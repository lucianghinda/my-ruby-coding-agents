# frozen_string_literal: true

require "test_helper"
require "my_ruby_coding_agents/templates"

class TestBundledTemplates < Minitest::Test
  def setup
    @models = MyRubyCodingAgents::Templates.models
    @text = MyRubyCodingAgents::Templates::TEXT
    @paths = Dir.glob(File.join(MyRubyCodingAgents::Templates::AGENTS_DIR, "*.md")).sort
  end

  def test_every_bundled_agent_renders_for_both_tools
    assert_equal 19, @paths.length
    @paths.each do |path|
      agent = MyRubyCodingAgents::Agent.load(path, models: @models, text: @text)
      assert_includes MyRubyCodingAgents::Renderers.codex(agent), "model = \"#{agent.codex_model}\""
      assert_includes MyRubyCodingAgents::Renderers.claude(agent), "model: #{agent.claude_model}"
      assert_includes MyRubyCodingAgents::Renderers.agy(agent), "model: #{agent.agy_model}"
    end
  end

  SESSION_ROLES = %w[chief-of-staff chief-orchestrator code-archaeologist].freeze
  MESSAGING_TOOLS = %w[SendMessage ListAgents].freeze

  def test_session_role_agents_can_message_other_claude_sessions
    (SESSION_ROLES - %w[chief-orchestrator]).each do |name|
      tools_line = MyRubyCodingAgents::Renderers.claude(bundled(name))[/^tools: .*$/]
      MESSAGING_TOOLS.each { |tool| assert_includes tools_line.split(/[:,]\s*/), tool, name }
    end
  end

  # No tools line means the lead inherits every tool, MCP servers included.
  def test_the_lead_of_a_space_has_every_tool
    refute_match(/^tools:/, MyRubyCodingAgents::Renderers.claude(bundled("chief-orchestrator")))
  end

  def test_codex_agents_get_no_claude_messaging_tools
    SESSION_ROLES.each do |name|
      codex = MyRubyCodingAgents::Renderers.codex(bundled(name))
      MESSAGING_TOOLS.each { |tool| refute_includes codex, tool, name }
    end
  end

  def test_only_session_role_agents_can_message_other_sessions
    others = @paths.map { |path| MyRubyCodingAgents::Agent.load(path, models: @models, text: @text) }
                   .reject { |agent| SESSION_ROLES.include?(agent.name) }
    others.each { |agent| assert_empty Array(agent.tools) & MESSAGING_TOOLS, agent.name }
  end

  def test_read_only_reviewer_keeps_its_read_only_tools
    rendered = MyRubyCodingAgents::Renderers.claude(bundled("rails-explorer"))
    assert_equal "tools: Read, Grep, Glob", rendered[/^tools: .*$/]
  end

  def test_every_bundled_tier_is_used
    used = @paths.map { |path| MyRubyCodingAgents::Agent.load(path, models: @models, text: @text).tier.name }.uniq
    assert_equal @models.names.sort, used.sort
  end

  def test_instructions_template_has_routing_placeholder
    instructions = File.read(MyRubyCodingAgents::Templates::INSTRUCTIONS_PATH)
    assert_includes instructions, MyRubyCodingAgents::Templates::ROUTING_PLACEHOLDER
  end

  private

  def bundled(name)
    path = File.join(MyRubyCodingAgents::Templates::AGENTS_DIR, "#{name}.md")
    MyRubyCodingAgents::Agent.load(path, models: @models, text: @text)
  end
end
