# frozen_string_literal: true

require "test_helper"
require "open3"
require "rbconfig"
require "tmpdir"

# Runs the chief-of-staff setup check the way the skill does, with a fake
# `claude` on PATH.
class TestChiefOfStaffSetup < Minitest::Test
  PLUGIN = File.expand_path("../../plugins/chief-of-staff", __dir__)
  SCRIPT = File.join(PLUGIN, "skills/setup/scripts/check.rb")

  def setup
    @tmp = File.realpath(Dir.mktmpdir("setup-check-"))
    @project = File.join(@tmp, "project")
    FileUtils.mkdir_p(@project)
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_reports_each_item_and_where_each_checklist_comes_from # rubocop:disable Metrics/MethodLength
    notes = File.join(@tmp, "notes")
    FileUtils.mkdir_p(File.join(notes, "context"))
    File.write(File.join(notes, "context/design-checklist.md"), "notes rules\n")
    fake_claude('[{"id": "change-workflow@my-ruby-coding-agents", "enabled": true}]')

    out, status = check(notes:)

    assert status.success?, out
    assert_match(/^ok +ruby 3\.4\+ +Ruby #{Regexp.escape(RUBY_VERSION)}/, out)
    assert_match(/^ok +review script +runs: ruby /, out)
    assert_match(%r{^ok +design-checklist\.md +from the notes folder: .*/notes/context/design-checklist\.md$}, out)
    assert_match(%r{^ok +rails-risk-checklists\.md +from the plugin copy: .*/checklists/rails-risk-}, out)
    assert_match(/^ok +change-workflow \(optional\) +change-workflow@my-ruby-coding-agents installed/, out)
  end

  def test_project_docs_come_before_the_plugin_copy
    FileUtils.mkdir_p(File.join(@project, "docs"))
    File.write(File.join(@project, "docs/rails-risk-checklists.md"), "project rules\n")
    fake_claude("[]")

    out, = check

    assert_match(%r{^ok +rails-risk-checklists\.md +from the project docs/: .*/project/docs/}, out)
  end

  def test_a_missing_optional_plugin_prints_the_fix_and_does_not_fail
    fake_claude("[]")

    out, status = check

    assert status.success?, out
    assert_includes out, "missing  change-workflow (optional)"
    assert_includes out, "fix: claude plugin install change-workflow@my-ruby-coding-agents"
  end

  def test_without_a_working_claude_the_plugin_check_is_unknown
    fake_claude("not json")

    out, status = check

    assert status.success?, out
    assert_match(/^unknown +change-workflow \(optional\) +could not run `claude plugin list --json`/, out)
  end

  def test_a_plugin_without_its_files_has_blocking_lines_with_the_reinstall_command
    load SCRIPT
    fake_claude("[]")
    lines = SetupCheck.new(plugin: File.join(@tmp, "empty"), project: @project, notes: "",
                           claude: File.join(@tmp, "bin/claude")).lines

    blocking = lines.select(&:blocking?).map(&:to_s)
    assert_equal 3, blocking.length
    blocking.each { |line| assert_includes line, "fix: claude plugin install chief-of-staff@my-ruby-coding-agents" }
  end

  private

  def fake_claude(json)
    bin = File.join(@tmp, "bin")
    FileUtils.mkdir_p(bin)
    path = File.join(bin, "claude")
    File.write(path, "#!/bin/sh\ncat <<'JSON'\n#{json}\nJSON\n")
    File.chmod(0o755, path)
  end

  def check(notes: "")
    env = { "NOTES_FOLDER" => notes, "PATH" => "#{File.join(@tmp, "bin")}:#{ENV.fetch("PATH")}" }
    Open3.capture2e(env, RbConfig.ruby, SCRIPT, chdir: @project)
  end
end
