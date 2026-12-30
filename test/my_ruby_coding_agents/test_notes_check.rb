# frozen_string_literal: true

require "test_helper"
require "json"

class TestNotesCheck < Minitest::Test
  def setup
    @home = File.realpath(Dir.mktmpdir)
    @notes = File.join(@home, "notes")
  end

  def teardown
    FileUtils.remove_entry(@home)
  end

  def test_unset_notes_folder_is_the_only_problem
    problems = check(env: {}).problems
    assert_equal 1, problems.length
    assert_includes problems.first, "NOTES_FOLDER is not set"
    assert_empty check(env: {}).init
  end

  def test_missing_folder_points_at_init
    assert_includes check(targets: []).problems.first, "my-ruby-coding-agents notes --init"
  end

  def test_init_creates_the_standard_subfolders_once
    starters = MyRubyCodingAgents::NotesCheck::STARTERS.keys
    assert_equal (NotesCheckSubfolders + starters).map { |name| File.join(@notes, name) }, check.init
    assert_empty check.init
    assert_empty check(targets: []).problems
  end

  def test_a_memory_import_that_does_not_resolve_is_a_problem
    check.init
    write("notes/context/agents/rails-explorer.md", "@../missing.md\n")
    assert_includes check(targets: []).problems.first, "rails-explorer.md imports @../missing.md, which does not"
  end

  def test_a_folder_inside_a_git_repository_is_a_problem
    system("git", "init", "-q", @home, exception: true)
    check.init
    assert_includes check(targets: []).problems.first, "inside the git repository #{@home}"
  end

  def test_codex_needs_the_folder_in_writable_roots
    check.init
    assert_includes check(targets: [:codex]).problems.first, "writable_roots = [\"#{@notes}\"]"
    write(".codex/config.toml", "model = \"x\"\n")
    assert_equal 1, check(targets: [:codex]).problems.length, "a config without the folder"
    write(".codex/config.toml", "[sandbox_workspace_write]\nwritable_roots = [\"#{@notes}\"]\n")
    assert_empty check(targets: [:codex]).problems
  end

  def test_codex_home_moves_the_config
    check.init
    write("elsewhere/config.toml", "writable_roots = [\"#{@notes}\"]\n")
    assert_empty check(targets: [:codex], env: env("CODEX_HOME" => File.join(@home, "elsewhere"))).problems
  end

  def test_claude_needs_the_folder_in_additional_directories
    check.init
    assert_includes check(targets: [:claude]).problems.first, "additionalDirectories"
    write(".claude/settings.json", JSON.generate("permissions" => { "additionalDirectories" => ["~/notes"] }))
    assert_empty check(targets: [:claude]).problems
  end

  def test_claude_reports_a_skill_turned_off_by_name
    check.init
    settings = { "skillOverrides" => { "open-decision" => "off", "other" => "off" },
                 "permissions" => { "additionalDirectories" => [@notes] } }
    write(".claude/settings.json", JSON.generate(settings))
    assert_equal ["#{@home}/.claude/settings.json turns the open-decision skill off " \
                  "(\"skillOverrides\": { \"open-decision\": \"off\" }). Remove that line."],
                 check(targets: [:claude]).problems
  end

  def test_agy_needs_read_and_write_permissions_for_the_notes_folder
    check.init
    assert_includes check(targets: [:agy]).problems.first, "read_file(#{@notes})"
    write(".gemini/antigravity-cli/settings.json",
          JSON.generate("permissions" => { "allow" => ["read_file(~/notes)", "write_file(/other)"] }))
    assert_equal 1, check(targets: [:agy]).problems.length
    write(".gemini/antigravity-cli/settings.json",
          JSON.generate("permissions" => { "allow" => ["read_file(~/notes)", "write_file(~/notes)"] }))
    assert_empty check(targets: [:agy]).problems
  end

  private

  NotesCheckSubfolders = MyRubyCodingAgents::NotesCheck::SUBFOLDERS

  def env(extra = {})
    { "NOTES_FOLDER" => @notes }.merge(extra)
  end

  def check(targets: %i[codex claude], env: self.env)
    MyRubyCodingAgents::NotesCheck.new(targets:, env:, home: @home)
  end

  def write(relative, content)
    path = File.join(@home, relative)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
  end
end
