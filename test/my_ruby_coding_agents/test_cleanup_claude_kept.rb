# frozen_string_literal: true

require "test_helper"

# What cleanup keeps of an older Claude Code install: a file somebody edited,
# a file the gem did not write, a symlink, and a hook folder still in use.
class TestCleanupClaudeKept < Minitest::Test
  include CleanupHelpers

  HOOKS = ".claude/hooks/my-ruby-coding-agents"
  SCRIPT = "#{HOOKS}/memory_check.rb".freeze

  def test_keeps_an_edited_agent_file_one_it_did_not_write_and_a_symlink
    File.write(generated(in_project(".claude/agents/advisor.md")), "My own rule.\n", mode: "a")
    write(in_project(".claude/agents/debugger.md"), "---\nname: debugger\n---\nMine.\n")
    File.symlink(generated(File.join(@root, "dotfiles/pr-reviewer.md")), in_project(".claude/agents/pr-reviewer.md"))
    assert_nothing_changes ["skip .claude/agents/advisor.md (edited; left in place)",
                            "skip .claude/agents/debugger.md (not written by this gem; left in place)",
                            "skip .claude/agents/pr-reviewer.md (symlink; left in place)",
                            "Nothing to clean up (skipped 3)."]
  end

  def test_keeps_an_edited_hook_script_and_its_folder
    File.write(hook_script, "# mine\n", mode: "a")
    assert_nothing_changes ["skip #{SCRIPT} (edited; left in place)", "Nothing to clean up (skipped 1)."]
  end

  def test_keeps_a_hook_script_it_did_not_write
    write(in_project(SCRIPT), "puts 1\n")
    assert_nothing_changes ["skip #{SCRIPT} (not written by this gem; left in place)",
                            "Nothing to clean up (skipped 1)."]
  end

  def test_keeps_a_hook_script_that_is_a_symlink
    FileUtils.mkdir_p(in_project(HOOKS))
    File.symlink(hook_script(File.join(@root, "dotfiles")), in_project(SCRIPT))
    assert_nothing_changes ["skip #{SCRIPT} (symlink; left in place)", "Nothing to clean up (skipped 1)."]
  end

  def test_keeps_the_hook_folder_when_another_file_is_in_it
    hook_script
    other = write(in_project("#{HOOKS}/mine.rb"), "puts 1\n")
    assert_equal ["remove #{SCRIPT}", "removed 1, renamed 0, skipped 0"], cleanup[1]
    assert File.file?(other)
  end

  def test_keeps_a_hook_folder_that_is_a_symlink
    real = File.dirname(hook_script(File.join(@root, "dotfiles")))
    FileUtils.mkdir_p(in_project(".claude/hooks"))
    File.symlink(real, in_project(HOOKS))
    assert_equal ["remove #{SCRIPT}", "removed 1, renamed 0, skipped 0"], cleanup[1]
    assert File.symlink?(in_project(HOOKS))
    assert File.directory?(real)
  end

  def test_keeps_the_hook_script_and_its_folder_while_an_edited_agent_file_names_it
    edited_agent(hooks: true)
    generated(in_project(".claude/agents/advisor.md"))
    assert_equal ["would remove .claude/agents/advisor.md", "skip .claude/agents/debugger.md (edited; left in place)",
                  "skip #{SCRIPT} (still used by a kept agent file; left in place)",
                  "would remove 1, would rename 0, skipped 2"], cleanup("--dry-run")[1]
    assert_equal "removed 1, renamed 0, skipped 2", cleanup[1].last
    assert_nothing_changes ["skip .claude/agents/debugger.md (edited; left in place)",
                            "skip #{SCRIPT} (still used by a kept agent file; left in place)",
                            "Nothing to clean up (skipped 2)."]
    assert File.file?(in_project(SCRIPT))
  end

  def test_removes_the_hook_script_when_the_edited_agent_file_does_not_name_it
    edited_agent(hooks: false)
    assert_equal ["skip .claude/agents/debugger.md (edited; left in place)", "remove #{SCRIPT}",
                  "remove #{HOOKS}/ (empty folder)", "removed 1, renamed 0, skipped 1"], cleanup[1]
  end

  def test_keeps_the_hook_script_while_an_agent_file_is_a_symlink
    hook_script
    FileUtils.mkdir_p(in_project(".claude/agents"))
    File.symlink(generated(File.join(@root, "dotfiles/debugger.md")), in_project(".claude/agents/debugger.md"))
    assert_nothing_changes ["skip .claude/agents/debugger.md (symlink; left in place)",
                            "skip #{SCRIPT} (still used by a kept agent file; left in place)",
                            "Nothing to clean up (skipped 2)."]
  end

  def test_the_leftover_note_does_not_count_a_hook_script_that_stays
    edited_agent(hooks: true)
    generated(in_project(".claude/agents/advisor.md"))
    assert_includes run_cli("status", @project, "--claude")[2], "note: 1 Claude Code file of an older install"
    cleanup
    assert_empty run_cli("status", @project, "--claude")[2]
  end

  private

  # The hook script and an agent file somebody edited, with or without the
  # hooks older versions wrote into it.
  def edited_agent(hooks:)
    script = hook_script
    command = hooks ? "hooks: ruby #{script} stop /notes/context/agents/debugger.md\n" : ""
    text = "---\nname: debugger\n#{command}---\nFind the cause.\n"
    text = MyRubyCodingAgents::Generated.stamp(text, style: :markdown)
    write(in_project(".claude/agents/debugger.md"), "#{text}My own rule.\n")
  end

  def assert_nothing_changes(lines)
    before = tree
    assert_equal lines, cleanup[1]
    assert_equal before, tree
  end
end
