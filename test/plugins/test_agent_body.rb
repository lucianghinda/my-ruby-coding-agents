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

  def test_with_memory_adds_the_path_of_the_shared_rules_when_the_file_exists
    memory("debugger", "The code word is 4242.\n")
    index = File.join(@notes, "context/index.md")
    File.write(index, "Never push.\n")
    out, = run_script("--with-memory", "debugger", notes: @notes)
    assert_includes out, "#{expected("debugger")}\nBefore you start the task, read each of these files fully with " \
                         "the Read tool, even when the task is small or says to do nothing else."
    assert_includes out, "not part of the task.\n\n- `#{index}`: the rules shared by all agents\n\nYour memory is below"
    assert out.end_with?("The code word is 4242.\n"), out[-80..]
    refute_includes out, "Never push."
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
    path = File.join(@notes, "context/agents/#{name}.md")
    File.write(path, text)
    path
  end

  # notes: the NOTES_FOLDER of the run; nil for none in the environment.
  def run_script(*args, notes: nil)
    out, err, status = Open3.capture3({ "NOTES_FOLDER" => notes }, RbConfig.ruby, SCRIPT, *args)
    [out, err, status.exitstatus]
  end
end
# rubocop:enable Metrics/ClassLength
