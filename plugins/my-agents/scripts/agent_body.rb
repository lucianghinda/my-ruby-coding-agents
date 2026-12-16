#!/usr/bin/env ruby
# frozen_string_literal: true

# Prints the instructions of one agent of the my-agents plugin, for a script
# that starts a session with them (`claude --append-system-prompt ...`).
#
#   agent_body.rb <name>                the agent's text, without the frontmatter
#   agent_body.rb --with-memory <name>  the same, then the agent's memory
#   agent_body.rb --list                the agent names, one per line (also with no argument)
#
# <name> is the short name (`chief-of-staff`) or the full one
# (`my-agents:chief-of-staff`). An unknown name prints the names on stderr
# and exits 1.
#
# The plugin's SubagentStart hook gives a sub-agent its memory. A session
# started from this text is a main session, so no hook does that. With
# --with-memory the text ends with the files the hook would give, found by
# the same code (agent_memory.rb), all as text and none as a path to read:
# $NOTES_FOLDER/context/agents/<name>.md (or one line that says there is no
# memory file yet), the files it imports, $NOTES_FOLDER/context/index.md
# when it exists and the files that imports. There is no size limit, since
# the text goes into a system prompt. The files are read once, when the
# script runs.
#
# Claude Code replaces ${CLAUDE_PLUGIN_ROOT} only in an agent it loads from
# the plugin. Text passed on the command line gets no such replacement, so
# this script puts the plugin's folder in its place.
#
# Standard library only; runs on Ruby 2.6 and later.

require_relative "agent_memory"

# The agent files next to this script and the text of each one.
class AgentBody
  PREFIX = "my-agents:"
  FRONTMATTER = /\A---\r?\n.*?\r?\n---\r?\n/m.freeze
  # The line the generator adds after the frontmatter; it is not an instruction.
  MARKER = /\A<!-- my-ruby-coding-agents: [0-9a-f]{16} -->\r?\n/.freeze
  ROOT_VARIABLE = "${CLAUDE_PLUGIN_ROOT}"

  def initialize(root)
    @root = root
  end

  # Agent name => file, sorted by name.
  def files
    @files ||= Dir.glob(File.join(@root, "agents", "*.md")).sort.map { |path| [File.basename(path, ".md"), path] }.to_h
  end

  def names
    files.keys
  end

  # The text of the agent called name, or nil when the plugin has no such
  # agent. The name is looked up in the list; it never becomes part of a path.
  def text(name)
    path = files[short(name)]
    return nil unless path

    body = File.read(path, encoding: "UTF-8").sub(FRONTMATTER, "").sub(MARKER, "")
    "#{body.gsub(ROOT_VARIABLE) { @root }.strip}\n"
  end

  # text(name), then the agent's memory and the shared rules from the notes
  # folder env names, with the files they import, all as text.
  def text_with_memory(name, env)
    text = text(name)
    memory = AgentMemoryText.new(short(name), env).context if text
    memory ? "#{text}\n#{memory}\n" : text
  end

  private

  def short(name)
    name = name.to_s
    name.start_with?(PREFIX) ? name[PREFIX.length..] : name
  end
end

if $PROGRAM_NAME == __FILE__
  agents = AgentBody.new(File.expand_path("..", __dir__))
  args = ARGV.reject { |arg| arg == "--with-memory" }
  with_memory = args.length < ARGV.length
  name = args.first
  list = name.nil? || name == "--list"
  if args.length > 1 || (with_memory && list)
    warn "usage: agent_body.rb [--with-memory] <name> | --list"
    exit 1
  elsif list
    puts agents.names
  elsif (text = with_memory ? agents.text_with_memory(name, ENV) : agents.text(name))
    $stdout.write(text)
  else
    warn "agent_body.rb: no agent named #{name.inspect}. Agents: #{agents.names.join(", ")}"
    exit 1
  end
end
