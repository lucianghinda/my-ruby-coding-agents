# frozen_string_literal: true

module MyRubyCodingAgents
  # Convert canonical agent definitions to tool-specific file formats.
  # Each file carries a Generated marker.
  module Renderers
    # Canonical template tool names mapped to AGY CLI tool names. AGY
    # 1.5.14 drops grep_search and find_by_name without an error, so the shell
    # is the only way to search.
    AGY_TOOLS = {
      "Read" => "read_file", "Edit" => "edit_file", "Write" => "write_file",
      "Bash" => "run_command", "Grep" => "run_command", "Glob" => "run_command",
      "SendMessage" => "send_message", "ListAgents" => "manage_subagents"
    }.freeze
    # For an agent without a `tools` line, which means every tool in Claude Code.
    # AGY gives such an agent a small set that cannot edit files or run commands.
    AGY_ALL_TOOLS = %w[read_file edit_file write_file run_command manage_task search_web
                       invoke_subagent send_message manage_subagents].freeze
    # For an agent that has the shell only to search. An instruction, not a block.
    AGY_SEARCH_ONLY = "Use run_command only to search and read files (for example rg, grep, find, ls). " \
                      "Never use it to create, change or delete anything."
    SUBAGENT_ONLY = %w[pr-reviewer].freeze
    MAIN_AGENT_ONLY = %w[chief-orchestrator].freeze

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

    # The agent file for AGY CLI (.agents/agents/<name>.md or
    # ~/.gemini/config/agents/<name>.md). Uses YAML array tools and AGY model
    # tiers (inherit, flash_lite, flash, pro).
    def agy(agent, memory: nil)
      directive = memory&.directive(agent, tool: "read_file")
      body = [directive, (AGY_SEARCH_ONLY if agy_search_only?(agent.tools)), agent.body].compact.join("\n\n")
      Generated.stamp("---\n#{agy_metadata(agent).join("\n")}\n---\n\n#{body}\n", style: :markdown)
    end

    def agy_metadata(agent)
      ["name: #{yaml(agent.name)}", "description: #{yaml(agent.description)}", "model: #{yaml(agent.agy_model)}",
       ("mainAgent: false" if SUBAGENT_ONLY.include?(agent.name)),
       ("subagent: false" if MAIN_AGENT_ONLY.include?(agent.name)),
       *agy_tools(agent.tools)].compact
    end
    private_class_method :agy_metadata

    # True when the shell stands in for Grep or Glob and the agent has no Bash.
    def agy_search_only?(tools)
      names = Array(tools)
      names.intersect?(%w[Grep Glob]) && !names.include?("Bash")
    end
    private_class_method :agy_search_only?

    def agy_tools(tools)
      mapped = tools&.any? ? tools.map { |tool| AGY_TOOLS.fetch(tool, tool) }.uniq : AGY_ALL_TOOLS
      ["tools:", *mapped.map { |tool| "  - #{tool}" }]
    end
    private_class_method :agy_tools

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
