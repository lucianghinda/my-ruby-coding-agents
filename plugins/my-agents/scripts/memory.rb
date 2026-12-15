#!/usr/bin/env ruby
# frozen_string_literal: true

# SubagentStart hook of the my-agents plugin: gives a plugin agent its memory
# from the notes folder when it starts.
#
#   memory.rb   (hook JSON on stdin; `agent_type` is `my-agents:<name>`)
#
# The memory file is $NOTES_FOLDER/context/agents/<name>.md, the same file
# the gem's memory line names. When the file fits, the hook passes its text
# to the agent as additional context; when it is too long, it passes the path
# and tells the agent to read the file first.
#
# A plugin agent with no memory to read (no NOTES_FOLDER, no file, an empty
# file) gets one line that says so. Its instructions tell it to look for the
# file when it was given nothing, and this line saves that lookup.
#
# A hook must never stop an agent: for another agent type, a name that is not
# a plain agent name, bad input or any error, the script prints nothing. It
# always exits 0.
#
# Standard library only; runs on Ruby 2.6 and later, since it runs with
# whatever `ruby` is on PATH when the hook fires.

require "json"

# Finds one agent's memory file and builds the context the hook returns.
class AgentMemory
  PREFIX = "my-agents:"
  # A plain agent name: no slash, no dot, so it cannot leave context/agents.
  NAME = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/.freeze
  # Claude Code gives an agent at most 10,000 characters of one hook's
  # additional context. The whole context stays under this many bytes: a byte
  # count is never lower than a character count, and it leaves a margin.
  LIMIT = 9_000
  # An `@path` import, as Claude Code writes them: at a line start or after a space.
  IMPORT = %r{(?:^|\s)@\S*[/.]\S}.freeze
  IMPORTS = "A line with `@path` in it imports another file (a relative path starts at the memory file's " \
            "folder). Read each imported file fully with the Read tool before anything else."
  NONE = "You have no memory file in the notes folder. Do not look for one."

  def initialize(input, env)
    @input = input.is_a?(Hash) ? input : {}
    @notes = env["NOTES_FOLDER"].to_s
  end

  # The hook output, or nil when there is nothing to give.
  def output
    text = context
    return nil unless text

    { "hookSpecificOutput" => { "hookEventName" => "SubagentStart", "additionalContext" => text } }
  end

  # The text for a plugin agent: its memory, where to read it, or that it has
  # none. nil for any other agent.
  def context
    return nil unless name

    path = file
    return NONE unless path
    return pointer(path) if File.size(path) > LIMIT

    memory = File.read(path, mode: "rb").force_encoding(Encoding::UTF_8)
    return pointer(path) unless memory.valid_encoding?
    return NONE if memory.strip.empty?

    inline = inline(path, memory)
    inline.bytesize > LIMIT ? pointer(path) : inline
  end

  private

  # The agent's name without the plugin prefix, or nil for any other agent.
  def name
    return @name if defined?(@name)

    type = @input["agent_type"].to_s
    short = type.start_with?(PREFIX) ? type[PREFIX.length..] : ""
    @name = NAME.match?(short) ? short : nil
  end

  # The memory file's absolute path, or nil when there is none to read.
  def file
    return nil if @notes.empty?

    path = File.join(File.expand_path(@notes), "context", "agents", "#{name}.md")
    File.file?(path) && File.readable?(path) ? path : nil
  end

  def inline(path, memory)
    lines = ["Your memory, from #{path}. It extends your instructions; follow it.",
             (IMPORTS if memory.match?(IMPORT)), "", memory.strip]
    lines.compact.join("\n")
  end

  def pointer(path)
    "Your memory is in #{path}. It is too long to include here. Read this file first, fully, with the Read " \
      "tool, before anything else. #{IMPORTS}"
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    raw = $stdin.read.to_s
    result = AgentMemory.new(JSON.parse(raw), ENV).output
    puts JSON.generate(result) if result
  rescue StandardError
    # Stay quiet: the agent starts anyway, and its own instructions name the memory file.
  end
  exit 0
end
