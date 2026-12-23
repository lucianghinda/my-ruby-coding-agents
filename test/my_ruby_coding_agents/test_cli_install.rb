# frozen_string_literal: true

require "test_helper"

class TestCLIInstall < Minitest::Test
  include CLIHelpers

  def setup
    @dir = Dir.mktmpdir
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def test_install_defaults_to_current_directory_and_both_targets
    code, out, = Dir.chdir(@dir) { run_cli("install", "--dry-run") }
    assert_equal 0, code
    assert_includes out, "would write .codex/agents/rails-explorer.toml"
    assert_includes out, "would write CLAUDE.md"
    refute_includes out, ".claude/agents/"
    assert_empty Dir.children(@dir)
  end

  def test_install_writes_no_claude_agent_files_and_no_hook_script
    code, out, = run_cli("install", @dir)
    assert_equal 0, code
    assert_equal 21, out.lines.grep(/\Awrite /).length, "19 Codex agents and the two guide files"
    assert_equal %w[.codex AGENTS.md CLAUDE.md], Dir.children(@dir).sort
  end

  def test_codex_flag_limits_writes_to_codex_files
    _, out, = run_cli("install", @dir, "--codex", "--dry-run")
    assert_includes out, ".codex/agents/"
    refute_match(/claude/i, out)
  end

  def test_claude_flag_limits_writes_to_the_claude_guide_file
    _, out, = run_cli("install", @dir, "--claude", "--dry-run")
    assert_equal "would write CLAUDE.md\n", out.lines.first
    refute_match(%r{codex|AGENTS\.md|agents/}, out)
  end

  def test_agy_flag_writes_agents_markdown_and_guide_without_touching_claude_or_codex
    code, out, = run_cli("install", @dir, "--agy")
    assert_equal 0, code
    assert_equal 20, out.lines.grep(/\Awrite /).length, "19 AGY agents and AGENTS.md"
    assert_equal %w[.agents AGENTS.md], Dir.children(@dir).sort
    assert_includes File.read(File.join(@dir, ".agents/agents/rails-explorer.md")), "model: flash\n"
  end

  def test_install_fills_model_routing_in_both_instruction_files
    run_cli("install", @dir)
    content = File.read(File.join(@dir, "AGENTS.md"))
    refute_includes content, "{{model_routing}}"
    assert_includes content, "Model assignments are starting points. Model tiers: `fast` for quick read-only " \
                             "lookups (Codex gpt-6-luna low, Claude sonnet low, AGY flash): `rails-explorer`. "
    claude = File.read(File.join(@dir, "CLAUDE.md"))
    assert_includes claude, "Claude sonnet low, AGY flash): `my-agents:rails-explorer`. "
    assert_equal content.gsub("`my-agents:", "`"), claude.gsub("`my-agents:", "`"), "only the agent names differ"
  end

  def test_claude_md_names_every_bundled_agent_in_full_and_agents_md_none
    run_cli("install", @dir)
    claude = File.read(File.join(@dir, "CLAUDE.md"))
    names = MyRubyCodingAgents::Templates.agents(MyRubyCodingAgents::Templates.models).map(&:name)
    names.each do |name|
      assert_includes claude, "`my-agents:#{name}`"
      refute_includes claude, "`#{name}`"
    end
    refute_includes File.read(File.join(@dir, "AGENTS.md")), "my-agents:"
  end

  def test_repeat_install_only_skips
    run_cli("install", @dir)
    _, out, = run_cli("install", @dir, "--no-plugin")
    assert out.lines.all? { |line| line.start_with?("skip ") }, out
  end

  def test_force_flag_overwrites_edited_agent_file
    run_cli("install", @dir, "--codex")
    File.write(codex_explorer_path, "# my notes\n", mode: "a")
    _, out, = run_cli("install", @dir, "--codex", "--force")
    assert_includes out, "overwrite .codex/agents/rails-explorer.toml\n"
    refute_includes File.read(codex_explorer_path), "# my notes"
  end

  def test_status_exits_one_before_install
    code, out, = run_cli("status", @dir)
    assert_equal 1, code
    assert_includes out, "missing block AGENTS.md"
  end

  def test_status_exits_zero_after_install
    run_cli("install", @dir)
    code, out, = run_cli("status", @dir)
    assert_equal 0, code
    assert_equal 21, out.lines.length
    assert out.lines.all? { |line| line.start_with?("up to date ") }, out
  end

  def test_status_claude_checks_the_guide_block_and_not_the_plugin
    run_cli("install", @dir, "--claude", "--no-plugin")
    assert_equal [0, "up to date    CLAUDE.md\n", ""], run_cli("status", @dir, "--claude")
  end

  def test_status_reports_edited_agent_and_exits_one
    run_cli("install", @dir, "--codex")
    File.write(codex_explorer_path, "# my notes\n", mode: "a")
    code, out, = run_cli("status", @dir, "--codex")
    assert_equal 1, code
    assert_includes out, "edited        .codex/agents/rails-explorer.toml\n"
    refute_includes out, ".claude/"
  end

  private

  def codex_explorer_path = File.join(@dir, ".codex/agents/rails-explorer.toml")
end
