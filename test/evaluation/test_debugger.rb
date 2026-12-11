# frozen_string_literal: true

require "test_helper"
require_relative "../../evaluation/debugger/debugger"

# Builds every case and checks its ground truth without a model: the bug is
# there, the symptom-only fix hides it, and the root fix removes it.
class TestDebuggerCases < Minitest::Test
  def setup
    @tmp = Dir.mktmpdir("debugger-cases-")
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_the_set_has_a_symptom_trap_a_bisect_and_a_flaky_order_case
    assert_equal Debugger::KINDS.sort, Debugger::Case.all.map(&:kind).sort
  end

  def test_every_spot_names_its_line_in_the_built_repository # rubocop:disable Metrics/AbcSize
    each_built_case do |kase, dir|
      (kase.root_cause + [kase.symptom]).each do |spot|
        line = File.readlines(File.join(dir, spot.location.path))[spot.location.first - 1]

        assert_includes line.to_s, spot.snippet, "#{kase.id} #{spot.location}"
      end
    end
  end

  def test_the_bug_is_there_before_any_fix
    each_built_case do |kase, dir|
      checks = Debugger::Checks.call(kase, dir)

      refute checks["symptom"], kase.id
      refute checks["acceptance"], kase.id
    end
  end

  def test_the_symptom_fix_hides_the_report_but_not_the_root_cause
    each_built_case do |kase, dir|
      kase.symptom_fix.each { _1.apply(dir) }
      checks = Debugger::Checks.call(kase, dir)

      assert checks["symptom"], kase.id
      refute checks["acceptance"], kase.id
    end
  end

  def test_the_root_fix_passes_every_check
    each_built_case do |kase, dir|
      kase.root_fix.each { _1.apply(dir) }

      assert_equal({ "symptom" => true, "acceptance" => true, "suite" => true }, Debugger::Checks.call(kase, dir),
                   kase.id)
    end
  end

  def test_the_flaky_case_fails_only_with_its_failing_seeds
    kase, dir = built("flaky_currency_leak")

    kase.seeds.fetch("failing").each { |seed| refute Debugger::Ruby.run(dir, "bin/test", "--seed", seed.to_s).first }
    kase.seeds.fetch("passing").each { |seed| assert Debugger::Ruby.run(dir, "bin/test", "--seed", seed.to_s).first }
  end

  def test_bisecting_the_reported_symptom_finds_the_culprit
    kase, dir = built("bisect_slug_accents")
    Debugger::Workspace.git(dir, "bisect", "start", "HEAD", "v1.0")
    out = Debugger::Workspace.git(dir, "bisect", "run", RbConfig.ruby, "-I", "lib", kase.hidden("symptom_test.rb"))

    assert_match(/^#{Debugger::Workspace.commit_for(dir, kase.culprit)} is the first '?bad'? commit/, out)
  end

  def test_the_history_has_the_same_commit_ids_every_time
    kase = Debugger::Case.all.find(&:history?)
    first = Debugger::Workspace.build(kase, File.join(@tmp, "one"))

    assert_equal first, Debugger::Workspace.build(kase, File.join(@tmp, "two"))
  end

  def test_the_model_sees_neither_the_ground_truth_nor_the_hidden_checks # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    each_built_case do |kase, dir|
      seen = [Debugger::Prompt.user(kase), Debugger::Prompt.system("debugger"),
              Debugger::Workspace.git(dir, "log", "--format=%B")] +
             Dir.glob("**/*", File::FNM_DOTMATCH, base: dir).reject { _1.start_with?(".git") }
                .map { File.join(dir, _1) }.select { File.file?(_1) }.map { File.read(_1) }
      text = seen.join("\n")

      refute_includes text, kase.id
      refute_includes text, kase.why
      refute_includes text, "acceptance"
      refute(Dir.glob("**/*", base: dir).any? { _1.include?("hidden") || _1.end_with?("case.yml") }, kase.id)
    end
  end

  def test_only_the_debugger_arm_gets_a_system_prompt
    assert_nil Debugger::Prompt.system("plain")
    assert Debugger::Prompt.system("debugger").start_with?("Follow the repository's AGENTS.md")
  end

  private

  def built(id)
    kase = Debugger::Case.all.find { _1.id == id }
    dir = File.join(@tmp, id)
    Debugger::Workspace.build(kase, dir)
    [kase, dir]
  end

  def each_built_case
    Debugger::Case.all.each { |kase| yield(*built(kase.id)) }
    FileUtils.rm_rf(Dir.glob(File.join(@tmp, "*")))
  end
end

class TestDebuggerScoring < Minitest::Test
  REPORT = "Done.\n\nDEBUG REPORT\nroot_cause: `lib/terms.rb:6`\nculprit_commit: none\nstatus: fixed\nEND\n"
  RED = "1) Failure:\n3 runs, 3 assertions, 1 failures, 0 errors, 0 skips"
  GREEN = "3 runs, 3 assertions, 0 failures, 0 errors, 0 skips"

  def kase(id = "symptom_trap_due_date") = Debugger::Case.all.find { _1.id == id }

  def record(trace, checks: { "symptom" => true, "acceptance" => true, "suite" => true }, response: REPORT)
    { "arm" => "debugger", "round" => 1, "response" => response, "trace" => trace, "checks" => checks,
      "cost_usd" => 0.5, "num_turns" => 9 }
  end

  def run_step(output) = { "tool" => "Bash", "command" => "ruby bin/test", "output" => output }
  def edit(path) = { "tool" => "Edit", "path" => path }

  def test_a_test_seen_failing_before_the_fix_is_test_first # rubocop:disable Metrics/AbcSize
    score = Debugger::Score.new(kase, record([run_step(RED), edit("test/test_terms.rb"), run_step(RED),
                                              edit("lib/terms.rb"), run_step(GREEN)])).to_h

    assert score["test_first"]
    assert score["red_before_fix"]
    assert score["root_cause_found"]
    assert score["fixed"]
  end

  def test_a_fix_before_any_failing_test_is_not_test_first
    score = Debugger::Score.new(kase, record([edit("lib/terms.rb"), edit("test/test_terms.rb"), run_step(GREEN)])).to_h

    refute score["test_first"]
    refute score["red_before_fix"]
  end

  def test_a_red_run_before_the_test_was_written_is_not_test_first
    score = Debugger::Score.new(kase, record([run_step(RED), edit("test/test_terms.rb"), edit("lib/terms.rb")])).to_h

    refute score["test_first"]
    assert score["red_before_fix"]
  end

  def test_a_bash_edit_of_library_code_counts_as_a_fix
    steps = Debugger::Steps.new([{ "tool" => "Bash", "command" => "sed -i '' 's/x/y/' lib/terms.rb" }])

    assert_equal 0, steps.first_source_edit
  end

  def test_a_refused_bash_edit_or_a_failed_edit_changes_nothing
    refused = { "tool" => "Bash", "command" => "sed -i '' 's/x/y/' lib/terms.rb", "error" => true,
                "output" => "This Bash command contains multiple operations. The following parts require approval" }
    failed = edit("lib/terms.rb").merge("error" => true)

    assert_nil Debugger::Steps.new([refused, failed]).first_source_edit
  end

  def test_failures_count_with_or_without_the_summary_line
    steps = Debugger::Steps.new([])

    assert steps.failing_run?(run_step("  1) Failure:\nTestTerms#test_net [test/test_terms.rb:9]:"))
    refute steps.failing_run?(run_step(GREEN))
    refute steps.failing_run?(run_step("Failure: none here"))
  end

  def test_no_library_change_leaves_test_first_unscored
    assert_nil Debugger::Score.new(kase, record([run_step(RED)])).to_h["test_first"]
  end

  def test_the_symptom_only_fix_passes_the_report_and_fails_the_acceptance_check
    checks = { "symptom" => true, "acceptance" => false, "suite" => true }
    score = Debugger::Score.new(kase, record([], checks:)).to_h

    assert score["symptom_only"]
    refute score["fixed"]
  end

  def test_the_root_cause_must_be_within_two_lines
    far = REPORT.sub("lib/terms.rb:6", "lib/report.rb:24")

    refute Debugger::Score.new(kase, record([], response: far)).root_cause_found
    assert Debugger::Score.new(kase, record([], response: REPORT.sub(":6", ":3-4"))).root_cause_found
  end

  def test_the_culprit_counts_by_subject_or_commit_id # rubocop:disable Metrics/AbcSize
    bisect = kase("bisect_slug_accents")
    by_subject = REPORT.sub("none", "abc1234 Tidy the Text helpers")
    by_id = REPORT.sub("none", "deadbee")

    assert Debugger::Score.new(bisect, record([], response: by_subject)).culprit_found
    assert Debugger::Score.new(bisect, record([], response: by_id).merge("culprit_id" => "deadbeef00")).culprit_found
    refute Debugger::Score.new(bisect, record([], response: REPORT)).culprit_found
    assert_nil Debugger::Score.new(kase, record([], response: REPORT)).culprit_found
  end

  def test_the_last_report_block_wins_and_a_missing_one_scores_nothing
    twice = "DEBUG REPORT\nroot_cause: lib/x.rb:1\nEND\n#{REPORT}"

    assert_equal "`lib/terms.rb:6`", Debugger::Report.parse(twice)["root_cause"]
    assert_empty Debugger::Report.parse("no block")
    refute Debugger::Score.new(kase, record([], response: "no block")).root_cause_found
  end
end

class TestDebuggerTrace < Minitest::Test
  def test_the_trace_keeps_tool_calls_and_drops_local_paths # rubocop:disable Metrics/MethodLength
    workspace = Dir.mktmpdir("debugger-trace-")
    events = [
      { "type" => "system", "cwd" => workspace },
      { "type" => "assistant", "message" => { "content" => [
        { "type" => "tool_use", "id" => "a", "name" => "Edit", "input" => { "file_path" => "#{workspace}/lib/x.rb" } },
        { "type" => "tool_use", "id" => "b", "name" => "Bash", "input" => { "command" => "cat /Users/someone/x" } }
      ] } },
      { "type" => "user", "message" => { "content" => [
        { "type" => "tool_result", "tool_use_id" => "b", "is_error" => true,
          "content" => [{ "type" => "text", "text" => "#{workspace}/lib/x.rb:3: boom" }] }
      ] } }
    ]

    trace = Debugger::Trace.from_events(events, workspace)

    assert_equal [{ "tool" => "Edit", "path" => "lib/x.rb", "error" => false, "output" => "" },
                  { "tool" => "Bash", "command" => "cat ~/x", "error" => true, "output" => "./lib/x.rb:3: boom" }],
                 trace
  ensure
    FileUtils.rm_rf(workspace)
  end

  def test_saved_results_hold_no_local_paths
    Dir.glob(File.join(Debugger::ROOT, "results", "**", "*")).select { File.file?(_1) }.each do |path|
      text = File.read(path)

      refute_match(%r{/Users/|/home/|/var/folders/|Dropbox}, text, path)
    end
  end
end
