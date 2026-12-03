# frozen_string_literal: true

module MyRubyCodingAgents
  # Works out which files an install would touch and the state of each one.
  # Install and status share this plan.
  class Planner
    # state is one of :missing, :up_to_date, :outdated, :edited (agent and
    # script files), :missing_block, :up_to_date, :outdated (instruction
    # files), or :imported (CLAUDE.md that imports AGENTS.md). note is extra
    # text for output.
    Entry = Data.define(:path, :content, :kind, :state, :note)

    EXTENSIONS = { codex: "toml", claude: "md" }.freeze

    # locations maps each target to its Locations::Location. notes is the
    # notes folder; without it agents get no memory line and no hooks.
    def initialize(locations:, agents:, instructions:, targets:, notes: nil)
      @locations = locations
      @agents = agents
      @instructions = instructions
      @targets = EXTENSIONS.keys & Array(targets).map(&:to_sym)
      @memory = Memory.new(notes:, script: script_path) unless notes.to_s.empty?
    end

    # Entries in install order. A linked CLAUDE.md and AGENTS.md refer to the
    # same file, so only the first entry for a real path is kept.
    def entries
      @targets.flat_map { |target| target_entries(target) }.uniq { |entry| identity(entry.path) }
    end

    private

    def target_entries(target)
      dir = @locations.fetch(target).dir
      agents = @agents.map do |agent|
        path = File.join(dir, "#{agent.name}.#{EXTENSIONS.fetch(target)}")
        generated_entry(path, Renderers.public_send(target, agent, memory: @memory), :agent)
      end
      agents << script_entry if target == :claude && @memory
      agents << guide_entry(target)
    end

    # The hook script the Claude agents run, next to the agents folder.
    def script_path
      File.join(File.dirname(@locations.fetch(:claude).dir), "hooks", Memory::SCRIPT_PATH)
    end

    def script_entry
      generated_entry(script_path, Generated.stamp(File.read(Memory::SCRIPT_TEMPLATE), style: :toml), :script)
    end

    def generated_entry(path, content, kind)
      Entry.new(path:, content:, kind:, state: generated_state(path, content), note: nil)
    end

    def generated_state(path, content)
      return :missing unless File.exist?(path)

      existing = File.read(path)
      return :edited unless Generated.status(existing) == :unmodified

      existing == content ? :up_to_date : :outdated
    end

    def guide_entry(target)
      path = @locations.fetch(target).guide
      claude = target == :claude
      unless claude && InstructionFile.imports_agents?(path)
        return instruction_entry(path, import: claude && own_file?(path))
      end
      if @targets == [:claude]
        return instruction_entry(File.join(File.dirname(path), "AGENTS.md"), note: "imported by CLAUDE.md")
      end

      Entry.new(path:, content: nil, kind: :instructions, state: :imported, note: "imports AGENTS.md")
    end

    # False when CLAUDE.md is a link to AGENTS.md.
    def own_file?(path)
      identity(path) != identity(@locations.fetch(:codex).guide)
    end

    # import adds the shared context import; only a real CLAUDE.md gets it,
    # since Codex reads AGENTS.md as plain text.
    def instruction_entry(path, note: nil, import: false)
      existing = File.exist?(path) ? File.read(path) : nil
      content = InstructionFile.render(existing, instructions(import))
      Entry.new(path:, content:, kind: :instructions, state: instruction_state(existing, content), note:)
    end

    def instructions(import)
      line = @memory&.index_import if import
      line ? "#{@instructions}\n\n#{line}" : @instructions
    end

    def instruction_state(existing, content)
      return :missing_block unless InstructionFile.block?(existing)

      existing == content ? :up_to_date : :outdated
    end

    def identity(path)
      File.exist?(path) ? File.realpath(path) : path
    end
  end
end
