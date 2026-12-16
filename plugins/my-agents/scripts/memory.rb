#!/usr/bin/env ruby
# frozen_string_literal: true

# SubagentStart hook of the my-agents plugin: gives a plugin agent its memory
# from the notes folder when it starts.
#
#   memory.rb   (hook JSON on stdin; `agent_type` is `my-agents:<name>`)
#
# agent_memory.rb, next to this file, finds the memory and builds the text:
# the list of files to read first (a memory that is too long, its imports,
# the shared context/index.md), then the memory or a line that says there is
# none yet. This script passes that text to the agent as additional context.
#
# A plugin agent's instructions tell it to look for its memory file when it
# was given nothing, so the "none yet" line saves that lookup.
#
# A hook must never stop an agent: for another agent type, a name that is not
# a plain agent name, bad input or any error, the script prints nothing. It
# always exits 0.
#
# Standard library only; runs on Ruby 2.6 and later, since it runs with
# whatever `ruby` is on PATH when the hook fires.

begin
  require "json"
  require_relative "agent_memory"

  input = JSON.parse($stdin.read.to_s)
  name = AgentMemory.short_name(input["agent_type"]) if input.is_a?(Hash)
  text = AgentMemory.new(name, ENV).context if name
  if text
    puts JSON.generate("hookSpecificOutput" => { "hookEventName" => "SubagentStart", "additionalContext" => text })
  end
rescue StandardError, ScriptError
  # Stay quiet: the agent starts anyway, and its own instructions name the memory file.
end
exit 0
