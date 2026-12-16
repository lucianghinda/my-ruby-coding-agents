# frozen_string_literal: true

require "test_helper"

# cleanup and the memory files in the notes folder.
class TestCleanupMemory < Minitest::Test
  include CleanupHelpers

  def test_renames_an_old_memory_file_and_keeps_its_content
    old = write(memory("chief_of_staff.md"), "Always plan first.\n")
    code, out, err = cleanup
    assert_equal 0, code
    assert_equal ["rename #{old} to #{memory("chief-of-staff.md")}", "removed 0, renamed 1, skipped 0"], out
    assert_equal "Always plan first.\n", File.read(memory("chief-of-staff.md"))
    refute File.exist?(old)
    assert_empty err
  end

  def test_skips_the_rename_when_the_new_name_exists_and_changes_nothing
    old = write(memory("pr_reviewer.md"), "old\n")
    write(memory("pr-reviewer.md"), "new\n")
    before = tree
    _, out, = cleanup
    assert_equal ["skip #{old} (pr-reviewer.md already exists; merge the two files by hand)",
                  "Nothing to clean up (skipped 1)."], out
    assert_equal before, tree
  end

  def test_a_broken_link_under_the_new_name_is_a_clash_too
    old = write(memory("pr_reviewer.md"), "old\n")
    File.symlink(File.join(@root, "gone.md"), memory("pr-reviewer.md"))
    before = tree
    assert_includes cleanup[1], "skip #{old} (pr-reviewer.md already exists; merge the two files by hand)"
    assert_equal before, tree
  end

  def test_skips_an_old_memory_file_that_is_a_symlink
    target = write(File.join(@root, "elsewhere.md"), "linked\n")
    FileUtils.mkdir_p(memory(""))
    File.symlink(target, memory("rails_explorer.md"))
    before = tree
    assert_equal ["skip #{memory("rails_explorer.md")} (symlink; left in place)", "Nothing to clean up (skipped 1)."],
                 cleanup[1]
    assert_equal before, tree
  end

  def test_reports_imports_that_still_name_an_old_memory_file_with_file_and_line
    index = write(File.join(@notes, "context/index.md"), "# Shared\n\n@agents/chief_of_staff.md\n@agents/debugger.md\n")
    write(memory("chief_of_staff.md"), "Plan first.\n")
    write(memory("advisor.md"), "See @#{memory("chief_of_staff.md")}.\n")
    _, out, = cleanup
    assert_equal ["warning: #{memory("advisor.md")}:1 imports @#{memory("chief_of_staff.md")}; " \
                  "change it to @#{memory("chief-of-staff.md")}",
                  "warning: #{index}:3 imports @agents/chief_of_staff.md; change it to @agents/chief-of-staff.md"],
                 out[1..2]
    assert_equal "# Shared\n\n@agents/chief_of_staff.md\n@agents/debugger.md\n", File.read(index)
  end

  def test_an_import_inside_code_is_not_reported
    write(memory("pr-reviewer.md"), "Review rules.\n")
    write(memory("advisor.md"), "```\n@pr_reviewer.md\n```\nUse `@pr_reviewer.md` here.\n\n@pr_reviewer.md\n")
    _, out, = cleanup
    assert_equal ["warning: #{memory("advisor.md")}:6 imports @pr_reviewer.md; change it to @pr-reviewer.md",
                  "Nothing to clean up."], out
  end

  def test_a_renamed_file_is_named_by_its_new_path_in_a_warning
    write(memory("pr_reviewer.md"), "@security_reviewer.md\n")
    write(memory("security_reviewer.md"), "Check auth.\n")
    _, out, = cleanup
    assert_includes out, "warning: #{memory("pr-reviewer.md")}:1 imports @security_reviewer.md; " \
                         "change it to @security-reviewer.md"
  end

  def test_a_warning_gives_the_new_name_only_when_that_file_exists_after_the_run
    write(memory("pr_reviewer.md"), "old\n")
    write(memory("pr-reviewer.md"), "new\n")
    File.symlink(write(File.join(@root, "elsewhere.md"), "linked\n"), memory("rails_explorer.md"))
    write(memory("advisor.md"), "@pr_reviewer.md\n@rails_explorer.md\n")
    _, out, = cleanup
    assert_includes out, "warning: #{memory("advisor.md")}:1 imports @pr_reviewer.md; change it to @pr-reviewer.md"
    assert_includes out, "warning: #{memory("advisor.md")}:2 imports @rails_explorer.md; rails-explorer.md does not " \
                         "exist; give the file that name first, then change this line"
  end

  def test_without_notes_folder_memory_files_are_not_checked
    old = write(memory("chief_of_staff.md"), "Plan first.\n")
    ENV["NOTES_FOLDER"] = ""
    code, out, err = cleanup
    assert_equal 0, code
    assert_equal "note: NOTES_FOLDER is not set, so memory files were not checked.\n", err
    assert_equal ["Nothing to clean up."], out
    assert File.file?(old)
  end

  def test_a_notes_folder_that_does_not_exist_is_nothing_to_clean_up
    assert_equal [0, ["Nothing to clean up."], ""], cleanup
  end

  def test_user_run_shows_notes_under_the_home_folder_with_a_tilde
    ENV["NOTES_FOLDER"] = File.join(@home, "notes")
    write(File.join(@home, "notes/context/agents/test_designer.md"), "Notes.\n")
    _, out, = run_cli("cleanup", "--user")
    assert_includes out, "rename ~/notes/context/agents/test_designer.md to ~/notes/context/agents/test-designer.md\n"
  end
end
