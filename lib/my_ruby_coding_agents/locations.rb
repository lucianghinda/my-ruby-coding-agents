# frozen_string_literal: true

module MyRubyCodingAgents
  # Where each tool's agent files and guide file go. A project install keeps
  # them in the project. A user install puts them in each tool's home folder,
  # so nothing is written into the repository; use it for repositories you do
  # not own, such as an employer's.
  module Locations
    # dir holds the agent files; guide is the file that gets the delegation block.
    Location = Data.define(:dir, :guide)

    module_function

    def project(root)
      { codex: Location.new(dir: File.join(root, ".codex/agents"), guide: File.join(root, "AGENTS.md")),
        claude: Location.new(dir: File.join(root, ".claude/agents"), guide: File.join(root, "CLAUDE.md")),
        agy: Location.new(dir: File.join(root, ".agents/agents"), guide: File.join(root, "AGENTS.md")) }
    end

    # CODEX_HOME, CLAUDE_CONFIG_DIR and AGY_CONFIG_DIR move the homes.
    def user(env: ENV, home: Dir.home)
      { codex: user_location(env, "CODEX_HOME", ".codex", home, "AGENTS.md"),
        claude: user_location(env, "CLAUDE_CONFIG_DIR", ".claude", home, "CLAUDE.md"),
        agy: user_location(env, "AGY_CONFIG_DIR", ".gemini/config", home, "AGENTS.md") }
    end

    def user_location(env, var, default, home, guide)
      root = tool_home(env[var], File.join(home, default))
      Location.new(dir: File.join(root, "agents"), guide: File.join(root, guide))
    end
    private_class_method :user_location

    def tool_home(value, default)
      File.expand_path(value.to_s.empty? ? default : value)
    end
  end
end
