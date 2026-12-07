# frozen_string_literal: true

require_relative 'test_helper'

class DigestTest < Minitest::Test
  include DigestTestHelpers

  def test_prompts_keep_what_the_person_typed_and_drop_harness_text
    digest = digest_of(
      turn(:user, text('Add a retry to the webhook job')),
      turn(:user, text('<system-reminder>be brief</system-reminder>')),
      turn(:user, text('<environment_context><cwd>/work/app</cwd></environment_context>')),
      turn(:user, text('# AGENTS.md instructions for /work/app')),
      turn(:user, text('skill body'), raw: { 'isMeta' => true }),
      turn(:user, result('ok', 't1'))
    )

    assert_equal ['Add a retry to the webhook job'], digest.prompts
  end

  def test_a_later_prompt_that_pushes_back_is_a_correction
    digest = digest_of(
      turn(:user, text('Rename the column')),
      turn(:user, text('No, keep the old name and add an alias')),
      turn(:user, text('As I said, the alias goes in the model')),
      turn(:user, text('Now run the tests'))
    )

    assert_equal ['No, keep the old name and add an alias', 'As I said, the alias goes in the model'],
                 digest.corrections
    assert_equal 4, digest.prompts.size
  end

  def test_agreement_is_not_a_correction
    digest = digest_of(turn(:user, text('Rename it')), turn(:user, text('No problem, carry on')))

    assert_empty digest.corrections
  end

  def test_the_first_prompt_is_never_a_correction
    assert_empty digest_of(turn(:user, text('Wait for CI, then merge'))).corrections
  end

  def test_claude_interrupts_are_counted_and_not_prompts
    digest = digest_of(
      turn(:user, text('Go')),
      turn(:user, text('[Request interrupted by user for tool use]'))
    )

    assert_equal 1, digest.interrupts
    assert_equal ['Go'], digest.prompts
  end

  def test_only_recorded_user_stops_count_as_interrupts
    stop = ->(reason) { Agent::Sessions::Interruption.new(at: nil, reason: reason, turn_id: 't', raw: {}) }
    digest = digest_of(turn(:user, text('Go')), turn(:user, text('<turn_aborted>')), agent: :codex)
    digest.add_interruptions([stop.call('interrupted'), stop.call('replaced'), stop.call('interrupted')])

    assert_equal 2, digest.interrupts
    assert_equal ['Go'], digest.prompts
  end

  def test_no_recorded_stops_leaves_the_count_alone
    digest = digest_of(turn(:user, text('[Request interrupted by user]')))
    digest.add_interruptions(nil)

    assert_equal 1, digest.interrupts
  end

  def test_tool_calls_are_counted_by_name
    digest = digest_of(
      turn(:assistant, call('Bash', '{"command":"ls"}', 't1'), call('Read', '{}', 't2')),
      turn(:assistant, call('Bash', '{"command":"pwd"}', 't3'))
    )

    assert_equal({ 'Bash' => 2, 'Read' => 1 }, digest.tools)
    assert_equal 3, digest.tool_calls
  end

  def test_a_flagged_tool_result_is_an_error_for_its_tool
    digest = digest_of(
      turn(:assistant, call('Edit', '{}', 't1')),
      turn(:user, result('String to replace not found', 't1', error: true))
    )

    assert_equal [%w[Edit String\ to\ replace\ not\ found]], digest.errors.map { |f| [f.tool, f.text] }
  end

  def test_an_exit_code_in_the_output_is_an_error_without_a_flag
    digest = digest_of(
      turn(:assistant, call('exec', 'bundle exec rake', 'c1'), call('exec', 'ls', 'c2'), call('exec', 'x', 'c3')),
      turn(:tool, result('{"output":"failed","metadata":{"exit_code": 1}}', 'c1')),
      turn(:tool, result('Process exited with code 2', 'c2')),
      turn(:tool, result('{"metadata":{"exit_code":0}}', 'c3')), agent: :codex
    )

    assert_equal 2, digest.errors.size
  end

  def test_denied_calls_and_hook_blocks_are_told_apart_from_errors
    digest = digest_of(
      turn(:assistant, call('Bash', '{}', 't1'), call('Bash', '{}', 't2'), call('Write', '{}', 't3')),
      turn(:user, result('Permission to use Bash with command rm -r tmp has been denied.', 't1', error: true)),
      turn(:user, result('PreToolUse:Bash hook error: blocked a wildcard delete', 't2', error: true)),
      turn(:user, result("The user doesn't want to proceed with this tool use.", 't3', error: true))
    )

    assert_equal %w[Bash Write], digest.denied.map(&:tool)
    assert_equal %w[Bash], digest.hook_blocks.map(&:tool)
    assert_empty digest.errors
  end

  def test_codex_denials_and_hook_blocks_come_from_the_text_alone
    digest = digest_of(
      turn(:assistant, call('exec', 'rm -r tmp', 'c1'), call('exec', 'git commit', 'c2')),
      turn(:tool, result('The user rejected this command', 'c1')),
      turn(:tool, result('blocked by the pre-commit hook', 'c2')), agent: :codex
    )

    assert_equal %w[denied hook], digest.failures.map { |failure| failure.kind.to_s }
  end

  def test_an_unflagged_claude_result_is_never_a_failure
    digest = digest_of(
      turn(:assistant, call('Bash', '{}', 't1'), call('Bash', '{}', 't2')),
      turn(:user, result('Exit code 1: grep found nothing, blocked by the pre-commit hook', 't1')),
      turn(:user, result('Exit code 1: grep found nothing', 't2', error: false))
    )

    assert_empty digest.failures
  end

  def test_a_codex_flag_wins_over_the_output_text
    digest = digest_of(
      turn(:assistant, call('mcp', '{}', 'c1'), call('mcp', '{}', 'c2')),
      turn(:tool, result('Exit code: 1 is part of the answer', 'c1', error: false)),
      turn(:tool, result('tool returned an error', 'c2', error: true)), agent: :codex
    )

    assert_equal ['tool returned an error'], digest.errors.map(&:text)
  end

  def test_a_result_for_an_unknown_call_names_an_unknown_tool
    digest = digest_of(turn(:user, result('Exit code 1', 'missing')), agent: :codex)

    assert_equal ['unknown'], digest.errors.map(&:tool)
  end

  def test_skills_come_from_the_skill_tool_slash_commands_skill_blocks_and_skill_files
    digest = digest_of(
      turn(:assistant, call('Skill', '{"skill":"handoff"}', 't1')),
      turn(:assistant, call('Skill', 'not json', 't2')),
      turn(:user, text('<command-name>/retro-week</command-name><command-args>last week</command-args>')),
      turn(:user, text('<skill><name>open-decision</name>body</skill>')),
      turn(:assistant, call('exec', 'cat ~/.agents/skills/change-spec/SKILL.md', 'c1')),
      turn(:assistant, call('Skill', '{"skill":"handoff"}', 't3'))
    )

    assert_equal %w[handoff retro-week open-decision change-spec], digest.skills
    assert_equal ['/retro-week last week'], digest.prompts
  end

  def test_start_and_end_come_from_message_times
    digest = digest_of(
      turn(:user, text('b'), at: Time.utc(2026, 12, 2, 10)),
      turn(:user, text('a'), at: Time.utc(2026, 12, 2, 9)),
      turn(:assistant, text('c'))
    )

    assert_equal Time.utc(2026, 12, 2, 9), digest.start_time
    assert_equal Time.utc(2026, 12, 2, 10), digest.end_time
    assert_equal 3, digest.messages
  end

  def test_without_message_times_the_session_times_are_used
    digest = digest_of(turn(:assistant, text('c')))

    assert_nil digest.start_time
    assert_equal Time.utc(2026, 12, 2, 12), digest.end_time
  end

  def test_to_h_is_json_ready
    digest = digest_of(turn(:user, text('hi'), at: Time.utc(2026, 12, 2, 9)))
    digest.usage = Agent::Sessions::Usage.new(input: 5, output: 7)

    hash = JSON.parse(JSON.generate(digest.to_h))
    assert_equal 'claude', hash['agent']
    assert_equal 5, hash.dig('usage', 'input')
    assert_equal ['hi'], hash['prompts']
  end
end
