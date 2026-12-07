# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../scripts/lib', __dir__)

require 'minitest/autorun'
require 'agent_sessions'
require 'fileutils'
require 'json'
require 'stringio'
require 'tmpdir'
require 'session_digest/requirements'
require 'session_digest/cli'

# Builds small synthetic stores and messages. Nothing here reads a real
# transcript: every store lives in a temporary HOME passed to the gem as env.
module DigestTestHelpers
  Sessions = Agent::Sessions
  FakeSession = Struct.new(:agent, :id, :path, :project_path, :started_at, :updated_at, keyword_init: true)

  def fake_session(agent: :claude)
    FakeSession.new(agent: agent, id: 'abc12345-session', path: '/store/abc.jsonl', project_path: '/work/app',
                    started_at: nil, updated_at: Time.utc(2026, 12, 2, 12))
  end

  def turn(role, *parts, at: nil, raw: {})
    Sessions::Message.new(role: role, at: at, parts: parts, raw: raw)
  end

  def text(value) = Sessions::Part.new(type: :text, text: value)
  def call(name, input, id) = Sessions::Part.new(type: :tool_use, name: name, text: input, call_id: id)
  def result(value, id, error: nil) = Sessions::Part.new(type: :tool_result, text: value, call_id: id, error: error)

  def trip(*messages) = Sessions::RoundTrip.new(index: 0, messages: messages, usage: nil, recorded: false)

  def digest_of(*messages, agent: :claude)
    digest = SessionDigest::Digest.new(fake_session(agent: agent))
    messages.each { |each| digest.add_round_trip(trip(each)) }
    digest
  end

  def claude_record(type, content, at:, cwd: '/work/app', id: nil, usage: nil, **extra)
    message = { role: type, content: content }
    message[:id] = id if id
    message[:usage] = usage if usage
    { type: type, uuid: "u-#{rand(1 << 30)}", cwd: cwd, timestamp: at, message: message, **extra }
  end

  def write_claude(home, name, records, mtime:, project: '-work-app')
    dir = File.join(home, '.claude', 'projects', project)
    FileUtils.mkdir_p(dir)
    path = File.join(dir, "#{name}.jsonl")
    File.write(path, records.map { |record| JSON.generate(record) }.join("\n") << "\n")
    File.utime(mtime, mtime, path)
    path
  end

  def write_codex(home, uuid, records, mtime:)
    dir = File.join(home, '.codex', 'sessions', '2026', '12', '01')
    FileUtils.mkdir_p(dir)
    path = File.join(dir, "rollout-2026-12-01T10-00-00-#{uuid}.jsonl")
    File.write(path, records.map { |record| JSON.generate(record) }.join("\n") << "\n")
    File.utime(mtime, mtime, path)
    path
  end

  def run_digest(home, *argv, now: Time.local(2026, 12, 4, 12))
    out = StringIO.new
    err = StringIO.new
    status = SessionDigest::CLI.new(argv, out: out, err: err, env: { 'HOME' => home }, now: now).run
    [status, out.string, err.string]
  end
end
