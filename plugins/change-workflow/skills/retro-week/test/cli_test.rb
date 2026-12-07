# frozen_string_literal: true

require_relative 'test_helper'
require 'minitest/mock'

# Drives session_digest end to end against synthetic Claude Code and Codex
# stores in a temporary HOME.
class CLITest < Minitest::Test
  include DigestTestHelpers

  CODEX_ID = '0199a213-81c0-7800-8aa1-bbab2a035a53'

  def setup
    @home = Dir.mktmpdir('retro-week-test')
    write_claude(@home, 'this-week', this_week_records, mtime: Time.local(2026, 12, 2, 18))
    write_claude(@home, 'last-week', [claude_record('user', 'Draft the release notes', at: '2026-11-25T12:00:00Z',
                                                        cwd: '/work/blog')],
                 mtime: Time.local(2026, 11, 25, 18), project: '-work-blog')
    write_codex(@home, CODEX_ID, codex_records, mtime: Time.local(2026, 12, 1, 18))
  end

  def teardown
    FileUtils.rm_rf(@home)
  end

  def test_the_default_window_is_the_current_iso_week
    status, out, = run_digest(@home)

    assert_equal 0, status
    assert_includes out, '# Session digest 2026-W49'
    assert_includes out, 'sessions: claude 1, codex 1; skipped: 0'
    refute_includes out, 'Draft the release notes'
  end

  def test_a_claude_session_digest
    _, out, = run_digest(@home, '--agents', 'claude')

    assert_includes out, '## claude this-week'
    assert_includes out, 'project: /work/app'
    assert_includes out, '  1. Fix the flaky webhook test'
    assert_includes out, "corrections (1):\n  1. No, run only that one test file"
    assert_includes out, 'tools (2 calls): Bash 1, Skill 1'
    assert_includes out, "errors (1):\n  - Bash: Exit code 1 1 failure"
    assert_includes out, 'skills: codebase-research'
    assert_includes out, 'tokens: input 10, output 20, cache read 300'
  end

  def test_a_codex_session_digest
    _, out, = run_digest(@home, '--agents', 'codex')

    assert_includes out, "## codex #{CODEX_ID}"
    assert_includes out, '  1. Add a CHANGELOG entry'
    refute_includes out, 'environment_context'
    assert_includes out, 'tools (1 calls): exec 1'
    assert_includes out, 'errors (1):'
    assert_includes out, 'tokens: input 60, output 15, cache read 40'
  end

  def test_last_week
    _, out, = run_digest(@home, '--last-week')

    assert_includes out, '# Session digest 2026-W48'
    assert_includes out, 'Draft the release notes'
    refute_includes out, 'Fix the flaky webhook test'
  end

  def test_a_session_still_changing_after_the_window_counts_when_it_began_inside
    _, inside, = run_digest(@home, '--from', '2026-12-02', '--to', '2026-12-02', '--agents', 'claude')
    _, before, = run_digest(@home, '--from', '2026-12-01', '--to', '2026-12-01', '--agents', 'claude')

    assert_includes inside, 'Fix the flaky webhook test'
    refute_includes before, 'Fix the flaky webhook test'
  end

  def test_a_project_filter_by_folder_name
    _, out, = run_digest(@home, '--week', '2026-W48', '--project', 'blog')

    assert_includes out, 'sessions: claude 1;'
    assert_includes out, 'Draft the release notes'
  end

  def test_a_project_filter_by_path_drops_other_projects
    _, out, = run_digest(@home, '--last-week', '--project', '/work/app')

    assert_includes out, 'sessions: none;'
  end

  def test_one_session_by_id_prefix_outside_any_window
    status, out, = run_digest(@home, '--session', CODEX_ID[0, 8])

    assert_equal 0, status
    assert_includes out, "# Session digest session #{CODEX_ID}"
  end

  def test_one_session_by_path
    path = Dir[File.join(@home, '.claude/projects/-work-blog/*.jsonl')].first
    _, out, = run_digest(@home, '--session', path)

    assert_includes out, 'Draft the release notes'
  end

  def test_an_unknown_session_fails
    status, _, err = run_digest(@home, '--session', 'nope')

    assert_equal 1, status
    assert_includes err, 'No session matches nope'
  end

  def test_a_prefix_shared_by_two_sessions_names_both
    twin = "#{CODEX_ID[0, 8]}-0000-7000-8000-000000000000"
    write_codex(@home, twin, [{ timestamp: '2026-12-01T12:00:00Z', type: 'session_meta', payload: { id: twin } }],
                mtime: Time.local(2026, 12, 1, 18))
    status, _, err = run_digest(@home, '--session', CODEX_ID[0, 8])

    assert_equal 1, status
    assert_includes err, 'matches more than one session; give more of the id:'
    assert_includes err, CODEX_ID
    assert_includes err, twin
  end

  def test_codex_text_items_flags_and_user_stops_reach_the_digest
    write_codex(@home, CODEX_ID, codex_records + codex_stops_and_text_items, mtime: Time.local(2026, 12, 1, 18))
    _, out, = run_digest(@home, '--agents', 'codex')

    assert_includes out, "errors (2):\n  - exec: {\"output\":\"1 failure\""
    assert_includes out, '  - exec: Process exited with code 2 Wall time: 1.2s'
    assert_includes out, 'interrupts: 1'
    refute_includes out, 'turn_aborted'
  end

  def test_the_listing_does_not_read_sessions
    _, out, = run_digest(@home, '--list')

    assert_equal 2, out.lines.count { |line| line.start_with?("claude\t", "codex\t") }
    refute_includes out, 'Fix the flaky webhook test'
  end

  def test_json_output
    _, out, = run_digest(@home, '--json', '--agents', 'claude')
    data = JSON.parse(out)

    assert_equal '2026-W49', data['window']
    assert_equal ['this-week'], data['sessions'].map { |session| session['id'] }
    assert_equal 1, data['sessions'].first['failures'].size
  end

  def test_all_agents_reads_every_installed_agent
    _, out, = run_digest(@home, '--all-agents')

    assert_includes out, 'sessions: claude 1, codex 1;'
  end

  def test_a_session_the_gem_cannot_read_is_skipped_with_one_line
    failing = ->(*) { raise Agent::Sessions::UnsupportedFormat, 'no reader for this format' }
    status, out, = Agent::Sessions.stub(:read, failing) { run_digest(@home, '--agents', 'claude') }

    assert_equal 0, status
    assert_includes out, 'skipped claude this-week: UnsupportedFormat: no reader for this format'
  end

  def test_an_agent_whose_store_fails_is_skipped_with_one_line
    failing = ->(*, **) { raise Agent::Sessions::MissingDependency, 'needs the sqlite3 gem' }
    _, out, = Agent::Sessions.stub(:sessions, failing) { run_digest(@home, '--agents', 'claude') }

    assert_includes out, 'skipped claude: MissingDependency: needs the sqlite3 gem'
  end

  def test_an_unknown_agent_is_refused
    status, _, err = run_digest(@home, '--agents', 'claude,nobody')

    assert_equal 1, status
    assert_includes err, 'unknown agent: nobody'
  end

  def test_bad_arguments_print_the_usage
    status, _, err = run_digest(@home, '--from', 'someday')

    assert_equal 1, status
    assert_includes err, 'Usage: session_digest.rb'
  end

  def test_help
    status, out, = run_digest(@home, '--help')

    assert_equal 0, status
    assert_includes out, '--last-week'
  end

  def test_an_old_ruby_is_refused
    assert_equal 'session_digest.rb needs Ruby 3.2 or newer; this is 3.1.4.',
                 SessionDigest::Requirements.ruby_problem('3.1.4')
    assert_nil SessionDigest::Requirements.ruby_problem('3.2.0')
  end

  def test_a_session_changed_after_the_window_counts_when_its_first_message_is_inside
    write_claude(@home, 'long-running', [claude_record('user', 'Start the long migration', at: '2026-12-02T12:00:00Z')],
                 mtime: Time.local(2026, 12, 3, 18))
    _, out, = run_digest(@home, '--from', '2026-12-02', '--to', '2026-12-02', '--agents', 'claude')

    assert_includes out, 'Start the long migration'
  end

  private

  def this_week_records
    usage = { input_tokens: 10, output_tokens: 20, cache_read_input_tokens: 300 }
    error = [{ type: 'tool_result', tool_use_id: 't2', content: 'Exit code 1 1 failure', is_error: true }]
    [
      claude_record('user', 'Fix the flaky webhook test', at: '2026-12-02T12:00:00Z'),
      claude_record('assistant', [{ type: 'tool_use', id: 't1', name: 'Skill', input: { skill: 'codebase-research' } }],
                    at: '2026-12-02T12:00:05Z', id: 'm1', usage: usage),
      claude_record('assistant', [{ type: 'tool_use', id: 't2', name: 'Bash', input: { command: 'bin/rails test' } }],
                    at: '2026-12-02T12:00:09Z', id: 'm2'),
      claude_record('user', error, at: '2026-12-02T12:00:30Z'),
      claude_record('user', 'No, run only that one test file', at: '2026-12-02T12:01:00Z')
    ]
  end

  def codex_records
    [
      { timestamp: '2026-12-01T12:00:00Z', type: 'session_meta', payload: { id: CODEX_ID, cwd: '/work/app' } },
      codex_item(codex_text('user', '<environment_context><cwd>/work/app</cwd></environment_context>')),
      codex_item(codex_text('user', 'Add a CHANGELOG entry')),
      codex_item(type: 'function_call', name: 'exec', call_id: 'c1', arguments: '{"cmd":"bundle exec rake"}'),
      codex_item(type: 'function_call_output', call_id: 'c1', output: '{"output":"1 failure","metadata":{"exit_code":1}}'),
      { timestamp: '2026-12-01T12:02:00Z', type: 'event_msg',
        payload: { type: 'token_count', info: { total_token_usage: { input_tokens: 100, cached_input_tokens: 40,
                                                                     output_tokens: 15 } } } }
    ]
  end

  def codex_stops_and_text_items
    output = [{ type: 'input_text', text: "Process exited with code 2\n" }, { type: 'input_text', text: 'Wall time: 1.2s' }]
    [
      codex_item(type: 'function_call', name: 'exec', call_id: 'c2', arguments: '{"cmd":"bin/rails test"}'),
      codex_item(type: 'function_call_output', call_id: 'c2', output: output),
      { timestamp: '2026-12-01T12:03:00Z', type: 'event_msg', payload: { type: 'turn_aborted', reason: 'interrupted' } },
      codex_item(codex_text('user', '<turn_aborted>The user interrupted the turn.</turn_aborted>')),
      { timestamp: '2026-12-01T12:04:00Z', type: 'event_msg', payload: { type: 'turn_aborted', reason: 'replaced' } }
    ]
  end

  def codex_text(role, text)
    { type: 'message', role: role, content: [{ type: 'input_text', text: text }] }
  end

  def codex_item(payload)
    { timestamp: '2026-12-01T12:01:00Z', type: 'response_item', payload: payload }
  end
end
