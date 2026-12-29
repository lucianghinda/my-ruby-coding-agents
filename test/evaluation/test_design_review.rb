# frozen_string_literal: true

require "test_helper"
require_relative "../../evaluation/design_review/design_review"

class TestDesignReviewCases < Minitest::Test
  def cases = DesignReview::Case.all

  def test_every_case_has_a_known_kind_and_a_reason
    cases.each do |kase|
      assert_includes DesignReview::KINDS, kase.kind, kase.id
      refute_empty kase.why, kase.id
      refute_empty kase.files, kase.id
    end
  end

  def test_every_rule_has_a_true_positive_case
    planted = cases.select { |kase| kase.kind == "true_positive" }.map(&:rule)

    assert_equal DesignReview::RULES.to_a, planted.uniq.sort
  end

  def test_the_scored_rules_are_the_rules_of_the_checklist
    checklist = File.read(File.expand_path("../../docs/design-checklist.md", __dir__))

    assert_equal DesignReview::RULES.to_a, checklist.scan(/^\| (\d+) \| \*\*/).flatten.map(&:to_i)
  end

  def test_true_positives_plant_their_own_rule
    cases.select { |kase| kase.kind == "true_positive" }.each do |kase|
      assert_equal [kase.rule], kase.expected.map(&:rule), kase.id
      assert_empty kase.not_expected, kase.id
    end
  end

  def test_near_misses_and_clean_cases_expect_no_finding
    cases.reject { |kase| kase.kind == "true_positive" }.each do |kase|
      assert_empty kase.expected, kase.id
      assert_equal kase.kind == "near_miss", kase.not_expected.any?, kase.id
    end
  end

  def test_every_location_points_inside_a_case_file # rubocop:disable Metrics/AbcSize
    cases.each do |kase|
      locations = kase.expected.flat_map(&:locations) + kase.not_expected
      locations.each do |location|
        text = kase.files.fetch(location.path) { flunk "#{kase.id}: no file #{location.path}" }

        assert_operator location.first, :>=, 1, "#{kase.id} #{location}"
        assert_operator location.last, :<=, text.lines.size, "#{kase.id} #{location}"
      end
    end
  end

  def test_the_prompt_shows_code_but_not_the_ground_truth
    kase = cases.find { |candidate| candidate.id == "r5_special_case_in_general" }
    prompt = DesignReview::Prompt.user(kase)

    assert_includes prompt, "  11        raise if error.is_a?(Stripe::CardError)"
    refute_includes prompt, kase.id
    refute_includes prompt, kase.why
  end
end

class TestDesignReviewFindings < Minitest::Test
  def test_reads_the_last_findings_block # rubocop:disable Metrics/MethodLength
    text = <<~TEXT
      FINDINGS
      rule 1 | a.rb:1-2 | earlier draft
      END
      Review text.
      FINDINGS
      rule 6 | app/x.rb:3-9 | pass-through method
      - rule - | app/y.rb:4 | missing test
      END
    TEXT
    findings = DesignReview::Findings.parse(text)

    assert_equal [6, nil], findings.map(&:rule)
    assert_equal "app/x.rb:3-9", findings.first.location.to_s
    assert_equal "app/y.rb:4-4", findings.last.location.to_s
  end

  def test_none_means_no_findings
    assert_empty DesignReview::Findings.parse("FINDINGS\nnone\nEND\n")
  end

  def test_a_response_without_a_block_is_unreadable
    assert_nil DesignReview::Findings.parse("Looks good to me.")
  end
end

class TestDesignReviewScore < Minitest::Test
  def kase(kind: "true_positive", expected: [], not_expected: [])
    DesignReview::Case.new(id: "example", kind: kind, rule: 6, description: "", why: "", files: {},
                           expected: expected.map { |hash| DesignReview::Expected.from(hash) },
                           not_expected: not_expected.map { |text| DesignReview::Location.parse(text) })
  end

  def finding(rule, location)
    DesignReview::Finding.new(rule: rule, location: DesignReview::Location.parse(location), flag: "")
  end

  def planted = kase(expected: [{ "rules" => [6, 1], "flag" => "pass-through", "locations" => ["app/s.rb:10-12"] }])

  def test_accepted_rule_at_the_location_is_a_true_positive
    score = DesignReview::Score.new(planted, [finding(1, "app/s.rb:13-14")])

    assert_equal [6], score.true_positives.map(&:rule)
    assert_empty score.false_positives
  end

  def test_another_rule_at_a_found_flag_is_not_noise
    score = DesignReview::Score.new(planted, [finding(6, "app/s.rb:10"), finding(8, "app/s.rb:11")])

    assert_empty score.false_positives
    assert_equal [8], score.relabelled.map(&:rule)
  end

  def test_wrong_rule_alone_misses_but_still_hits_the_location
    score = DesignReview::Score.new(planted, [finding(9, "app/s.rb:11")])

    assert_equal [6], score.misses.map(&:rule)
    assert_equal [6], score.location_hits.map(&:rule)
    assert_empty score.false_positives
    assert_equal [9], score.relabelled.map(&:rule)
  end

  def test_a_whole_file_finding_is_not_a_location_hit
    small = DesignReview::Case.new(id: "example", kind: "true_positive", rule: 6, description: "", why: "",
                                   files: { "app/s.rb" => "x\n" * 20 }, expected: planted.expected, not_expected: [])
    score = DesignReview::Score.new(small, [finding(nil, "app/s.rb:1-20")])

    assert_empty score.location_hits
  end

  def test_flagging_a_near_miss_is_a_false_positive
    near_miss = kase(kind: "near_miss", not_expected: ["app/n.rb:3-20"])
    score = DesignReview::Score.new(near_miss, [finding(8, "app/n.rb:5-9"), finding(nil, "app/n.rb:5")])

    assert_equal 1, score.near_miss_flags.size
    assert_equal 1, score.to_h[:other_findings]
  end

  def test_tally_reports_precision_and_recall
    scores = [DesignReview::Score.new(planted, [finding(6, "app/s.rb:10"), finding(4, "app/t.rb:1")])]
    row = DesignReview::Tally.new(scores).row

    assert_equal [1, 1, 0], [row.tp, row.fp, row.miss]
    assert_in_delta 0.5, row.precision
    assert_in_delta 1.0, row.recall
  end
end
