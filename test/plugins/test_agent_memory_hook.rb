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
  READ = "Before you start the task, read each of these files fully with the Read tool, even when the task is " \
         "small or says to do nothing else. They are part of your instructions; reading them is part of starting " \
         "up, not part of the task."

  def setup
    @dir = File.realpath(Dir.mktmpdir)
    @notes = File.join(@dir, "notes")
    FileUtils.mkdir_p(File.join(@notes, "context/agents"))
    @file = File.join(@notes, "context/agents/debugger.md")
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def test_a_memory_that_fits_reaches_the_agent_as_text
    memory("Run the seed 4242 first.\n")
    assert_equal inline("Run the seed 4242 first."), context
  end

  def test_the_output_is_the_subagent_start_hook_shape
    memory("Rule.\n")
    out = JSON.parse(run_hook("my-agents:debugger"))
    assert_equal ["hookSpecificOutput"], out.keys
    assert_equal "SubagentStart", out["hookSpecificOutput"]["hookEventName"]
  end

  def test_a_memory_that_is_too_long_reaches_the_agent_as_a_path_to_read
    memory("#{"rule\n" * 2000}the last line\n")
    assert_equal "#{READ}\n\n- `#{@file}`: your memory, too long to include here", context
  end

  def test_the_whole_context_stays_under_the_limit_at_the_edge
    memory("a" * LIMIT)
    assert_includes context, "too long to include here"
    fits = "a" * (LIMIT - 500)
    memory(fits)
    assert_equal inline(fits), context
    assert_operator context.bytesize, :<=, LIMIT
  end

  def test_the_limit_counts_bytes_so_non_ascii_text_never_passes_it
    memory("ă" * 4300)
    assert_includes context, "ă" * 4300
    memory("ă" * 4600)
    assert_includes context, "too long to include here"
  end

  def test_non_ascii_text_comes_through_when_the_locale_is_plain_c
    memory("Rulează testele: “întâi” 日本語 ✓\n")
    assert_includes context("LC_ALL" => "C", "LANG" => "C"), "Rulează testele: “întâi” 日本語 ✓"
  end

  def test_a_notes_folder_with_a_non_ascii_name_works_when_the_locale_is_plain_c
    notes = File.join(@dir, "notițe")
    @file = File.join(notes, "context/agents/debugger.md")
    FileUtils.mkdir_p(File.dirname(@file))
    memory("Rulează “întâi” testele.\n")
    assert_equal inline("Rulează “întâi” testele."), context("NOTES_FOLDER" => notes, "LC_ALL" => "C", "LANG" => "C")
  end

  def test_a_memory_that_is_not_utf8_reaches_the_agent_as_a_path
    memory("caf\xE9 rules\n".b)
    assert_equal "#{READ}\n\n- `#{@file}`: your memory, not included here because it is not UTF-8 text", context
  end

  # The hook is two files: without the one it requires it still exits 0 and prints nothing.
  def test_the_hook_stays_quiet_when_the_file_it_requires_is_missing
    FileUtils.cp(SCRIPT, File.join(@dir, "memory.rb"))
    out, err, status = Open3.capture3(env, RbConfig.ruby, File.join(@dir, "memory.rb"),
                                      stdin_data: JSON.generate("agent_type" => "my-agents:debugger"))
    assert_equal ["", "", 0], [out, err, status.exitstatus]
  end

  # An import is not expanded: the agent gets the file's absolute path in the
  # list of files to read, before the memory text.
  def test_the_files_a_memory_imports_are_listed_by_absolute_path_before_the_text
    rules = note("context/rules.md", "Never push.\n")
    home = note("home/style.md", "Short lines.\n")
    memory("Local rules:\n@../rules.md and @~/style.md, then @#{@dir}/missing.md\n")
    assert_equal "#{READ}\n\n- `#{rules}`: imported by your memory\n- `#{home}`: imported by your memory\n\n" \
                 "#{inline("Local rules:\n@../rules.md and @~/style.md, then @#{@dir}/missing.md")}",
                 context("HOME" => File.join(@notes, "home"))
  end

  def test_the_files_an_imported_file_imports_are_listed_too_and_each_file_once
    first = note("context/first.md", "@second.md\n@agents/debugger.md\n")
    second = note("context/second.md", "@first.md\n")
    memory("@../first.md\n@../second.md\n")
    assert_equal ["- `#{first}`: imported by your memory", "- `#{second}`: imported by your memory"],
                 context.lines(chomp: true).grep(/\A- /)
  end

  def test_imports_stop_four_levels_deep
    (1..6).each { |level| note("context/level#{level}.md", "@level#{level + 1}.md\n") }
    memory("@../level1.md\n")
    listed = context.lines.grep(/\A- /).map { |line| File.basename(line[/`(.*)`/, 1]) }
    assert_equal %w[level1.md level2.md level3.md level4.md], listed
  end

  def test_an_at_sign_in_code_or_in_an_address_is_not_an_import
    note("context/rules.md", "Never push.\n")
    memory("Mail dev@example.com about `@../rules.md`.\n```\n@../rules.md\n```\n@x\n")
    refute_includes context, READ
  end

  def test_a_memory_too_long_with_imports_lists_the_memory_first
    rules = note("context/rules.md", "Never push.\n")
    memory("@../rules.md\n#{"rule\n" * 2000}")
    assert_equal "#{READ}\n\n- `#{@file}`: your memory, too long to include here\n" \
                 "- `#{rules}`: imported by your memory", context
  end

  # A plugin agent with nothing to read is told so, so it does not go and
  # look for the file its instructions name. The line says "yet" and names
  # the place, so it does not read as if memory were closed.
  def test_no_memory_file_tells_the_agent_it_has_none_yet_and_where_it_would_be
    assert_equal "You have no memory file yet (it would be `#{@file}`). Do not look for one now.", context
  end

  def test_an_empty_memory_file_tells_the_agent_to_go_on_without_it
    memory(" \n\n")
    assert_equal "Your memory file `#{@file}` is empty. Continue without it.", context
  end

  def test_an_unreadable_memory_file_tells_the_agent_to_go_on_without_it
    skip "root reads every file" if Process.uid.zero?

    memory("Rule.\n")
    File.chmod(0o000, @file)
    assert_equal "Your memory file `#{@file}` cannot be read. Continue without it.", context
  end

  def test_no_notes_folder_in_the_environment_names_the_file_by_the_variable
    memory("Rule.\n")
    none = "You have no memory file yet (it would be `$NOTES_FOLDER/context/agents/debugger.md`, and " \
           "`NOTES_FOLDER` is not set). Do not look for one now."
    assert_equal none, context("NOTES_FOLDER" => nil)
    assert_equal none, context("NOTES_FOLDER" => "")
  end

  def test_a_notes_folder_that_does_not_exist_tells_the_agent_it_has_none_yet
    gone = File.join(@dir, "gone")
    assert_equal "You have no memory file yet (it would be `#{gone}/context/agents/debugger.md`). " \
                 "Do not look for one now.", context("NOTES_FOLDER" => gone)
  end

  # The shared rules reach the agent as a path to read, never as text, so
  # they do not use the byte limit.
  def test_shared_rules_reach_the_agent_as_a_path_before_its_memory
    memory("Run the seed 4242 first.\n")
    index = note("context/index.md", "Never push.\n")
    assert_equal "#{READ}\n\n- `#{index}`: the rules shared by all agents\n\n#{inline("Run the seed 4242 first.")}",
                 context
  end

  def test_shared_rules_reach_an_agent_with_no_memory_file_of_its_own
    index = note("context/index.md", "Never push.\n")
    assert_equal "#{READ}\n\n- `#{index}`: the rules shared by all agents\n\n" \
                 "You have no memory file yet (it would be `#{@file}`). Do not look for one now.", context
  end

  def test_shared_rules_follow_a_memory_that_is_too_long
    memory("rule\n" * 2000)
    index = note("context/index.md", "Never push.\n")
    assert_equal "#{READ}\n\n- `#{@file}`: your memory, too long to include here\n" \
                 "- `#{index}`: the rules shared by all agents", context
  end

  def test_the_files_the_shared_rules_import_are_listed_once
    rules = note("context/rules.md", "Never push.\n")
    style = note("context/style.md", "Short lines.\n")
    index = note("context/index.md", "@rules.md\n@style.md\n@agents/debugger.md\n")
    memory("@../rules.md\n")
    assert_equal ["- `#{rules}`: imported by your memory", "- `#{index}`: the rules shared by all agents",
                  "- `#{style}`: imported by the shared rules"], context.lines(chomp: true).grep(/\A- /)
  end

  def test_shared_rules_the_memory_imports_too_are_listed_once
    rules = note("context/rules.md", "Never push.\n")
    index = note("context/index.md", "@rules.md\n")
    memory("@../index.md\n")
    assert_equal ["- `#{rules}`: imported by your memory", "- `#{index}`: the rules shared by all agents"],
                 context.lines(chomp: true).grep(/\A- /)
  end

  def test_the_whole_context_with_the_list_of_files_stays_under_the_limit
    index = note("context/index.md", "Never push.\n")
    room = LIMIT - "#{READ}\n\n- `#{index}`: the rules shared by all agents\n\n#{inline("")}".bytesize
    memory("a" * (room + 1))
    assert_includes context, "too long to include here"
    memory("a" * room)
    assert_equal LIMIT, context.bytesize
  end

  def test_no_shared_rules_line_without_the_file_or_with_an_empty_one
    memory("Rule.\n")
    assert_equal inline("Rule."), context
    index = note("context/index.md", "")
    assert_equal inline("Rule."), context
    FileUtils.rm(index)
    FileUtils.mkdir(index)
    assert_equal inline("Rule."), context
  end

  def test_shared_rules_never_reach_an_agent_of_another_plugin
    note("context/index.md", "Never push.\n")
    assert_equal "", run_hook("other-plugin:debugger")
    assert_equal "", run_hook("Explore")
  end

  def test_a_name_with_path_characters_never_leaves_the_agents_folder
    note("context/secret.md", "outside\n")
    File.write(File.join(@dir, "secret.md"), "outside\n")
    ["my-agents:../secret", "my-agents:../../secret", "my-agents:/etc/hosts", "my-agents:a/b",
     "my-agents:.", "my-agents:", "my-agents:debugger.md", "my-agents:de bugger", "my-agents:Debugger\n"].each do |type|
      assert_equal "", run_hook(type), type
    end
  end

  def test_an_agent_of_another_plugin_or_of_no_plugin_gets_no_output
    memory("Rule.\n")
    note("context/agents/Explore.md", "Rule.\n")
    ["debugger", "Explore", "other-plugin:debugger", "x-my-agents:debugger", nil, 7].each do |type|
      assert_equal "", run_hook(type), type.inspect
    end
  end

  def test_bad_input_prints_nothing_and_exits_zero
    memory("Rule.\n")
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

  # Writes the debugger's memory file.
  def memory(text)
    File.binwrite(@file, text)
  end

  # Writes a file in the notes folder and returns its path.
  def note(path, text)
    path = File.join(@notes, path)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, text)
    path
  end

  # What the agent gets for a memory text that fits.
  def inline(text)
    "Your memory is below: the full text of `#{@file}`. It extends your instructions; follow it. Do not read " \
      "that file again.\n\n#{text}"
  end

  # The context the debugger agent gets.
  def context(extra = {})
    JSON.parse(run_hook("my-agents:debugger", extra)).dig("hookSpecificOutput", "additionalContext")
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
