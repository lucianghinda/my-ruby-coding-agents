# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"

module MyRubyCodingAgents
  # Checks that the notes folder works for the selected tools. The skills and
  # chief-of-staff write research, specs, open decisions and the work log to
  # NOTES_FOLDER, a folder outside every repository. Each check returns the
  # problems it found as plain sentences with the fix.
  class NotesCheck
    SUBFOLDERS = %w[research specs open-decisions handoffs retros codebase weeks context context/agents team].freeze
    SKILLS = %w[codebase-research open-decision change-spec handoff handoff-resume handoff-list
                retro-session retro-week].freeze
    # Starter files init writes when they are missing.
    STARTERS = {
      "context/index.md" => <<~MD,
        # Shared context

        Every Claude Code session loads this file through the guide file
        (CLAUDE.md). Import the files every agent needs, one per line, for example:

        `@README.md` and `@rules.md` (write them without the backticks).
      MD
      "context/agents/README.md" => <<~MD
        # Agent memory

        One optional file per agent: `<agent name>.md`, for example
        `rails-implementer.md`. It extends the agent's built-in instructions.
        In Claude Code the my-agents plugin gives each agent its file when the
        agent starts. A Codex agent is told to read its file, fully, before
        anything else.

        A memory file may import other files with `@path` on its own line,
        relative to the file (`@../design-checklist.md`), absolute, or with `~`.
        Imports nest at most four levels; `@` inside code is ignored.
        `my-ruby-coding-agents notes` reports imports that do not resolve.
      MD
    }.freeze

    # env and home are injectable for tests.
    def initialize(targets:, env: ENV, home: Dir.home)
      @targets = targets
      @env = env
      @home = home
      @notes = env["NOTES_FOLDER"].to_s
    end

    def problems
      return [unset_problem] if @notes.empty?

      [*folder_problems, *Memory.problems(@notes), *@targets.flat_map { |target| public_send(:"#{target}_problems") }]
    end

    # Creates the notes folder, its standard subfolders and the starter
    # files. Returns the paths created.
    def init
      return [] if @notes.empty?

      dirs = SUBFOLDERS.map { |name| File.join(@notes, name) }.reject { |dir| File.directory?(dir) }
      dirs.each { |dir| FileUtils.mkdir_p(dir) }
      dirs + write_starters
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

    def agy_problems
      path = File.join(tool_home("AGY_SETTINGS_DIR", ".gemini/antigravity-cli"), "settings.json")
      allow = Array((File.file?(path) ? JSON.parse(File.read(path)) : {}).dig("permissions", "allow"))
      return [] if %w[read_file write_file].all? { |tool| agy_allowed?(allow, tool, File.expand_path(@notes)) }

      ["AGY CLI needs permission to read and write #{@notes}. Add to #{path}:\n" \
       "  \"permissions\": { \"allow\": [\"read_file(#{@notes})\", \"write_file(#{@notes})\"] }\n" \
       "  (or pass --add-dir \"#{@notes}\" when starting agy)"]
    end

    private

    def write_starters
      paths = STARTERS.to_h { |name, text| [File.join(@notes, name), text] }.reject { |path, _| File.exist?(path) }
      paths.each { |path, text| File.write(path, text) }
      paths.keys
    end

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

    def agy_allowed?(allow, tool, notes)
      pattern = /\A#{Regexp.escape(tool)}\((.+)\)\z/
      allow.any? { |entry| (match = pattern.match(entry.to_s)) && expand(match[1]) == notes }
    end

    def tool_home(variable, default)
      Locations.tool_home(@env[variable], File.join(@home, default))
    end
  end
end
