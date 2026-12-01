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
        claude: Location.new(dir: File.join(root, ".claude/agents"), guide: File.join(root, "CLAUDE.md")) }
    end

    # CODEX_HOME and CLAUDE_CONFIG_DIR move the homes, as they do for the tools.
    def user(env: ENV, home: Dir.home)
      codex = tool_home(env["CODEX_HOME"], File.join(home, ".codex"))
      claude = tool_home(env["CLAUDE_CONFIG_DIR"], File.join(home, ".claude"))
      { codex: Location.new(dir: File.join(codex, "agents"), guide: File.join(codex, "AGENTS.md")),
        claude: Location.new(dir: File.join(claude, "agents"), guide: File.join(claude, "CLAUDE.md")) }
    end

    def tool_home(value, default)
      File.expand_path(value.to_s.empty? ? default : value)
    end
  end
end
