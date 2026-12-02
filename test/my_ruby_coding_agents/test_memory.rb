# frozen_string_literal: true

require "test_helper"
require "yaml"

# What an agent file says about its memory: the memory line and the hooks.
class TestMemory < Minitest::Test
  include InstallerHelpers
  include MemoryHelpers

  DIRECTIVE = "Before anything else, read your memory with the Read tool, fully, plus every file it @-imports: @"

  def memory
    MyRubyCodingAgents::Memory.new(notes: notes_dir, script: "/hooks/memory check.rb")
  end

  def claude_hooks
    text = MyRubyCodingAgents::Renderers.claude(@agent, memory:)
    YAML.safe_load(text[/\A---\n(.*?)\n---\n/m, 1]).fetch("hooks")
  end

  def test_claude_agent_gets_the_memory_line_before_its_instructions
    text = MyRubyCodingAgents::Renderers.claude(@agent, memory:)
    assert_includes text, " -->\n\n#{DIRECTIVE}#{memory_path}\n\nRead the app"
    assert_equal :unmodified, MyRubyCodingAgents::Generated.status(text)
  end

  def test_claude_agent_gets_hooks_for_three_events
    hooks = claude_hooks
    assert_equal %w[PreToolUse PostToolUse Stop], hooks.keys
    assert_equal([".*", "Read", nil], hooks.values.map { |entries| entries.first["matcher"] })
    assert_equal "ruby /hooks/memory\\ check.rb pre_tool_use #{memory_path}",
                 hooks["PreToolUse"].first["hooks"].first["command"]
  end

  def test_codex_agent_gets_only_the_memory_line
    text = MyRubyCodingAgents::Renderers.codex(@agent, memory:)
    assert_includes text, "developer_instructions = \"\"\"\n#{DIRECTIVE}#{memory_path}\n"
    refute_includes text, "hooks"
  end

  def test_without_a_notes_folder_agents_get_no_memory_line
    refute_includes MyRubyCodingAgents::Renderers.claude(@agent), "read your memory"
    refute_includes MyRubyCodingAgents::Renderers.codex(@agent), "read your memory"
  end

  def test_problems_report_imports_that_do_not_resolve_but_skip_the_readme
    note("context/agents/README.md", "@missing.md\n")
    note("context/agents/sample_agent.md", "@gone.md\n")
    problem = "#{File.realpath(memory_path)} imports @gone.md, which does not resolve. Fix the path or remove the line."
    assert_equal [problem], MyRubyCodingAgents::Memory.problems(notes_dir)
  end

  def test_problems_report_an_import_deeper_than_four_levels
    note("context/index.md", "@a.md\n")
    %w[a b c d].zip(%w[b c d e]).each { |from, to| note("context/#{from}.md", "@#{to}.md\n") }
    note("context/e.md", "end\n")
    problems = MyRubyCodingAgents::Memory.problems(notes_dir)
    assert_equal 1, problems.length
    assert_match(/d\.md imports @e\.md, more than 4 imports deep/, problems.first)
  end
end
