# frozen_string_literal: true

require "test_helper"
require "open3"
require "tmpdir"

# Runs the my-agents agent_body script the way a launcher script does.
# rubocop:disable Metrics/ClassLength
class TestAgentBody < Minitest::Test
  PLUGIN = File.expand_path("../../plugins/my-agents", __dir__)
  SCRIPT = File.join(PLUGIN, "scripts/agent_body.rb")
  NAMES = Dir.children(File.join(PLUGIN, "agents")).map { |file| File.basename(file, ".md") }.sort
  USAGE = "usage: agent_body.rb [--with-memory] <name> | --list\n"
  INCLUDED = "The files that `@path` lines below name are in this text under their absolute paths, or are named " \
             "as left out, down to four imports deep. Do not read any of them."

  def setup
    @dir = File.realpath(Dir.mktmpdir)
    @notes = File.join(@dir, "notes")
    FileUtils.mkdir_p(File.join(@notes, "context/agents"))
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def test_prints_the_agent_text_without_frontmatter_or_marker
    out, err, status = run_script("debugger")
    assert_equal ["", 0], [err, status]
    assert_equal expected("debugger"), out
    assert_includes out, "Follow the repository's AGENTS.md"
    refute out.start_with?("---", "<!--", "\n"), out[0, 80]
    refute_match(/^name: debugger$|^tools:|my-ruby-coding-agents: \h{16}/, out)
  end

  def test_accepts_the_full_plugin_name
    assert_equal run_script("chief-of-staff"), run_script("my-agents:chief-of-staff")
    assert_equal expected("chief-of-staff"), run_script("my-agents:chief-of-staff").first
  end

  def test_puts_the_plugin_folder_where_the_text_names_the_plugin_root
    out, = run_script("pr-reviewer")
    assert_includes out, %(`ruby "#{PLUGIN}/skills/pr-review/scripts/review.rb" prepare`)
    assert File.file?(File.join(PLUGIN, "skills/pr-review/scripts/review.rb"))
    assert_includes File.read(File.join(PLUGIN, "agents/pr-reviewer.md")), "${CLAUDE_PLUGIN_ROOT}"
  end

  def test_every_agent_prints_a_text_with_no_plugin_root_variable_left
    NAMES.each do |name|
      out, err, status = run_script(name)
      assert_equal ["", 0], [err, status], name
      refute_includes out, "CLAUDE_PLUGIN_ROOT", name
      refute_empty out.strip, name
    end
  end

  def test_lists_the_names_with_the_list_option_and_with_no_argument
    assert_equal ["#{NAMES.join("\n")}\n", "", 0], run_script("--list")
    assert_equal ["#{NAMES.join("\n")}\n", "", 0], run_script
  end

  def test_an_unknown_name_fails_and_lists_the_names_on_stderr
    out, err, status = run_script("principal")
    assert_equal ["", 1], [out, status]
    assert_equal "agent_body.rb: no agent named \"principal\". Agents: #{NAMES.join(", ")}\n", err
  end

  def test_a_name_is_never_used_as_a_path
    ["../README", "../agents/debugger", "debugger.md", "my-agents:../README", "/etc/hosts", "my-agents:", "",
     "other-plugin:debugger", "Debugger"].each do |name|
      out, err, status = run_script(name)
      assert_equal ["", 1], [out, status], name
      assert_includes err, "no agent named", name
    end
  end

  def test_two_names_print_the_usage_and_fail
    assert_equal ["", USAGE, 1], run_script("debugger", "advisor")
    assert_equal ["", USAGE, 1], run_script("--with-memory", "debugger", "advisor")
  end

  def test_with_memory_puts_the_memory_text_after_the_agent_text
    path = memory("debugger", "The code word is 4242.\n")
    out, err, status = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal ["", 0], [err, status]
    assert_equal "#{expected("debugger")}\nYour memory is below: the full text of `#{path}`. It extends your " \
                 "instructions; follow it. Do not read that file again.\n\nThe code word is 4242.\n", out
  end

  def test_with_memory_takes_the_option_after_the_name_and_the_full_name
    memory("debugger", "The code word is 4242.\n")
    first = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal first, run_script("debugger", "--with-memory", notes: @notes)
    assert_equal first, run_script("--with-memory", "my-agents:debugger", notes: @notes)
  end

  # A system prompt has no 10,000 character cap, so a long memory is text too.
  def test_with_memory_has_no_size_limit
    memory("debugger", "#{"rule\n" * 4000}the last line\n")
    out, = run_script("--with-memory", "debugger", notes: @notes)
    assert out.end_with?("rule\nthe last line\n"), out[-80..]
    refute_includes out, "too long to include here"
  end

  # A main session often skips a file it is only told to read, so the shared
  # rules are text, after the memory.
  def test_with_memory_adds_the_text_of_the_shared_rules_when_the_file_exists
    path = memory("debugger", "The code word is 4242.\n")
    index = note("context/index.md", "Never push.\n")
    out, = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal "#{expected("debugger")}\n#{INCLUDED}\n\n#{inline(path, "The code word is 4242.")}\n\n" \
                 "#{block(index, "the rules shared by all agents", "Never push.")}\n", out
  end

  def test_with_memory_gives_the_shared_rules_to_an_agent_with_no_memory_file
    index = note("context/index.md", "Never push.\n")
    out, = run_script("--with-memory", "debugger", notes: @notes)
    assert out.end_with?("\n#{INCLUDED}\n\nYou have no memory file yet (it would be " \
                         "`#{@notes}/context/agents/debugger.md`). Do not look for one now.\n\n" \
                         "#{block(index, "the rules shared by all agents", "Never push.")}\n"), out[-400..]
  end

  def test_with_memory_adds_the_text_of_each_imported_file_under_its_absolute_path
    rules = note("context/rules.md", "Small commits.\n@deep.md\n")
    deep = note("context/deep.md", "Run the tests.\n")
    path = memory("debugger", "The code word is 4242.\n@../rules.md\n")
    out, = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal [INCLUDED, inline(path, "The code word is 4242.\n@../rules.md"),
                  block(rules, "imported by your memory", "Small commits.\n@deep.md"),
                  block(deep, "imported by your memory", "Run the tests.")].join("\n\n"), memory_part(out)
  end

  def test_with_memory_adds_the_text_of_each_file_the_shared_rules_import_after_the_rules
    style = note("context/style.md", "Short lines.\n")
    index = note("context/index.md", "Never push.\n@style.md\n")
    path = memory("debugger", "The code word is 4242.\n")
    out, = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal [INCLUDED, inline(path, "The code word is 4242."),
                  block(index, "the rules shared by all agents", "Never push.\n@style.md"),
                  block(style, "imported by the shared rules", "Short lines.")].join("\n\n"), memory_part(out)
  end

  def test_with_memory_never_tells_the_session_to_read_a_file
    note("context/rules.md", "Small commits.\n")
    note("context/index.md", "Never push.\n@missing.md\n")
    memory("debugger", "@../rules.md\n")
    part = memory_part(run_script("--with-memory", "debugger", notes: @notes).first)
    refute_match(/read each of these files|Before you start the task|^- `/, part)
  end

  def test_with_memory_has_each_file_once_when_the_memory_and_the_shared_rules_import_each_other
    both = note("context/both.md", "In both.\n")
    index = note("context/index.md", "Never push.\n@agents/debugger.md\n@both.md\n")
    path = memory("debugger", "The code word is 4242.\n@../index.md\n@../both.md\n")
    out, = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal [INCLUDED, inline(path, "The code word is 4242.\n@../index.md\n@../both.md"),
                  block(index, "imported by your memory", "Never push.\n@agents/debugger.md\n@both.md"),
                  block(both, "imported by your memory", "In both.")].join("\n\n"), memory_part(out)
  end

  def test_with_memory_has_a_file_once_when_two_paths_lead_to_it
    rules = note("real/rules.md", "Small commits.\n")
    File.symlink(File.join(@notes, "real"), File.join(@notes, "context/link"))
    path = memory("debugger", "@../../real/rules.md\n@../link/rules.md\n")
    out, = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal [INCLUDED, inline(path, "@../../real/rules.md\n@../link/rules.md"),
                  block(rules, "imported by your memory", "Small commits.")].join("\n\n"), memory_part(out)
  end

  def test_with_memory_stops_four_imports_deep_like_the_hook
    (1..6).each { |level| note("context/level#{level}.md", "word#{level}\n@level#{level + 1}.md\n") }
    memory("debugger", "@../level1.md\n")
    part = memory_part(run_script("--with-memory", "debugger", notes: @notes).first)
    assert_equal %w[word1 word2 word3 word4], part.scan(/^word\d$/)
  end

  def test_with_memory_names_an_import_that_is_not_utf8_or_is_empty_in_one_line
    binary = note("context/binary.md", "caf\xE9\n".b)
    blank = note("context/blank.md", " \n")
    memory("debugger", "@../binary.md\n@../blank.md\n")
    assert_equal [left_out(binary, "it is not UTF-8 text"), left_out(blank, "it is empty")], last_lines(2)
  end

  def test_with_memory_names_an_import_that_is_missing_or_unreadable_in_one_line
    locked = note("context/locked.md", "Locked.\n")
    File.chmod(0o000, locked)
    memory("debugger", "@../gone.md\n@../locked.md\n@~no-such-user-4242/x.md\n")
    assert_equal [File.join(@notes, "context/gone.md"), locked, "~no-such-user-4242/x.md"]
      .map { |path| left_out(path, "it is missing or cannot be read") }, last_lines(3)
  ensure
    File.chmod(0o644, locked)
  end

  def test_with_memory_takes_an_import_with_a_nul_byte_as_text_and_not_as_a_file
    path = memory("debugger", "Rule.\n@a\0.md\n")
    out, err, status = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal ["", 0], [err, status]
    assert_equal inline(path, "Rule.\n@a\0.md"), memory_part(out)
  end

  def test_with_memory_names_a_memory_or_shared_rules_file_that_is_not_utf8
    path = memory("debugger", "caf\xE9\n".b)
    index = note("context/index.md", "r\xE8gles\n".b)
    out, err, status = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal ["", 0], [err, status]
    assert_equal "#{INCLUDED}\n\nYour memory file `#{path}` is not UTF-8 text, so it is not included here. " \
                 "Continue without it.\n\n`#{index}` (the rules shared by all agents) is not included here: " \
                 "it is not UTF-8 text. Continue without it.", memory_part(out)
  end

  def test_with_memory_works_with_a_non_ascii_folder_and_a_plain_c_locale
    @notes = File.join(@dir, "notițe")
    rules = note("context/rules.md", "Rulează “întâi” testele.\n")
    path = memory("debugger", "Cuvântul este 4242.\n@../rules.md\n")
    out, status = Open3.capture2({ "NOTES_FOLDER" => @notes, "LC_ALL" => "C", "LANG" => "C" }, RbConfig.ruby, SCRIPT,
                                 "--with-memory", "debugger")
    assert status.success?
    assert_equal [INCLUDED, inline(path, "Cuvântul este 4242.\n@../rules.md"),
                  block(rules, "imported by your memory", "Rulează “întâi” testele.")].join("\n\n"),
                 memory_part(out.force_encoding(Encoding::UTF_8))
  end

  def test_with_memory_and_no_memory_file_prints_the_text_and_says_there_is_none_yet
    out, err, status = run_script("--with-memory", "debugger", notes: @notes)
    assert_equal ["", 0], [err, status]
    assert_equal "#{expected("debugger")}\nYou have no memory file yet (it would be " \
                 "`#{@notes}/context/agents/debugger.md`). Do not look for one now.\n", out
  end

  def test_with_memory_and_no_notes_folder_prints_the_text_and_says_there_is_none_yet
    ["", nil].each do |notes|
      out, err, status = run_script("--with-memory", "debugger", notes: notes)
      assert_equal ["", 0], [err, status]
      assert_equal "#{expected("debugger")}\nYou have no memory file yet (it would be " \
                   "`$NOTES_FOLDER/context/agents/debugger.md`, and `NOTES_FOLDER` is not set). " \
                   "Do not look for one now.\n", out
    end
  end

  def test_without_the_option_the_notes_folder_is_never_read
    memory("debugger", "The code word is 4242.\n")
    assert_equal [expected("debugger"), "", 0], run_script("debugger", notes: @notes)
  end

  def test_with_memory_an_unknown_name_fails_and_never_reads_outside_the_agents_folder
    File.write(File.join(@notes, "context/secret.md"), "outside\n")
    ["../secret", "my-agents:../secret", "principal", ""].each do |name|
      out, err, status = run_script("--with-memory", name, notes: @notes)
      assert_equal ["", 1], [out, status], name
      assert_includes err, "no agent named", name
    end
  end

  def test_with_memory_needs_a_name
    assert_equal ["", USAGE, 1], run_script("--with-memory")
    assert_equal ["", USAGE, 1], run_script("--with-memory", "--list")
  end

  # The script and the file it requires work from any folder, as in the plugin cache.
  def test_works_from_a_copy_of_the_plugin_in_another_folder
    copy = File.join(@dir, "cache/my-agents/0.0.0")
    FileUtils.mkdir_p(File.dirname(copy))
    FileUtils.cp_r(PLUGIN, copy)
    memory("debugger", "The code word is 4242.\n")
    out, status = Open3.capture2({ "NOTES_FOLDER" => @notes }, RbConfig.ruby,
                                 File.join(copy, "scripts/agent_body.rb"), "--with-memory", "debugger", chdir: @dir)
    assert status.success?
    assert out.end_with?("The code word is 4242.\n"), out[-80..]
  end

  def test_works_from_another_folder_and_with_a_plain_c_locale
    Dir.mktmpdir do |dir|
      out, status = Open3.capture2({ "LC_ALL" => "C", "LANG" => "C" }, RbConfig.ruby, SCRIPT, "debugger", chdir: dir)
      assert status.success?
      assert_equal expected("debugger"), out.force_encoding(Encoding::UTF_8)
    end
  end

  private

  # The committed agent file after its frontmatter and marker line.
  def expected(name)
    text = File.read(File.join(PLUGIN, "agents/#{name}.md"))
    body = text.split(/^<!-- my-ruby-coding-agents: \h{16} -->\n/, 2).fetch(1)
    "#{body.gsub("${CLAUDE_PLUGIN_ROOT}", PLUGIN).strip}\n"
  end

  def memory(name, text)
    note("context/agents/#{name}.md", text)
  end

  # Writes a file in the notes folder and returns its path.
  def note(path, text)
    path = File.join(@notes, path)
    FileUtils.mkdir_p(File.dirname(path))
    File.binwrite(path, text)
    path
  end

  # What follows the debugger's own text in the output.
  def memory_part(out)
    out.delete_prefix("#{expected("debugger")}\n").chomp
  end

  # The last blocks of the debugger's memory part.
  def last_lines(count)
    memory_part(run_script("--with-memory", "debugger", notes: @notes).first).split("\n\n").last(count)
  end

  def inline(path, text)
    "Your memory is below: the full text of `#{path}`. It extends your instructions; follow it. Do not read " \
      "that file again.\n\n#{text}"
  end

  def block(path, what, text)
    "The full text of `#{path}` (#{what}) is below. It is part of your instructions; follow it. Do not read " \
      "that file again.\n\n#{text}"
  end

  def left_out(path, why)
    "`#{path}` (imported by your memory) is not included here: #{why}. Continue without it."
  end

  # notes: the NOTES_FOLDER of the run; nil for none in the environment.
  def run_script(*args, notes: nil)
    out, err, status = Open3.capture3({ "NOTES_FOLDER" => notes }, RbConfig.ruby, SCRIPT, *args)
    [out, err, status.exitstatus]
  end
end
# rubocop:enable Metrics/ClassLength
