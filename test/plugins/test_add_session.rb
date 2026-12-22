# frozen_string_literal: true

require "test_helper"
require "json"
require "open3"
require "shellwords"
require "tmpdir"

# Runs the my-agents add_session script against a fake Herdr desktop app
# that lists one open space and logs each call.
# rubocop:disable Metrics/ClassLength
class TestAddSession < Minitest::Test
  SCRIPT = File.expand_path("../../plugins/my-agents/scripts/add_session.rb", __dir__)
  FAKE_APP = <<~RUBY.freeze
    #!#{RbConfig.ruby}
    require "json"
    dir = File.dirname(__FILE__)
    File.open(File.join(dir, "calls.jsonl"), "a") { |f| f.puts(JSON.generate(ARGV)) }
    puts(ARGV.first == "ls" ? File.read(File.join(dir, "spaces.json")) : JSON.generate("ok" => true))
  RUBY

  def setup
    @dir = File.realpath(Dir.mktmpdir)
    @notes = File.join(@dir, "notes")
    @work = File.join(@dir, "work")
    @bin = File.join(@dir, "bin")
    [@notes, @work, @bin].each { |d| FileUtils.mkdir_p(d) }
    @app = File.join(@bin, "herdr-app")
    File.write(@app, FAKE_APP)
    File.chmod(0o755, @app)
    open_space("orchestrator", "minion-1", "minion-2")
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def test_opens_the_next_minion_tab_in_the_space_and_prints_its_name
    out, err, code = run_script("Choose Ruby")
    assert_equal ["choose_ruby_minion_3\n", "", 0], [out, err, code]
    assert_equal({ "space" => "sp7", "name" => "minion-3", "folder" => @work },
                 new_tab.slice("space", "name", "folder"))
    assert_equal %w[claude -n choose_ruby_minion_3], claude_words.first(3)
  end

  def test_the_new_session_reports_its_name_and_role_to_the_lead
    run_script("--role", "pr-reviewer", "Choose Ruby")
    assert_equal "Read the files listed under `## This space`. Then send `choose_ruby_orchestrator` one line with " \
                 "SendMessage: ready, I am `choose_ruby_pr_reviewer`, role pr-reviewer. Then wait for its tasks.",
                 claude_words.last
  end

  def test_the_new_session_loads_the_named_skill_before_it_reports
    run_script("--skill", "my-agents:pr-review", "Choose Ruby")
    assert_includes claude_words.last, "Then load the skill `my-agents:pr-review` with the Skill tool. Then send"
  end

  def test_the_new_session_knows_the_lead_and_the_sessions_already_there
    run_script("--role", "pr-reviewer", "Choose Ruby")
    prompt = claude_words[claude_words.index("--append-system-prompt") + 1]
    assert_includes prompt, "You are `choose_ruby_pr_reviewer`, role pr-reviewer. " \
                            "Your lead is `choose_ruby_orchestrator`."
    assert_includes prompt, "- `choose_ruby_minion_1`: minion\n- `choose_ruby_minion_2`: minion\n" \
                            "- `choose_ruby_pr_reviewer`: pr-reviewer (you)"
    assert_includes prompt, "A task from your lead is not the user's OK"
  end

  def test_takes_the_number_after_the_highest_when_a_tab_was_closed
    open_space("orchestrator", "minion-1", "minion-4", "notes")
    out, = run_script("Choose Ruby")
    assert_equal "choose_ruby_minion_5\n", out
  end

  def test_a_session_with_another_role_is_named_after_the_role
    out, = run_script("--role", "pr-reviewer", "Choose Ruby")
    assert_equal "choose_ruby_pr_reviewer\n", out
    assert_equal "pr-reviewer", new_tab["name"]
  end

  def test_a_second_session_of_one_role_gets_a_number
    open_space("orchestrator", "minion-1", "pr-reviewer")
    out, = run_script("--role", "pr-reviewer", "Choose Ruby")
    assert_equal "choose_ruby_pr_reviewer_2\n", out
    assert_equal "pr-reviewer-2", new_tab["name"]
  end

  def test_refuses_a_space_that_is_not_open
    _, err, code = run_script("Other")
    assert_equal 1, code
    assert_includes err, 'no open space is named "Other"'
    assert_nil new_tab
  end

  def test_refuses_a_seventh_minion
    open_space("orchestrator", *(1..6).map { |n| "minion-#{n}" })
    _, err, code = run_script("Choose Ruby")
    assert_equal 1, code
    assert_includes err, "the space has 6 tabs besides the lead"
    assert_nil new_tab
  end

  def test_rejects_a_role_or_a_skill_that_is_not_a_name
    assert_equal 2, run_script("--role", "../x", "Choose Ruby").last
    assert_equal 2, run_script("--skill", "a b; rm", "Choose Ruby").last
    assert_equal 2, run_script.last
    assert_nil new_tab
  end

  def test_dry_run_prints_the_session_and_opens_nothing
    out, err, code = run_script("--dry-run", "--role", "pr-reviewer", "Choose Ruby")
    assert_equal ["", 0], [err, code]
    assert_includes out, "== tab pr-reviewer: claude -n choose_ruby_pr_reviewer (pr-reviewer) in #{@work}"
    assert_includes out, "-- first message --\nRead the files listed"
    assert_nil new_tab
  end

  def test_a_tab_name_with_a_space_gives_a_session_name_without_one
    open_space("orchestrator", "principal dev")
    run_script("Choose Ruby")
    assert_includes claude_words.join(" "), "- `choose_ruby_principal_dev`: minion"
  end

  def test_the_lead_of_a_new_space_is_given_the_command
    script = File.expand_path("../../plugins/my-agents/scripts/new_space.rb", __dir__)
    out, = Open3.capture3(env, RbConfig.ruby, script, "--dry-run", "--cwd", @work, "--minions", "1", "Choose Ruby")
    lead, minion = out.split("== tab minion-1")
    assert_includes lead, "To add a session to this space, run `ruby #{SCRIPT} --role ROLE Choose\\ Ruby`"
    refute_includes minion, "To add a session"
  end

  private

  def env
    { "NOTES_FOLDER" => @notes, "HERDR_APP" => @app, "SHELL" => "/bin/zsh",
      "DEFAULT_WORK_FOLDER" => nil }
  end

  def run_script(*args)
    out, err, status = Open3.capture3(env, RbConfig.ruby, SCRIPT, *args)
    [out, err, status.exitstatus]
  end

  def open_space(*tabs)
    space = { "id" => "sp7", "name" => "Choose Ruby", "folder" => @work,
              "tabs" => tabs.map { |name| { "name" => name } } }
    File.write(File.join(@bin, "spaces.json"), JSON.generate("spaces" => [space]))
  end

  def new_tab
    path = File.join(@bin, "calls.jsonl")
    calls = File.exist?(path) ? File.readlines(path).map { |line| JSON.parse(line) } : []
    call = calls.find { |c| c[1] == "tab.new" }
    call && JSON.parse(call[2])
  end

  def claude_words
    Shellwords.split(new_tab["argv"].last.delete_prefix("exec "))
  end
end
# rubocop:enable Metrics/ClassLength
