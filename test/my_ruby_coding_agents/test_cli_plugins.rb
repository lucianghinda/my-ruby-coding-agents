# frozen_string_literal: true

require "test_helper"

# install and the plugin commands that run after the file writes: the
# my-agents plugin for Claude Code by default, and --advisor, --skills and
# --pr-watch for each selected tool.
class TestCLIPlugins < Minitest::Test
  include CLIHelpers

  MARKETPLACE = %w[claude plugin marketplace add lucianghinda/my-ruby-coding-agents].freeze
  MY_AGENTS = %w[claude plugin install my-agents@my-ruby-coding-agents --scope project].freeze

  def setup
    @dir = Dir.mktmpdir
    @calls = []
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def test_plain_install_installs_the_my_agents_plugin_into_claude_code_only
    code, out, = install
    assert_equal 0, code
    assert_equal [MARKETPLACE, MY_AGENTS], @calls
    assert_equal ["write CLAUDE.md", "run #{MARKETPLACE.join(" ")}", "run #{MY_AGENTS.join(" ")}"],
                 out.lines(chomp: true).last(3)
  end

  def test_the_plugin_commands_run_in_the_project_directory
    dirs = []
    run_cli("install", @dir, "--claude", plugin_runner: ->(_argv, dir) { dirs << dir && ["", true] })
    assert_equal([File.realpath(@dir)] * 2, dirs.map { |dir| File.realpath(dir) })
  end

  def test_no_plugin_flag_runs_no_command
    code, out, = install("--no-plugin")
    assert_equal 0, code
    assert_empty @calls
    refute_includes out, "run "
    assert File.file?(File.join(@dir, "CLAUDE.md")), "the guide block is still written"
  end

  def test_codex_alone_runs_no_command
    code, = install("--codex")
    assert_equal 0, code
    assert_empty @calls
  end

  def test_dry_run_prints_the_commands_and_runs_none
    code, out, = install("--dry-run")
    assert_equal 0, code
    assert_empty @calls
    assert_equal ["would run #{MARKETPLACE.join(" ")}", "would run #{MY_AGENTS.join(" ")}"],
                 out.lines(chomp: true).last(2)
    assert_empty Dir.children(@dir)
  end

  def test_claude_code_missing_from_path_is_reported_and_the_install_still_exits_zero
    code, out, = run_cli("install", @dir, "--claude", plugin_runner: ->(_argv, _dir) {})
    assert_equal 0, code
    assert_equal "write CLAUDE.md\nrun #{MARKETPLACE.join(" ")}\nskip claude plugin (claude not found on PATH)\n", out
  end

  def test_a_failing_my_agents_command_exits_one
    runner = ->(argv, _dir) { argv[2] == "install" ? ["no network", false] : ["", true] }
    code, out, = run_cli("install", @dir, plugin_runner: runner)
    assert_equal 1, code
    assert_includes out, "no network\nfailed: #{MY_AGENTS.join(" ")}\n"
  end

  def test_advisor_flag_adds_its_plugin_to_the_same_run_for_both_tools
    code, out, = install("--advisor")
    assert_equal 0, code
    refute_includes out, ".claude/agents/"
    assert_equal [%w[codex plugin marketplace add lucianghinda/my-ruby-coding-agents],
                  %w[codex plugin add advisor@my-ruby-coding-agents], MARKETPLACE, MY_AGENTS,
                  %w[claude plugin install advisor@my-ruby-coding-agents --scope project]], @calls
  end

  def test_no_plugin_with_advisor_installs_only_the_advisor_plugin
    install("--claude", "--no-plugin", "--advisor")
    assert_equal [MARKETPLACE, %w[claude plugin install advisor@my-ruby-coding-agents --scope project]], @calls
  end

  def test_advisor_source_overrides_the_marketplace_source_and_dry_run_only_prints
    code, out, = install("--codex", "--advisor", "--advisor-source", "/tmp/co", "--dry-run")
    assert_equal 0, code
    assert_includes out, "would run codex plugin marketplace add /tmp/co"
    assert_empty @calls
  end

  def test_advisor_flag_exits_one_when_a_plugin_command_fails
    code, out, = run_cli("install", @dir, "--advisor", plugin_runner: ->(_argv, _dir) { ["no network", false] })
    assert_equal 1, code
    assert_includes out, "failed: codex plugin marketplace add"
  end

  def test_skills_flag_installs_the_change_workflow_plugin_after_advisor
    code, = install("--claude", "--advisor", "--skills", "--plugin-source", "/tmp/co")
    assert_equal 0, code
    assert_equal [%w[claude plugin marketplace add /tmp/co], MY_AGENTS,
                  %w[claude plugin install advisor@my-ruby-coding-agents --scope project],
                  %w[claude plugin install change-workflow@my-ruby-coding-agents --scope project]], @calls
  end

  def test_pr_watch_flag_installs_the_pr_watch_plugin
    code, = install("--codex", "--pr-watch")
    assert_equal 0, code
    assert_equal %w[codex plugin add pr-watch@my-ruby-coding-agents], @calls.last
  end

  def test_no_plugin_is_an_install_option_only
    code, _, err = run_cli("status", @dir, "--no-plugin")
    assert_equal 2, code
    assert_includes err, "--no-plugin"
    assert_includes run_cli("install", "--help")[1], "--no-plugin"
  end

  private

  # Runs install on the temp project with a runner that records each command.
  def install(*options)
    run_cli("install", @dir, *options, plugin_runner: ->(argv, _dir) { @calls << argv && ["", true] })
  end
end
