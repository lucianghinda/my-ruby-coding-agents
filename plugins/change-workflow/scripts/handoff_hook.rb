#!/usr/bin/env ruby
# frozen_string_literal: true

# Hook script for the handoff skills. Claude Code runs it around compaction:
#
#   handoff_hook.rb pre_compact     (PreCompact)  save what git knows to a handoff
#   handoff_hook.rb session_start   (SessionStart, matcher "compact")  load it back
#
# Hook JSON comes on stdin (cwd, session_id, trigger, source). Handoffs go to
# $NOTES_FOLDER/handoffs/, never into the repository; without NOTES_FOLDER
# nothing is written. A hook must never block compaction, so every error ends
# with exit 0 and a line on stderr.
#
# Standard library only; runs on Ruby 2.6 and later, since it runs with
# whatever `ruby` is on PATH.

require "json"
require "fileutils"
require "open3"
require "time"

# Writes and finds the handoff file a compaction leaves behind.
class HandoffHook
  TO_FILL = "<!-- to fill from the conversation -->"
  SECTIONS = ["Goal", "Current State", "Key Decisions", "Failed Approaches", "Files to Read", "Next Steps",
              "Open Questions"].freeze

  def initialize(input, env: ENV, now: Time.now.utc)
    @input = input
    @notes = env["NOTES_FOLDER"].to_s
    @now = now
    @cwd = input["cwd"].to_s.empty? ? Dir.pwd : input["cwd"]
  end

  def dir
    File.join(@notes, "handoffs")
  end

  # Returns the path written, or nil when NOTES_FOLDER is not set. One file per
  # session: a later compaction of the same session refreshes what git knows
  # and keeps every section the model already filled in.
  def pre_compact
    return nil if @notes.empty?

    FileUtils.mkdir_p(File.join(dir, "_archive"))
    path = File.join(dir, "#{@now.strftime("%Y-%m-%d")}-#{topic}-compact-#{session_tag}.md")
    File.write(path, File.exist?(path) ? refreshed(File.read(path)) : document)
    path
  end

  # The start of the session id, so two sessions never share a file.
  def session_tag
    tag = session_id.gsub(/[^A-Za-z0-9]/, "")[0, 8]
    tag.empty? ? @now.strftime("%H%M%S") : tag
  end

  def session_id
    (@input["session_id"] || @input["conversationId"]).to_s
  end

  def refreshed(text)
    text.sub(/^head: .*$/) { "head: #{git("rev-parse", "--short", "HEAD") || "unknown"}" }
        .sub(/^## Modified Files\n.*?(?=^## |\z)/m) { "## Modified Files\n#{modified_files}\n\n" }
  end

  # Returns the context text for the model after compaction.
  def session_start
    if @notes.empty?
      return "[handoff] NOTES_FOLDER is not set, so no handoff was saved before compaction. " \
             "Run the `handoff` skill if this work is unfinished."
    end

    path = latest
    return "" unless path

    "[handoff] Before compaction the hook saved #{path}. Fill every section marked " \
      "`#{TO_FILL}` in that file now, from what you still know of this session, and keep " \
      "`restored: false` so a later session can resume it with `handoff-resume`.\n\n#{File.read(path)}"
  end

  def git(*args)
    out, status = Open3.capture2e("git", "-C", @cwd, *args)
    status.success? ? out.strip : nil
  rescue SystemCallError
    nil
  end

  def repo
    top = git("rev-parse", "--show-toplevel")
    File.basename(top || @cwd)
  end

  def branch
    name = git("branch", "--show-current")
    name.nil? || name.empty? ? "none" : name
  end

  # The branch without prefixes such as feature/ or lg/, else the repository name.
  def topic
    base = branch == "none" ? repo : branch.split("/").last
    slug = base.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-+|-+\z/, "")[0, 40]
    slug.empty? ? "session" : slug
  end

  def modified_files
    lines = (git("status", "--porcelain") || "").lines.map { |line| "- #{line[3..].strip}" }
    lines.empty? ? "- none" : lines.join("\n")
  end

  def frontmatter
    { "created" => @now.iso8601, "repo" => repo, "branch" => branch, "head" => git("rev-parse", "--short", "HEAD"),
      "trigger" => "compact", "restored" => false, "topic" => topic,
      "session_id" => @input["session_id"] || @input["conversationId"] }
  end

  def document
    meta = frontmatter.map { |key, value| "#{key}: #{value.nil? ? "unknown" : value}" }.join("\n")
    body = SECTIONS.map { |name| "## #{name}\n#{TO_FILL}\n" }
    body.insert(3, "## Modified Files\n#{modified_files}\n")
    "---\n#{meta}\n---\n\n# Handoff: #{topic} (saved before compaction)\n\n#{body.join("\n")}"
  end

  # The newest unrestored compaction handoff, preferring this session's.
  def latest
    files = Dir.glob(File.join(dir, "*-compact-*.md")).select { |file| field(file, "restored") == "false" }
    mine = files.select { |file| field(file, "session_id") == session_id }
    (mine.empty? ? files : mine).max_by { |file| File.mtime(file) }
  end

  def field(file, key)
    File.foreach(file).lazy.map { |line| line[/\A#{key}: (.*)$/, 1] }.find { |value| value }
  end

  # Formats session_start output for AGY (protojson) or Claude/Codex (plain text).
  def format_session_start
    text = session_start
    return text unless @input.key?("hookEventName") || @input.key?("conversationId")

    JSON.generate(text.empty? ? {} : { "injectSteps" => [{ "systemMessage" => { "systemMessage" => text } }] })
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    raw = $stdin.read.to_s
    hook = HandoffHook.new(raw.strip.empty? ? {} : JSON.parse(raw))
    case ARGV.first
    when "pre_compact" then hook.pre_compact
    when "session_start" then puts hook.format_session_start
    else warn "usage: handoff_hook.rb pre_compact|session_start"
    end
  rescue StandardError => e
    warn "handoff_hook: #{e.message}"
  end
  exit 0
end
