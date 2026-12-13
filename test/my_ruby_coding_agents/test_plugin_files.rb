# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class TestPluginFiles < Minitest::Test
  PluginFiles = MyRubyCodingAgents::PluginFiles

  def test_copies_every_review_file_and_both_checklists
    review = Dir.children(PluginFiles::REVIEW_LIB).map { |name| File.basename(name, ".rb") }
    assert_equal review.sort, PluginFiles::REVIEW_FILES.sort
    assert_equal ["checklists/design-checklist.md", "checklists/rails-risk-checklists.md"],
                 PluginFiles.files.keys.grep(/\Achecklists/)
    assert_equal File.read(File.join(PluginFiles::REVIEW_LIB, "prepare.rb")),
                 PluginFiles.files.fetch("skills/pr-review/scripts/lib/prepare.rb")
  end

  def test_the_script_loads_the_copies_in_order_after_a_version_check
    script = PluginFiles.files.fetch(PluginFiles::SCRIPT)
    assert_operator script.index("Gem::Version.new(\"3.4\")"), :<, script.index("require_relative")
    assert_includes script, "%w[git config change result bundle plan prepare verdict command]"
  end

  def test_write_removes_stale_copies_and_keeps_other_files
    Dir.mktmpdir do |root|
      FileUtils.mkdir_p(File.join(root, "checklists"))
      File.write(File.join(root, "checklists/old.md"), "old")
      File.write(File.join(root, "README.md"), "kept")

      assert_equal ["checklists/old.md"], PluginFiles.write(root)
      assert File.file?(File.join(root, "README.md"))
      assert_empty PluginFiles.write(root)
    end
  end
end
