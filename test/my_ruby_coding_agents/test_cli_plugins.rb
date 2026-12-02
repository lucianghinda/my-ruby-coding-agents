# frozen_string_literal: true

require "test_helper"

# install --advisor and --skills: the plugin commands that run after the agent files.
class TestCLIPlugins < Minitest::Test
  include CLIHelpers

  def setup
    @dir = Dir.mktmpdir
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def test_advisor_flag_runs_plugin_commands_after_the_install
    calls = []
    runner = ->(argv, dir) { calls << [argv, dir] && ["done", true] }
    code, out, = run_cli("install", @dir, "--claude", "--advisor", plugin_runner: runner)
    assert_equal 0, code
    assert_includes out, "write .claude/agents/advisor.md"
    assert_equal [%w[claude plugin marketplace add lucianghinda/my-ruby-coding-agents],
                  %w[claude plugin install advisor@my-ruby-coding-agents --scope project]], calls.map(&:first)
    assert_equal([File.realpath(@dir)] * 2, calls.map { |_, dir| File.realpath(dir) })
  end

  def test_advisor_source_overrides_the_marketplace_source_and_dry_run_only_prints
    calls = []
    runner = ->(argv, _dir) { calls << argv }
    code, out, = run_cli("install", @dir, "--codex", "--advisor", "--advisor-source", "/tmp/co", "--dry-run",
                         plugin_runner: runner)
    assert_equal 0, code
    assert_includes out, "would run codex plugin marketplace add /tmp/co"
    assert_empty calls
  end

  def test_advisor_flag_exits_one_when_a_plugin_command_fails
    code, out, = run_cli("install", @dir, "--advisor", plugin_runner: ->(_argv, _dir) { ["no network", false] })
    assert_equal 1, code
    assert_includes out, "failed: codex plugin marketplace add"
  end

  def test_skills_flag_installs_the_change_workflow_plugin_after_advisor
    calls = []
    runner = ->(argv, _dir) { calls << argv && ["", true] }
    code, = run_cli("install", @dir, "--claude", "--advisor", "--skills", "--plugin-source", "/tmp/co",
                    plugin_runner: runner)
    assert_equal 0, code
    assert_equal [%w[claude plugin marketplace add /tmp/co],
                  %w[claude plugin install advisor@my-ruby-coding-agents --scope project],
                  %w[claude plugin install change-workflow@my-ruby-coding-agents --scope project]], calls
  end

  def test_pr_watch_flag_installs_the_pr_watch_plugin
    calls = []
    code, = run_cli("install", @dir, "--codex", "--pr-watch", plugin_runner: lambda { |argv, _dir|
      calls << argv && ["", true]
    })
    assert_equal 0, code
    assert_equal %w[codex plugin add pr-watch@my-ruby-coding-agents], calls.last
  end

  def test_install_without_advisor_flag_runs_no_plugin_commands
    code, = run_cli("install", @dir, plugin_runner: ->(_argv, _dir) { flunk "must not run" })
    assert_equal 0, code
  end
end
