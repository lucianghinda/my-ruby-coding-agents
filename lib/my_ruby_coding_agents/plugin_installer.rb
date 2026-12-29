# frozen_string_literal: true

require "open3"

module MyRubyCodingAgents
  # Installs plugins from this repository's marketplace (my-agents, advisor,
  # change-workflow, pr-watch) into Codex and Claude Code by running each tool's own
  # marketplace and plugin commands. Both tools accept repeated runs, so an
  # install can be rerun safely.
  class PluginInstaller
    MARKETPLACE = "my-ruby-coding-agents"
    DEFAULT_SOURCE = "lucianghinda/my-ruby-coding-agents"

    GITHUB_REPO = %r{\A\w[\w.-]*/[\w.-]+\z}

    # Where AGY finds the plugins folder: `owner/repo` becomes its GitHub URL,
    # a checkout path or a URL stays as it is.
    def self.agy_base(source)
      source.match?(GITHUB_REPO) ? "https://github.com/#{source}/tree/main" : source.chomp("/")
    end

    # For each tool: the command that adds the marketplace (given its source)
    # and the command that installs one plugin (given its name, scope and source).
    # Codex plugins are always per user, so Codex ignores the scope. AGY knows
    # no marketplace by our name, so it installs each plugin from the source.
    COMMANDS = {
      codex: {
        marketplace: ->(source) { %W[codex plugin marketplace add #{source}] },
        plugin: ->(name, _scope, _source) { %W[codex plugin add #{name}@#{MARKETPLACE}] }
      },
      claude: {
        marketplace: ->(source) { %W[claude plugin marketplace add #{source}] },
        plugin: ->(name, scope, _source) { %W[claude plugin install #{name}@#{MARKETPLACE} --scope #{scope}] }
      },
      agy: {
        plugin: ->(name, _scope, source) { ["agy", "plugin", "install", "#{agy_base(source)}/plugins/#{name}"] }
      }
    }.freeze

    # Runs a command in dir. Returns [output, success] or nil when the
    # executable is not on PATH.
    DEFAULT_RUNNER = lambda do |argv, dir|
      output, status = Open3.capture2e(*argv, chdir: dir)
      [output, status.success?]
    rescue Errno::ENOENT
      nil
    end

    # plugins maps each target to the names of its plugins. A target with no
    # plugin runs no command.
    def initialize(dir:, targets:, plugins:, source: DEFAULT_SOURCE, runner: DEFAULT_RUNNER)
      @root = File.expand_path(dir)
      @plugins = plugins
      @targets = COMMANDS.keys & Array(targets).map(&:to_sym)
      @source = source
      @runner = runner
    end

    # Runs the commands for every target. Returns true when none failed. A
    # tool missing from PATH is skipped, not failed, and the commands to run
    # once it is there are printed. scope is "project"
    # (Claude Code installs into dir) or "user".
    def install(out:, dry_run: false, scope: "project")
      @targets.all? { |target| install_target(target, out:, dry_run:, scope:) }
    end

    private

    def install_target(target, out:, dry_run:, scope:)
      commands(target, scope).each do |argv|
        out.puts("#{"would " if dry_run}run #{argv.join(" ")}")
        next if dry_run

        result = @runner.call(argv, @root)
        return skip(target, scope, out:) if result.nil?
        return failed(argv, result, out:) unless result[1]

        report(result, out:)
      end
      true
    end

    # The marketplace command first (when the tool uses one), then one install
    # command per plugin.
    def commands(target, scope)
      names = @plugins.fetch(target, [])
      return [] if names.empty?

      builders = COMMANDS.fetch(target)
      market = builders[:marketplace] ? [builders[:marketplace].call(@source)] : []
      market + names.map { |name| builders[:plugin].call(name, scope, @source) }
    end

    # The first command already fails when the tool is missing, so none of
    # the target's commands ran.
    def skip(target, scope, out:)
      out.puts("skip #{target} plugin (#{target} not found on PATH)",
               "Nothing was installed for #{target}. Once #{target} is on PATH, run install again, or run:",
               commands(target, scope).map { |argv| "  #{argv.join(" ")}" })
      true
    end

    def failed(argv, result, out:)
      report(result, out:)
      out.puts("failed: #{argv.join(" ")}")
      false
    end

    def report(result, out:)
      text = result[0].to_s.strip
      out.puts(text) unless text.empty?
    end
  end
end
