# frozen_string_literal: true

require "test_helper"
require "tmpdir"

# Which files an @-import pulls in, as Claude Code resolves them.
class TestMemoryImports < Minitest::Test
  def setup
    @root = File.realpath(Dir.mktmpdir)
    @memory = write("notes/context/agents/probe.md", "Codeword one.\n\n@../shared.md\n")
    @shared = write("notes/context/shared.md", "Codeword two.\n")
  end

  def teardown
    FileUtils.rm_rf(@root)
  end

  def test_imports_resolve_relative_absolute_and_home_paths_and_skip_code
    write("home/h.md", "home\n")
    text = "@a.md\nsee `@b.md` here\n```\n@c.md\n```\n@#{@root}/x.md and mail me@d.md\n@~/h.md.\n@alice\n"
    assert_equal ["a.md", "#{@root}/x.md", "~/h.md"], MyRubyCodingAgents::MemoryImports.references(text)
    assert_equal "#{@root}/home/h.md", resolve_home("~/h.md")
    assert_equal "#{@root}/notes/a.md", MyRubyCodingAgents::MemoryImports.resolve("a.md", "#{@root}/notes/m.md")
  end

  def test_imports_follow_chains_and_stop_at_cycles
    write("notes/context/shared.md", "@agents/probe.md\n")
    assert_equal [@memory, @shared], MyRubyCodingAgents::MemoryImports.new(@memory).files
  end

  def test_a_memory_file_may_import_four_levels_deep
    write("notes/context/shared.md", "@a.md\n")
    %w[a b c].zip(%w[b c d]).each { |from, to| write("notes/context/#{from}.md", "@#{to}.md\n") }
    write("notes/context/d.md", "end\n")
    imports = MyRubyCodingAgents::MemoryImports.new(@memory)
    assert_equal 5, imports.files.length
    assert_match(/c\.md imports @d\.md, more than 4/, imports.problems.first)
  end

  def test_a_missing_memory_file_requires_nothing
    imports = MyRubyCodingAgents::MemoryImports.new(File.join(@root, "none.md"))
    assert_empty imports.files
    assert_empty imports.problems
  end

  private

  def write(name, text)
    file = File.join(@root, name)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, text)
    file
  end

  def resolve_home(ref)
    saved = ENV.fetch("HOME", nil)
    ENV["HOME"] = File.join(@root, "home")
    MyRubyCodingAgents::MemoryImports.resolve(ref, "/x/m.md")
  ensure
    ENV["HOME"] = saved
  end
end
