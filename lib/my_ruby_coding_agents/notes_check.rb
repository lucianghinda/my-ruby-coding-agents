# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"

module MyRubyCodingAgents
  # Checks that the notes folder works for the selected tools. The skills and
  # chief_of_staff write research, specs, open decisions and the work log to
  # NOTES_FOLDER, a folder outside every repository. Each check returns the
  # problems it found as plain sentences with the fix.
  class NotesCheck
    SUBFOLDERS = %w[research specs open-decisions handoffs codebase weeks context team].freeze
    SKILLS = %w[codebase-research open-decision change-spec handoff handoff-resume handoff-list].freeze

    # env and home are injectable for tests.
    def initialize(targets:, env: ENV, home: Dir.home)
      @targets = targets
      @env = env
      @home = home
      @notes = env["NOTES_FOLDER"].to_s
    end

    def problems
      return [unset_problem] if @notes.empty?

      [*folder_problems, *@targets.flat_map { |target| public_send(:"#{target}_problems") }]
    end

    # Creates the notes folder and its standard subfolders. Returns the ones created.
    def init
      return [] if @notes.empty?

      SUBFOLDERS.map { |name| File.join(@notes, name) }.reject { |dir| File.directory?(dir) }.each do |dir|
        FileUtils.mkdir_p(dir)
      end
    end

    def codex_problems
      config = File.join(tool_home("CODEX_HOME", ".codex"), "config.toml")
      return [] if File.file?(config) && File.read(config).include?(@notes)

      ["Codex's sandbox blocks writes to #{@notes}. Add it to #{config}:\n" \
       "  [sandbox_workspace_write]\n  writable_roots = [\"#{@notes}\"]"]
    end

    def claude_problems
      path = File.join(tool_home("CLAUDE_CONFIG_DIR", ".claude"), "settings.json")
      settings = File.file?(path) ? JSON.parse(File.read(path)) : {}
      [*hidden_skills(settings, path), *missing_directory(settings, path)]
    end

    private

    def unset_problem
      "NOTES_FOLDER is not set. Pick a folder outside every repository and add to your shell profile:\n" \
        "  export NOTES_FOLDER=\"$HOME/notes/<project>\""
    end

    def folder_problems
      return ["NOTES_FOLDER (#{@notes}) does not exist. Create it with: my-ruby-coding-agents notes --init"] \
        unless File.directory?(@notes)

      top, status = Open3.capture2e("git", "-C", @notes, "rev-parse", "--show-toplevel")
      return [] unless status.success?

      ["NOTES_FOLDER is inside the git repository #{top.strip}; notes would end up in commits. " \
       "Pick a folder outside it."]
    rescue Errno::ENOENT
      []
    end

    def hidden_skills(settings, path)
      overrides = settings.fetch("skillOverrides", {})
      SKILLS.select { |name| overrides[name] == "off" }.map do |name|
        "#{path} turns the #{name} skill off (\"skillOverrides\": { \"#{name}\": \"off\" }). Remove that line."
      end
    end

    def missing_directory(settings, path)
      dirs = Array(settings.dig("permissions", "additionalDirectories")).map { |dir| expand(dir) }
      return [] if dirs.include?(File.expand_path(@notes))

      ["Claude Code asks before every write to #{@notes}. Add it to #{path}:\n" \
       "  \"permissions\": { \"additionalDirectories\": [\"#{@notes}\"] }"]
    end

    # Expands ~ against the home given to this check, not the process HOME.
    def expand(path)
      File.expand_path(path.sub(%r{\A~(?=/|\z)}, @home), @home)
    end

    def tool_home(variable, default)
      Locations.tool_home(@env[variable], File.join(@home, default))
    end
  end
end
