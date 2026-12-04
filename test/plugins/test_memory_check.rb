# frozen_string_literal: true

require "test_helper"
require "json"
require "open3"
require "tmpdir"

# Drives the memory hook the way Claude Code does: JSON on stdin, a decision
# (or nothing) on stdout, always exit 0.
class TestMemoryCheck < Minitest::Test # rubocop:disable Metrics/ClassLength
  SCRIPT = File.expand_path("../../templates/hooks/memory_check.rb", __dir__)
  SYSTEM_RUBY = "/usr/bin/ruby"

  def setup
    @root = File.realpath(Dir.mktmpdir)
    @state = File.join(@root, "tmp")
    FileUtils.mkdir_p(@state)
    @state_dir = File.join(@state, "my-ruby-coding-agents-memory-#{Process.uid}")
    @memory = write("notes/context/agents/probe.md", "Codeword one.\n\n@../shared.md\n")
    @shared = write("notes/context/shared.md", "Codeword two.\n")
  end

  def teardown
    FileUtils.rm_rf(@root)
  end

  def test_other_tools_are_denied_until_every_required_file_is_read
    reason = deny_reason(hook("pre_tool_use", tool("Bash", "command" => "ls")))
    assert_equal "Read your memory first: #{@memory}, #{@shared}", reason
  end

  def test_a_read_of_a_required_file_is_allowed_and_recorded_after_it_returns
    assert_equal "", hook("pre_tool_use", tool("Read", "file_path" => @memory))
    hook("post_tool_use", read(@memory))
    assert_equal "Read your memory first: #{@shared}", deny_reason(hook("pre_tool_use", tool("Grep")))
    hook("post_tool_use", read(@shared))
    assert_equal "", hook("pre_tool_use", tool("Grep"))
  end

  def test_reads_of_other_files_are_denied_and_not_recorded
    other = write("other.md", "x\n")
    refute_empty hook("pre_tool_use", tool("Read", "file_path" => other))
    hook("post_tool_use", read(other))
    assert_includes deny_reason(hook("pre_tool_use", tool("Grep"))), @memory
  end

  def test_a_partial_read_does_not_count_until_the_parts_join_up
    write("notes/context/agents/probe.md", "1\n2\n3\n4\n")
    hook("post_tool_use", read(@shared))
    hook("post_tool_use", read(@memory, offset: 1, limit: 2))
    hook("post_tool_use", read(@memory, offset: 4, limit: 1))
    assert_equal "Read your memory first: #{@memory}", deny_reason(hook("pre_tool_use", tool("Grep"))),
                 "line 3 is still unread"
    hook("post_tool_use", read(@memory, offset: 3, limit: 1))
    assert_equal "", hook("pre_tool_use", tool("Grep"))
  end

  def test_reads_recorded_at_the_same_time_are_all_kept
    files = %w[a b c d e f].map { |name| write("notes/context/#{name}.md", "#{name}\n") }
    write("notes/context/agents/probe.md", "#{files.map { |file| "@../#{File.basename(file)}" }.join("\n")}\n")
    files.map { |file| Thread.new { hook("post_tool_use", read(file)) } }.each(&:join)
    hook("post_tool_use", read(@memory))
    assert_equal "", hook("pre_tool_use", tool("Grep"))
  end

  def test_read_ranges_come_from_the_tool_response_when_it_has_them
    response = { "type" => "text", "file" => { "startLine" => 1, "numLines" => 1, "totalLines" => 4 } }
    write("notes/context/agents/probe.md", "1\n2\n3\n4\n")
    hook("post_tool_use", read(@shared))
    hook("post_tool_use", read(@memory).merge("tool_response" => response))
    refute_empty hook("pre_tool_use", tool("Grep")), "the response says only one line came back"
  end

  def test_stop_blocks_once_when_memory_was_not_read
    out = JSON.parse(hook("stop", stop_input))
    assert_equal "block", out["decision"]
    assert_equal "You answered without reading #{@memory}, #{@shared}; read them fully and check your answer",
                 out["reason"]
    assert_equal "", hook("stop", stop_input), "a second stop of the same agent is let through"
  end

  def test_stop_lets_the_agent_stop_while_a_stop_hook_is_active
    assert_equal "", hook("stop", stop_input("stop_hook_active" => true))
  end

  def test_stop_accepts_full_reads_found_in_the_transcript
    transcript = write("agent.jsonl", [transcript_read("t1", @memory), transcript_read("t2", @shared),
                                       "not json", JSON.generate("message" => "text")].join("\n"))
    assert_equal "", hook("stop", stop_input("agent_transcript_path" => transcript))
  end

  def test_stop_ignores_transcript_reads_that_failed
    lines = [transcript_read("t1", @memory), transcript_read("t2", @shared, error: true)]
    transcript = write("agent.jsonl", lines.join("\n"))
    assert_includes JSON.parse(hook("stop", stop_input("agent_transcript_path" => transcript)))["reason"],
                    "without reading #{@shared};"
  end

  def test_stop_accepts_reads_recorded_by_post_tool_use
    hook("post_tool_use", read(@memory))
    hook("post_tool_use", read(@shared))
    assert_equal "", hook("stop", stop_input)
  end

  def test_fails_open_without_an_agent_or_a_memory_file
    assert_equal "", hook("pre_tool_use", tool("Bash").merge("agent_id" => nil))
    assert_equal "", hook("pre_tool_use", tool("Bash"), memory: File.join(@root, "none.md"))
    assert_equal "", hook("stop", stop_input.merge("agent_id" => ""))
    assert_equal "", hook("post_tool_use", tool("Bash"))
  end

  def test_fails_open_on_bad_input_and_unknown_events
    assert_equal "", run_script("pre_tool_use", @memory, "{not json")
    assert_equal "", run_script("pre_tool_use", nil, "")
    assert_equal "", run_script("unknown", @memory, "{}")
    assert_equal "", run_script("pre_tool_use", @memory, "[1]")
  end

  def test_a_broken_state_file_is_treated_as_empty
    FileUtils.mkdir_p(@state_dir)
    File.write(File.join(@state_dir, "a1.json"), "[1]")
    refute_empty hook("pre_tool_use", tool("Grep"))
    File.write(File.join(@state_dir, "a1.json"), "{oops")
    refute_empty hook("pre_tool_use", tool("Grep"))
  end

  def test_state_files_older_than_a_day_are_removed
    old = File.join(@state_dir, "old.json")
    FileUtils.mkdir_p(@state_dir)
    File.write(old, "{}")
    File.utime(Time.now - (2 * 86_400), Time.now - (2 * 86_400), old)
    hook("post_tool_use", read(@memory))
    refute File.exist?(old)
  end

  def test_runs_under_the_system_ruby
    skip "no #{SYSTEM_RUBY}" unless File.executable?(SYSTEM_RUBY)

    out = run_script("pre_tool_use", @memory, JSON.generate(tool("Bash")), ruby: SYSTEM_RUBY)
    assert_includes out, "Read your memory first"
  end

  private

  def write(name, text)
    file = File.join(@root, name)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, text)
    file
  end

  def tool(name, input = {})
    { "agent_id" => "a1", "hook_event_name" => "PreToolUse", "tool_name" => name, "tool_input" => input }
  end

  def read(file, offset: nil, limit: nil)
    input = { "file_path" => file, "offset" => offset, "limit" => limit }.compact
    tool("Read", input).merge("hook_event_name" => "PostToolUse")
  end

  def stop_input(extra = {})
    { "agent_id" => "a1", "hook_event_name" => "SubagentStop", "stop_hook_active" => false }.merge(extra)
  end

  def transcript_read(id, file, error: false)
    call = { "type" => "assistant",
             "message" => { "content" => [{ "type" => "tool_use", "id" => id, "name" => "Read",
                                            "input" => { "file_path" => file } }] } }
    result = { "type" => "user",
               "message" => { "content" => [{ "type" => "tool_result", "tool_use_id" => id, "is_error" => error }] } }
    "#{JSON.generate(call)}\n#{JSON.generate(result)}"
  end

  def deny_reason(out)
    JSON.parse(out).dig("hookSpecificOutput", "permissionDecisionReason")
  end

  def hook(event, input, memory: @memory)
    run_script(event, memory, JSON.generate(input))
  end

  def run_script(event, memory, stdin, ruby: RbConfig.ruby)
    env = { "TMPDIR" => @state }
    env.merge!(ruby_env_cleared) if ruby != RbConfig.ruby
    out, err, status = Open3.capture3(env, ruby, SCRIPT, event, *memory, stdin_data: stdin)
    assert status.success?, err
    out
  end

  # Another Ruby must not load this Ruby's bundle. Newer RubyGems requires
  # BUNDLER_SETUP at boot, so every Bundler and gem variable is cleared.
  def ruby_env_cleared
    ENV.keys.grep(/\A(BUNDLE_|BUNDLER_|GEM_|RUBYOPT\z|RUBYLIB\z)/).to_h { |key| [key, nil] }
  end
end
