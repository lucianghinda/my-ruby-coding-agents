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
# file) gets one line that says so and names where the file would be, so the
# user can add it later. The agent's instructions tell it to look for the file
# when it was given nothing, and this line saves that lookup.
#
# When $NOTES_FOLDER/context/index.md exists, the agent also gets its path
# with "read this file", with or without a memory file of its own. The path
# costs a few bytes; the text of the file would use up the limit below.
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
  # none yet; then where the shared rules are. nil for any other agent.
  def context
    return nil unless name

    shared = shared_rules
    [memory(shared ? LIMIT - shared.bytesize - 2 : LIMIT), shared].compact.join("\n\n")
  end

  private

  # The agent's name without the plugin prefix, or nil for any other agent.
  def name
    return @name if defined?(@name)

    type = @input["agent_type"].to_s
    short = type.start_with?(PREFIX) ? type[PREFIX.length..] : ""
    @name = NAME.match?(short) ? short : nil
  end

  # The memory part: the text when it takes at most limit bytes with its
  # first line, else the path to read.
  def memory(limit)
    return none unless File.file?(file)
    return unused("cannot be read") unless File.readable?(file)
    return pointer if File.size(file) > limit

    text = File.read(file, mode: "rb").force_encoding(Encoding::UTF_8)
    text.valid_encoding? ? fitting(text, limit) : pointer
  end

  # text with its first line when both fit in limit bytes, else the path.
  def fitting(text, limit)
    return unused("is empty") if text.strip.empty?

    inline = inline(text)
    inline.bytesize > limit ? pointer : inline
  end

  # The file is there and gives the agent nothing.
  def unused(why)
    "Your memory file `#{file}` #{why}. Continue without it."
  end

  # The notes folder's context folder as an absolute path, or nil without NOTES_FOLDER.
  def context_folder
    @notes.empty? ? nil : File.join(File.expand_path(@notes), "context")
  end

  # Where the agent's memory file is, or would be.
  def file
    @file ||= File.join(context_folder || "$NOTES_FOLDER/context", "agents", "#{name}.md")
  end

  # There is no memory file yet. The line names its place, so the user can add it later.
  def none
    return "You have no memory file yet (it would be `#{file}`). Do not look for one now." if context_folder

    "You have no memory file yet (it would be `#{file}`, and `NOTES_FOLDER` is not set). Do not look for one now."
  end

  def inline(text)
    lines = ["Your memory, from #{file}. It extends your instructions; follow it.",
             (IMPORTS if text.match?(IMPORT)), "", text.strip]
    lines.compact.join("\n")
  end

  def pointer
    "Your memory is in #{file}. It is too long to include here. Read this file first, fully, with the Read " \
      "tool, before anything else. #{IMPORTS}"
  end

  # Where the rules shared by all agents are, or nil when the notes folder has no such file.
  def shared_rules
    return nil unless context_folder

    index = File.join(context_folder, "index.md")
    return nil unless File.file?(index) && File.readable?(index) && !File.zero?(index)

    "The rules shared by all agents are in `#{index}`. Read this file fully with the Read tool, and each file " \
      "it imports with an `@path` line, before anything else."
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
