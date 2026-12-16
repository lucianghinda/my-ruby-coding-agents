# frozen_string_literal: true

require "optparse"

module MyRubyCodingAgents
  # Handles the command line interface for installing, checking, and listing agents.
  class CLI
    MEMORY_NOTE = "note: NOTES_FOLDER is not set, so agents get no memory line and no memory hooks. " \
                  "Set it and run install again."
    CLEANUP_NOTE = "note: NOTES_FOLDER is not set, so memory files were not checked."

    # plugin_runner runs the plugin commands for install --advisor.
    def self.run(argv, out: $stdout, err: $stderr, plugin_runner: PluginInstaller::DEFAULT_RUNNER)
      new(argv, out:, err:, plugin_runner:).run
    end

    def initialize(argv, out:, err:, plugin_runner:)
      @argv = argv.dup
      @out = out
      @err = err
      @plugin_runner = plugin_runner
    end

    def run
      dispatch(@argv.shift) || 0
    rescue OptionParser::ParseError, ArgumentError => e
      @err.puts(e.message)
      2
    end

    private

    def dispatch(command) # rubocop:disable Metrics/CyclomaticComplexity, Metrics/MethodLength
      case command
      when "install" then install
      when "status" then status
      when "list" then list
      when "notes" then notes
      when "cleanup" then cleanup
      when "review" then Review::Command.new(@argv, out: @out, err: @err).run
      when "--version", "-v" then @out.puts(MyRubyCodingAgents::VERSION)
      when "--help", "-h", nil then @out.puts(help)
      else unknown_command(command)
      end
    end

    def unknown_command(command)
      @err.puts("Unknown command: #{command}")
      @err.puts(help)
      2
    end

    # Exit 1 when a plugin command fails.
    def install
      options = parse_options("install")
      return 0 if options[:help]

      @err.puts(MEMORY_NOTE) if notes_folder.empty?
      installer(options).install(force: options[:force], dry_run: options[:dry_run], out: @out)
      return 0 if options[:plugins].empty?

      scope = options[:user] ? "user" : "project"
      plugin_installer(options).install(out: @out, dry_run: options[:dry_run], scope:) ? 0 : 1
    end

    # Exit 0 when every planned file is up to date, 1 otherwise.
    def status
      options = parse_options("status")
      return 0 if options[:help]

      installer(options).status(out: @out) ? 0 : 1
    end

    # Exit 0 when the notes folder works for the selected tools, 1 otherwise.
    def notes
      options = parse_options("notes")
      return 0 if options[:help]
      raise ArgumentError, "notes takes no directory; it reads NOTES_FOLDER" unless @argv.empty?

      check = NotesCheck.new(targets: options[:targets])
      check.init.each { |dir| @out.puts("create #{dir}") } if options[:init]
      report_notes(check.problems)
    end

    # Exit 0 also when files were skipped.
    def cleanup
      options = parse_options("cleanup")
      return 0 if options[:help]

      @err.puts(CLEANUP_NOTE) if notes_folder.empty?
      Cleanup.new(dir: @argv.first || ".", targets: options[:targets], user: options[:user], notes: notes_folder)
             .run(out: @out, dry_run: options[:dry_run])
      0
    end

    def report_notes(problems)
      @out.puts(problems.empty? ? "Notes folder: OK" : problems.map { |problem| "- #{problem}" })
      problems.empty? ? 0 : 1
    end

    def parse_options(command)
      CLIOptions.parse(command, @argv, out: @out)
    end

    def installer(options)
      models = Templates.models
      agents = Templates.agents(models)
      Installer.new(dir: @argv.first || ".", agents:, instructions: Templates.instructions(models, agents),
                    targets: options[:targets], user: options[:user], notes: notes_folder)
    end

    def notes_folder
      ENV.fetch("NOTES_FOLDER", "")
    end

    # A user install runs the plugin commands from the home folder, with
    # Claude Code's user scope.
    def plugin_installer(options)
      dir = options[:user] ? Dir.home : @argv.first || "."
      PluginInstaller.new(dir:, targets: options[:targets], plugins: options[:plugins],
                          source: options[:plugin_source], runner: @plugin_runner)
    end

    def list
      Templates.agents(Templates.models).each { |agent| @out.puts(list_line(agent)) }
      0
    end

    def list_line(agent)
      [agent.name, agent.tier.name, "Codex: #{agent.codex_model} (#{agent.codex_effort})",
       "Claude: #{agent.claude_model} (#{agent.claude_effort})", agent.description].join(" | ")
    end

    def help
      CLIHelp::TEXT
    end
  end
end
