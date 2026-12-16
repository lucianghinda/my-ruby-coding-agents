# frozen_string_literal: true

# The memory of one my-agents plugin agent, read from the notes folder. Both
# scripts next to this file require it: memory.rb (the SubagentStart hook)
# and agent_body.rb (for a launcher script), so they follow the same rules
# for the name, the files and the imports.
#
# The memory file is $NOTES_FOLDER/context/agents/<name>.md, the same file
# the gem's memory line names.
#
# AgentMemory builds the text the hook gives a sub-agent. It has two parts.
#
# First, when there is any, the list of files the agent must read before its
# task, each as an absolute path:
#
# - the memory file itself, when its text is over the limit or is not UTF-8;
# - each file the memory imports with an `@path` line;
# - $NOTES_FOLDER/context/index.md, the rules shared by all agents, when it
#   exists, with or without a memory file, and each file it imports.
#
# These are paths and never text, so they do not use up the limit. The list
# comes first because in live runs an agent read the files more often with
# the list before the memory text than after it.
#
# Then one of:
#
# - the memory text, after one line that names the file;
# - one line that says there is no memory file yet and names where it would
#   be, so the user can add it later (no NOTES_FOLDER, no file), or that the
#   file is empty or cannot be read.
#
# AgentMemoryText builds the text for a launcher session. It has the same
# files, but each one as text under its absolute path and never as a path to
# read: a system prompt has no size limit, and in live runs a main session
# often skipped the read.
#
# Standard library only; runs on Ruby 2.6 and later, since the scripts run
# with whatever `ruby` is on PATH.

# Finds the files an `@path` import pulls in, the way Claude Code reads them:
# `@path` at the start of a line or after a space, outside code spans and
# fenced code blocks, relative to the importing file, absolute or with `~`,
# at most four imports deep.
class AgentMemoryImports
  FENCE = /\A\s*(```|~~~)/.freeze
  TOKEN = /(?:\A|(?<=\s))@(\S+)/.freeze
  CODE_SPAN = /`[^`]*`/.freeze
  TRAILING = /[.,;:!?)\]]+\z/.freeze
  MAX_DEPTH = 4

  # The absolute paths of the files root imports, and the files those import.
  # An import that is not a readable file is left out.
  def self.of(root)
    walk(root).first
  end

  # Two lists: the files root imports, and the files those import; then the
  # imports that are not a readable file, each as an absolute path (or as
  # written, when the path cannot be expanded).
  def self.walk(root)
    all = []
    queue = [[root, 0]]
    until queue.empty?
      path, depth = queue.shift
      new = depth < MAX_DEPTH ? references(path) - all - [root] : []
      all.concat(new)
      queue.concat(new.map { |file| [file, depth + 1] })
    end
    all.partition { |file| readable?(file) }
  end

  # The paths the lines of path outside fenced code blocks import.
  def self.references(path)
    text = File.read(path, mode: "rb").force_encoding(Encoding::UTF_8)
    return [] unless text.valid_encoding?

    prose(text).flat_map { |line| line.gsub(CODE_SPAN, "").scan(TOKEN) }.map { |ref,| resolve(ref, path) }.compact.uniq
  rescue SystemCallError
    []
  end

  def self.readable?(file)
    File.file?(file) && File.readable?(file)
  end

  # The lines outside fenced code blocks.
  def self.prose(text)
    fenced = false
    text.each_line.reject do |line|
      fence = line.match?(FENCE)
      fenced = !fenced if fence
      fence || fenced
    end
  end

  def self.resolve(ref, from)
    ref = ref.sub(TRAILING, "")
    return nil unless ref.include?("/") || ref.include?(".")
    # No file name has a NUL byte, and File methods raise on one.
    return nil if ref.include?("\0")

    ref.start_with?("~") ? File.expand_path(ref) : File.expand_path(ref, File.dirname(from))
  rescue ArgumentError
    # `~name` for a user that does not exist: no path to give, so the import as written.
    ref
  end
end

# Builds the text the hook gives one agent about its memory and the shared rules.
class AgentMemory
  PREFIX = "my-agents:"
  # A plain agent name: no slash, no dot, so it cannot leave context/agents.
  NAME = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/.freeze
  # Claude Code gives an agent at most 10,000 characters of one hook's
  # additional context. The whole context stays under this many bytes: a byte
  # count is never lower than a character count, and it leaves a margin.
  LIMIT = 9_000
  READ = "Before you start the task, read each of these files fully with the Read tool, even when the task is " \
         "small or says to do nothing else. They are part of your instructions; reading them is part of starting " \
         "up, not part of the task."

  # The agent's name without the plugin prefix (`my-agents:debugger` gives
  # `debugger`), or nil when type is not an agent of this plugin.
  def self.short_name(type)
    type = type.to_s
    short = type.start_with?(PREFIX) ? type[PREFIX.length..] : ""
    NAME.match?(short) ? short : nil
  end

  # name is the short agent name.
  def initialize(name, env)
    @name = name.to_s
    # A path is bytes. In a plain C locale Ruby tags it as ASCII, and joining
    # it with UTF-8 memory text would raise for a folder with a non-ASCII name.
    @notes = env["NOTES_FOLDER"].to_s.dup.force_encoding(Encoding::UTF_8)
  end

  # The text for the agent: the files to read first, then its memory or the
  # line that says why it has none. nil when the name is not a plain agent name.
  def context
    return nil unless NAME.match?(@name)

    first, reads = parts(load, imported + shared)
    [(["#{READ}\n", *reads].join("\n") unless reads.empty?), first].compact.join("\n\n")
  end

  private

  # The notes folder's context folder as an absolute path, or nil without NOTES_FOLDER.
  def context_folder
    @notes.empty? ? nil : File.join(File.expand_path(@notes), "context")
  end

  # Where the agent's memory file is, or would be.
  def file
    @file ||= File.join(context_folder || "$NOTES_FOLDER/context", "agents", "#{@name}.md")
  end

  # What the memory file holds: its text, or the reason there is no text to give.
  def load
    return :none unless File.file?(file)
    return :unreadable unless File.readable?(file)

    text = File.read(file, mode: "rb").force_encoding(Encoding::UTF_8)
    return :not_utf8 unless text.valid_encoding?

    text.strip.empty? ? :empty : text.strip
  end

  # The first lines and the list of files to read, for what load returned.
  # later is the list without the memory file.
  def parts(memory, later)
    case memory
    when :none then [none, later]
    when :unreadable then ["Your memory file `#{file}` cannot be read. Continue without it.", later]
    when :empty then ["Your memory file `#{file}` is empty. Continue without it.", later]
    when :not_utf8 then [nil, ["- `#{file}`: your memory, not included here because it is not UTF-8 text", *later]]
    else
      inline = inline(memory)
      return [inline, later] if fits?(inline, later)

      [nil, ["- `#{file}`: your memory, too long to include here", *later]]
    end
  end

  # There is no memory file yet. The line names its place, so the user can add it later.
  def none
    return "You have no memory file yet (it would be `#{file}`). Do not look for one now." if context_folder

    "You have no memory file yet (it would be `#{file}`, and `NOTES_FOLDER` is not set). Do not look for one now."
  end

  def inline(text)
    "Your memory is below: the full text of `#{file}`. It extends your instructions; follow it. Do not read " \
      "that file again.\n\n#{text}"
  end

  # Whether the memory text and the list after it stay within the limit.
  def fits?(inline, later)
    list = later.empty? ? 0 : READ.bytesize + later.sum { |line| line.bytesize + 1 } + 3
    inline.bytesize + list <= LIMIT
  end

  def imported
    return [] unless context_folder

    (AgentMemoryImports.of(file) - [index]).map { |path| "- `#{path}`: imported by your memory" }
  end

  # The file with the rules shared by all agents, or nil when the notes folder has none.
  def index
    path = File.join(context_folder.to_s, "index.md")
    context_folder && File.file?(path) && !File.zero?(path) && File.readable?(path) ? path : nil
  end

  # The rules shared by all agents and the files they import. A file the
  # memory imports too is listed once, above.
  def shared
    return [] unless index

    more = AgentMemoryImports.of(index) - AgentMemoryImports.of(file) - [file]
    ["- `#{index}`: the rules shared by all agents", *more.map { |path| "- `#{path}`: imported by the shared rules" }]
  end
end

# Builds the text a launcher session gets about its memory and the shared
# rules: the same files as AgentMemory, each as text, since nothing makes a
# main session read a file before its first task. Each file is in the text
# once, under its absolute path. A file that is missing, cannot be read, is
# empty or is not UTF-8 gets one line that names it.
class AgentMemoryText < AgentMemory
  INCLUDED = "The files that `@path` lines below name are in this text under their absolute paths, or are named " \
             "as left out, down to four imports deep. Do not read any of them."

  # The memory or the line that says why there is none, then the files the
  # memory imports, the shared rules and the files they import. nil when the
  # name is not a plain agent name.
  def context
    return nil unless NAME.match?(@name)
    return none unless context_folder

    @seen = []
    new?(file)
    more = blocks(file, "imported by your memory") + shared_rules
    [(INCLUDED unless more.empty?), memory, *more].compact.join("\n\n")
  end

  private

  def memory
    case (text = load)
    when :none then none
    when :unreadable then "Your memory file `#{file}` cannot be read. Continue without it."
    when :empty then "Your memory file `#{file}` is empty. Continue without it."
    when :not_utf8 then "Your memory file `#{file}` is not UTF-8 text, so it is not included here. Continue without it."
    else inline(text)
    end
  end

  # One block for each file root imports that is not in the text yet.
  def blocks(root, what)
    found, missing = AgentMemoryImports.walk(root)
    (found + missing).select { |path| new?(path) }.map { |path| block(path, what) }
  end

  # Whether path is not in the text yet; it counts as in the text from now on.
  # Two paths to one file (a symlink) are one file.
  def new?(path)
    real = File.exist?(path) ? File.realpath(path) : path
    return false if @seen.include?(real)

    @seen << real
    true
  rescue SystemCallError
    true
  end

  # The shared rules, when the notes folder has the file, and the files they import.
  def shared_rules
    path = File.join(context_folder, "index.md")
    return [] unless File.file?(path)

    rules = new?(path) ? [block(path, "the rules shared by all agents")] : []
    rules + blocks(path, "imported by the shared rules")
  end

  # The text of one file under a line that names it, or one line that says why it is left out.
  def block(path, what)
    text = AgentMemoryImports.readable?(path) ? File.read(path, mode: "rb").force_encoding(Encoding::UTF_8) : nil
    return left_out(path, what, "it is missing or cannot be read") unless text
    return left_out(path, what, "it is not UTF-8 text") unless text.valid_encoding?
    return left_out(path, what, "it is empty") if text.strip.empty?

    "The full text of `#{path}` (#{what}) is below. It is part of your instructions; follow it. Do not read " \
      "that file again.\n\n#{text.strip}"
  rescue SystemCallError
    left_out(path, what, "it is missing or cannot be read")
  end

  def left_out(path, what, why)
    "`#{path}` (#{what}) is not included here: #{why}. Continue without it."
  end
end
