# frozen_string_literal: true

module MyRubyCodingAgents
  # Plans the cleanup of what older gem versions wrote for Claude Code,
  # before those agents moved to the my-agents plugin: the agent files under
  # the old and the current names, the hook script, and its folder when that
  # is left empty.
  class ClaudeCleanup
    # The hook script, relative to the folder that holds the agents folder.
    HOOK_SCRIPT = "hooks/my-ruby-coding-agents/memory_check.rb"

    # dir is the Claude Code agents folder.
    def initialize(dir)
      @dir = dir
      @script = File.join(File.dirname(dir), HOOK_SCRIPT)
    end

    def steps
      agents = names.filter_map { |name| Cleanup.file_step(File.join(@dir, "#{name}.md")) }
      steps = [*agents, hook_step(agents)].compact
      emptied_folder?(steps) ? steps << Cleanup::Step.new(action: :remove_folder, path: File.dirname(@script)) : steps
    end

    private

    # The current names come from the templates, so a new agent needs no change here.
    def names
      (Cleanup::OLD_NAMES + Templates.agents(Templates.models).map(&:name)).sort
    end

    # The hook script stays while an agent file that is kept still names it:
    # that agent's hooks would point at a file that is gone.
    def hook_step(agents)
      step = Cleanup.file_step(@script)
      return step unless step&.action == :remove && agents.any? { |agent| runs_hook?(agent) }

      Cleanup::Step.new(action: :skip, path: @script, note: "still used by a kept agent file; left in place")
    end

    # True for a kept agent file whose text names the hook script. A symlink
    # is not read, so it counts as using it.
    def runs_hook?(step)
      return false unless step.action == :skip

      File.symlink?(step.path) || File.read(step.path).include?(File.basename(HOOK_SCRIPT))
    end

    # True when removing the hook script leaves its folder empty. A linked
    # folder stays.
    def emptied_folder?(steps)
      folder = File.dirname(@script)
      return false if File.symlink?(folder)
      return false unless steps.any? { |step| step.action == :remove && step.path == @script }

      Dir.children(folder) == [File.basename(@script)]
    end
  end
end
