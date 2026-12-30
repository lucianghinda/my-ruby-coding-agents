# frozen_string_literal: true

require "test_helper"
require "my_ruby_coding_agents/agent"
require "my_ruby_coding_agents/renderers"

class TestRenderers < Minitest::Test
  def setup
    @agent = AgentFixture.agent
  end

  def test_renders_codex_toml
    assert_equal <<~TOML, MyRubyCodingAgents::Renderers.codex(@agent)
      # my-ruby-coding-agents: 318cb542d4351ded
      name = "sample_agent"
      description = "Reads Rails code."
      model = "gpt-6-luna"
      model_reasoning_effort = "low"
      developer_instructions = """
      Read the app and explain the workflow.
      """
    TOML
  end

  CLAUDE_MARKDOWN = <<~MD
    ---
    name: sample_agent
    description: "Reads Rails code."
    model: sonnet
    effort: low
    tools: Read, Grep, Glob
    ---
    <!-- my-ruby-coding-agents: 5ee4bbfacb3eb34f -->

    Read the app and explain the workflow.
  MD

  def test_renders_claude_markdown
    assert_equal CLAUDE_MARKDOWN, MyRubyCodingAgents::Renderers.claude(@agent)
  end

  def test_claude_markdown_omits_tools_line_when_agent_has_no_tools
    agent = AgentFixture.agent(AgentFixture::SOURCE.sub("tools: Read, Grep, Glob\n", ""))
    refute_includes MyRubyCodingAgents::Renderers.claude(agent), "tools:"
  end

  def test_claude_markdown_omits_tools_line_when_tools_field_is_blank
    agent = AgentFixture.agent(AgentFixture::SOURCE.sub("tools: Read, Grep, Glob", 'tools: ""'))
    refute_includes MyRubyCodingAgents::Renderers.claude(agent), "tools:"
  end

  def test_renders_agy_markdown_with_mapped_tool_array
    rendered = MyRubyCodingAgents::Renderers.agy(@agent)
    assert_includes rendered, "name: sample_agent\n"
    assert_includes rendered, "model: flash\n"
    assert_includes rendered, "tools:\n  - read_file\n  - run_command\n---\n"
    refute_includes rendered, "mainAgent:"
    refute_includes rendered, "subagent:"
  end

  def test_agy_markdown_prepends_memory_and_role_flags
    memory = MyRubyCodingAgents::Memory.new(notes: "/tmp/notes")
    reviewer = AgentFixture.agent(AgentFixture::SOURCE.sub("sample_agent", "pr-reviewer")
                                                      .sub("tools: Read, Grep, Glob\n", ""))
    rendered = MyRubyCodingAgents::Renderers.agy(reviewer, memory:)
    assert_includes rendered, "mainAgent: false\n"
    assert_includes rendered, "read your memory with the read_file tool"

    lead = AgentFixture.agent(AgentFixture::SOURCE.sub("sample_agent", "chief-orchestrator")
                                                  .sub("tools: Read, Grep, Glob", 'tools: ""'))
    assert_includes MyRubyCodingAgents::Renderers.agy(lead), "subagent: false\n"
  end

  def test_agy_limits_the_shell_to_searching_only_for_an_agent_without_bash
    { "Read, Grep, Glob" => true, "Read, Grep, Bash" => false, "Read" => false, '""' => false }.each do |tools, limited|
      agent = AgentFixture.agent(AgentFixture::SOURCE.sub("tools: Read, Grep, Glob", "tools: #{tools}"))
      rendered = MyRubyCodingAgents::Renderers.agy(agent)
      assert_equal limited, rendered.include?(MyRubyCodingAgents::Renderers::AGY_SEARCH_ONLY), tools
    end
  end

  # AGY gives an agent without `tools` no way to edit files.
  def test_agy_markdown_lists_every_tool_when_the_agent_names_none
    ["", "tools: \"\"\n"].each do |line|
      agent = AgentFixture.agent(AgentFixture::SOURCE.sub("tools: Read, Grep, Glob\n", line))
      rendered = MyRubyCodingAgents::Renderers.agy(agent)
      %w[read_file edit_file write_file run_command].each { |tool| assert_includes rendered, "  - #{tool}\n" }
    end
  end
end
