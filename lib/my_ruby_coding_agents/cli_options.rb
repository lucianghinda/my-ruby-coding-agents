# frozen_string_literal: true

require "optparse"

module MyRubyCodingAgents
  # Parses the options of the install, status, notes and cleanup commands. Removes them from
  # argv, leaving at most the target directory.
  module CLIOptions
    # The --dry-run text of each command that has the option.
    DRY_RUN = { "install" => "Show planned writes without changing files",
                "cleanup" => "Show what would be removed or renamed without changing files" }.freeze

    module_function

    # Raises OptionParser::ParseError on bad options. Prints the command's
    # help to out and sets :help when asked for it.
    def parse(command, argv, out:)
      options = { targets: [], force: false, dry_run: false, help: false, plugins: [], user: false, init: false,
                  agents_plugin: true, plugin_source: PluginInstaller::DEFAULT_SOURCE }
      parser(command, options, out).parse!(argv)
      raise OptionParser::InvalidArgument, "expected at most one target directory" if argv.length > 1
      if user_with_dir?(options, argv)
        raise OptionParser::InvalidArgument, "--user uses your home folders; drop the directory"
      end

      options[:targets] = %i[codex claude] if options[:targets].empty?
      options
    end

    def parser(command, options, out)
      OptionParser.new do |opts|
        opts.banner = "Usage: my-ruby-coding-agents #{command} [DIR] [options]"
        opts.on("--codex", "Use Codex agents and AGENTS.md") { options[:targets] << :codex }
        opts.on("--claude", "Use CLAUDE.md and the Claude Code plugins") { options[:targets] << :claude }
        opts.on("--agy", "Use AGY CLI agents and AGENTS.md") { options[:targets] << :agy }
        opts.on("--user", "Use tool home folders instead of the project") { options[:user] = true }
        add_command_options(opts, options, command)
        opts.on("-h", "--help", "Show this help") { show_help(opts, options, out) }
      end
    end

    def add_install_options(opts, options)
      opts.on("--force", "Overwrite Codex agent files, including edited ones") { options[:force] = true }
      opts.on("--no-plugin", "Do not install the my-agents plugin into Claude Code") do |value|
        options[:agents_plugin] = value
      end
      opts.on("--advisor", "Also install the advisor plugin") { options[:plugins] |= ["advisor"] }
      opts.on("--skills", "Also install the change-workflow skills plugin") { options[:plugins] |= ["change-workflow"] }
      opts.on("--pr-watch", "Also install the pr-watch plugin") { options[:plugins] |= ["pr-watch"] }
      opts.on("--plugin-source SOURCE", "--advisor-source SOURCE", "Marketplace source for plugins") do |src|
        options[:plugin_source] = src
      end
    end

    def add_command_options(opts, options, command)
      add_install_options(opts, options) if command == "install"
      opts.on("--dry-run", DRY_RUN[command]) { options[:dry_run] = true } if DRY_RUN.key?(command)
      opts.on("--init", "Create the notes folder and its subfolders") { options[:init] = true } if command == "notes"
    end

    def show_help(opts, options, out)
      out.puts(opts)
      options[:help] = true
    end

    def user_with_dir?(options, argv)
      options[:user] && !argv.empty?
    end
  end
end
