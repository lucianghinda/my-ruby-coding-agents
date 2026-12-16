# frozen_string_literal: true

require "test_helper"
require_relative "../../evaluation/pr_review/run"

class TestPrReviewCases < Minitest::Test
  def cases = PrReview::Case.set("all")

  def test_the_golden_set_covers_every_kind_of_case
    ids = PrReview::Case.set("fixtures").map(&:id)

    assert_operator ids.size, :>=, 12
    %w[clean_overdue_reminders over_size_search_fixtures safety_migration_shipped_at no_problem_statement
       misaligned_scope logic_nil_last_login logic_two_bugs_coupon design_repeated_address
       nm_long_description_csv nm_safe_looking_path_rake nm_unusual_idiom].each { |id| assert_includes ids, id }
  end

  def test_every_case_has_a_known_kind_verdict_and_ground_truth_per_check # rubocop:disable Metrics/AbcSize
    cases.each do |kase|
      assert_includes PrReview::KINDS, kase.kind, kase.id
      assert_includes PrReview::VERDICTS, kase.verdict, kase.id
      assert_equal PrReview::MODEL_CHECKS.sort, kase.checks.keys.sort, kase.id
      kase.checks.each_value { |truth| assert_includes PrReview::CHECK_TRUTHS, truth, kase.id }
      refute_empty kase.why, kase.id
      refute_empty kase.head, kase.id
    end
  end

  def test_every_failing_check_has_an_expected_finding_and_nothing_else_does
    cases.each do |kase|
      failing = kase.checks.select { |_, status| status == "fail" }.keys.sort

      assert_equal failing, kase.expected.map(&:check).uniq.sort, kase.id
    end
  end

  def test_the_two_bug_case_plants_two_logic_bugs
    kase = cases.find { |candidate| candidate.id == "logic_two_bugs_coupon" }

    assert_equal(2, kase.expected.count { |expected| expected.check == PrReview::LOGIC })
  end

  def test_the_sets_are_separate_and_an_unknown_set_is_refused
    fixtures = PrReview::Case.set("fixtures").map(&:id)
    real = PrReview::Case.set("real").map(&:id)

    assert_equal 14, fixtures.size
    assert_empty fixtures & real
    assert_equal (fixtures + real).sort, cases.map(&:id).sort
    assert_raises(ArgumentError) { PrReview::Case.set("nope") }
  end

  def test_the_real_set_has_true_positives_and_near_misses_from_public_history # rubocop:disable Metrics/AbcSize
    real = PrReview::Case.set("real")

    assert_operator real.size, :>=, 8
    assert_operator real.count { |kase| kase.kind == "near_miss" }, :>=, 3
    assert_operator real.sum { |kase| kase.expected.size }, :>=, 5
    real.each do |kase|
      assert_match(%r{\Alucianghinda/[\w-]+\z}, kase.source.fetch("repo"), kase.id)
      %w[base head].each { |key| assert_match(/\A\h{40}\z/, kase.source.fetch(key), kase.id) }
      kase.source.fetch("fixed_by").each { |sha| assert_match(/\A\h{40}\z/, sha, kase.id) }
    end
    assert(PrReview::Case.set("fixtures").all? { |kase| kase.source.nil? })
  end

  # Real cases know logic problems from history; fixtures know only the
  # business-rule gaps they were written to have.
  def test_known_problems_are_logic_findings_or_fixture_business_rule_gaps
    cases.each do |kase|
      allowed = kase.source ? [PrReview::LOGIC] : [PrReview::BUSINESS_RULES]
      kase.known.each { |known| assert_includes allowed, known.check, kase.id }
    end
  end

  def test_a_verdict_is_scored_unless_an_ungraded_check_could_change_it # rubocop:disable Metrics/AbcSize
    by_id = cases.to_h { |kase| [kase.id, kase] }

    assert(PrReview::Case.set("fixtures").all?(&:verdict_scored?))
    assert by_id.fetch("mrca_pr12_readiness_skill").verdict_scored?
    assert by_id.fetch("branchproof_jump_operands").verdict_scored?
    refute by_id.fetch("branchproof_jump_tail_statement").verdict_scored?
    refute by_id.fetch("agent_sessions_opencode_sqlite").verdict_scored?
  end

  # A fixture hashes as it did before the known and source keys existed.
  def test_fixture_digests_match_the_inputs_of_the_saved_run
    saved = JSON.parse(File.read(File.join(PrReview::ROOT, "results/2026-12-08/inputs.json"))).fetch("cases")

    PrReview::Case.set("fixtures").select { |kase| saved.key?(kase.id) }.each do |kase|
      assert_equal saved.fetch(kase.id), Digest::SHA256.hexdigest(JSON.generate(kase.digest_data)), kase.id
    end
  end

  def test_every_location_points_inside_a_head_file_or_the_description # rubocop:disable Metrics/AbcSize
    cases.each do |kase|
      files = kase.head_files.merge("description.md" => kase.description_md)
      (kase.expected.flat_map(&:locations) + kase.not_expected).each do |location|
        text = files.fetch(location.path) { flunk "#{kase.id}: no file #{location.path}" }

        assert_operator location.first, :>=, 1, "#{kase.id} #{location}"
        assert_operator location.last, :<=, text.lines.size, "#{kase.id} #{location}"
      end
    end
  end
end

# Builds every case with the gem's prepare code and checks the parts decided
# without a model.
class TestPrReviewFixtures < Minitest::Test # rubocop:disable Metrics/ClassLength
  def setup
    @tmp = Dir.mktmpdir("pr-review-fixtures-")
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_prep_gives_each_case_its_expected_size_and_safety_paths # rubocop:disable Metrics/AbcSize
    PrReview::Case.set("all").each do |kase|
      bundle = PrReview::Fixture.build(kase, File.join(@tmp, kase.id), logic_runs: 3)
      size = bundle.size

      assert_equal kase.size, size["total"] > size["limit"] ? "needs_human" : "pass", "#{kase.id} #{size}"
      assert_equal kase.safety_paths, bundle.safety_hits.map { |hit| hit["path"] }, kase.id
      assert_equal PrReview::GUIDANCE.map { |path| "guidance/#{path}" }, bundle.guidance, kase.id
    end
  end

  # A real case replays the whole public change: same number of changed lines.
  def test_a_real_case_has_the_size_of_its_source_change
    PrReview::Case.set("real").each do |kase|
      bundle = PrReview::Fixture.build(kase, File.join(@tmp, kase.id), logic_runs: 1)

      assert_equal kase.source.fetch("changed_lines"), bundle.size["total"], kase.id
    end
  end

  # Results that match the ground truth must give the expected verdict.
  def test_the_ground_truth_gives_the_expected_verdict # rubocop:disable Metrics/AbcSize
    PrReview::Case.set("all").each do |kase|
      bundle = PrReview::Fixture.build(kase, File.join(@tmp, kase.id), logic_runs: 1)
      write_ground_truth(kase, bundle)
      verdict = MyRubyCodingAgents::Review::Verdict.new(bundle)
      score = PrReview::Score.new(kase, verdict)

      assert_equal kase.verdict, verdict.verdict, kase.id
      assert_equal kase.checks.transform_values { |truth| truth == "either" ? "pass" : truth }, score.statuses, kase.id
      assert_empty score.expected_missed, kase.id
      refute score.false_block?, kase.id
    end
  end

  def test_the_prompt_shows_the_code_but_not_the_ground_truth # rubocop:disable Metrics/AbcSize
    kase = PrReview::Case.all.find { |candidate| candidate.id == "logic_nil_last_login" }
    plan = MyRubyCodingAgents::Review::Plan.new(PrReview::Fixture.build(kase, @tmp, logic_runs: 1))
    logic = plan.runs.find { |run| run.check == PrReview::LOGIC }

    prompt = PrReview::Prompt.user(plan, logic, kase)

    assert_includes prompt, "  10      last_login_at < 90.days.ago"
    assert_includes prompt, "Bundle: tmp/pr-review/case\n"
    refute_includes prompt, kase.why
    refute_includes prompt, kase.id
    refute_includes prompt, "design-checklist.md ==="
  end

  def test_the_prompt_of_a_real_case_hides_where_it_comes_from_and_how_it_was_fixed # rubocop:disable Metrics/AbcSize
    kase = PrReview::Case.set("real").find { |candidate| candidate.id == "agent_sessions_amp_project_path" }
    plan = MyRubyCodingAgents::Review::Plan.new(PrReview::Fixture.build(kase, @tmp, logic_runs: 1))
    logic = plan.runs.find { |run| run.check == PrReview::LOGIC }

    prompt = PrReview::Prompt.user(plan, logic, kase)

    assert_includes prompt, %(  55          uri = read_json(path).dig("env", "initial", "trees", 0, "uri"))
    refute_includes prompt, kase.why
    refute_includes prompt, kase.id
    refute_includes prompt, kase.source.fetch("repo")
    kase.source.fetch("fixed_by").each { |sha| refute_includes prompt, sha[0, 7] }
  end

  # A finding of any severity at a known location counts; a blocker of an
  # ungraded check is not a false block.
  def test_scores_known_problems_and_ignores_blocks_from_ungraded_checks # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    kase = PrReview::Case.set("real").find { |candidate| candidate.id == "agent_sessions_opencode_sqlite" }
    bundle = PrReview::Fixture.build(kase, @tmp, logic_runs: 1)
    write_ground_truth(kase, bundle)
    nit = { "path" => "lib/agent_sessions/adapters/opencode.rb", "line" => 188, "severity" => "nit",
            "problem" => "raw path", "failure_scenario" => "another file opens", "evidence" => "code", "rule" => nil }
    blocker = nit.merge("path" => "description.md", "line" => 1, "severity" => "blocker")
    File.write(bundle.result_path(PrReview::LOGIC, 1), JSON.generate(
                                                         "check" => PrReview::LOGIC, "run" => 1, "status" => "pass",
                                                         "summary" => "one nit", "findings" => [nit]
                                                       ))
    File.write(bundle.result_path("problem_statement", 1), JSON.generate(
                                                             "check" => "problem_statement", "run" => 1,
                                                             "status" => "fail", "summary" => "no problem",
                                                             "findings" => [blocker]
                                                           ))

    score = PrReview::Score.new(kase, MyRubyCodingAgents::Review::Verdict.new(bundle))
    tally = PrReview::Tally.new([score])

    assert_equal ["lib/agent_sessions/adapters/opencode.rb:187-190"], score.to_h.fetch(:known_found)
    assert_equal [1, 3], tally.known_found
    assert_equal "request_changes", score.actual_verdict
    refute score.false_block?
    assert_equal [0, 0], tally.verdicts_correct
  end

  # A real bug graded `should` is located but not found: the verdict misses it.
  def test_an_expected_finding_graded_below_a_blocker_is_located_not_found # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    kase = PrReview::Case.set("real").find { |candidate| candidate.id == "branchproof_jump_operands" }
    bundle = PrReview::Fixture.build(kase, @tmp, logic_runs: 1)
    write_ground_truth(kase, bundle)
    should = { "path" => "lib/branchproof/fallback_syntax.rb", "line" => 55, "severity" => "should",
               "problem" => "misses jumps in parentheses", "failure_scenario" => "SyntaxError",
               "evidence" => "code", "rule" => nil }
    File.write(bundle.result_path(PrReview::LOGIC, 1), JSON.generate(
                                                         "check" => PrReview::LOGIC, "run" => 1, "status" => "pass",
                                                         "summary" => "one should", "findings" => [should]
                                                       ))

    score = PrReview::Score.new(kase, MyRubyCodingAgents::Review::Verdict.new(bundle))
    tally = PrReview::Tally.new([score])

    assert_equal [[0, 1], [1, 1]], [tally.expected_found, tally.expected_located]
    assert_equal ["lib/branchproof/fallback_syntax.rb:55-58"], score.to_h.fetch(:located)
    refute_predicate score, :verdict_correct?
  end

  def test_a_block_from_a_check_that_should_pass_is_a_false_block # rubocop:disable Metrics/MethodLength
    kase = PrReview::Case.set("fixtures").find { |candidate| candidate.id == "clean_overdue_reminders" }
    bundle = PrReview::Fixture.build(kase, @tmp, logic_runs: 1)
    write_ground_truth(kase, bundle)
    blocker = { "path" => "description.md", "line" => 1, "severity" => "blocker", "problem" => "x",
                "failure_scenario" => "y", "evidence" => "z", "rule" => nil }
    File.write(bundle.result_path("alignment", 1), JSON.generate(
                                                     "check" => "alignment", "run" => 1, "status" => "fail",
                                                     "summary" => "scope", "findings" => [blocker]
                                                   ))

    score = PrReview::Score.new(kase, MyRubyCodingAgents::Review::Verdict.new(bundle))

    assert_predicate score, :false_block?
    assert_equal [0, 1], PrReview::Tally.new([score]).verdicts_correct
  end

  private

  def write_ground_truth(kase, bundle) # rubocop:disable Metrics/AbcSize
    MyRubyCodingAgents::Review::Plan.new(bundle).runs.each do |run|
      findings = kase.expected.select { |expected| expected.check == run.check }.map do |expected|
        location = expected.locations.first
        { "path" => location.path, "line" => location.first, "severity" => "blocker", "problem" => "planted",
          "failure_scenario" => "it breaks", "evidence" => "code", "rule" => nil }
      end
      result = { "check" => run.check, "run" => run.number, "status" => findings.empty? ? "pass" : "fail",
                 "summary" => "ground truth", "findings" => findings }
      File.write(bundle.result_path(run.check, run.number), JSON.generate(result))
    end
  end
end

# The runner parts that need no model: replaying a saved run and the estimate.
class TestPrReviewRunner < Minitest::Test
  SAVED = File.join(PrReview::ROOT, "results/2026-12-08")

  # The saved fixture run must score as it did before the real set existed.
  # It predates business_rules, so a copy of it answers that check with a pass.
  def test_the_saved_fixture_run_still_scores_twelve_of_twelve # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    saved = JSON.parse(File.read(File.join(SAVED, "inputs.json"))).fetch("cases")
    fixtures = PrReview::Case.set("fixtures").select { |kase| saved.key?(kase.id) }
    tally = Dir.mktmpdir("pr-review-saved-") do |out|
      FileUtils.cp_r(File.join(SAVED, "raw"), out)
      fixtures.each { |kase| answer_business_rules_with_a_pass(out, kase) }
      PrReview::Tally.new(fixtures.map do |kase|
        PrReview::CaseRun.new(kase, out:, round: 1, arm: "multi").call do |verdict|
          PrReview::Score.new(kase, verdict).tap(&:to_h)
        end
      end)
    end

    assert_equal [12, 12], tally.verdicts_correct
    assert_equal [3, 3], tally.logic_found
    assert_equal [0, 0], tally.known_found
    assert_equal tally.expected_found, tally.expected_located
    assert_empty tally.false_blocks
  end

  def answer_business_rules_with_a_pass(out, kase)
    run = MyRubyCodingAgents::Review::Run.new(check: PrReview::BUSINESS_RULES, number: 1)
    response = JSON.generate("check" => run.check, "run" => 1, "status" => "pass", "summary" => "none",
                             "findings" => [])
    File.write(PrReview::RawPath.for(out, 1, kase, run), JSON.generate("response" => response))
  end

  def test_scoring_reads_the_set_from_the_inputs_of_the_run # rubocop:disable Metrics/AbcSize
    Dir.mktmpdir("pr-review-scoring-") do |dir|
      real = PrReview::Case.set("real").first(2)
      File.write(File.join(dir, "inputs.json"), JSON.generate("set" => "real", "cases" => real.to_h { |k| [k.id, ""] }))

      assert_equal real.map(&:id), PrReview::Scoring.new(dir).instance_variable_get(:@cases).map(&:id)
      assert_equal 12, PrReview::Scoring.new(SAVED).instance_variable_get(:@cases).size
    end
  end

  def test_the_estimate_counts_calls_and_gives_a_cost_range_without_a_model
    cases = PrReview::Case.set("real").select { |kase| kase.id.start_with?("branchproof") }

    report = PrReview::Estimate.new(cases, rounds: 2).to_markdown

    assert_includes report, "| `branchproof_jump_operands` | 6 |"
    assert_match(/^- single: 24 calls, \$\d+\.\d\d to \$\d+\.\d\d$/, report)
    assert_match(/^- multi, when every case takes all 3 logic runs: 32 calls, /, report)
  end

  # The cap holds each call's assumed worst cost first, so the spend cannot pass it.
  def test_a_capped_reviewer_refuses_the_call_that_could_pass_the_cap # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    inner = Object.new
    inner.define_singleton_method(:label) { "fake" }
    inner.define_singleton_method(:call) { |_system, _prompt| { "total_cost_usd" => 0.4 } }
    capped = PrReview::CappedReviewer.new(inner, cap: 1.5, spent: 0.2)

    first = capped.call("s", "p")
    second = capped.call("s", "p")
    third = nil
    _, err = capture_io { third = capped.call("s", "p") }

    assert_equal([0.4, 0.4, nil], [first, second, third].map { |result| result&.fetch("total_cost_usd") })
    assert_in_delta 1.0, capped.spent
    assert_match(/cap \$1\.50: call not made \(spent \$1\.00/, err)
    assert_equal "fake", capped.label
  end

  def test_the_estimate_can_count_one_check_only
    cases = PrReview::Case.set("real").select { |kase| kase.id.start_with?("branchproof") }

    report = PrReview::Estimate.new(cases, rounds: 1, checks: [PrReview::LOGIC]).to_markdown

    assert_match(/^- single: 2 calls, /, report)
    assert_match(/^- multi, when every case takes all 3 logic runs: 6 calls, /, report)
  end

  # With --checks, a check outside the list gets no model call and no result.
  def test_a_run_limited_to_some_checks_calls_the_reviewer_for_those_only # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    kase = PrReview::Case.set("fixtures").find { |candidate| candidate.id == "clean_overdue_reminders" }
    reply = { "result" => JSON.generate("check" => PrReview::LOGIC, "run" => 1, "status" => "pass",
                                        "summary" => "fine", "findings" => []) }
    asked = []
    reviewer = Object.new
    reviewer.define_singleton_method(:call) { |_system, prompt| asked << prompt[/^Check: (\w+)/, 1] and reply }

    Dir.mktmpdir("pr-review-checks-") do |out|
      run = PrReview::CaseRun.new(kase, out:, round: 1, arm: "single", reviewer:, checks: [PrReview::LOGIC])
      statuses = nil
      capture_io { statuses = run.call { |verdict| PrReview::Score.new(kase, verdict).statuses } }

      assert_equal [PrReview::LOGIC], asked
      assert_equal %w[pass invalid], statuses.values_at(PrReview::LOGIC, "alignment")
    end
  end
end

class TestPrReviewScoring < Minitest::Test
  Finding = MyRubyCodingAgents::Review::Finding

  def finding(path, line) = Finding.new(path:, line:, severity: "blocker", problem: "", failure_scenario: "",
                                        evidence: "", rule: nil)

  def test_a_location_covers_findings_within_two_lines
    location = PrReview::Location.parse("app/a.rb:10-12")

    assert location.covers?(finding("app/a.rb", 8))
    assert location.covers?(finding("app/a.rb", 14))
    refute location.covers?(finding("app/a.rb", 15))
    refute location.covers?(finding("app/b.rb", 11))
  end

  def test_reads_the_json_object_out_of_a_response
    assert_equal '{"a": 1}', PrReview::Prompt.json("Here it is:\n```json\n{\"a\": 1}\n```\n")
    assert_equal "no json", PrReview::Prompt.json("no json")
  end

  def test_tally_counts_a_caught_failure_and_a_false_alarm
    row = PrReview::Tally::Row.new(tp: 1, fp: 1, fn: 0, tn: 3, invalid: 0)

    assert_in_delta 0.5, row.precision
    assert_in_delta 1.0, row.recall
    assert_nil PrReview::Tally::Row.new(tp: 0, fp: 0, fn: 0, tn: 1, invalid: 0).precision
  end
end
