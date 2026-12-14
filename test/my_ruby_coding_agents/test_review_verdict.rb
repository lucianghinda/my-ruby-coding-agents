# frozen_string_literal: true

require "test_helper"

class TestReviewVerdict < Minitest::Test # rubocop:disable Metrics/ClassLength
  include ReviewHelpers

  Verdict = MyRubyCodingAgents::Review::Verdict
  LOGIC = MyRubyCodingAgents::Review::Plan::LOGIC

  def setup
    @tmp = Dir.mktmpdir("review-verdict-")
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_approves_when_every_check_passes_within_the_size_limit
    bundle = fake_bundle(@tmp, total: 150)
    pass_all(bundle)

    verdict = Verdict.new(bundle)

    assert_equal "approve", verdict.verdict
    assert_equal %w[pass] * 6, verdict.rows.map(&:status)
  end

  def test_one_line_over_the_size_limit_needs_a_human
    bundle = fake_bundle(@tmp, total: 151)
    pass_all(bundle)

    assert_equal "needs_human", Verdict.new(bundle).verdict
    assert_equal "151 changed lines, limit 150", row(bundle, "size").note
  end

  def test_a_safety_path_needs_a_human
    bundle = fake_bundle(@tmp, hits: [{ "path" => "db/migrate/1_x.rb", "pattern" => "db/migrate/**" }])
    pass_all(bundle)

    assert_equal "needs_human", Verdict.new(bundle).verdict
    assert_includes row(bundle, "safety").note, "db/migrate/1_x.rb matches db/migrate/**"
  end

  def test_a_safety_change_type_needs_a_human
    bundle = fake_bundle(@tmp)
    pass_all(bundle)
    write_result(bundle, "safety", findings: [finding_hash(rule: "payments")])

    assert_equal "needs_human", Verdict.new(bundle).verdict
    assert_equal "needs_human", row(bundle, "safety").status
  end

  def test_a_blocker_in_any_blocking_check_requests_changes
    %w[problem_statement alignment expert_guidance].each do |check|
      bundle = fake_bundle(File.join(@tmp, check))
      pass_all(bundle)
      write_result(bundle, check, findings: [finding_hash])

      assert_equal "request_changes", Verdict.new(bundle).verdict, check
    end
  end

  def test_logic_findings_from_every_run_add_up # rubocop:disable Metrics/AbcSize
    bundle = fake_bundle(@tmp)
    write_result(bundle, LOGIC, findings: [finding_hash(severity: "nit")])
    write_result(bundle, LOGIC, run: 2, findings: [finding_hash(line: 40)])
    write_result(bundle, LOGIC, run: 3)
    pass_all(bundle)

    logic = row(bundle, LOGIC)

    assert_equal ["fail", 2], [logic.status, logic.findings.size]
    assert_match(/\A3 run\(s\)/, logic.note)
    assert_equal "request_changes", Verdict.new(bundle).verdict
  end

  def test_changes_requested_win_over_a_human_review
    bundle = fake_bundle(@tmp, total: 900)
    pass_all(bundle)
    write_result(bundle, "alignment", findings: [finding_hash])

    assert_equal "request_changes", Verdict.new(bundle).verdict
  end

  def test_a_missing_result_fails_closed
    bundle = fake_bundle(@tmp)
    pass_all(bundle)
    File.delete(bundle.result_path("alignment", 1))

    assert_equal "needs_human", Verdict.new(bundle).verdict
    assert_equal ["invalid", "result missing or invalid: missing"],
                 row(bundle, "alignment").to_h.values_at(:status, :note)
  end

  def test_an_invalid_result_fails_closed_in_every_check
    [LOGIC, "safety", "expert_guidance"].each do |check|
      bundle = fake_bundle(File.join(@tmp, check))
      pass_all(bundle)
      File.write(bundle.result_path(check, 1), JSON.generate(result_hash(check).merge("status" => "fail")))

      assert_equal "needs_human", Verdict.new(bundle).verdict, check
      assert_equal "invalid", row(bundle, check).status, check
    end
  end

  def test_a_due_logic_run_that_never_ran_fails_closed
    bundle = fake_bundle(@tmp)
    write_result(bundle, LOGIC, findings: [finding_hash(severity: "nit")])
    pass_all(bundle)
    File.delete(bundle.result_path(LOGIC, 2))

    logic = row(bundle, LOGIC)

    assert_equal ["invalid", "result missing or invalid: run 2 missing", 1],
                 [logic.status, logic.note, logic.findings.size]
    assert_equal "needs_human", Verdict.new(bundle).verdict
  end

  def test_a_known_logic_blocker_requests_changes_while_the_next_run_is_missing
    bundle = fake_bundle(@tmp)
    write_result(bundle, LOGIC, findings: [finding_hash])
    pass_all(bundle)
    File.delete(bundle.result_path(LOGIC, 2))

    markdown = Verdict.new(bundle).write

    assert_includes markdown, "Verdict: **request_changes**"
    assert_includes markdown,
                    "| logical_correctness | fail | 1 | 2 run(s): known blocker, review incomplete: run 2 missing |"
  end

  def test_a_known_logic_blocker_requests_changes_when_a_later_run_is_malformed
    bundle = fake_bundle(@tmp)
    write_result(bundle, LOGIC, findings: [finding_hash])
    File.write(bundle.result_path(LOGIC, 2), "not json")
    pass_all(bundle)

    logic = row(bundle, LOGIC)

    assert_equal ["fail", 1], [logic.status, logic.findings.size]
    assert_match(/\A2 run\(s\): known blocker, review incomplete: run 2 not JSON/, logic.note)
    assert_equal "request_changes", Verdict.new(bundle).verdict
  end

  def test_no_logic_result_at_all_fails_closed
    bundle = fake_bundle(@tmp)
    pass_all(bundle)
    File.delete(bundle.result_path(LOGIC, 1))

    assert_equal ["invalid", "result missing or invalid: run 1 missing"],
                 row(bundle, LOGIC).to_h.values_at(:status, :note)
    assert_equal "needs_human", Verdict.new(bundle).verdict
  end

  def test_skipped_checks_pass_with_a_note
    bundle = fake_bundle(@tmp, guidance: [], change_types: [])
    pass_all(bundle)

    assert_equal "approve", Verdict.new(bundle).verdict
    assert_equal ["skipped", "no guidance files"], row(bundle, "expert_guidance").to_h.values_at(:status, :note)
    assert_equal "pass", row(bundle, "safety").status
  end

  def test_writes_json_and_a_markdown_table_with_details # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    bundle = fake_bundle(@tmp)
    pass_all(bundle)
    write_result(bundle, "alignment", findings: [finding_hash(rule: "scope"), finding_hash(severity: "nit")])

    markdown = Verdict.new(bundle).write

    assert_includes markdown, "Verdict: **request_changes**"
    assert_includes markdown, "| alignment | fail | 2 | alignment done |"
    assert_includes markdown, "- `app/a.rb:3` nit: breaks"
    assert_includes markdown, "- `app/a.rb:3` blocker (scope): breaks"
    assert_equal markdown, File.read(File.join(bundle.dir, "verdict.md"))
    saved = JSON.parse(File.read(File.join(bundle.dir, "verdict.json")))
    assert_equal ["request_changes", 6], [saved["verdict"], saved["checks"].size]
  end

  private

  def row(bundle, check) = Verdict.new(bundle).rows.find { |candidate| candidate.check == check }
end
