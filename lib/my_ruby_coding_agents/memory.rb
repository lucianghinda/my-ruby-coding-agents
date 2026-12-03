# frozen_string_literal: true

require "json"
require "shellwords"
require_relative "../../templates/hooks/memory_check"

module MyRubyCodingAgents
  # Per-agent memory in the notes folder. Each agent file gets one line that
  # names its memory file, $NOTES_FOLDER/context/agents/<name>.md. A Claude
  # agent file also gets hooks that run the memory_check script: they deny
  # other tools until the memory and its @-imports are read in full, and send
  # an agent back once when it answers without reading them.
  class Memory
    SCRIPT_TEMPLATE = File.expand_path("../../templates/hooks/memory_check.rb", __dir__)
    # Where the script goes, under the Claude hooks folder of the install.
    SCRIPT_PATH = "my-ruby-coding-agents/memory_check.rb"
    # The hook events and the script mode each one runs.
    HOOKS = [["PreToolUse", ".*", "pre_tool_use"], ["PostToolUse", "Read", "post_tool_use"],
             ["Stop", nil, "stop"]].freeze

    attr_reader :notes, :script

    # notes is the absolute notes folder; script is where the installed
    # memory_check.rb lives.
    def initialize(notes:, script:)
      @notes = File.expand_path(notes)
      @script = script
    end

    def path(agent)
      File.join(@notes, "context", "agents", "#{agent.name}.md")
    end

    def index
      File.join(@notes, "context", "index.md")
    end

    def directive(agent)
      "Before anything else, read your memory with the Read tool, fully, plus every file it @-imports: " \
        "@#{path(agent)}"
    end

    # The frontmatter lines of the hooks block for one Claude agent.
    def claude_hooks(agent)
      lines = HOOKS.flat_map do |event, matcher, mode|
        command = ["ruby", @script, mode, path(agent)].map { |part| Shellwords.escape(part) }.join(" ")
        ["  #{event}:", "    - #{"matcher: #{JSON.generate(matcher)}\n      " if matcher}hooks:",
         "        - type: command", "          command: #{JSON.generate(command)}"]
      end
      ["hooks:", *lines]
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
