# frozen_string_literal: true

module MyRubyCodingAgents
  # Convert canonical agent definitions to tool-specific file formats.
  # Each file carries a Generated marker.
  module Renderers
    module_function

    # memory is a Memory, or nil when NOTES_FOLDER is not set.
    def codex(agent, memory: nil)
      Generated.stamp(<<~TOML, style: :toml)
        name = #{toml(agent.name)}
        description = #{toml(agent.description)}
        model = #{toml(agent.codex_model)}
        model_reasoning_effort = #{toml(agent.codex_effort)}
        developer_instructions = """
        #{body(agent, memory).lines(chomp: true).join("\n")}
        """
      TOML
    end

    def claude(agent, memory: nil)
      metadata = claude_metadata(agent, memory).join("\n")
      Generated.stamp("---\n#{metadata}\n---\n\n#{body(agent, memory)}\n", style: :markdown)
    end

    def claude_metadata(agent, memory)
      metadata = ["name: #{yaml(agent.name)}", "description: #{yaml(agent.description)}",
                  "model: #{yaml(agent.claude_model)}", "effort: #{yaml(agent.claude_effort)}"]
      metadata << "tools: #{agent.tools.join(", ")}" if agent.tools&.any?
      memory ? metadata + memory.claude_hooks(agent) : metadata
    end
    private_class_method :claude_metadata

    # The memory line goes first, so the agent reads its memory before anything else.
    def body(agent, memory)
      memory ? "#{memory.directive(agent)}\n\n#{agent.body}" : agent.body
    end
    private_class_method :body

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
