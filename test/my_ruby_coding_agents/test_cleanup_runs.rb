# frozen_string_literal: true

require "test_helper"

# cleanup as a whole: dry run, a second run, help and bad options.
class TestCleanupRuns < Minitest::Test
  include CleanupHelpers

  def setup
    super
    generated(in_project(".claude/agents/chief_of_staff.md"))
    generated(in_project(".codex/agents/chief_of_staff.toml"))
    write(in_project(".claude/agents/pr_reviewer.md"), "My own agent.\n")
    write(memory("chief_of_staff.md"), "Plan first.\n")
    write(memory("advisor.md"), "@chief_of_staff.md\n")
  end

  def test_dry_run_leaves_every_file_as_it_was
    before = tree
    code, out, = cleanup("--dry-run")
    assert_equal 0, code
    assert_equal "would remove 2, would rename 1, skipped 1", out.last
    assert_equal before, tree
  end

  def test_dry_run_names_the_same_paths_as_the_real_run
    _, planned, = cleanup("--dry-run")
    _, done, = cleanup
    assert_equal 6, done.length
    assert_equal done[0..-2], planned[0..-2].map { |line| line.delete_prefix("would ") }, "same lines without would"
    assert_equal "removed 2, renamed 1, skipped 1", done.last
  end

  def test_a_second_run_changes_nothing
    cleanup
    after_first = tree
    code, out, = cleanup
    assert_equal 0, code
    assert_equal "Nothing to clean up (skipped 1).", out.last
    assert_equal(["skip", "warning:"], out[0..-2].map { |line| line.split.first })
    assert_equal after_first, tree
  end

  def test_help_lists_the_cleanup_options_and_changes_nothing
    before = tree
    code, out, = run_cli("cleanup", @project, "--help")
    assert_equal 0, code
    assert_includes out, "Usage: my-ruby-coding-agents cleanup [DIR] [options]"
    assert_includes out, "--dry-run"
    refute_includes out, "--force"
    assert_equal before, tree
  end

  def test_the_main_help_lists_the_command
    assert_includes run_cli("--help")[1], "cleanup [DIR]  Remove files that older versions left behind"
  end

  def test_an_unknown_option_is_a_usage_error_and_changes_nothing
    before = tree
    code, out, err = cleanup("--force")
    assert_equal 2, code
    assert_includes err, "invalid option: --force"
    assert_empty out
    assert_equal before, tree
  end

  def test_user_with_a_directory_is_a_usage_error
    code, _, err = cleanup("--user")
    assert_equal 2, code
    assert_includes err, "--user uses your home folders"
  end

  def test_agy_cleanup_has_no_legacy_files_to_remove
    code, out, = run_cli("cleanup", @project, "--agy")
    assert_equal 0, code
    assert_includes out, "removed 0, renamed 1, skipped 0"
  end
end
