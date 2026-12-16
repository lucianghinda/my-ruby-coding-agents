# frozen_string_literal: true

module MyRubyCodingAgents
  # Convert canonical agent definitions to tool-specific file formats.
  # Each file carries a Generated marker.
  module Renderers
    module_function

    # memory is a Memory, or nil when NOTES_FOLDER is not set. The memory
    # line goes first, so the agent reads its memory before anything else.
    def codex(agent, memory: nil)
      body = memory ? "#{memory.directive(agent)}\n\n#{agent.body}" : agent.body
      Generated.stamp(<<~TOML, style: :toml)
        name = #{toml(agent.name)}
        description = #{toml(agent.description)}
        model = #{toml(agent.codex_model)}
        model_reasoning_effort = #{toml(agent.codex_effort)}
        developer_instructions = """
        #{body.lines(chomp: true).join("\n")}
        """
      TOML
    end

    # The agent file of the my-agents plugin. `install` writes no Claude
    # Code agent files.
    def claude(agent)
      metadata = ["name: #{yaml(agent.name)}", "description: #{yaml(agent.description)}",
                  "model: #{yaml(agent.claude_model)}", "effort: #{yaml(agent.claude_effort)}"]
      metadata << "tools: #{agent.tools.join(", ")}" if agent.tools&.any?
      Generated.stamp("---\n#{metadata.join("\n")}\n---\n\n#{agent.body}\n", style: :markdown)
    end

    def toml(value)
      "\"#{value.to_s.gsub("\\", "\\\\").gsub('"', '\\"').gsub("\n", '\\n')}\""
    end
    private_class_method :toml

    def yaml(value)
      value.to_s.match?(/\A[A-Za-z0-9_.-]+\z/) ? value.to_s : value.to_s.inspect
    end
    private_class_method :yaml
  end
end
