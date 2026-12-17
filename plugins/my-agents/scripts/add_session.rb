#!/usr/bin/env ruby
# frozen_string_literal: true

# Adds one Claude session to a space that new_space.rb opened. The lead of
# the space runs it; the command is in its `## This space` section.
#
#   add_session.rb [--role AGENT] [--skill NAME] [--dry-run] "<space name>"
#
# It finds the open space by its name in the Herdr desktop app, opens one
# more tab there (minion-<n>, the next free number) and starts
# `claude -n <slug>_minion_<n>` in the space's folder. The new session gets
# the role's text with its memory, the `## This space` section with every
# session name, and a first message: read its files, load the skill when
# --skill names one, then send the lead `ready` with its own name and role.
#
# --role AGENT   the agent whose text the session gets (default principal-dev)
# --skill NAME   a skill the session loads before it reports ready
# --dry-run      print the session as it would start; open nothing
#
# Prints the new session's name. A space has at most six minions.
# Exit codes: 0 done, 1 Herdr failed or the space is not open or full, 2 usage.
# Standard library only; runs on Ruby 2.6 and later.

require_relative "new_space"

# One more session for a space that is already open.
class AddSession
  MINION_TAB = /\Aminion-(\d+)\z/.freeze
  SKILL = /\A[a-z0-9][a-z0-9:_-]*\z/i.freeze
  EXISTING = "minion"

  attr_reader :session

  def initialize(space:, role:, env:, app:, skill: nil)
    raise NewSpaceUsage, "--role takes an agent name (letters, digits, - and _)" unless role.match?(ProjectBrief::NAME)
    if skill && !skill.match?(SKILL)
      raise NewSpaceUsage, "--skill takes a skill name, like pr-review or my-agents:pr-review"
    end

    @app = app
    @skill = skill
    @found = app.space_named(space) || raise(NewSpaceFailed, "no open space is named #{space.inspect}")
    @space = NewSpace.new(space: space, folder: @found["folder"], env: env, minions: 1)
    @space.minions = minions_with(role)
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

  # The minions already in the space, by tab number, plus the new one.
  def minions_with(role)
    numbers = @found.fetch("tabs", []).map { |tab| tab["name"].to_s[MINION_TAB, 1] }.compact.map(&:to_i)
    if numbers.length >= NewSpace::MAX_MINIONS
      raise NewSpaceFailed, "the space has #{numbers.length} minions; the most is #{NewSpace::MAX_MINIONS}"
    end

    numbers.to_h { |number| [number, EXISTING] }.merge((numbers.max || 0) + 1 => role)
  end
end

if $PROGRAM_NAME == __FILE__
  options = { role: NewSpace::MINION_ROLE }
  parser = OptionParser.new do |o|
    o.banner = 'Usage: add_session.rb [--role AGENT] [--skill NAME] [--dry-run] "<space name>"'
    o.on("--role AGENT") { |v| options[:role] = v }
    o.on("--skill NAME") { |v| options[:skill] = v }
    o.on("--dry-run") { options[:dry_run] = true }
  end
  begin
    parser.parse!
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
