# frozen_string_literal: true

require "test_helper"

# install when the claude program is not on PATH: the plugin commands are
# skipped, the user is told what to run later, and the exit code stays 0.
class TestCLIMissingTool < Minitest::Test
  include CLIHelpers

  MARKETPLACE = %w[claude plugin marketplace add lucianghinda/my-ruby-coding-agents].freeze
  MY_AGENTS = %w[claude plugin install my-agents@my-ruby-coding-agents --scope project].freeze

  def setup
    @dir = Dir.mktmpdir
    @home = Dir.mktmpdir
    @saved = ENV.to_h.slice("HOME", "CODEX_HOME", "CLAUDE_CONFIG_DIR")
    ENV.update("HOME" => @home, "CODEX_HOME" => nil, "CLAUDE_CONFIG_DIR" => nil)
  end

  def teardown
    %w[HOME CODEX_HOME CLAUDE_CONFIG_DIR].each { |key| ENV[key] = @saved[key] }
    [@dir, @home].each { |dir| FileUtils.remove_entry(dir) }
  end

  def test_claude_code_missing_from_path_is_reported_and_the_install_still_exits_zero
    code, out, = run_cli("install", @dir, "--claude", "--advisor", plugin_runner: ->(_argv, _dir) {})
    assert_equal 0, code
    assert_equal <<~TEXT, out
      write CLAUDE.md
      run #{MARKETPLACE.join(" ")}
      skip claude plugin (claude not found on PATH)
      Nothing was installed for claude. Once claude is on PATH, run install again, or run:
        #{MARKETPLACE.join(" ")}
        #{MY_AGENTS.join(" ")}
        claude plugin install advisor@my-ruby-coding-agents --scope project
    TEXT
  end

  def test_the_commands_named_for_a_missing_claude_code_have_the_user_scope
    _, out, = run_cli("install", "--user", "--claude", plugin_runner: ->(_argv, _dir) {})
    assert_includes out, "  claude plugin install my-agents@my-ruby-coding-agents --scope user\n"
  end
end
