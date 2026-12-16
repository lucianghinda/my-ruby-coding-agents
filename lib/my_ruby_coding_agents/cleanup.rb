# frozen_string_literal: true

module MyRubyCodingAgents
  # Removes what older gem versions left behind: agent files under the old
  # underscore names, the Claude Code agent files and the hook script the gem
  # wrote before those agents moved to the my-agents plugin, and memory files
  # in the notes folder under the old names. Current Codex agent files stay.
  # It plans every step first, then prints and applies the plan, so a dry run
  # prints the same paths as a real run.
  class Cleanup
    # The agent names before they moved to hyphens. A fixed list: a file a
    # person named with underscores is never matched by a pattern.
    OLD_NAMES = %w[api_cli_implementer chief_of_staff code_archaeologist coherence_reviewer contract_mapper
                   evidence_reviewer pr_readiness_checker pr_reviewer quality_investigator rails_explorer
                   rails_implementer security_mapper security_reviewer test_designer ui_implementer].freeze
    # Old name => current name.
    RENAMES = OLD_NAMES.to_h { |name| [name, name.tr("_", "-")] }.freeze
    # The hook script older versions wrote for the Claude Code agents, relative
    # to the folder that holds the Claude Code agents folder.
    HOOK_SCRIPT = "hooks/my-ruby-coding-agents/memory_check.rb"

    # action is :remove, :remove_folder, :rename (path to target), :skip or
    # :warn; note is the reason of a skip or the text of a warning.
    Step = Data.define(:action, :path, :target, :note) do
      def initialize(action:, path:, target: nil, note: nil) = super
    end

    # user: true cleans each tool's home folder instead of dir. notes is the
    # notes folder (NOTES_FOLDER); empty leaves memory files alone.
    def initialize(dir:, targets:, user:, notes:)
      @root = user ? Dir.home : File.expand_path(dir)
      @shown_root = user ? "~/" : ""
      @locations = user ? Locations.user : Locations.project(@root)
      @targets = Planner::EXTENSIONS.keys & Array(targets).map(&:to_sym)
      @notes = notes
    end

    # Prints one line per step and a summary. Changes nothing when dry_run
    # is true. Returns the steps.
    def run(out:, dry_run:)
      steps = plan
      steps.each do |step|
        out.puts(line(step, dry_run))
        apply(step) unless dry_run
      end
      out.puts(summary(steps, dry_run))
      steps
    end

    # The files a run would remove.
    def removable
      plan.select { |step| step.action == :remove }.map(&:path)
    end

    # The line `install` and `status` print while a cleanup would still remove
    # Claude Code files of an older install, else nil. dir is the directory as
    # the user gave it, or nil.
    def self.leftover_note(dir:, user:)
      count = new(dir: dir || ".", targets: [:claude], user:, notes: "").removable.length
      return nil if count.zero?

      command = ["my-ruby-coding-agents cleanup", user ? "--user" : dir].compact.join(" ")
      "note: #{count} Claude Code #{count == 1 ? "file" : "files"} of an older install still in place. Claude Code " \
        "now gets its agents from the #{PluginAgents::PLUGIN} plugin. Remove with: #{command} " \
        "(add --dry-run to see the list first)"
    end

    private

    def plan
      steps = @targets.flat_map { |target| target == :codex ? codex_steps : claude_steps }
      @notes.empty? ? steps : steps + MemoryCleanup.new(@notes).steps
    end

    # Codex still gets its agent files from this gem, so only the old names go.
    def codex_steps
      file_steps(OLD_NAMES.map { |name| File.join(@locations.fetch(:codex).dir, "#{name}.toml") })
    end

    # Every Claude Code agent file this gem wrote, under the old and the
    # current names, then the hook script, and its folder when that is left
    # empty.
    def claude_steps
      dir = @locations.fetch(:claude).dir
      script = File.join(File.dirname(dir), HOOK_SCRIPT)
      steps = file_steps([*claude_names.map { |name| File.join(dir, "#{name}.md") }, script])
      emptied_folder?(steps, script) ? steps << Step.new(action: :remove_folder, path: File.dirname(script)) : steps
    end

    # The current names come from the templates, so a new agent needs no change here.
    def claude_names
      (OLD_NAMES + Templates.agents(Templates.models).map(&:name)).sort
    end

    def file_steps(paths)
      paths.filter_map { |path| file_step(path) }
    end

    # True when removing the hook script leaves its folder empty. A linked
    # folder stays.
    def emptied_folder?(steps, script)
      folder = File.dirname(script)
      return false if File.symlink?(folder)
      return false unless steps.any? { |step| step.action == :remove && step.path == script }

      Dir.children(folder) == [File.basename(script)]
    end

    # Only a generated file nobody edited is removed.
    def file_step(path)
      return Step.new(action: :skip, path:, note: "symlink; left in place") if File.symlink?(path)
      return nil unless File.file?(path)

      case Generated.status(File.read(path))
      when :unmodified then Step.new(action: :remove, path:)
      when :modified then Step.new(action: :skip, path:, note: "edited; left in place")
      else Step.new(action: :skip, path:, note: "not written by this gem; left in place")
      end
    end

    def line(step, dry_run)
      would = dry_run ? "would " : ""
      case step.action
      when :remove then "#{would}remove #{relative(step.path)}"
      when :remove_folder then "#{would}remove #{relative(step.path)}/ (empty folder)"
      when :rename then "#{would}rename #{relative(step.path)} to #{relative(step.target)}"
      when :skip then "skip #{relative(step.path)} (#{step.note})"
      else "warning: #{relative(step.path)} #{step.note}"
      end
    end

    def apply(step)
      case step.action
      when :remove then File.delete(step.path)
      when :remove_folder then Dir.rmdir(step.path)
      when :rename then File.rename(step.path, step.target)
      end
    end

    def summary(steps, dry_run)
      removed, renamed, skipped = %i[remove rename skip].map { |action| steps.count { |step| step.action == action } }
      return "Nothing to clean up#{" (skipped #{skipped})" if skipped.positive?}." if (removed + renamed).zero?

      verbs = dry_run ? ["would remove", "would rename"] : %w[removed renamed]
      "#{verbs.first} #{removed}, #{verbs.last} #{renamed}, skipped #{skipped}"
    end

    # Paths under the root are shown relative to it (with ~/ for a user
    # run); a tool home or notes folder elsewhere is shown in full.
    def relative(path)
      return path unless path.start_with?("#{@root}/")

      "#{@shown_root}#{path.delete_prefix("#{@root}/")}"
    end
  end
end
