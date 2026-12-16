# frozen_string_literal: true

require "test_helper"

# cleanup and the agent files under the old underscore names.
class TestCleanupAgents < Minitest::Test
  include CleanupHelpers

  def test_removes_unedited_old_files_of_both_tools_from_a_project
    claude = generated(in_project(".claude/agents/chief_of_staff.md"))
    codex = generated(in_project(".codex/agents/chief_of_staff.toml"))
    code, out, = cleanup
    assert_equal 0, code
    assert_equal ["remove .codex/agents/chief_of_staff.toml", "remove .claude/agents/chief_of_staff.md",
                  "removed 2, renamed 0, skipped 0"], out
    refute File.exist?(claude)
    refute File.exist?(codex)
  end

  def test_user_removes_from_the_tool_homes_and_leaves_the_project_alone
    ENV["CODEX_HOME"] = File.join(@root, "codex-home")
    generated(File.join(@home, ".claude/agents/rails_explorer.md"))
    generated(File.join(@root, "codex-home/agents/rails_explorer.toml"))
    kept = generated(in_project(".claude/agents/rails_explorer.md"))
    code, out, = Dir.chdir(@project) { run_cli("cleanup", "--user") }
    assert_equal 0, code
    assert_equal "remove #{@root}/codex-home/agents/rails_explorer.toml\nremove ~/.claude/agents/rails_explorer.md\n" \
                 "removed 2, renamed 0, skipped 0\n", out
    assert File.file?(kept)
  end

  def test_a_target_flag_limits_the_cleanup_to_that_tool
    generated(in_project(".claude/agents/pr_reviewer.md"))
    codex = generated(in_project(".codex/agents/pr_reviewer.toml"))
    _, out, = cleanup("--claude")
    assert_equal ["remove .claude/agents/pr_reviewer.md", "removed 1, renamed 0, skipped 0"], out
    assert File.file?(codex)
  end

  def test_cleans_the_current_folder_when_no_directory_is_given
    generated(in_project(".claude/agents/test_designer.md"))
    _, out, = Dir.chdir(@project) { run_cli("cleanup") }
    assert_includes out, "remove .claude/agents/test_designer.md\n"
  end

  def test_keeps_an_edited_old_file_and_reports_it
    path = generated(in_project(".claude/agents/pr_reviewer.md"))
    File.write(path, "#{File.read(path)}My own rule.\n")
    before = tree
    code, out, = cleanup
    assert_equal 0, code
    assert_equal ["skip .claude/agents/pr_reviewer.md (edited; left in place)", "Nothing to clean up (skipped 1)."], out
    assert_equal before, tree
  end

  def test_keeps_an_old_named_file_the_gem_did_not_write
    write(in_project(".codex/agents/security_mapper.toml"), "name = \"mine\"\n")
    before = tree
    _, out, = cleanup
    assert_equal "skip .codex/agents/security_mapper.toml (not written by this gem; left in place)", out.first
    assert_equal before, tree
  end

  def test_skips_a_symlink_even_when_it_points_at_an_unedited_generated_file
    FileUtils.mkdir_p(in_project(".claude/agents"))
    File.symlink(generated(File.join(@root, "dotfiles/chief.md")), in_project(".claude/agents/chief_of_staff.md"))
    FileUtils.mkdir_p(in_project(".codex/agents"))
    File.symlink(File.join(@root, "gone.toml"), in_project(".codex/agents/ui_implementer.toml"))
    before = tree
    _, out, = cleanup
    assert_equal ["skip .codex/agents/ui_implementer.toml (symlink; left in place)",
                  "skip .claude/agents/chief_of_staff.md (symlink; left in place)",
                  "Nothing to clean up (skipped 2)."], out
    assert_equal before, tree
  end

  def test_leaves_current_files_and_other_underscore_names_alone
    %w[.claude/agents/chief-of-staff.md .codex/agents/chief-of-staff.toml
       .claude/agents/my_own_agent.md].each { |name| generated(in_project(name)) }
    %w[CLAUDE.md AGENTS.md .claude/settings.json
       .claude/hooks/my-ruby-coding-agents/memory_check.rb].each { |name| write(in_project(name), "keep\n") }
    FileUtils.mkdir_p(in_project(".claude/agents/chief_of_staff.md.d"))
    before = tree
    assert_equal ["Nothing to clean up."], cleanup[1]
    assert_equal before, tree
  end

  def test_every_old_name_maps_to_a_bundled_agent
    bundled = MyRubyCodingAgents::Templates.agents(MyRubyCodingAgents::Templates.models).map(&:name)
    assert_equal 15, MyRubyCodingAgents::Cleanup::OLD_NAMES.length
    assert_empty MyRubyCodingAgents::Cleanup::RENAMES.values - bundled
    assert_equal "chief-of-staff", MyRubyCodingAgents::Cleanup::RENAMES.fetch("chief_of_staff")
  end
end
