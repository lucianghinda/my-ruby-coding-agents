# frozen_string_literal: true

require "test_helper"
require "yaml"

# What an agent file says about its memory: the memory line of a Codex agent.
class TestMemory < Minitest::Test
  include InstallerHelpers
  include MemoryHelpers

  DIRECTIVE = "Before anything else, read your memory with the Read tool, fully, plus every file it @-imports: @"

  def memory
    MyRubyCodingAgents::Memory.new(notes: notes_dir)
  end

  def test_claude_agent_gets_no_memory_line_and_no_hooks_from_the_gem
    text = MyRubyCodingAgents::Renderers.claude(@agent)
    assert_includes text, " -->\n\nRead the app"
    assert_equal %w[name description model effort tools], YAML.safe_load(text[/\A---\n(.*?)\n---\n/m, 1]).keys
    assert_raises(ArgumentError) { MyRubyCodingAgents::Renderers.claude(@agent, memory:) }
  end

  def test_codex_agent_gets_only_the_memory_line
    text = MyRubyCodingAgents::Renderers.codex(@agent, memory:)
    assert_includes text, "developer_instructions = \"\"\"\n#{DIRECTIVE}#{memory_path}\n"
    refute_includes text, "hooks"
  end

  def test_without_a_notes_folder_agents_get_no_memory_line
    refute_includes MyRubyCodingAgents::Renderers.codex(@agent), "read your memory"
  end

  def test_problems_report_imports_that_do_not_resolve_but_skip_the_readme
    note("context/agents/README.md", "@missing.md\n")
    note("context/agents/sample_agent.md", "@gone.md\n")
    problem = "#{File.realpath(memory_path)} imports @gone.md, which does not resolve. Fix the path or remove the line."
    assert_equal [problem], MyRubyCodingAgents::Memory.problems(notes_dir)
  end

  def test_problems_count_the_index_as_one_level_below_claude_md
    note("context/index.md", "@a.md\n")
    %w[a b c].zip(%w[b c d]).each { |from, to| note("context/#{from}.md", "@#{to}.md\n") }
    note("context/d.md", "end\n")
    problems = MyRubyCodingAgents::Memory.problems(notes_dir)
    assert_equal 1, problems.length
    assert_match(/c\.md imports @d\.md, more than 4 imports deep/, problems.first)
  end
end
