# frozen_string_literal: true

require "test_helper"

class TestReviewPlan < Minitest::Test
  include ReviewHelpers

  Plan = MyRubyCodingAgents::Review::Plan
  LOGIC = Plan::LOGIC

  def setup
    @tmp = Dir.mktmpdir("review-plan-")
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_runs_every_model_check_once_to_start
    plan = Plan.new(fake_bundle(@tmp))

    assert_equal %w[problem_statement alignment business_rules expert_guidance safety logical_correctness],
                 plan.pending.map(&:check)
  end

  def test_skips_expert_guidance_without_files_and_safety_without_change_types
    plan = Plan.new(fake_bundle(@tmp, guidance: [], change_types: []))

    assert_equal %w[problem_statement alignment business_rules logical_correctness], plan.runs.map(&:check)
  end

  def test_a_logic_run_with_no_findings_ends_the_logic_runs
    bundle = fake_bundle(@tmp)
    write_result(bundle, LOGIC)

    assert_equal [1], logic_numbers(bundle)
  end

  def test_a_logic_run_with_a_new_finding_asks_for_another
    bundle = fake_bundle(@tmp)
    write_result(bundle, LOGIC, findings: [finding_hash(severity: "nit")])

    assert_equal [1, 2], logic_numbers(bundle)
    assert_equal [2], Plan.new(bundle).pending.select { |run| run.check == LOGIC }.map(&:number)
  end

  def test_a_run_that_only_repeats_earlier_findings_ends_the_logic_runs
    bundle = fake_bundle(@tmp)
    write_result(bundle, LOGIC, findings: [finding_hash(line: 10)])
    write_result(bundle, LOGIC, run: 2, findings: [finding_hash(line: 12)])

    assert_equal [1, 2], logic_numbers(bundle)
  end

  def test_the_same_line_in_another_file_is_a_new_finding
    bundle = fake_bundle(@tmp)
    write_result(bundle, LOGIC, findings: [finding_hash(path: "app/a.rb")])
    write_result(bundle, LOGIC, run: 2, findings: [finding_hash(path: "app/b.rb")])

    assert_equal [1, 2, 3], logic_numbers(bundle)
  end

  def test_logic_runs_stop_at_the_configured_limit
    bundle = fake_bundle(@tmp)
    [10, 30, 50].each.with_index(1) { |line, run| write_result(bundle, LOGIC, run:, findings: [finding_hash(line:)]) }

    assert_equal [1, 2, 3], logic_numbers(bundle)
    assert_equal [1], logic_numbers(fake_bundle(File.join(@tmp, "single"), logic_runs: 1))
  end

  def test_an_invalid_logic_run_asks_for_no_more_runs
    bundle = fake_bundle(@tmp)
    File.write(bundle.result_path(LOGIC, 1), "not json")

    assert_equal [1], logic_numbers(bundle)
  end

  def test_the_brief_names_the_check_bundle_and_result_path
    plan = Plan.new(fake_bundle(@tmp))

    brief = plan.brief(MyRubyCodingAgents::Review::Run.new(check: "alignment", number: 1))

    assert_includes brief, "Check: alignment\n"
    assert_includes brief, "Bundle: tmp/pr-review/x\n"
    assert_includes brief, "Write your JSON result to tmp/pr-review/x/results/alignment.1.json"
    refute_includes brief, "already found"
  end

  def test_a_later_logic_brief_lists_what_earlier_runs_found
    bundle = fake_bundle(@tmp)
    write_result(bundle, LOGIC, findings: [finding_hash(path: "app/order.rb", line: 7)])
    plan = Plan.new(bundle)

    brief = plan.brief(plan.pending.last)

    assert_includes brief, "Check: logical_correctness (run 2 of at most 3)"
    assert_includes brief, "- app/order.rb:7 (blocker) breaks"
  end

  private

  def logic_numbers(bundle) = Plan.new(bundle).runs.select { |run| run.check == LOGIC }.map(&:number)
end
