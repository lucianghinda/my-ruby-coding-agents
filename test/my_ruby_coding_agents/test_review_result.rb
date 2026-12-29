# frozen_string_literal: true

require "test_helper"

class TestReviewResult < Minitest::Test
  include ReviewHelpers

  ResultFile = MyRubyCodingAgents::Review::ResultFile

  def test_reads_a_valid_result
    result = parse(result_hash("alignment", findings: [finding_hash, finding_hash(severity: "nit", rule: "rule 4")]))

    refute result.pass?
    assert_equal ["app/a.rb:3", "app/a.rb:3"], result.findings.map(&:location)
    assert_equal "rule 4", result.findings.last.rule
  end

  def test_a_finding_may_leave_out_the_rule
    finding = finding_hash(severity: "should").except("rule")

    assert_nil parse(result_hash("alignment", findings: [finding])).findings.first.rule
  end

  def test_a_finding_may_carry_a_fix_or_leave_it_out
    with_fix, without = parse(result_hash("alignment", findings: [finding_hash.merge("fix" => "Add a guard."),
                                                                  finding_hash])).findings

    assert_equal "Add a guard.", with_fix.to_h["fix"]
    assert_nil without.fix
  end

  def test_a_missing_file_is_invalid
    error = assert_raises(ResultFile::Invalid) { ResultFile.load("/nonexistent/x.json", check: "alignment", run: 1) }
    assert_equal "missing", error.message
  end

  def test_text_that_is_not_json_is_invalid
    assert_invalid("not JSON") { ResultFile.parse("All good!", check: "alignment", run: 1) }
  end

  def test_the_top_level_must_have_exactly_the_schema_keys
    assert_invalid("keys must be") { parse([]) }
    assert_invalid("keys must be") { parse(result_hash("alignment").merge("verdict" => "approve")) }
  end

  def test_check_and_run_must_match_the_brief
    assert_invalid("expected check alignment run 1") { parse(result_hash("safety")) }
    assert_invalid("expected check alignment run 1") { parse(result_hash("alignment", run: 2)) }
  end

  def test_status_and_summary_must_be_well_formed
    assert_invalid("bad status") { parse(result_hash("alignment").merge("status" => "ok")) }
    assert_invalid("bad status") { parse(result_hash("alignment").merge("summary" => nil)) }
  end

  def test_status_must_agree_with_the_findings
    assert_invalid("status must be fail") { parse(result_hash("alignment").merge("status" => "fail")) }
    assert_invalid("status must be fail") do
      parse(result_hash("alignment", findings: [finding_hash]).merge("status" => "pass"))
    end
  end

  def test_findings_must_follow_the_schema # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    assert_invalid("findings must be a list") { parse(result_hash("alignment").merge("findings" => {})) }
    assert_invalid("finding keys") { parse_finding("oops") }
    assert_invalid("finding keys") { parse_finding(finding_hash.merge("verdict" => "x")) }
    assert_invalid("finding path") { parse_finding(finding_hash(path: "")) }
    assert_invalid("finding path") { parse_finding(finding_hash.merge("path" => 3)) }
    assert_invalid("finding line") { parse_finding(finding_hash(line: 0)) }
    assert_invalid("finding line") { parse_finding(finding_hash.merge("line" => "12")) }
    assert_invalid("finding severity") { parse_finding(finding_hash(severity: "major")) }
    assert_invalid("finding needs") { parse_finding(finding_hash.merge("evidence" => " ")) }
    assert_invalid("finding needs") { parse_finding(finding_hash.merge("problem" => nil)) }
    assert_invalid("finding rule") { parse_finding(finding_hash(rule: 4)) }
    assert_invalid("finding fix") { parse_finding(finding_hash.merge("fix" => 4)) }
    assert_invalid("finding fix") { parse_finding(finding_hash.merge("fix" => " ")) }
  end

  private

  def parse(data) = ResultFile.parse(JSON.generate(data), check: "alignment", run: 1)

  def parse_finding(finding)
    parse(result_hash("alignment").merge("status" => "fail", "findings" => [finding]))
  end

  def assert_invalid(text, &)
    error = assert_raises(ResultFile::Invalid, &)
    assert_includes error.message, text
  end
end
