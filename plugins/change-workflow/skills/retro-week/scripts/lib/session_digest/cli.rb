# frozen_string_literal: true

require 'date'
require 'json'
require 'optparse'
require_relative 'window'
require_relative 'digest'
require_relative 'report'

module SessionDigest
  # session_digest.rb: finds the sessions of a week (or one session) through
  # the agent_sessions gem and prints a digest of each one.
  class CLI
    DEFAULT_AGENTS = %i[claude codex].freeze
    MINIMUM_RUBY = [3, 2].freeze
    INSTALL_HINT = 'session_digest.rb needs the agent_sessions gem. Install it with: gem install agent_sessions'

    USAGE = <<~TEXT
      Usage: session_digest.rb [window] [options]

      Window (default: the current ISO week):
        --week [YYYY-Www]     an ISO week, or the current one
        --last-week           the ISO week before the current one
        --from DAY --to DAY   days, both inclusive; DAY is YYYY-MM-DD, today or yesterday

      Options:
        --agents a,b          agents to read (default: claude,codex)
        --all-agents          every agent installed on this machine
        --project PATH|NAME   only sessions recorded in this project (a path or its folder name)
        --session ID|PATH     one session, by id, id prefix (8+ characters) or transcript path; ignores the window
        --list                one line per session, without reading them
        --json                print JSON instead of text
        --prompt-chars N      truncate prompts and errors to N characters (default 160)
        --max-prompts N       print at most N prompts per session (default 12)
    TEXT

    Options = Struct.new(:window_args, :agents, :all_agents, :project, :session, :list, :json,
                         :prompt_chars, :max_prompts, keyword_init: true)

    def initialize(argv, out:, err:, env: ENV, now: Time.now, ruby_version: RUBY_VERSION)
      @argv = argv.dup
      @out = out
      @err = err
      @env = env
      @now = now
      @ruby_version = ruby_version
    end

    def run
      return fail_with("session_digest.rb needs Ruby 3.2 or newer; this is #{@ruby_version}.") unless ruby_supported?
      return fail_with(INSTALL_HINT) unless load_gem

      @options = parse
      return 0 if @options.nil?

      @options.session ? run_one : run_window
    rescue OptionParser::ParseError, ArgumentError => e
      fail_with("#{e.message}\n\n#{USAGE}")
    end

    private

    def ruby_supported?
      (@ruby_version.split('.').map(&:to_i) <=> MINIMUM_RUBY) >= 0
    end

    def load_gem
      require 'agent_sessions'
      true
    rescue LoadError
      false
    end

    def fail_with(message)
      @err.puts message
      1
    end

    def parse
      options = Options.new(window_args: {}, agents: DEFAULT_AGENTS, prompt_chars: 160, max_prompts: 12)
      parser = OptionParser.new do |opts|
        opts.on('--week [WEEK]') { |week| options.window_args[:week] = week || :current }
        opts.on('--last-week') { options.window_args[:last_week] = true }
        opts.on('--from DAY') { |day| options.window_args[:from] = day }
        opts.on('--to DAY') { |day| options.window_args[:to] = day }
        opts.on('--agents LIST') { |list| options.agents = list.split(',').map { |name| name.strip.to_sym } }
        opts.on('--all-agents') { options.all_agents = true }
        opts.on('--project PROJECT') { |project| options.project = project }
        opts.on('--session SESSION') { |session| options.session = session }
        opts.on('--list') { options.list = true }
        opts.on('--json') { options.json = true }
        opts.on('--prompt-chars N', Integer) { |count| options.prompt_chars = count }
        opts.on('--max-prompts N', Integer) { |count| options.max_prompts = count }
        opts.on('-h', '--help') { return @out.puts(USAGE) }
      end
      parser.parse!(@argv)
      raise ArgumentError, "unexpected argument: #{@argv.first}" if @argv.any?

      options
    end

    def window
      @window ||= build_window(@options.window_args, @now.to_date)
    end

    def build_window(args, today)
      return Window.week(today - 7) if args[:last_week]
      return Window.iso_week(args[:week]) if args[:week].is_a?(String)
      return Window.week(today) unless args[:from] || args[:to]

      first = Window.parse_day(args[:from] || args[:to], today)
      Window.days(first, Window.parse_day(args[:to] || args[:from], today))
    end

    def agents
      return Agent::Sessions.installed(env: @env).map(&:agent) if @options.all_agents

      unknown = @options.agents - Agent::Sessions.agents
      raise ArgumentError, "unknown agent: #{unknown.join(', ')} (known: #{Agent::Sessions.agents.join(', ')})" if unknown.any?

      @options.agents
    end

    def run_window
      skipped = []
      sessions = agents.flat_map { |agent| window_sessions(agent, skipped) }
      sessions = sessions.select { |session| in_project?(session) } if @options.project
      print_sessions(window.label, sessions, skipped)
    end

    def run_one
      skipped = []
      session = agents.lazy.flat_map { |agent| all_sessions(agent, skipped) }.find { |candidate| named?(candidate) }
      return fail_with("No session matches #{@options.session} for #{agents.join(', ')}.") unless session

      print_sessions("session #{session.id}", [session], skipped)
    end

    def print_sessions(label, sessions, skipped)
      sessions = sessions.sort_by { |session| session.started_at || session.updated_at }
      return print_listing(label, sessions, skipped) if @options.list

      digests = sessions.filter_map { |session| digest_for(session, skipped) }
      if @options.json
        @out.puts JSON.pretty_generate(window: label, skipped: skipped, sessions: digests.map(&:to_h))
      else
        report.header(label, digests, skipped)
        digests.each { |digest| report.session(digest) }
      end
      0
    end

    def print_listing(label, sessions, skipped)
      report.header(label, sessions, skipped)
      sessions.each { |session| report.listing(session) }
      0
    end

    def report
      @report ||= Report.new(@out, home: @env['HOME'] || Dir.home, prompt_chars: @options.prompt_chars,
                                   max_prompts: @options.max_prompts)
    end

    # Sessions touched in the window. `since` keeps the scan to files changed
    # after the window opened; a session still changing after it closed is kept
    # when its first message falls inside.
    def window_sessions(agent, skipped)
      Agent::Sessions.sessions(agent, env: @env, since: window.from).select do |session|
        session.updated_at < window.to || began_before_end?(session)
      end.to_a
    rescue Agent::Sessions::Error, SystemCallError => e
      skipped << "#{agent}: #{e.class.name.split('::').last}: #{e.message}"
      []
    end

    def all_sessions(agent, skipped)
      Agent::Sessions.sessions(agent, env: @env).to_a
    rescue Agent::Sessions::Error, SystemCallError => e
      skipped << "#{agent}: #{e.class.name.split('::').last}: #{e.message}"
      []
    end

    def began_before_end?(session)
      first = reader_for(session).each_message.lazy.filter_map(&:at).first
      (first || session.started_at || session.updated_at) < window.to
    rescue Agent::Sessions::Error, SystemCallError
      true
    end

    def digest_for(session, skipped)
      Digest.from_reader(session, reader_for(session))
    rescue Agent::Sessions::Error, SystemCallError => e
      skipped << "#{session.agent} #{session.id}: #{e.class.name.split('::').last}: #{e.message}"
      nil
    end

    # Only the Claude reader takes resolve_spills; the digest never needs the
    # spilled tool output, so it is not read.
    def reader_for(session)
      options = session.agent == :claude ? { resolve_spills: false } : {}
      Agent::Sessions.read(session, **options)
    end

    def in_project?(session)
      project = session.project_path or return false
      wanted = @options.project
      expanded = File.expand_path(wanted)
      project == expanded || project.start_with?("#{expanded}/") || File.basename(project) == wanted
    end

    def named?(session)
      wanted = @options.session
      return true if session.id == wanted || session.path == File.expand_path(wanted)

      wanted.length >= 8 && session.id.start_with?(wanted)
    end
  end
end
