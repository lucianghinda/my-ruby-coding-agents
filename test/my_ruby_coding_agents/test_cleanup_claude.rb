# frozen_string_literal: true

require "test_helper"

# cleanup and what the gem wrote for Claude Code before those agents moved to
# the my-agents plugin: the agent files under the current names and the hook
# script.
class TestCleanupClaude < Minitest::Test
  include CleanupHelpers

  HOOKS = ".claude/hooks/my-ruby-coding-agents"

  def test_removes_unedited_claude_agent_files_the_hook_script_and_its_folder
    generated(in_project(".claude/agents/debugger.md"))
    generated(in_project(".claude/agents/rails_explorer.md"))
    hook_script
    code, out, = cleanup
    assert_equal 0, code
    assert_equal ["remove .claude/agents/debugger.md", "remove .claude/agents/rails_explorer.md",
                  "remove #{HOOKS}/memory_check.rb", "remove #{HOOKS}/ (empty folder)",
                  "removed 3, renamed 0, skipped 0"], out
    assert_equal %w[.claude/agents .claude/hooks], Dir.glob(".claude/**/*", base: @project).sort
  end

  def test_removes_the_claude_file_of_every_bundled_agent
    names = MyRubyCodingAgents::Templates.agents(MyRubyCodingAgents::Templates.models).map(&:name)
    names.each { |name| generated(in_project(".claude/agents/#{name}.md")) }
    _, out, = cleanup
    assert_equal 19, names.length
    assert_equal names.sort.map { |name| "remove .claude/agents/#{name}.md" }, out[0..-2]
    assert_empty Dir.children(in_project(".claude/agents"))
  end

  def test_leaves_the_current_codex_files_the_guide_files_and_the_settings
    kept = %w[.codex/agents/debugger.toml .codex/agents/rails-explorer.toml].map { |name| generated(in_project(name)) }
    kept += %w[CLAUDE.md AGENTS.md .claude/settings.json].map { |name| write(in_project(name), "keep\n") }
    generated(in_project(".claude/agents/debugger.md"))
    _, out, = cleanup
    assert_equal ["remove .claude/agents/debugger.md", "removed 1, renamed 0, skipped 0"], out
    kept.each { |path| assert File.file?(path), path }
  end

  def test_codex_flag_leaves_every_claude_file
    generated(in_project(".claude/agents/debugger.md"))
    hook_script
    before = tree
    assert_equal ["Nothing to clean up."], cleanup("--codex")[1]
    assert_equal before, tree
  end

  def test_user_removes_from_the_claude_home_and_leaves_the_project_alone
    home = File.join(@root, "claude-home")
    ENV["CLAUDE_CONFIG_DIR"] = home
    generated(File.join(home, "agents/debugger.md"))
    hook_script(home)
    kept = generated(in_project(".claude/agents/debugger.md"))
    _, out, = Dir.chdir(@project) { run_cli("cleanup", "--user") }
    assert_equal "remove #{home}/agents/debugger.md\nremove #{home}/hooks/my-ruby-coding-agents/memory_check.rb\n" \
                 "remove #{home}/hooks/my-ruby-coding-agents/ (empty folder)\nremoved 2, renamed 0, skipped 0\n", out
    assert File.file?(kept)
  end

  def test_dry_run_changes_nothing
    generated(in_project(".claude/agents/debugger.md"))
    generated(in_project(".codex/agents/debugger.toml"))
    hook_script
    before = tree
    assert_equal "would remove 2, would rename 0, skipped 0", cleanup("--dry-run")[1].last
    assert_equal before, tree
  end

  def test_dry_run_names_the_same_paths_as_the_real_run
    generated(in_project(".claude/agents/debugger.md"))
    hook_script
    planned = cleanup("--dry-run")[1].first(3)
    assert_equal ["would remove .claude/agents/debugger.md", "would remove #{HOOKS}/memory_check.rb",
                  "would remove #{HOOKS}/ (empty folder)"], planned
    assert_equal(planned.map { |line| line.delete_prefix("would ") }, cleanup[1].first(3))
  end

  def test_a_second_run_does_nothing
    generated(in_project(".claude/agents/debugger.md"))
    hook_script
    cleanup
    after_first = tree
    assert_equal ["Nothing to clean up."], cleanup[1]
    assert_equal after_first, tree
  end
end
