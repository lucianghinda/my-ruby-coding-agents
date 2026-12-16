# frozen_string_literal: true

require "test_helper"
require "tmpdir"
require_relative "../../plugins/my-agents/scripts/agent_memory"

# Two parsers find the files an `@path` import pulls in: the gem's
# (MemoryImports in templates/hooks/memory_check.rb) and the plugin's
# (AgentMemoryImports in plugins/my-agents/scripts/agent_memory.rb). The
# plugin cannot require the gem's file, so the rules are written twice. Both
# run here on the same files and must find the same imports in the same order.
# rubocop:disable Metrics/ClassLength
class TestImportParsersAgree < Minitest::Test
  # Memory texts. Every path a parser could take for an import exists, so a
  # parser that reads one more or one fewer import gives another list.
  TEXTS = {
    "relative paths" => "@a.md\nSee @sub/b.md and @../up.md\n@./c.txt\n",
    "an absolute path" => "@%<dir>s/notes/a.md\n",
    "a home path" => "@~/h.md\n@~/sub/h2.md\n",
    "start of line, after a space and after a tab" => "@a.md\n  @c.txt\n\t@sub/b.md\nx\t@d.md\n",
    "not after other characters" => "mail me@a.md (@c.txt) x:@d.md \"@sub/b.md\" -@e.md\n",
    "a code span" => "see `@a.md` and `x @c.txt y`, then @d.md\n",
    "two code spans on a line" => "`@a.md` @c.txt `@d.md`\n",
    "an open code span" => "`@a.md and @c.txt\n",
    "a fenced block" => "```\n@a.md\n```\n@c.txt\n~~~ruby\n@d.md\n~~~\n",
    "an indented fence and one never closed" => "@a.md\n  ```\n@c.txt\n  ```\n@d.md\n```\n@e.md\n",
    "a fence closed by the other mark" => "```\n@a.md\n~~~\n@c.txt\n",
    "punctuation after the path" => "@a.md. @c.txt, @d.md; @e.md: (see @sub/b.md)! @a.md?] \n",
    "a name with no slash and no dot" => "@alice @a @sub/b.md @c.\n",
    "the same import twice" => "@a.md\n@a.md and @./a.md\n@sub/../a.md\n",
    "windows line ends" => "@a.md\r\n```\r\n@c.txt\r\n```\r\n@d.md\r\n",
    "an import that is missing" => "@gone.md\n@a.md\n@sub/gone.md\n",
    "a folder" => "@sub\n@sub/\n@./sub/.\n@a.md\n",
    "an at sign alone and two at signs" => "@ a.md\n@@a.md\n@c.txt@d.md\n",
    "non ascii text and names" => "Rulează “întâi” @notițe.md și @a.md\n",
    "the file imports itself" => "@m.md\n@./m.md\n@a.md\n",
    "no imports" => "Plain rules.\n",
    "an empty file" => ""
  }.freeze

  def setup
    @dir = File.realpath(Dir.mktmpdir)
    @home = ENV.fetch("HOME", nil)
    ENV["HOME"] = File.join(@dir, "home")
    ["notes/a.md", "notes/c.txt", "notes/d.md", "notes/e.md", "notes/sub/b.md", "up.md", "home/h.md",
     "home/sub/h2.md", "notes/notițe.md", "notes/c", "notes/alice", "notes/a"].each { |path| write(path, "leaf\n") }
  end

  def teardown
    ENV["HOME"] = @home
    FileUtils.remove_entry(@dir)
  end

  TEXTS.each do |name, text|
    define_method("test_both_find_the_same_imports_for_#{name.tr(" ,", "__")}") do
      root = write("notes/m.md", format(text, dir: @dir))
      assert_equal gem_imports(root), AgentMemoryImports.of(root), name
    end
  end

  # The set above would pass with two parsers that find nothing.
  def test_the_inputs_have_imports_to_find
    found = TEXTS.transform_values { |text| AgentMemoryImports.of(write("notes/m.md", format(text, dir: @dir))) }
    assert_equal %w[a.md b.md up.md c.txt], names(found["relative paths"])
    assert_equal ["d.md"], names(found["a code span"])
    assert_equal ["not after other characters", "an at sign alone and two at signs", "no imports", "an empty file"],
                 found.select { |_, files| files.empty? }.keys
  end

  def test_both_follow_a_chain_and_stop_at_a_cycle
    write("notes/a.md", "@sub/b.md\n")
    write("notes/sub/b.md", "@../m.md\n@../a.md\n@../d.md\n")
    root = write("notes/m.md", "@a.md\n")
    assert_equal gem_imports(root), AgentMemoryImports.of(root)
    assert_equal %w[a.md b.md d.md], names(AgentMemoryImports.of(root))
  end

  def test_both_list_a_file_once_in_the_order_they_first_meet_it
    write("notes/a.md", "@e.md\n@d.md\n")
    write("notes/d.md", "@c.txt\n")
    root = write("notes/m.md", "@a.md\n@d.md\n@e.md\n")
    assert_equal gem_imports(root), AgentMemoryImports.of(root)
    assert_equal %w[a.md d.md e.md c.txt], names(AgentMemoryImports.of(root))
  end

  def test_both_stop_four_imports_deep
    (1..6).each { |level| write("notes/level#{level}.md", "@level#{level + 1}.md\n") }
    root = write("notes/m.md", "@level1.md\n")
    assert_equal gem_imports(root), AgentMemoryImports.of(root)
    assert_equal %w[level1.md level2.md level3.md level4.md], names(AgentMemoryImports.of(root))
  end

  def test_both_resolve_an_import_from_the_folder_of_the_file_that_has_it
    write("notes/sub/b.md", "@inner.md\n@../d.md\n")
    inner = write("notes/sub/inner.md", "leaf\n")
    root = write("notes/m.md", "@sub/b.md\n")
    assert_equal gem_imports(root), AgentMemoryImports.of(root)
    assert_includes AgentMemoryImports.of(root), inner
  end

  def test_both_find_nothing_for_a_root_that_is_missing
    root = File.join(@dir, "notes/none.md")
    assert_empty AgentMemoryImports.of(root)
    assert_empty MyRubyCodingAgents::MemoryImports.new(root).files
  end

  # Known differences, kept here so a change to either parser shows up. The
  # plugin's parser feeds a hook and a launcher, which must never fail, so it
  # leaves out what it cannot read. The gem's parser raises; the gem's hook
  # script rescues every error and lets the agent go on.

  def test_difference_a_symlink_keeps_its_name_in_the_plugin_and_is_resolved_in_the_gem
    real = write("real/x.md", "leaf\n")
    File.symlink(File.join(@dir, "real"), File.join(@dir, "notes/link"))
    root = write("notes/m.md", "@link/x.md\n@../real/x.md\n")
    assert_equal [File.join(@dir, "notes/link/x.md"), real], AgentMemoryImports.of(root)
    assert_equal [real], gem_imports(root)
  end

  def test_difference_a_file_that_is_not_utf8_has_no_imports_in_the_plugin_and_raises_in_the_gem
    binary = write("notes/binary.md", "caf\xE9\n@a.md\n".b)
    root = write("notes/m.md", "@binary.md\n")
    assert_equal [binary], AgentMemoryImports.of(root)
    assert_raises(ArgumentError) { gem_imports(root) }
  end

  def test_difference_an_unreadable_import_is_left_out_by_the_plugin_and_raises_in_the_gem
    locked = write("notes/locked.md", "leaf\n")
    File.chmod(0o000, locked)
    root = write("notes/m.md", "@locked.md\n@a.md\n")
    assert_equal [File.join(@dir, "notes/a.md")], AgentMemoryImports.of(root)
    assert_raises(Errno::EACCES) { gem_imports(root) }
  ensure
    File.chmod(0o644, locked)
  end

  def test_difference_a_home_path_of_an_unknown_user_is_left_out_by_the_plugin_and_raises_in_the_gem
    root = write("notes/m.md", "@~no-such-user-4242/x.md\n@a.md\n")
    assert_equal [File.join(@dir, "notes/a.md")], AgentMemoryImports.of(root)
    assert_raises(ArgumentError) { gem_imports(root) }
  end

  def test_difference_an_import_with_a_nul_byte_is_no_import_in_the_plugin_and_raises_in_the_gem
    root = write("notes/m.md", "@a\0.md\n@a.md\n")
    assert_equal [File.join(@dir, "notes/a.md")], AgentMemoryImports.of(root)
    assert_raises(ArgumentError) { gem_imports(root) }
  end

  private

  def names(files)
    files.map { |path| File.basename(path) }
  end

  def write(path, text)
    path = File.join(@dir, path)
    FileUtils.mkdir_p(File.dirname(path))
    File.binwrite(path, text)
    path
  end

  # The files the gem's parser finds, without the root it lists first.
  def gem_imports(root)
    MyRubyCodingAgents::MemoryImports.new(root).files.drop(1)
  end
end
# rubocop:enable Metrics/ClassLength
