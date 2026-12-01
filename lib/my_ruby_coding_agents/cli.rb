# frozen_string_literal: true

require "optparse"

module MyRubyCodingAgents
  # Handles the command line interface for installing, checking, and listing agents.
  class CLI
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

    def dispatch(command)
      case command
      when "install" then install
      when "status" then status
      when "list" then list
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

      installer(options).install(force: options[:force], dry_run: options[:dry_run], out: @out)
      return 0 if options[:plugins].empty?

      plugin_installer(options).install(out: @out, dry_run: options[:dry_run]) ? 0 : 1
    end

    # Exit 0 when every planned file is up to date, 1 otherwise.
    def status
      options = parse_options("status")
      return 0 if options[:help]

      installer(options).status(out: @out) ? 0 : 1
    end

    def parse_options(command)
      options = { targets: [], force: false, dry_run: false, help: false, plugins: [],
                  plugin_source: PluginInstaller::DEFAULT_SOURCE }
      option_parser(command, options).parse!(@argv)
      raise OptionParser::InvalidArgument, "expected at most one target directory" if @argv.length > 1

      options[:targets] = %i[codex claude] if options[:targets].empty?
      options
    end

    def option_parser(command, options)
      OptionParser.new do |opts|
        opts.banner = "Usage: my-ruby-coding-agents #{command} [DIR] [options]"
        opts.on("--codex", "Use Codex agents and AGENTS.md") { options[:targets] << :codex }
        opts.on("--claude", "Use Claude agents and CLAUDE.md") { options[:targets] << :claude }
        add_install_options(opts, options) if command == "install"
        opts.on("-h", "--help", "Show this help") { show_help(opts, options) }
      end
    end

    def add_install_options(opts, options)
      opts.on("--force", "Overwrite agent files, including edited ones") { options[:force] = true }
      opts.on("--dry-run", "Show planned writes without changing files") { options[:dry_run] = true }
      opts.on("--advisor", "Also install the advisor plugin") { options[:plugins] |= ["advisor"] }
      opts.on("--skills", "Also install the change-workflow skills plugin") { options[:plugins] |= ["change-workflow"] }
      opts.on("--plugin-source SOURCE", "--advisor-source SOURCE", "Marketplace source for plugins") do |src|
        options[:plugin_source] = src
      end
    end

    def show_help(opts, options)
      @out.puts(opts)
      options[:help] = true
    end

    def installer(options)
      models = Templates.models
      agents = Templates.agents(models)
      Installer.new(dir: @argv.first || ".", agents:, instructions: Templates.instructions(models, agents),
                    targets: options[:targets])
    end

    def plugin_installer(options)
      PluginInstaller.new(dir: @argv.first || ".", targets: options[:targets], plugins: options[:plugins],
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
