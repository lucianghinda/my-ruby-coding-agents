# frozen_string_literal: true

module SessionDigest
  # Prints digests as short plain text: one block per session, each line
  # truncated, so a model can read a week of sessions and pick which full
  # transcripts to open.
  class Report
    def initialize(out, home:, prompt_chars: 160, max_prompts: 12, max_failures: 6)
      @out = out
      @home = home
      @prompt_chars = prompt_chars
      @max_prompts = max_prompts
      @max_failures = max_failures
    end

    def header(label, digests, skipped)
      counts = digests.group_by(&:agent).sort.map { |agent, list| "#{agent} #{list.size}" }
      @out.puts "# Session digest #{label}"
      @out.puts "sessions: #{counts.empty? ? 'none' : counts.join(', ')}; skipped: #{skipped.size}"
      skipped.each { |line| @out.puts "skipped #{line}" }
    end

    def session(digest)
      @out.puts
      @out.puts "## #{digest.agent} #{digest.id}"
      @out.puts "project: #{short(digest.project || 'unknown')}"
      @out.puts "when: #{stamp(digest.start_time)} -> #{stamp(digest.end_time)}; " \
                "messages: #{digest.messages}; round trips: #{digest.round_trips}"
      @out.puts "path: #{short(digest.path)}"
      list("prompts (#{digest.prompts.size})", digest.prompts, @max_prompts)
      list("corrections (#{digest.corrections.size})", digest.corrections, @max_prompts) if digest.corrections.any?
      @out.puts "interrupts: #{digest.interrupts}" if digest.interrupts.positive?
      @out.puts "tools (#{digest.tool_calls} calls): #{tool_counts(digest)}"
      failures('errors', digest.errors)
      failures('denied', digest.denied)
      failures('hook blocks', digest.hook_blocks)
      @out.puts "skills: #{digest.skills.empty? ? 'none' : digest.skills.join(', ')}"
      @out.puts "tokens: #{tokens(digest.usage)}"
    end

    # One line per session, without reading it.
    def listing(session)
      @out.puts [session.agent, session.id, stamp(session.started_at), stamp(session.updated_at),
                 short(session.project_path || 'unknown'), short(session.path)].join("\t")
    end

    private

    def list(title, items, limit)
      @out.puts "#{title}:"
      items.first(limit).each_with_index { |item, index| @out.puts "  #{index + 1}. #{clip(item)}" }
      @out.puts "  ... #{items.size - limit} more" if items.size > limit
    end

    def failures(title, items)
      return if items.empty?

      @out.puts "#{title} (#{items.size}):"
      items.first(@max_failures).each { |failure| @out.puts "  - #{failure.tool}: #{clip(failure.text)}" }
      @out.puts "  ... #{items.size - @max_failures} more" if items.size > @max_failures
    end

    def tool_counts(digest)
      return 'none' if digest.tools.empty?

      digest.tools.sort_by { |name, count| [-count, name] }.map { |name, count| "#{name} #{count}" }.join(', ')
    end

    def tokens(usage)
      return 'not recorded' unless usage

      parts = usage.to_h.reject { |_, value| value.nil? }.map { |name, value| "#{name.to_s.tr('_', ' ')} #{value}" }
      parts.empty? ? 'not recorded' : parts.join(', ')
    end

    def clip(text)
      flat = text.to_s.gsub(/\s+/, ' ').strip
      flat.length > @prompt_chars ? "#{flat[0, @prompt_chars - 3]}..." : flat
    end

    def stamp(time)
      time ? time.getlocal.strftime('%Y-%m-%d %H:%M') : 'unknown'
    end

    def short(path)
      path.to_s.start_with?("#{@home}/") ? "~#{path.to_s.delete_prefix(@home)}" : path.to_s
    end
  end
end
