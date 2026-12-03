#!/usr/bin/env ruby
# frozen_string_literal: true

# Hook script for agent memory. An agent file's frontmatter runs it while that
# agent is active:
#
#   memory_check.rb pre_tool_use MEMORY   (PreToolUse, matcher ".*")  deny tools until memory is read
#   memory_check.rb post_tool_use MEMORY  (PostToolUse, matcher "Read")  record what Read returned
#   memory_check.rb stop MEMORY           (Stop, run as SubagentStop)  block one answer given unread
#
# MEMORY is the agent's memory file. The files it must read are MEMORY plus
# every file it @-imports, at most four imports deep, as Claude Code resolves
# them. Hook JSON comes on stdin. Reads are recorded per agent_id in a state
# file in the temp folder, never in the notes folder.
#
# A hook must never break the agent: a missing memory file, a missing
# agent_id, bad input or any error allows the call and exits 0.
#
# Standard library only; runs on Ruby 2.6 and later, since it runs with
# whatever `ruby` is on PATH. The gem loads it too, for the `notes` check.

require "json"
require "fileutils"
require "tmpdir"

module MyRubyCodingAgents
  # Finds the files an @-import pulls in, the way Claude Code reads them:
  # `@path` at the start of a line or after a space, outside code spans and
  # fenced code blocks, relative to the importing file, absolute or with ~.
  class MemoryImports
    FENCE = /\A\s*(```|~~~)/.freeze
    TOKEN = /(?:\A|(?<=\s))@(\S+)/.freeze
    CODE_SPAN = /`[^`]*`/.freeze
    TRAILING = /[.,;:!?)\]]+\z/.freeze

    MAX_DEPTH = 4

    attr_reader :files, :problems

    # files: real paths of the root and each import found, root first.
    # problems: imports that do not resolve or sit too deep. depth is how
    # deep the root itself sits: 1 for a file CLAUDE.md imports.
    def initialize(root, depth: 0)
      @files = []
      @problems = []
      walk(root, depth) if File.file?(root)
    end

    # The paths named by @-imports in text, as written.
    def self.references(text)
      refs = prose(text).flat_map { |line| line.gsub(CODE_SPAN, "").scan(TOKEN).map(&:first) }
      refs.map { |ref| ref.sub(TRAILING, "") }.select { |ref| ref.include?("/") || ref.include?(".") }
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
      return File.expand_path(ref) if ref.start_with?("~")

      File.expand_path(ref, File.dirname(from))
    end

    private

    def walk(root, depth)
      queue = [[File.realpath(root), depth]]
      until queue.empty?
        path, depth = queue.shift
        next if @files.include?(path)

        @files << path
        queue.concat(children(path, depth))
      end
    end

    def children(path, depth)
      MemoryImports.references(File.read(path)).each_with_object([]) do |ref, found|
        target = MemoryImports.resolve(ref, path)
        problem = problem(path, ref, target, depth)
        problem ? @problems << problem : found << [File.realpath(target), depth + 1]
      end
    end

    def problem(path, ref, target, depth)
      return "#{path} imports @#{ref}, which does not resolve. Fix the path or remove the line." \
        unless File.file?(target)
      return nil if depth < MAX_DEPTH

      "#{path} imports @#{ref}, more than #{MAX_DEPTH} imports deep, so it is never loaded. " \
        "Import it from a file nearer the top."
    end
  end

  # The Read calls in an agent's JSONL transcript that returned without error.
  class MemoryTranscript
    def initialize(path)
      @calls = {}
      @done = []
      File.foreach(path) { |line| entries(line).each { |item| note(item) } } if File.file?(path.to_s)
    end

    # The input of each successful Read call.
    def reads
      @calls.select { |id, _| @done.include?(id) }.values
    end

    private

    def entries(line)
      message = JSON.parse(line)
      content = message.is_a?(Hash) && message["message"].is_a?(Hash) ? message["message"]["content"] : nil
      content.is_a?(Array) ? content.select { |item| item.is_a?(Hash) } : []
    rescue JSON::ParserError
      []
    end

    def note(item)
      @calls[item["id"]] = item["input"] || {} if item["type"] == "tool_use" && item["name"] == "Read"
      @done << item["tool_use_id"] if item["type"] == "tool_result" && item["is_error"] != true
    end
  end

  # Checks that an agent read its memory, and every file it imports, in full.
  class MemoryCheck
    # Read returns at most this many lines when no limit is given.
    DEFAULT_LIMIT = 2000

    def initialize(input, memory:, state_dir: MemoryCheck.state_dir)
      @input = input.is_a?(Hash) ? input : {}
      @memory = memory.to_s
      @agent = @input["agent_id"].to_s.gsub(/[^A-Za-z0-9_-]/, "")
      @store = MemoryState.new(state_dir, @agent)
    end

    def self.state_dir
      File.join(Dir.tmpdir, "my-ruby-coding-agents-memory-#{Process.uid}")
    end

    # Returns the hook output, or nil to allow the call. A Read of a required
    # file is always allowed, so a long file can be read in parts.
    def pre_tool_use
      return nil if @agent.empty? || required.empty?
      return nil if read_tool? && required.include?(real(tool_input["file_path"]))

      missing = unread
      return nil if missing.empty?

      { "hookSpecificOutput" => { "hookEventName" => "PreToolUse", "permissionDecision" => "deny",
                                  "permissionDecisionReason" => "Read your memory first: #{missing.join(", ")}" } }
    end

    # Records the lines a Read of a required file returned. PostToolUse fires
    # only after a Read succeeded, so a failed or refused Read never counts.
    def post_tool_use
      return nil if @agent.empty? || !read_tool?

      path = real(tool_input["file_path"])
      return nil unless required.include?(path)

      range = response_range
      @store.update { |state| (state["ranges"][path] ||= []) << range }
      nil
    end

    # Returns a block once per agent when a required file was not read in full,
    # by the transcript or the recorded reads; nil lets the agent stop.
    def stop
      return nil if @agent.empty? || @input["stop_hook_active"] == true || required.empty?

      read = transcript_ranges
      missing = @store.update do |state|
        files = state["blocked"] ? [] : unread(state, read)
        state["blocked"] = true unless files.empty?
        files
      end
      return nil if missing.empty?

      { "decision" => "block",
        "reason" => "You answered without reading #{missing.join(", ")}; read them fully and check your answer" }
    end

    def required
      @required ||= MemoryImports.new(@memory).files
    end

    private

    def read_tool?
      @input["tool_name"] == "Read"
    end

    def tool_input
      @input["tool_input"].is_a?(Hash) ? @input["tool_input"] : {}
    end

    def unread(state = load_state, extra = {})
      required.reject do |path|
        full?(path, Array(state["ranges"][path]) + Array(extra[path]))
      end
    end

    # A file is read in full when the ranges read join up from line 1 to its
    # last line.
    def full?(path, ranges)
      last = File.read(path).lines.length
      reached = 0
      ranges.sort.each do |first, final|
        break if first > reached + 1

        reached = [reached, final].max
      end
      reached >= last && !ranges.empty?
    end

    # The lines Read returned: from its response when it reports them, else
    # from the offset and limit asked for.
    def response_range
      file = @input["tool_response"].is_a?(Hash) ? @input["tool_response"]["file"] : nil
      return input_range(tool_input) unless file.is_a?(Hash) && file["startLine"] && file["numLines"]

      first = file["startLine"].to_i
      [first, first + file["numLines"].to_i - 1]
    end

    def input_range(input)
      first = [input["offset"].to_i, 1].max
      limit = input["limit"].nil? ? DEFAULT_LIMIT : input["limit"].to_i
      [first, first + limit - 1]
    end

    # Ranges of successful Reads of required files in the agent's transcript.
    def transcript_ranges
      MemoryTranscript.new(@input["agent_transcript_path"]).reads.each_with_object({}) do |input, ranges|
        file = real(input["file_path"])
        (ranges[file] ||= []) << input_range(input) if required.include?(file)
      end
    end

    def real(path)
      return "" if path.to_s.empty?

      File.realpath(path)
    rescue SystemCallError
      File.expand_path(path)
    end

    def load_state
      @store.load
    end
  end

  # One agent's recorded reads and whether its answer was sent back, kept in
  # a JSON file in the temp folder: { "ranges" => { path => [[first, last]] },
  # "blocked" => true }. Claude Code can run two Reads at once, so every
  # access takes a file lock.
  class MemoryState
    TTL = 24 * 60 * 60

    def initialize(dir, agent)
      @dir = dir
      @path = File.join(dir, "#{agent}.json")
    end

    def load
      return parse("") unless File.file?(@path)

      File.open(@path, "r") do |file|
        file.flock(File::LOCK_SH)
        parse(file.read)
      end
    end

    # Yields the state under an exclusive lock, saves it, and returns what
    # the block returned.
    def update
      FileUtils.mkdir_p(@dir)
      prune
      File.open(@path, File::RDWR | File::CREAT) do |file|
        file.flock(File::LOCK_EX)
        state = parse(file.read)
        result = yield state
        overwrite(file, JSON.generate(state))
        result
      end
    end

    private

    def overwrite(file, text)
      file.rewind
      file.truncate(0)
      file.write(text)
    end

    def parse(text)
      state = text.strip.empty? ? {} : JSON.parse(text)
      state = {} unless state.is_a?(Hash)
      state["ranges"] = {} unless state["ranges"].is_a?(Hash)
      state
    rescue JSON::ParserError
      { "ranges" => {} }
    end

    # Drops the files of agents that finished a day ago or more.
    def prune
      Dir.glob(File.join(@dir, "*.json")).each do |file|
        File.delete(file) if Time.now - File.mtime(file) > TTL
      end
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    raw = $stdin.read.to_s
    event, memory = ARGV
    check = MyRubyCodingAgents::MemoryCheck.new(raw.strip.empty? ? {} : JSON.parse(raw), memory: memory)
    result = case event
             when "pre_tool_use" then check.pre_tool_use
             when "post_tool_use" then check.post_tool_use
             when "stop" then check.stop
             else warn "usage: memory_check.rb pre_tool_use|post_tool_use|stop MEMORY_FILE"
             end
    puts JSON.generate(result) if result
  rescue StandardError => e
    warn "memory_check: #{e.message}"
  end
  exit 0
end
