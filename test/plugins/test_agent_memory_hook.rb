# frozen_string_literal: true

require "test_helper"
require "json"
require "open3"
require "tmpdir"

# Drives the my-agents memory hook the way Claude Code runs it at SubagentStart.
# rubocop:disable Metrics/ClassLength
class TestAgentMemoryHook < Minitest::Test
  PLUGIN = File.expand_path("../../plugins/my-agents", __dir__)
  SCRIPT = File.join(PLUGIN, "scripts/memory.rb")
  LIMIT = 9_000

  def setup
    @dir = File.realpath(Dir.mktmpdir)
    @notes = File.join(@dir, "notes")
    FileUtils.mkdir_p(File.join(@notes, "context/agents"))
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def test_a_memory_that_fits_reaches_the_agent_as_text
    path = memory("debugger", "Run the seed 4242 first.\n")
    assert_equal "Your memory, from #{path}. It extends your instructions; follow it.\n\nRun the seed 4242 first.",
                 context("my-agents:debugger")
  end

  def test_the_output_is_the_subagent_start_hook_shape
    memory("debugger", "Rule.\n")
    out = JSON.parse(run_hook("my-agents:debugger"))
    assert_equal ["hookSpecificOutput"], out.keys
    assert_equal "SubagentStart", out["hookSpecificOutput"]["hookEventName"]
  end

  def test_a_memory_that_is_too_long_reaches_the_agent_as_a_path_to_read
    path = memory("debugger", "#{"rule\n" * 2000}the last line\n")
    text = context("my-agents:debugger")
    assert_includes text, "Your memory is in #{path}. It is too long to include here. Read this file first"
    refute_includes text, "the last line"
    assert_operator text.bytesize, :<, 1000
  end

  def test_the_whole_context_stays_under_the_limit_at_the_edge
    memory("debugger", "a" * LIMIT)
    assert_includes context("my-agents:debugger"), "It is too long to include here"
    memory("debugger", "a" * (LIMIT - 500))
    text = context("my-agents:debugger")
    assert_includes text, "a" * (LIMIT - 500)
    assert_operator text.bytesize, :<=, LIMIT
  end

  def test_the_limit_counts_bytes_so_non_ascii_text_never_passes_it
    memory("debugger", "ă" * 4400)
    assert_includes context("my-agents:debugger"), "ă" * 4400
    memory("debugger", "ă" * 4600)
    assert_includes context("my-agents:debugger"), "It is too long to include here"
  end

  def test_non_ascii_text_comes_through_when_the_locale_is_plain_c
    memory("debugger", "Rulează testele: “întâi” 日本語 ✓\n")
    out = run_hook("my-agents:debugger", "LC_ALL" => "C", "LANG" => "C")
    assert_includes JSON.parse(out)["hookSpecificOutput"]["additionalContext"], "Rulează testele: “întâi” 日本語 ✓"
  end

  def test_a_memory_that_is_not_utf8_reaches_the_agent_as_a_path
    path = memory("debugger", "caf\xE9 rules\n".b)
    assert_includes context("my-agents:debugger"), "Your memory is in #{path}."
  end

  def test_a_memory_with_imports_tells_the_agent_to_read_them
    memory("debugger", "Local rules:\n@../rules.md\n")
    text = context("my-agents:debugger")
    assert_includes text, "imports another file"
    assert_includes text, "@../rules.md"
  end

  def test_a_memory_without_imports_carries_no_import_sentence
    memory("debugger", "Mail me at dev@example.com about `@x`.\n")
    refute_includes context("my-agents:debugger"), "imports another file"
  end

  # A plugin agent with nothing to read is told so, so it does not go and
  # look for the file its instructions name. The line says "yet" and names
  # the place, so it does not read as if memory were closed.
  def test_no_memory_file_tells_the_agent_it_has_none_yet_and_where_it_would_be
    path = File.join(@notes, "context/agents/debugger.md")
    assert_equal "You have no memory file yet (it would be `#{path}`). Do not look for one now.",
                 context("my-agents:debugger")
  end

  def test_an_empty_memory_file_tells_the_agent_to_go_on_without_it
    path = memory("debugger", " \n\n")
    assert_equal "Your memory file `#{path}` is empty. Continue without it.", context("my-agents:debugger")
  end

  def test_an_unreadable_memory_file_tells_the_agent_to_go_on_without_it
    skip "root reads every file" if Process.uid.zero?

    path = memory("debugger", "Rule.\n")
    File.chmod(0o000, path)
    assert_equal "Your memory file `#{path}` cannot be read. Continue without it.", context("my-agents:debugger")
  end

  def test_no_notes_folder_in_the_environment_names_the_file_by_the_variable
    memory("debugger", "Rule.\n")
    none = "You have no memory file yet (it would be `$NOTES_FOLDER/context/agents/debugger.md`, and " \
           "`NOTES_FOLDER` is not set). Do not look for one now."
    assert_equal none, context("my-agents:debugger", "NOTES_FOLDER" => nil)
    assert_equal none, context("my-agents:debugger", "NOTES_FOLDER" => "")
  end

  def test_a_notes_folder_that_does_not_exist_tells_the_agent_it_has_none_yet
    gone = File.join(@dir, "gone")
    assert_equal "You have no memory file yet (it would be `#{gone}/context/agents/debugger.md`). " \
                 "Do not look for one now.", context("my-agents:debugger", "NOTES_FOLDER" => gone)
  end

  # The shared rules reach the agent as a path to read, never as text, so
  # they do not use the byte limit.
  def test_shared_rules_reach_the_agent_as_a_path_after_its_memory
    path = memory("debugger", "Run the seed 4242 first.\n")
    index = shared("Never push.\n")
    assert_equal "Your memory, from #{path}. It extends your instructions; follow it.\n\nRun the seed 4242 first." \
                 "\n\n#{shared_line(index)}", context("my-agents:debugger")
    refute_includes context("my-agents:debugger"), "Never push."
  end

  def test_shared_rules_reach_an_agent_with_no_memory_file_of_its_own
    index = shared("Never push.\n")
    path = File.join(@notes, "context/agents/debugger.md")
    assert_equal "You have no memory file yet (it would be `#{path}`). Do not look for one now.\n\n" \
                 "#{shared_line(index)}", context("my-agents:debugger")
  end

  def test_shared_rules_follow_a_memory_that_is_too_long
    memory("debugger", "rule\n" * 2000)
    index = shared("Never push.\n")
    text = context("my-agents:debugger")
    assert_includes text, "It is too long to include here"
    assert text.end_with?("\n\n#{shared_line(index)}"), text
  end

  def test_the_whole_context_with_the_shared_rules_line_stays_under_the_limit
    room = LIMIT - shared_line(shared("Never push.\n")).bytesize
    memory("debugger", "a" * room)
    assert_includes context("my-agents:debugger"), "It is too long to include here"
    fits = "a" * (room - 500)
    memory("debugger", fits)
    text = context("my-agents:debugger")
    assert_includes text, fits
    assert_operator text.bytesize, :<=, LIMIT
  end

  def test_no_shared_rules_line_without_the_file_or_with_an_empty_one
    memory("debugger", "Rule.\n")
    refute_includes context("my-agents:debugger"), "shared by all agents"
    shared("")
    refute_includes context("my-agents:debugger"), "shared by all agents"
    FileUtils.rm(File.join(@notes, "context/index.md"))
    FileUtils.mkdir(File.join(@notes, "context/index.md"))
    refute_includes context("my-agents:debugger"), "shared by all agents"
  end

  def test_shared_rules_never_reach_an_agent_of_another_plugin
    shared("Never push.\n")
    assert_equal "", run_hook("other-plugin:debugger")
    assert_equal "", run_hook("Explore")
  end

  def test_a_name_with_path_characters_never_leaves_the_agents_folder
    File.write(File.join(@notes, "context/secret.md"), "outside\n")
    File.write(File.join(@dir, "secret.md"), "outside\n")
    ["my-agents:../secret", "my-agents:../../secret", "my-agents:/etc/hosts", "my-agents:a/b",
     "my-agents:.", "my-agents:", "my-agents:debugger.md", "my-agents:de bugger", "my-agents:Debugger\n"].each do |type|
      assert_equal "", run_hook(type), type
    end
  end

  def test_an_agent_of_another_plugin_or_of_no_plugin_gets_no_output
    memory("debugger", "Rule.\n")
    memory("Explore", "Rule.\n")
    ["debugger", "Explore", "other-plugin:debugger", "x-my-agents:debugger", nil, 7].each do |type|
      assert_equal "", run_hook(type), type.inspect
    end
  end

  def test_bad_input_prints_nothing_and_exits_zero
    memory("debugger", "Rule.\n")
    ["", "not json", "[]", "null", '"my-agents:debugger"'].each do |stdin|
      out, err, status = Open3.capture3(env, RbConfig.ruby, SCRIPT, stdin_data: stdin)
      assert_equal ["", "", 0], [out, err, status.exitstatus], stdin
    end
  end

  def test_hooks_file_runs_the_script_for_plugin_agents_only
    entries = JSON.parse(File.read(File.join(PLUGIN, "hooks/hooks.json")))["hooks"]
    assert_equal ["SubagentStart"], entries.keys
    entry = entries["SubagentStart"].fetch(0)
    assert_equal "^my-agents:", entry["matcher"]
    assert_equal(['ruby "${CLAUDE_PLUGIN_ROOT}/scripts/memory.rb"'], entry["hooks"].map { |hook| hook["command"] })
    assert File.file?(SCRIPT)
  end

  private

  def memory(name, text)
    path = File.join(@notes, "context/agents/#{name}.md")
    File.binwrite(path, text)
    path
  end

  def shared(text)
    path = File.join(@notes, "context/index.md")
    File.write(path, text)
    path
  end

  def shared_line(index)
    "The rules shared by all agents are in `#{index}`. Read this file fully with the Read tool, and each file " \
      "it imports with an `@path` line, before anything else."
  end

  def context(type, extra = {})
    JSON.parse(run_hook(type, extra)).dig("hookSpecificOutput", "additionalContext")
  end

  def env(extra = {})
    { "NOTES_FOLDER" => @notes }.merge(extra)
  end

  def run_hook(type, extra = {})
    input = { "hook_event_name" => "SubagentStart", "agent_id" => "a1", "agent_type" => type, "cwd" => @dir }
    out, status = Open3.capture2(env(extra), RbConfig.ruby, SCRIPT, stdin_data: JSON.generate(input))
    assert status.success?, out
    out
  end
end
# rubocop:enable Metrics/ClassLength
