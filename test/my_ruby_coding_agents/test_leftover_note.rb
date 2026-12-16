# frozen_string_literal: true

require "test_helper"

# install and status say when the Claude Code files of an older install are
# still in place. Neither removes them; only cleanup does.
class TestLeftoverNote < Minitest::Test
  include CleanupHelpers

  def setup
    super
    @agent = generated(in_project(".claude/agents/debugger.md"))
    @script = hook_script
  end

  def test_install_prints_one_note_and_removes_nothing
    before = [@agent, @script].map { |path| File.read(path) }
    code, _, err = run_cli("install", @project)
    assert_equal 0, code
    assert_equal "note: 2 Claude Code files of an older install still in place. Claude Code now gets its agents " \
                 "from the my-agents plugin. Remove with: my-ruby-coding-agents cleanup #{@project} " \
                 "(add --dry-run to see the list first)\n", err
    assert_equal(before, [@agent, @script].map { |path| File.read(path) })
  end

  def test_status_prints_the_same_note_once_and_keeps_its_exit_code
    _, _, install_err = run_cli("install", @project, "--claude")
    code, out, err = run_cli("status", @project, "--claude")
    assert_equal 0, code, "leftover files do not make status fail"
    assert_equal "up to date    CLAUDE.md\n", out
    assert_equal install_err, err
    assert_equal 1, err.lines.length
  end

  def test_dry_run_install_prints_the_note_too
    assert_match(/\Anote: 2 Claude Code files/, run_cli("install", @project, "--dry-run")[2])
  end

  def test_the_note_names_no_directory_when_none_was_given
    _, _, err = Dir.chdir(@project) { run_cli("status", "--claude") }
    assert_includes err, "Remove with: my-ruby-coding-agents cleanup (add --dry-run"
  end

  def test_user_install_looks_in_the_claude_home_and_names_the_user_flag
    assert_empty run_cli("install", "--user")[2], "the project's files are not the user's"
    generated(File.join(@home, ".claude/agents/advisor.md"))
    _, _, err = run_cli("status", "--user")
    assert_includes err, "note: 1 Claude Code file of an older install"
    assert_includes err, "my-ruby-coding-agents cleanup --user (add"
  end

  def test_no_note_for_codex_alone
    assert_empty run_cli("install", @project, "--codex")[2]
    assert_empty run_cli("status", @project, "--codex")[2]
  end

  def test_no_note_once_cleanup_ran
    cleanup
    assert_empty run_cli("install", @project)[2]
    assert_empty run_cli("status", @project)[2]
  end

  def test_no_note_for_files_cleanup_would_keep
    [@agent, @script].each { |path| File.write(path, "# mine\n", mode: "a") }
    write(in_project(".claude/agents/advisor.md"), "My own agent.\n")
    assert_empty run_cli("install", @project)[2]
  end
end
