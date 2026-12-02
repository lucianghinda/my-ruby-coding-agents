# frozen_string_literal: true

require_relative 'test_helper'

# Every case in here was a real defect found by a review panel reading the package
# after the first version passed its own tests. They are kept together because
# they share one lesson: the checks that broke were the ones whose rule was
# written as a regular expression over a single line of markdown, and the inputs
# that broke them were all ordinary — a table without outer pipes, a sentence that
# wrapped, a database key, a numbered appendix.
#
# Half are false positives, where the checker failed a correct document. Half are
# false negatives, where it passed a document the shape calls broken. The false
# negatives matter more: a checker that says "no errors" about a document with an
# untested requirement in it is worse than no checker, because it ends the search.
class RegressionsTest < Minitest::Test
  include ChangeSpecTestHelpers

  # --- false positives: the checker failed a correct document -------------

  def test_a_table_written_without_outer_pipes_is_still_a_table
    text = valid_spec
           .sub("| Id | Requirement | Where it comes from | How we tell it is met |\n|---|---|---|---|",
                "Id | Requirement | Where it comes from | How we tell it is met\n---|---|---|---")
    checks = check(text)

    refute_includes error_codes(checks), 'requirements-table-missing'
    assert_empty checks.errors, describe(checks)
  end

  def test_a_numbered_appendix_is_still_an_appendix
    checks = check(replace_once(valid_spec, '## Appendix — evidence', '## 12. Appendix — evidence'))

    refute_includes warning_codes(checks), 'missing-appendix'
    assert_empty checks.errors, describe(checks)
  end

  # A plain `---` rule under any sentence containing a pipe used to start a table
  # once outer pipes stopped being required.
  def test_a_horizontal_rule_under_a_sentence_with_a_pipe_is_not_a_table
    document = ChangeSpec::Document.new(<<~MD)
      ## 1. Summary and scope

      The command is `foo | bar`.

      ---
    MD

    assert_empty document.tables
  end

  def test_unknown_is_a_real_value_of_a_three_valued_condition
    checks = check(replace_once(valid_spec, '| 2 | yes | no | Allow the post. | R1 |',
                                '| 2 | yes | unknown | Allow the post. | R1 |'))

    refute_includes error_codes(checks), 'empty-cell'
  end

  def test_a_database_key_is_not_the_banned_phrase_keyed_off
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                'There is already a unique key on the account and billing period columns.'))

    refute_includes error_codes(checks), 'banned-word'
  end

  # Section 2 of the shape asks for "a ticket comment plus who wrote it", so
  # attribution has to survive the cross-reference check.
  def test_attributing_a_fact_to_a_person_is_not_a_cross_reference
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                'The cut-off day is as described by the finance lead.'))

    refute_includes error_codes(checks), 'self-reference'
  end

  def test_a_specified_validation_is_not_a_placeholder
    checks = check(replace_once(valid_spec, '- **Changes:** `app/services/billing/period_cut_off.rb` — new service.',
                                '- **Changes:** `app/services/billing/period_cut_off.rb` — new service. ' \
                                'It will add validation that the period start is the first of the month.'))

    refute_includes error_codes(checks), 'placeholder'
  end

  def test_a_vague_validation_is_still_a_placeholder
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                'One merge request. Add validation.'))

    assert_includes error_codes(checks), 'placeholder'
  end

  # The shape tells authors to keep an empty subsection's heading and write a
  # sentence. A change that creates nothing therefore has 4.1 with no table, and
  # the old positional fallback read the 4.2 Changed table as the list of new
  # objects — then demanded a public interface for every existing object in it.
  def test_a_change_that_creates_no_new_object_is_not_asked_for_an_interface
    text = replace_once(
      valid_spec,
      "| Object | File | Responsibility | Serves |\n|---|---|---|---|\n" \
      "| `Billing::PeriodCutOff` | `app/services/billing/period_cut_off.rb` | " \
      'Says whether a billing period is open for posting. | R1 |',
      'No new objects. The rule goes into the service that already accepts the charge.'
    )
    text = drop_the_new_object_from_the_call_tree(text)
    checks = check(text)

    refute_includes error_codes(checks), 'object-no-interface'
    assert_empty checks.errors, describe(checks)
  end

  def test_a_bullet_whose_citation_wrapped_onto_the_next_line_is_cited
    text = replace_once(
      valid_spec,
      '- Posting runs through the create service (`app/services/charges/create.rb:27`), which checks nothing about billing periods.',
      "- Posting runs through the create service, which checks nothing about billing periods\n  " \
      '(`app/services/charges/create.rb:27`).'
    )

    refute_includes warning_codes(check(text)), 'uncited-fact'
  end

  def test_an_open_entry_whose_owner_is_on_a_sub_bullet_has_an_owner
    text = replace_once(valid_spec, 'Refuse, reason `period_billed`.', 'OPEN-1')
    text = replace_once(text, "**Open questions**\n- none",
                        "**Open questions**\n- OPEN-1 — what does billed mean?\n" \
                        "  - **Owner:** the finance lead.\n" \
                        "  - We assume the invoice was sent.\n" \
                        '  - If that is wrong the refusal fires a day early.')

    refute_includes warning_codes(check(text)), 'open-no-owner'
    assert_empty check(text).errors, describe(check(text))
  end

  def test_a_decision_table_labelled_in_bold_rather_than_a_heading_is_found
    checks = check(replace_once(valid_spec, '#### T1 — may this account post into this billing period?',
                                '**T1 — may this account post into this billing period?**'))

    refute_includes error_codes(checks), 'unknown-table-reference'
    refute_includes warning_codes(checks), 'no-decision-table'
  end

  # --- false negatives: the checker passed a broken document --------------

  def test_a_requirement_named_only_in_deliberately_not_tested_is_not_tested
    text = replace_once(
      valid_spec,
      '| R1 | An account that pays by invoice cannot post a charge into a billed period. | request description, line 2 | ' \
      'Posting into a billed period is refused and writes no charge row. |',
      '| R1 | An account that pays by invoice cannot post a charge into a billed period. | request description, line 2 | ' \
      "Posting into a billed period is refused and writes no charge row. |\n" \
      '| R2 | The refusal names which rule stopped the post. | request description, line 3 | ' \
      'The refusal names the rule. |'
    )
    text = replace_once(text, '**D1 — the rule lives in a service** · serves R1',
                        '**D1 — the rule lives in a service** · serves R1, R2')
    text = replace_once(text, '- Two posts at once.', "- Nothing here relates to R2.\n- Two posts at once.")
    checks = check(text)

    assert_includes error_codes(checks), 'requirement-not-tested'
    refute_includes error_codes(checks), 'requirement-not-mapped'
  end

  def test_a_map_citing_a_case_that_does_not_exist_is_reported
    checks = check(replace_once(valid_spec, '| R1 | D1 | T1 rows 1, 2, 3 | C1, C2, C3 |',
                                '| R1 | D1 | T1 rows 1, 2, 3 | C1, C2, C9 |'))

    assert_includes error_codes(checks), 'unknown-case-reference'
  end

  def test_an_object_named_only_in_the_contract_table_has_no_interface_listing
    text = replace_once(valid_spec, '#### `Billing::PeriodCutOff` (new)', '#### The new service')
    text = replace_once(text, "```\nBilling::PeriodCutOff#open?", "```\nThe new service, #open?")
    text = replace_once(text, 'No existing contract changes.',
                        'No existing contract changes. Billing::PeriodCutOff is new, so it has no old contract.')
    checks = check(text)

    assert_includes error_codes(checks), 'object-no-interface'
  end

  def test_a_verify_label_with_nothing_after_it_is_reported
    checks = check(replace_once(valid_spec,
                                '- **Verify in production:** nothing yet. This piece has no caller.',
                                '- **Verify in production:**'))

    assert_includes error_codes(checks), 'piece-no-verify'
    assert_match(/nothing after it/, checks.errors.map(&:message).join)
  end

  def test_an_open_entry_with_only_an_owner_is_incomplete
    text = replace_once(valid_spec, 'Refuse, reason `period_billed`.', 'OPEN-1')
    text = replace_once(text, "**Open questions**\n- none",
                        "**Open questions**\n- OPEN-1 — what does billed mean? **Owner:** the finance lead.")
    codes = warning_codes(check(text))

    assert_includes codes, 'open-no-assumption'
    assert_includes codes, 'open-no-cost'
    refute_includes codes, 'open-no-owner'
  end

  # Everything in this package is hard-wrapped at about 100 columns, so a rule that
  # only sees one physical line at a time can never fire on a real document.
  def test_a_long_sentence_wrapped_across_lines_still_warns
    wrapped = (1..30).map { |n| "word#{n}" }.each_slice(10).map { |group| group.join(' ') }.join("\n")
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                "#{wrapped}."))

    assert_includes warning_codes(checks), 'long-sentence'
    assert_match(/30 words/, checks.warnings.map(&:message).join)
  end

  def test_a_cross_reference_to_a_section_number_is_reported
    checks = check(replace_once(valid_spec, '- **Changes:** `app/services/billing/period_cut_off.rb` — new service.',
                                '- **Changes:** `app/services/billing/period_cut_off.rb` — new service, ' \
                                'interface as in section 5.1.'))

    assert_includes error_codes(checks), 'self-reference'
  end

  def test_section_4_tables_under_unlabelled_headings_are_reported
    text = replace_once(valid_spec, '### 4.1 Created', '### The one we add')
    text = replace_once(text, '### 4.2 Changed', '### The one we touch')

    assert_includes warning_codes(check(text)), 'objects-tables-unlabelled'
  end

  # --- found by a second review, after the first round of fixes -----------

  # The first fix anchored the created and changed tables on their subsection
  # heading. It worked for `### 4.1 Created` and broke for `**4.1 Created**`, which
  # nothing forbids: the sentence under an empty 4.1 was collected into the 4.2
  # table's label, the label then matched both patterns, and the 4.2 table was
  # checked as the list of new objects again.
  def test_bold_subsection_labels_do_not_make_the_changed_table_the_created_one
    text = valid_spec
           .gsub('### 4.1 Created', '**4.1 Created**')
           .gsub('### 4.2 Changed', '**4.2 Changed**')
           .gsub('### 4.3 Deleted', '**4.3 Deleted**')
    text = replace_once(
      text,
      "| Object | File | Responsibility | Serves |\n|---|---|---|---|\n" \
      "| `Billing::PeriodCutOff` | `app/services/billing/period_cut_off.rb` | " \
      'Says whether a billing period is open for posting. | R1 |',
      'Nothing new is created.'
    )
    text = drop_the_new_object_from_the_call_tree(text)
    checks = check(text)

    refute_includes error_codes(checks), 'object-no-interface'
    assert_empty checks.errors, describe(checks)
  end

  def test_a_decision_table_labelled_in_bold_is_still_found_when_a_caption_sits_between
    checks = check(replace_once(valid_spec, '#### T1 — may this account post into this billing period?',
                                '**T1 — may this account post into this billing period?**'))

    refute_includes warning_codes(checks), 'no-decision-table'
    assert_empty checks.errors, describe(checks)
  end

  def test_a_specified_validation_split_across_two_lines_is_not_a_placeholder
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                "We also add validation\nthat the period start is the first of the month."))

    refute_includes error_codes(checks), 'placeholder'
  end

  def test_a_cross_reference_split_across_two_lines_is_still_reported
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                "The rule is as described\nabove in the decision list."))

    assert_includes error_codes(checks), 'self-reference'
  end

  # Accepting `unknown` as a cell value has to stop at the two columns that exist
  # to carry a verdict.
  def test_unknown_is_not_an_answer_to_whether_the_contract_changed
    checks = check(replace_once(valid_spec, 'Refuses the charge when the billing period is closed. | no |',
                                'Refuses the charge when the billing period is closed. | unknown |'))

    assert_includes error_codes(checks), 'contract-not-answered'
  end

  def test_unknown_is_not_an_answer_to_the_strength_question
    checks = check(replace_once(valid_spec, '| pays by invoice, billing period not billed | posting succeeds | R1 | yes |',
                                '| pays by invoice, billing period not billed | posting succeeds | R1 | unknown |'))

    assert_includes error_codes(checks), 'case-strength-not-answered'
  end

  def test_an_open_id_is_an_acceptable_contract_answer
    text = replace_once(valid_spec, 'Refuses the charge when the billing period is closed. | no |',
                        'Refuses the charge when the billing period is closed. | OPEN-1 |')
    text = replace_once(text, "**Open questions**\n- none",
                        "**Open questions**\n- OPEN-1 — does the bulk path rescue this? **Owner:** the " \
                        'platform team. We assume it does. If that is wrong the bulk job crashes.')

    assert_empty check(text).errors, describe(check(text))
  end

  # --- the guard that stops the code list drifting ------------------------

  def test_an_undeclared_finding_code_raises
    checks = ChangeSpec::Checks.new(ChangeSpec::Document.new(''))

    error = assert_raises(ArgumentError) { checks.send(:error, 'not-a-real-code', 1, 'x') }
    assert_match(/undeclared error code/, error.message)
  end
end
