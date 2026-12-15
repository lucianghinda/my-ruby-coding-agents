# frozen_string_literal: true

require "test_helper"
require "open3"
require "tmpdir"

# Runs the my-agents agent_body script the way a launcher script does.
class TestAgentBody < Minitest::Test
  PLUGIN = File.expand_path("../../plugins/my-agents", __dir__)
  SCRIPT = File.join(PLUGIN, "scripts/agent_body.rb")
  NAMES = Dir.children(File.join(PLUGIN, "agents")).map { |file| File.basename(file, ".md") }.sort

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

  def test_two_arguments_print_the_usage_and_fail
    assert_equal ["", "usage: agent_body.rb <name> | --list\n", 1], run_script("debugger", "advisor")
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

  def run_script(*args)
    out, err, status = Open3.capture3(RbConfig.ruby, SCRIPT, *args)
    [out, err, status.exitstatus]
  end
end
