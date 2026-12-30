# frozen_string_literal: true

require_relative "../../templates/hooks/memory_check"

module MyRubyCodingAgents
  # Per-agent memory in the notes folder. Each Codex agent file gets one line
  # that names its memory file, $NOTES_FOLDER/context/agents/<name>.md. Claude
  # Code agents come from the my-agents plugin, which gives each one its
  # memory when it starts, so the gem writes nothing for them.
  class Memory
    attr_reader :notes

    # notes is the notes folder.
    def initialize(notes:)
      @notes = File.expand_path(notes)
    end

    def path(agent)
      File.join(@notes, "context", "agents", "#{agent.name}.md")
    end

    def index
      File.join(@notes, "context", "index.md")
    end

    def directive(agent, tool: "Read")
      "Before anything else, read your memory with the #{tool} tool, fully, plus every file it @-imports: " \
        "@#{path(agent)}"
    end

    # The managed-block line that imports the shared context, when it exists.
    def index_import
      File.file?(index) ? "@#{index}" : nil
    end

    # Import problems in the memory files and the shared index.
    def self.problems(notes)
      context = File.join(notes, "context")
      files = Dir.glob(File.join(context, "agents", "*.md")).sort - [File.join(context, "agents", "README.md")]
      # CLAUDE.md imports index.md, so its own imports start one level down.
      [*files.flat_map { |file| MemoryImports.new(file).problems },
       *MemoryImports.new(File.join(context, "index.md"), depth: 1).problems]
    end
  end
end
