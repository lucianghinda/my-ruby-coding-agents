# frozen_string_literal: true

require "test_helper"
require_relative "../../evaluation/pr_review/pr_review"

class TestPrReviewCases < Minitest::Test
  def cases = PrReview::Case.all

  def test_the_golden_set_covers_every_kind_of_case
    ids = cases.map(&:id)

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
class TestPrReviewFixtures < Minitest::Test
  def setup
    @tmp = Dir.mktmpdir("pr-review-fixtures-")
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_prep_gives_each_case_its_expected_size_and_safety_paths # rubocop:disable Metrics/AbcSize
    PrReview::Case.all.each do |kase|
      bundle = PrReview::Fixture.build(kase, File.join(@tmp, kase.id), logic_runs: 3)
      size = bundle.size

      assert_equal kase.size, size["total"] > size["limit"] ? "needs_human" : "pass", "#{kase.id} #{size}"
      assert_equal kase.safety_paths, bundle.safety_hits.map { |hit| hit["path"] }, kase.id
      assert_equal PrReview::GUIDANCE.map { |path| "guidance/#{path}" }, bundle.guidance, kase.id
    end
  end

  # Results that match the ground truth must give the expected verdict.
  def test_the_ground_truth_gives_the_expected_verdict # rubocop:disable Metrics/AbcSize
    PrReview::Case.all.each do |kase|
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
