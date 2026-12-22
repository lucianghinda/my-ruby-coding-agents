#!/usr/bin/env ruby
# frozen_string_literal: true

# Adds one Claude session to a space that new_space.rb opened. The lead of
# the space runs it; the command is in its `## This space` section. In any
# session the user can run it with /my-agents:add-minion.
#
#   add_session.rb [--role AGENT] [--skill NAME] [--dry-run] "<space name>"
#   add_session.rb --list-agents [DIR]
#
# It finds the open space by its name in the Herdr desktop app, opens one
# more tab there and starts a named claude session in the space's folder.
# The tab and the session are named after the role: pr-reviewer gives the tab
# pr-reviewer and the session <slug>_pr_reviewer (pr-reviewer-2 for a second
# one). The default role keeps the minion numbers: minion-<n> and
# <slug>_minion_<n>, with the number after the highest. The new session gets
# the role's text with its memory, the `## This space` section with every
# session name, and a first message: read its files, load the skill when
# --skill names one, then send the lead `ready` with its own name and role.
#
# --role AGENT   the agent whose text the session gets (default principal-dev)
# --skill NAME   a skill the session loads before it reports ready
# --dry-run      print the session as it would start; open nothing
# --list-agents  print the agents --role takes, one per line with what each is
#                for: the plugin's, those in DIR/.claude/agents (default: the
#                current folder) and those in ~/.claude/agents. Needs no Herdr.
#
# Prints the new session's name. A space has at most six tabs besides the
# lead's; every such tab counts, also one you opened yourself.
# Exit codes: 0 done, 1 Herdr failed or the space is not open or full, 2 usage
# or an agent that does not exist.
# Standard library only; runs on Ruby 2.6 and later.

require_relative "new_space"

# One more session for a space that is already open.
class AddSession
  SKILL = /\A[a-z0-9][a-z0-9:_-]*\z/i.freeze
  EXISTING = "minion"

  attr_reader :session

  def initialize(space:, role:, env:, app:, skill: nil)
    check_names(role, skill)
    @app = app
    @skill = skill
    @found = app.space_named(space) || raise(NewSpaceFailed, "no open space is named #{space.inspect}")
    @space = NewSpace.new(space: space, folder: @found["folder"], env: env, minions: 1)
    check_agent(role, env)
    @space.tabs = tabs_with(role)
    @session = @space.sessions.last
  end

  def first_message
    load_skill = @skill ? " Then load the skill `#{@skill}` with the Skill tool." : ""
    "Read the files listed under `## This space`.#{load_skill} Then send `#{@space.sessions.first[:name]}` " \
      "one line with SendMessage: ready, I am `#{@session[:name]}`, role #{@session[:role]}. " \
      "Then wait for its tasks."
  end

  # Opens the tab and returns the new session's name.
  def start
    @app.run("tab.new", space: @found["id"], name: @session[:tab], folder: @space.folder,
                        argv: @space.claude_argv(@session, first_message))
    @session[:name]
  end

  def describe
    "== tab #{@session[:tab]}: claude -n #{@session[:name]} (#{@session[:role]}) in #{@space.folder}\n" \
      "-- appended prompt --\n#{@space.prompt(@session)}\n-- first message --\n#{first_message}\n"
  end

  private

  def check_names(role, skill)
    raise NewSpaceUsage, "--role takes an agent name (letters, digits, - and _)" unless role.match?(ProjectBrief::NAME)
    return if skill.nil? || skill.match?(SKILL)

    raise NewSpaceUsage, "--skill takes a skill name, like pr-review or my-agents:pr-review"
  end

  # A session without its role's text costs the same and does the wrong job.
  def check_agent(role, env)
    agents = SpaceAgents.new(@space.folder)
    return if agents.text(role, env)

    raise NewSpaceUsage, "no agent named #{role}. Agents: #{agents.names.join(", ")}"
  end

  # The tabs already in the space but the lead's, then the new one.
  def tabs_with(role)
    tabs = @found.fetch("tabs", []).map { |tab| tab["name"].to_s } - [NewSpace::LEAD_TAB]
    if tabs.length >= NewSpace::MAX_MINIONS
      raise NewSpaceFailed, "the space has #{tabs.length} tabs besides the lead's; the most is #{NewSpace::MAX_MINIONS}"
    end

    tabs.to_h { |tab| [tab, EXISTING] }.merge(NewSpace.next_tab(role, tabs) => role)
  end
end

if $PROGRAM_NAME == __FILE__
  options = { role: NewSpace::MINION_ROLE }
  parser = OptionParser.new do |o|
    o.banner = 'Usage: add_session.rb [--role AGENT] [--skill NAME] [--dry-run] "<space name>"' \
               "\n       add_session.rb --list-agents [DIR]"
    o.on("--role AGENT") { |v| options[:role] = v }
    o.on("--skill NAME") { |v| options[:skill] = v }
    o.on("--dry-run") { options[:dry_run] = true }
    o.on("--list-agents [DIR]") { |v| options[:list] = File.expand_path(v || Dir.pwd) }
  end
  begin
    parser.parse!
    if options[:list]
      raise NewSpaceUsage, "no such directory: #{options[:list]}" unless Dir.exist?(options[:list])

      puts SpaceAgents.new(options[:list]).list
      exit
    end

    name = ARGV.join(" ").strip
    raise NewSpaceUsage, "name the space" if name.empty?

    added = AddSession.new(space: name, role: options[:role], skill: options[:skill], env: ENV,
                           app: HerdrApp.find(ENV))
    puts(options[:dry_run] ? added.describe : added.start)
  rescue OptionParser::ParseError, NewSpaceUsage => e
    warn "add_session.rb: #{e.message}", parser.banner
    exit 2
  rescue NewSpaceFailed => e
    warn "add_session.rb: #{e.message}"
    exit 1
  end
end
