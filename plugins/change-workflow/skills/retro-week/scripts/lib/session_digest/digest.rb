# frozen_string_literal: true

require 'json'

module SessionDigest
  # A compact summary of one session, built from the messages an
  # Agent::Sessions reader yields. It holds only what a retro needs to decide
  # which transcripts to open: prompts, tool calls, failures, corrections,
  # skills and tokens.
  class Digest
    # Text a harness puts into a user message. It is not something the person typed.
    INJECTED = [
      '<system-reminder>', '<local-command-', '<command-message>', '<task-notification>', 'Caveat:',
      '<environment_context>', '<user_instructions>', '<permissions instructions>', '<codex_internal_context',
      '# AGENTS.md instructions', 'This session is being continued from a previous conversation'
    ].freeze
    INTERRUPT = /\A\s*(\[Request interrupted by user|<turn_aborted>)/
    SLASH_COMMAND = %r{<command-name>/?([^<\s]+)</command-name>}
    COMMAND_ARGS = %r{<command-args>(.*?)</command-args>}m
    SKILL_BLOCK = %r{\A\s*<skill>\s*<name>([^<]+)</name>}
    SKILL_FILE = %r{skills/([\w.-]+)/SKILL\.md}

    # A heuristic: a later prompt that opens by pushing back on what the agent did.
    CORRECTION = Regexp.new("\\A\\W*(no(?! (problem|worries))|nope|stop|wait|don'?t|do not|actually|instead|wrong|undo|revert|" \
                            "that'?s (not|wrong)|not (that|what|quite)|why did you|you (forgot|missed|didn'?t))\\b",
                            Regexp::IGNORECASE)
    REPEAT = /\b(I (said|told you|asked)|as I said|again,? you)\b/i

    DENIED = Regexp.new("\\A\\s*(Permission (to use|for this action)|The user doesn'?t want to|" \
                        "(The )?user (rejected|denied|declined)|.{0,40}auto mode classifier)", Regexp::IGNORECASE)
    HOOK_BLOCK = /\A\s*(\S+ hook (error|blocked|denied)|.{0,80}blocked by (a |the )?\S*\s?hook)/i
    FAILED_EXIT = /\A\s*(Exit code:? [1-9]|Process exited with code [1-9])|"exit_code":\s*[1-9]/

    Failure = Struct.new(:kind, :tool, :text)

    attr_reader :agent, :id, :path, :project, :started_at, :ended_at, :prompts, :corrections, :tools,
                :failures, :interrupts, :skills, :messages, :round_trips
    attr_accessor :usage

    def self.from_reader(session, reader, usage: true)
      digest = new(session)
      reader.each_round_trip { |trip| digest.add_round_trip(trip) }
      digest.usage = reader.usage if usage
      digest
    end

    def initialize(session)
      @agent = session.agent
      @id = session.id
      @path = session.path
      @project = session.project_path
      @started_at = session.started_at
      @ended_at = session.updated_at
      @first_at = @last_at = nil
      @prompts = []
      @corrections = []
      @tools = Hash.new(0)
      @calls = {}
      @failures = []
      @interrupts = 0
      @skills = []
      @messages = 0
      @round_trips = 0
      @usage = nil
    end

    def add_round_trip(trip)
      @round_trips += 1
      trip.messages.each { |message| add_message(message) }
    end

    def add_message(message)
      @messages += 1
      track_time(message.at)
      message.parts.each { |part| add_part(message, part) }
      add_user_text(message) if message.role == :user
    end

    def start_time = @first_at || started_at
    def end_time = @last_at || ended_at
    def tool_calls = tools.values.sum
    def errors = failures.select { |failure| failure.kind == :error }
    def denied = failures.select { |failure| failure.kind == :denied }
    def hook_blocks = failures.select { |failure| failure.kind == :hook }

    def to_h
      {
        agent: agent, id: id, path: path, project: project,
        started_at: start_time&.iso8601, ended_at: end_time&.iso8601,
        messages: messages, round_trips: round_trips, prompts: prompts, corrections: corrections,
        interrupts: interrupts, tools: tools, failures: failures.map(&:to_h), skills: skills,
        usage: usage&.to_h
      }
    end

    private

    def track_time(at)
      return unless at

      @first_at = at if @first_at.nil? || at < @first_at
      @last_at = at if @last_at.nil? || at > @last_at
    end

    def add_part(message, part)
      case part.type
      when :tool_use then add_call(part)
      when :tool_result then add_result(message, part)
      end
    end

    def add_call(part)
      name = part.name || 'unknown'
      @tools[name] += 1
      @calls[part.call_id] = name if part.call_id
      skill = skill_from_call(name, part.text.to_s)
      note_skill(skill) if skill
    end

    def skill_from_call(name, input)
      return JSON.parse(input)['skill'] if name == 'Skill'

      input[SKILL_FILE, 1]
    rescue JSON::ParserError
      nil
    end

    def add_result(message, part)
      text = result_text(message, part)
      kind = failure_kind(error_flag(message.raw, part.call_id), text)
      return unless kind

      @failures << Failure.new(kind, @calls.fetch(part.call_id, 'unknown'), text)
    end

    # Claude Code flags a failed tool call with is_error, so an unflagged result
    # is never a failure, whatever its text says. Codex has no flag, so its
    # output text has to say it.
    def failure_kind(flag, text)
      return nil if flag == false
      return :denied if text.match?(DENIED)
      return :hook if text.match?(HOOK_BLOCK)

      :error if flag || text.match?(FAILED_EXIT)
    end

    # true or false where the record carries Claude's is_error, nil where the
    # format has no such flag.
    def error_flag(raw, call_id)
      content = raw.is_a?(Hash) ? raw.dig('message', 'content') : nil
      return nil unless content.is_a?(Array)

      content.any? { |item| item.is_a?(Hash) && item['tool_use_id'] == call_id && item['is_error'] == true }
    end

    # Codex stores some outputs as an array of text items; the reader hands
    # that array over as JSON, so it is flattened back to its text here.
    def result_text(message, part)
      output = message.raw.is_a?(Hash) ? message.raw.dig('payload', 'output') : nil
      return part.text.to_s unless output.is_a?(Array)

      output.filter_map { |item| item['text'] if item.is_a?(Hash) }.join("\n")
    end

    def add_user_text(message)
      text = message.text
      return if text.strip.empty? || meta?(message)
      return @interrupts += 1 if text.match?(INTERRUPT)

      prompt = prompt_from(text)
      return unless prompt

      @corrections << prompt if @prompts.any? && (prompt.match?(CORRECTION) || prompt.match?(REPEAT))
      @prompts << prompt
    end

    def meta?(message)
      message.raw.is_a?(Hash) && message.raw['isMeta'] == true
    end

    # The person's own words, or nil for harness text. A slash command counts
    # as a prompt ("/name args") and as a skill used.
    def prompt_from(text)
      if (command = text[SLASH_COMMAND, 1])
        note_skill(command)
        return "/#{command} #{text[COMMAND_ARGS, 1]}".strip
      end
      return note_skill(text[SKILL_BLOCK, 1].strip) && nil if text.match?(SKILL_BLOCK)
      return nil if INJECTED.any? { |marker| text.lstrip.start_with?(marker) }

      text.strip
    end

    def note_skill(name)
      @skills << name unless name.nil? || @skills.include?(name)
      true
    end
  end
end
