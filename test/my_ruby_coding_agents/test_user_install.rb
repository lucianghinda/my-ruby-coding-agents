# frozen_string_literal: true

require "test_helper"

# install --user and status --user: files go to the tool homes, never the project.
class TestUserInstall < Minitest::Test
  include CLIHelpers

  def setup
    @home = File.realpath(Dir.mktmpdir)
    @project = Dir.mktmpdir
    @saved = ENV.to_h.slice("HOME", "CODEX_HOME", "CLAUDE_CONFIG_DIR")
    ENV["HOME"] = @home
    ENV.delete("CODEX_HOME")
    ENV.delete("CLAUDE_CONFIG_DIR")
  end

  def teardown
    %w[HOME CODEX_HOME CLAUDE_CONFIG_DIR].each { |key| ENV[key] = @saved[key] }
    FileUtils.remove_entry(@home)
    FileUtils.remove_entry(@project)
  end

  def test_user_install_writes_to_the_tool_homes_and_not_the_project
    code, out, = Dir.chdir(@project) { run_cli("install", "--user") }
    assert_equal 0, code
    assert File.file?(File.join(@home, ".codex/agents/rails-explorer.toml"))
    assert_equal ["CLAUDE.md"], Dir.children(File.join(@home, ".claude")), "no agents folder, no hooks folder"
    assert_includes out, "write ~/.codex/agents/rails-explorer.toml"
    assert_includes out, "write ~/.claude/CLAUDE.md"
    assert_empty Dir.children(@project)
  end

  def test_user_install_puts_the_guide_in_each_tool_home
    run_cli("install", "--user")
    assert_includes File.read(File.join(@home, ".codex/AGENTS.md")), "my-ruby-coding-agents:start"
    assert_includes File.read(File.join(@home, ".claude/CLAUDE.md")), "my-ruby-coding-agents:start"
  end

  def test_tool_home_variables_move_the_files_and_show_full_paths
    codex_home = File.join(@project, "codex-home")
    ENV["CODEX_HOME"] = codex_home
    ENV["CLAUDE_CONFIG_DIR"] = ""
    code, out, = run_cli("install", "--user", "--dry-run")
    assert_equal 0, code
    assert_includes out, "would write #{codex_home}/agents/rails-explorer.toml"
    assert_includes out, "would write ~/.claude/CLAUDE.md", "an empty variable keeps the default"
  end

  def test_status_user_is_clean_after_a_user_install
    run_cli("install", "--user")
    code, out, = run_cli("status", "--user")
    assert_equal 0, code
    assert_includes out, "up to date    ~/.claude/CLAUDE.md"
  end

  def test_user_with_a_directory_is_a_usage_error
    code, _out, err = run_cli("install", "--user", @project)
    assert_equal 2, code
    assert_includes err, "--user uses your home folders"
  end

  def test_user_plugins_install_with_user_scope_from_the_home_folder
    calls = []
    runner = ->(argv, dir) { calls << [argv, dir] && ["", true] }
    code, = run_cli("install", "--user", "--claude", "--skills", plugin_runner: runner)
    assert_equal 0, code
    assert_equal [%w[claude plugin install my-agents@my-ruby-coding-agents --scope user],
                  %w[claude plugin install change-workflow@my-ruby-coding-agents --scope user]],
                 calls.last(2).map(&:first)
    assert_equal([@home] * 3, calls.map { |_, dir| File.realpath(dir) })
  end

  def test_user_install_for_agy_writes_to_gemini_config
    code, out, = Dir.chdir(@project) { run_cli("install", "--user", "--agy") }
    assert_equal 0, code
    assert File.file?(File.join(@home, ".gemini/config/agents/rails-explorer.md"))
    assert_includes File.read(File.join(@home, ".gemini/config/AGENTS.md")), "my-ruby-coding-agents:start"
    assert_includes out, "write ~/.gemini/config/agents/rails-explorer.md"
    assert_empty Dir.children(@project)
  end
end
