# frozen_string_literal: true

module MyRubyCodingAgents
  # Works out which files an install would touch and the state of each one.
  # Install and status share this plan. Codex gets its agent files and the
  # guide block in AGENTS.md. Claude Code gets only the guide block in
  # CLAUDE.md: its agents come from the my-agents plugin.
  class Planner
    # state is one of :missing, :up_to_date, :outdated, :edited (agent
    # files), :missing_block, :up_to_date, :outdated (instruction files), or
    # :imported (CLAUDE.md that imports AGENTS.md). note is extra text for
    # output.
    Entry = Data.define(:path, :content, :kind, :state, :note)

    EXTENSIONS = { codex: "toml", claude: "md", agy: "md" }.freeze

    # locations maps each target to its Locations::Location. notes is the
    # notes folder; without it Codex agents get no memory line and CLAUDE.md
    # gets no shared context import.
    def initialize(locations:, agents:, instructions:, targets:, notes: nil)
      @locations = locations
      @agents = agents
      @instructions = instructions
      @targets = EXTENSIONS.keys & Array(targets).map(&:to_sym)
      @memory = Memory.new(notes:) unless notes.to_s.empty?
    end

    # Entries in install order. A linked CLAUDE.md and AGENTS.md refer to the
    # same file, so only the first entry for a real path is kept.
    def entries
      @targets.flat_map { |target| target_entries(target) }.uniq { |entry| identity(entry.path) }
    end

    private

    def target_entries(target)
      return [guide_entry(target)] if target == :claude

      dir = @locations.fetch(target).dir
      ext = EXTENSIONS.fetch(target)
      agents = @agents.map do |agent|
        content = Renderers.public_send(target, agent, memory: @memory)
        generated_entry(File.join(dir, "#{agent.name}.#{ext}"), content, :agent)
      end
      agents << guide_entry(target)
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
        return instruction_entry(path, claude_only: claude && own_file?(path))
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

    # claude_only is true for a CLAUDE.md that only Claude Code reads.
    def instruction_entry(path, note: nil, claude_only: false)
      existing = File.exist?(path) ? File.read(path) : nil
      content = InstructionFile.render(existing, claude_only ? claude_instructions : @instructions)
      Entry.new(path:, content:, kind: :instructions, state: instruction_state(existing, content), note:)
    end

    # The guide as only Claude Code reads it: each agent has its plugin name
    # (`my-agents:<name>`), since Claude Code rejects the short one, and the
    # shared context is imported. A file Codex reads too gets neither: Codex
    # knows the agents by their short names and reads an `@` line as plain
    # text.
    def claude_instructions
      text = PluginAgents.full_names(@instructions, @agents.map(&:name))
      line = @memory&.index_import
      line ? "#{text}\n\n#{line}" : text
    end

    def instruction_state(existing, content)
      return :missing_block unless InstructionFile.block?(existing)

      existing == content ? :up_to_date : :outdated
    end

    # The file a path leads to. A link to a file that does not exist yet
    # still counts as that file, so the block is never written twice.
    def identity(path)
      File.realdirpath(path)
    rescue SystemCallError
      path
    end
  end
end
