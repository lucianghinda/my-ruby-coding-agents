# frozen_string_literal: true

# A notes folder and an Installer with agent memory, for the memory tests.
module MemoryHelpers
  # Where older versions wrote the hook script; install no longer does.
  SCRIPT = ".claude/hooks/my-ruby-coding-agents/memory_check.rb"

  def notes_dir
    @notes_dir ||= File.join(@dir, "notes")
  end

  def memory_path
    File.join(notes_dir, "context/agents/sample_agent.md")
  end

  def note(name, text)
    file = File.join(notes_dir, name)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, text)
  end

  def install_with_notes(targets: %i[codex claude])
    out = StringIO.new
    planned(targets).install(out:)
    out.string.lines(chomp: true)
  end

  def status_with_notes
    planned(%i[codex claude]).status(out: StringIO.new)
  end

  def planned(targets)
    MyRubyCodingAgents::Installer.new(dir: @dir, agents: [@agent], instructions: @instructions, targets:,
                                      notes: notes_dir)
  end
end
