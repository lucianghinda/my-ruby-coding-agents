# frozen_string_literal: true

require_relative 'test_helper'

class ChecksTest < Minitest::Test
  include ChangeSpecTestHelpers

  def test_the_valid_fixture_produces_nothing
    checks = check(valid_spec)

    assert_empty checks.findings, describe(checks)
  end

  def test_stats_report_what_the_document_contains
    stats = check(valid_spec).stats

    assert_equal 1, stats[:requirements]
    assert_equal 1, stats[:objects_created]
    assert_equal 1, stats[:objects_changed]
    assert_equal 1, stats[:decision_tables]
    assert_equal 3, stats[:test_cases]
    assert_equal 2, stats[:pieces]
    assert_equal 0, stats[:open_ids]
  end

  # --- shape and header --------------------------------------------------

  def test_a_missing_section_is_reported
    checks = check(replace_once(valid_spec, '## 3. What exists today', '## What we already know'))

    assert_includes error_codes(checks), 'missing-section'
    assert_match(/section 3/, checks.errors.first.message)
  end

  def test_sections_out_of_order_are_reported
    checks = check(replace_once(valid_spec, '## 3. What exists today', '## 9. What exists today'))

    assert_includes error_codes(checks), 'section-order'
  end

  def test_a_section_titled_something_else_is_a_warning_not_an_error
    checks = check(replace_once(valid_spec, '## 7. Main logic', '## 7. How it runs'))

    assert_includes warning_codes(checks), 'section-title'
    assert_empty checks.errors, describe(checks)
  end

  def test_a_missing_appendix_is_a_warning
    checks = check(replace_once(valid_spec, '## Appendix — evidence', '## Notes'))

    assert_includes warning_codes(checks), 'missing-appendix'
  end

  def test_a_missing_title_is_reported
    checks = check(replace_once(valid_spec, "# Period cut-off — change spec\n", ''))

    assert_includes error_codes(checks), 'missing-title'
  end

  def test_a_missing_header_line_is_reported
    checks = check(replace_once(valid_spec, "**Requirements:** 1, of which 0 still OPEN\n", ''))

    assert_includes error_codes(checks), 'header-missing'
  end

  # Leaving it blank is the failure mode the implementation-plan skill hit: a plan
  # that was never reviewed reads exactly like one that was.
  def test_a_blank_reviewed_by_is_reported
    checks = check(replace_once(valid_spec, '**Reviewed by:** self-check only', '**Reviewed by:**'))

    assert_includes error_codes(checks), 'reviewed-by-blank'
  end

  # --- budgets -----------------------------------------------------------

  def test_prose_over_the_budget_is_reported
    checks = check(valid_spec, prose_budget: 10)

    assert_includes error_codes(checks), 'prose-over-budget'
    assert_match(/515 words/, checks.errors.map(&:message).join)
  end

  def test_tables_and_code_do_not_count_towards_the_prose_budget
    with_table = replace_once(valid_spec, '## 11. Rollout and undo',
                              "## 11. Rollout and undo\n\n| a | b |\n|---|---|\n| one two three four five six | seven eight nine ten |\n")

    assert_equal check(valid_spec).stats[:prose_words], check(with_table).stats[:prose_words]
  end

  # --- the plain-words summary -------------------------------------------

  def test_a_missing_plain_words_block_is_reported
    checks = check(replace_once(valid_spec, '### 1.1 In plain words', '### Overview'))

    assert_includes error_codes(checks), 'summary-missing'
  end

  def test_a_summary_over_the_budget_is_reported
    checks = check(valid_spec, summary_budget: 20)

    assert_includes error_codes(checks), 'summary-over-budget'
  end

  def test_a_class_name_in_the_summary_is_reported
    checks = check(replace_once(valid_spec, 'Two pieces of work.',
                                'Two pieces of work in Billing::PeriodCutOff.'))

    assert_includes error_codes(checks), 'code-in-summary'
  end

  def test_a_file_path_in_the_summary_is_reported
    checks = check(replace_once(valid_spec, 'Two pieces of work.',
                                'Two pieces of work in app/services/billing/period_cut_off.rb.'))

    assert_includes error_codes(checks), 'code-in-summary'
  end

  def test_a_code_block_in_the_summary_is_reported
    checks = check(replace_once(valid_spec, "### 1.2 Scope", "```\nsome code\n```\n\n### 1.2 Scope"))

    assert_includes error_codes(checks), 'code-in-summary'
  end

  def test_a_summary_missing_one_of_its_five_questions_is_a_warning
    checks = check(replace_once(valid_spec, '**What is the risk if we get it wrong?**', '**Risk**'))

    assert_includes warning_codes(checks), 'summary-question'
    assert_empty checks.errors, describe(checks)
  end

  # --- tables ------------------------------------------------------------

  def test_an_empty_cell_is_reported
    checks = check(replace_once(valid_spec, '| 2 | yes | no | Allow the post. | R1 |',
                                '| 2 | yes |  | Allow the post. | R1 |'))

    assert_includes error_codes(checks), 'empty-cell'
    assert_match(/"Period billed\?" is empty/, checks.errors.map(&:message).join)
  end

  def test_a_dash_counts_as_an_empty_cell
    checks = check(replace_once(valid_spec, '| 2 | yes | no | Allow the post. | R1 |',
                                '| 2 | yes | — | Allow the post. | R1 |'))

    assert_includes error_codes(checks), 'empty-cell'
  end

  def test_a_bare_not_applicable_counts_as_an_empty_cell
    checks = check(replace_once(valid_spec, '| 2 | yes | no | Allow the post. | R1 |',
                                '| 2 | yes | n/a | Allow the post. | R1 |'))

    assert_includes error_codes(checks), 'empty-cell'
  end

  def test_a_table_with_no_rows_is_a_warning
    checks = check(replace_once(valid_spec, 'Nothing is deleted.', "| Object | Why |\n|---|---|"))

    assert_includes warning_codes(checks), 'table-empty'
  end

  # Deleting the cell used to be a way round every "this column is never blank"
# rule in the shape: a short row produced only a warning about the count.
  def test_a_row_missing_its_last_cell_is_an_empty_cell_error
    checks = check(replace_once(valid_spec, '| 2 | yes | no | Allow the post. | R1 |',
                                '| 2 | yes | no | Allow the post. |'))

    assert_includes error_codes(checks), 'empty-cell'
    assert_match(/"Requirement" has no cell at all/, checks.errors.map(&:message).join)
  end

  def test_a_row_with_more_cells_than_the_header_is_a_warning
    checks = check(replace_once(valid_spec, '| 2 | yes | no | Allow the post. | R1 |',
                                '| 2 | yes | no | Allow the post. | R1 | extra |'))

    assert_includes warning_codes(checks), 'table-row-columns'
  end

  # --- OPEN ids ----------------------------------------------------------

  def test_an_open_id_with_no_entry_in_section_10_is_reported
    checks = check(replace_once(valid_spec, 'Refuse, reason `period_billed`.', 'OPEN-1'))

    assert_includes error_codes(checks), 'open-unanswered'
  end

  def test_an_open_id_that_is_answered_is_accepted
    text = replace_once(valid_spec, 'Refuse, reason `period_billed`.', 'OPEN-1')
    text = replace_once(text, "**Open questions**\n- none",
                        "**Open questions**\n- OPEN-1 — what does billed mean? **Owner:** the finance lead. " \
                        'We assume the invoice was sent. If wrong, the refusal fires a day early.')
    checks = check(text)

    assert_empty checks.errors, describe(checks)
    assert_equal 1, checks.stats[:open_ids]
  end

  def test_an_open_id_nothing_depends_on_is_a_warning
    checks = check(replace_once(valid_spec, "**Open questions**\n- none",
                                "**Open questions**\n- OPEN-9 — an old question. **Owner:** nobody."))

    assert_includes warning_codes(checks), 'open-unused'
  end

  def test_an_open_id_with_no_owner_is_a_warning
    text = replace_once(valid_spec, 'Refuse, reason `period_billed`.', 'OPEN-1')
    text = replace_once(text, "**Open questions**\n- none",
                        "**Open questions**\n- OPEN-1 — what does billed mean?")

    assert_includes warning_codes(check(text)), 'open-no-owner'
  end

  # --- requirements ------------------------------------------------------

  def test_a_requirement_with_no_decision_and_no_test_is_reported
    checks = check(replace_once(valid_spec, '| R1 | An account that pays by invoice',
                                '| R7 | An account that pays by invoice'))

    assert_includes error_codes(checks), 'requirement-not-mapped'
    assert_includes error_codes(checks), 'requirement-not-tested'
  end

  def test_a_requirement_missing_only_from_the_case_table_is_reported
    checks = check(valid_spec.gsub('| R1 | yes', '| R9 | yes'))

    assert_includes error_codes(checks), 'requirement-not-tested'
    refute_includes error_codes(checks), 'requirement-not-mapped'
  end

  def test_a_requirement_id_used_but_never_defined_is_reported
    checks = check(replace_once(valid_spec, '| R1 | D1 | T1 rows 1, 2, 3 | C1, C2, C3 |',
                                "| R1 | D1 | T1 rows 1, 2, 3 | C1, C2, C3 |\n| R4 | D1 | T1 row 1 | C1 |"))

    assert_includes error_codes(checks), 'requirement-unknown'
  end

  def test_a_duplicate_requirement_id_is_reported
    checks = check(replace_once(valid_spec, '| R1 | An account that pays by invoice cannot post a charge into a billed period. | request description, line 2 | Posting into a billed period is refused and writes no charge row. |',
                                "| R1 | An account that pays by invoice cannot post a charge into a billed period. | request description, line 2 | Posting into a billed period is refused and writes no charge row. |\n| R1 | A second rule with the same id. | request description, line 3 | It is refused. |"))

    assert_includes error_codes(checks), 'requirement-duplicate'
  end

  def test_a_missing_requirement_table_is_reported
    checks = check(replace_once(valid_spec, '| R1 | An account that pays by invoice', '| 1 | An account that pays by invoice'))

    assert_includes error_codes(checks), 'requirements-table-missing'
  end

  # --- objects and interfaces -------------------------------------------

  def test_a_new_object_with_no_interface_is_reported
    checks = check(replace_once(valid_spec, '| `Billing::PeriodCutOff` | `app/services/billing/period_cut_off.rb`',
                                '| `Billing::PeriodWindow` | `app/services/billing/period_window.rb`'))

    assert_includes error_codes(checks), 'object-no-interface'
    assert_match(/Billing::PeriodWindow/, checks.errors.map(&:message).join)
  end

  def test_a_changed_objects_table_with_no_contract_column_is_reported
    checks = check(replace_once(valid_spec, '| Object | File:line | What changes | Public interface change? |',
                                '| Object | File:line | What changes | Notes |'))

    assert_includes error_codes(checks), 'contract-column-missing'
  end

  def test_a_contract_change_with_no_detail_in_section_5_is_reported
    checks = check(replace_once(valid_spec, 'Refuses the charge when the billing period is closed. | no |',
                                'Refuses the charge when the billing period is closed. | yes — a new failure mode |'))

    assert_includes error_codes(checks), 'contract-not-detailed'
  end

  # --- decisions ---------------------------------------------------------

  def test_a_decision_table_over_twelve_rows_is_reported
    extra = (4..16).map { |n| "| #{n} | yes | no | Allow the post. | R1 |" }.join("\n")
    checks = check(replace_once(valid_spec, '| 3 | yes | yes | Refuse, reason `period_billed`. | R1 |',
                                "| 3 | yes | yes | Refuse, reason `period_billed`. | R1 |\n#{extra}"))

    assert_includes error_codes(checks), 'table-too-long'
  end

  def test_a_document_with_no_decision_table_is_a_warning
    checks = check(replace_once(valid_spec, '#### T1 — may this account post into this billing period?',
                                '#### May this account post into this billing period?'))

    assert_includes warning_codes(checks), 'no-decision-table'
  end

  def test_a_decision_table_no_test_case_mentions_is_a_warning
    checks = check(replace_once(valid_spec, '- T1 rows 1, 2 and 3 are covered by C1, C2 and C3.',
                                '- Rows 1, 2 and 3 are covered by C1, C2 and C3.'))

    assert_includes warning_codes(checks), 'table-not-covered'
  end

  # --- the call tree ------------------------------------------------------

  NEW_OBJECT_NODE = "    ├── Billing::PeriodCutOff#open?          NEW\n"

  def test_a_document_with_no_call_tree_is_reported
    checks = check(replace_once(valid_spec, '### 7.1 Call tree', '### 7.1 How it hangs together'))

    assert_includes error_codes(checks), 'call-tree-missing'
  end

  def test_a_call_tree_subsection_with_no_block_in_it_is_reported
    tree = valid_spec[/```\nApi::V2::Charges#create.*?```\n/m]

    refute_nil tree, 'the fixture no longer has a call tree block'

    checks = check(valid_spec.sub(tree, "The request reaches the create service.\n"))

    assert_includes error_codes(checks), 'call-tree-missing'
  end

  def test_a_call_that_carries_no_marking_is_reported
    checks = check(replace_once(valid_spec, '    └── Charge#save!                         unchanged',
                                '    └── Charge#save!'))

    assert_includes error_codes(checks), 'call-tree-unmarked'
    assert_match(/Charge#save!/, checks.errors.map(&:message).join)
  end

  def test_a_comment_line_in_the_call_tree_needs_no_marking
    checks = check(replace_once(valid_spec, '    └── Charge#save!                         unchanged',
                                "    # the bulk preview asks the same object\n    └── Charge#save!                         unchanged"))

    refute_includes error_codes(checks), 'call-tree-unmarked'
  end

  def test_a_call_marked_new_that_section_four_does_not_create_is_reported
    checks = check(replace_once(valid_spec, NEW_OBJECT_NODE,
                                "    ├── Billing::PeriodOpen#open?            NEW\n"))

    assert_includes error_codes(checks), 'call-tree-marking'
    assert_match(/Billing::PeriodOpen is marked NEW/, checks.errors.map(&:message).join)
  end

  def test_a_call_marked_changed_that_section_four_does_not_change_is_reported
    checks = check(replace_once(valid_spec, '    └── Charge#save!                         unchanged',
                                '    └── Charge#save!                         CHANGED'))

    assert_includes error_codes(checks), 'call-tree-marking'
    assert_match(/Charge is marked CHANGED/, checks.errors.map(&:message).join)
  end

  def test_an_object_section_four_creates_marked_unchanged_is_reported
    checks = check(replace_once(valid_spec, NEW_OBJECT_NODE,
                                "    ├── Billing::PeriodCutOff#open?          unchanged\n"))

    assert_includes error_codes(checks), 'call-tree-marking'
    assert_match(/marked unchanged in the call tree and section 4 creates it/,
                 checks.errors.map(&:message).join)
  end

  def test_an_object_section_four_changes_marked_unchanged_is_reported
    checks = check(replace_once(valid_spec, '└── Charges::Create#call                     CHANGED',
                                '└── Charges::Create#call                     unchanged'))

    assert_includes error_codes(checks), 'call-tree-marking'
    assert_match(/section 4 changes it/, checks.errors.map(&:message).join)
  end

  def test_an_object_the_call_tree_never_reaches_is_reported
    checks = check(replace_once(valid_spec, NEW_OBJECT_NODE,
                                "    ├── Invoice#reload                       unchanged\n"))

    assert_includes error_codes(checks), 'object-not-in-call-tree'
    assert_match(/Billing::PeriodCutOff is created or changed/, checks.errors.map(&:message).join)
  end

  # The third case in the reference: the object is genuinely reached another way,
  # and the author says so in a line under the tree instead of drawing a caller.
  def test_an_object_named_in_a_line_under_the_tree_counts_as_reached
    text = replace_once(valid_spec, NEW_OBJECT_NODE, '')
    text = replace_once(text, '### 7.2 Scenario traces',
                        "Billing::PeriodCutOff is built by the bulk preview, which is not on this path.\n\n" \
                        '### 7.2 Scenario traces')
    checks = check(text)

    refute_includes error_codes(checks), 'object-not-in-call-tree'
  end

  # Writing the namespace on every node makes a wide tree unreadable, so the short
  # form has to name the same object as the fully qualified one in section 4.
  def test_the_short_form_of_a_namespaced_object_is_the_same_object
    checks = check(replace_once(valid_spec, NEW_OBJECT_NODE,
                                "    ├── PeriodCutOff#open?                   NEW\n"))

    assert_empty checks.errors, describe(checks)
  end

  def test_a_call_tree_over_thirty_lines_is_reported
    filler = (1..30).map { |n| "    ├── Thing#{n}#call                        unchanged" }.join("\n")
    checks = check(replace_once(valid_spec, NEW_OBJECT_NODE, "#{filler}\n#{NEW_OBJECT_NODE}"))

    assert_includes error_codes(checks), 'call-tree-too-long'
  end

  # --- the scenario traces ------------------------------------------------

  S1_LABEL = '**S1 — the account does not pay by invoice** (T1 row 1, proved by C1)'

  S1_DIAGRAM = <<~MERMAID.chomp
    ```mermaid
    sequenceDiagram
        participant A as Api::V2::Charges
        participant S as Charges::Create
        participant W as Billing::PeriodCutOff
        A->>S: call
        S->>W: open?
        W-->>S: true, the setting is off
        S-->>A: the saved charge
    ```
  MERMAID

  def test_a_document_with_no_scenario_traces_is_reported
    checks = check(replace_once(valid_spec, '### 7.2 Scenario traces', '### 7.2 What happens'))

    assert_includes error_codes(checks), 'scenarios-missing'
  end

  def test_a_scenario_subsection_with_no_scenario_in_it_is_reported
    text = replace_once(valid_spec, S1_LABEL, 'The first case:')
    text = replace_once(text, '**S2 — the billing period is already billed** (T1 rows 2 and 3, proved by C2 and C3)',
                        'The second case:')
    checks = check(text)

    assert_includes error_codes(checks), 'scenarios-missing'
  end

  def test_a_scenario_that_names_no_decision_table_row_is_reported
    checks = check(replace_once(valid_spec, S1_LABEL,
                                '**S1 — the account does not pay by invoice** (proved by C1)'))

    assert_includes error_codes(checks), 'scenario-untraced'
    assert_match(/S1 names no decision-table row/, checks.errors.map(&:message).join)
  end

  def test_a_scenario_that_names_no_test_case_is_reported
    checks = check(replace_once(valid_spec, S1_LABEL,
                                '**S1 — the account does not pay by invoice** (T1 row 1)'))

    assert_includes error_codes(checks), 'scenario-untraced'
    assert_match(/S1 names no test case/, checks.errors.map(&:message).join)
  end

  def test_a_scenario_naming_a_case_that_does_not_exist_is_reported
    checks = check(replace_once(valid_spec, S1_LABEL,
                                '**S1 — the account does not pay by invoice** (T1 row 1, proved by C9)'))

    assert_includes error_codes(checks), 'unknown-case-reference'
  end

  def test_a_scenario_with_no_diagram_under_it_is_reported
    checks = check(replace_once(valid_spec, S1_DIAGRAM, 'Nothing is drawn for this one yet.'))

    assert_includes error_codes(checks), 'scenario-no-diagram'
    assert_match(/S1 has no diagram/, checks.errors.map(&:message).join)
  end

  def test_a_diagram_that_is_not_marked_as_mermaid_is_a_warning
    checks = check(replace_once(valid_spec, S1_DIAGRAM, "```\nsequenceDiagram\n    A->>S: call\n```"))

    assert_includes warning_codes(checks), 'scenario-diagram-not-mermaid'
    refute_includes error_codes(checks), 'scenario-no-diagram'
  end

  def test_a_scenario_diagram_over_twenty_lines_is_reported
    steps = (1..21).map { |n| "    A->>S: step #{n}" }.join("\n")
    checks = check(replace_once(valid_spec, S1_DIAGRAM, "```mermaid\nsequenceDiagram\n#{steps}\n```"))

    assert_includes error_codes(checks), 'scenario-diagram-too-long'
  end

  def test_more_than_eight_scenarios_is_reported
    extra = (3..10).map do |n|
      "**S#{n} — another path** (T1 row 1, proved by C1)\n\n" \
        "```mermaid\nsequenceDiagram\n    A->>S: call\n```\n"
    end.join("\n")
    checks = check(replace_once(valid_spec, '### 7.3 Pseudocode', "#{extra}\n### 7.3 Pseudocode"))

    assert_includes error_codes(checks), 'scenarios-too-many'
  end

  def test_a_decision_table_no_scenario_walks_is_a_warning
    text = replace_once(valid_spec, S1_LABEL,
                        '**S1 — the account does not pay by invoice** (proved by C1)')
    text = replace_once(text, '**S2 — the billing period is already billed** (T1 rows 2 and 3, proved by C2 and C3)',
                        '**S2 — the billing period is already billed** (proved by C2 and C3)')
    checks = check(text)

    assert_includes warning_codes(checks), 'table-not-in-scenario'
  end

  # Section 7 now holds four fenced blocks in a document that is entirely correct.
  # Counting them all against the three-block pseudocode cap failed every document
  # that drew its call flow.
  def test_the_call_tree_and_the_diagrams_are_not_counted_as_pseudocode
    doc = ChangeSpec::Document.new(valid_spec)

    assert_equal 4, doc.code_blocks_within(doc.section(7)).size
    refute_includes error_codes(check(valid_spec)), 'pseudocode-too-many'
  end

  # --- pseudocode --------------------------------------------------------

  def test_pseudocode_naming_a_table_that_does_not_exist_is_reported
    checks = check(replace_once(valid_spec, '# T1 row 1', '# T9 row 1'))

    assert_includes error_codes(checks), 'unknown-table-reference'
  end

  def test_too_many_pseudocode_blocks_is_reported
    extra = (1..3).map { |n| "```\nblock #{n}\n```" }.join("\n\n")
    checks = check(replace_once(valid_spec, '## 8. Test cases', "#{extra}\n\n## 8. Test cases"))

    assert_includes error_codes(checks), 'pseudocode-too-many'
  end

  def test_a_pseudocode_block_over_twenty_five_lines_is_reported
    filler = (1..30).map { |n| "  line #{n}" }.join("\n")
    checks = check(replace_once(valid_spec, '  true                                        # T1 row 2',
                                "  true                                        # T1 row 2\n#{filler}"))

    assert_includes error_codes(checks), 'pseudocode-too-long'
  end

  def test_an_interface_listing_over_fifteen_lines_is_reported
    filler = (1..10).map { |n| "#extra_#{n}      -> String" }.join("\n")
    checks = check(replace_once(valid_spec, 'private: #billed?', "#{filler}\nprivate: #billed?"))

    assert_includes error_codes(checks), 'interface-too-long'
  end

  # --- test cases --------------------------------------------------------

  def test_a_case_a_wrong_implementation_would_also_pass_is_reported
    checks = check(replace_once(valid_spec, '| pays by invoice, billing period not billed | posting succeeds | R1 | yes |',
                                '| pays by invoice, billing period not billed | posting succeeds | R1 | no |'))

    assert_includes error_codes(checks), 'weak-case'
    assert_match(/C2/, checks.errors.map(&:message).join)
  end

  def test_a_case_table_without_the_strength_column_is_reported
    checks = check(replace_once(valid_spec, '| Requirement | Would a wrong implementation fail it? |',
                                '| Requirement | Notes |'))

    assert_includes error_codes(checks), 'case-table-missing'
  end

  # --- build order -------------------------------------------------------

  def test_a_piece_with_no_verify_step_is_reported
    checks = check(replace_once(valid_spec,
                                "- **Verify in production:** nothing yet. This piece has no caller.\n", ''))

    assert_includes error_codes(checks), 'piece-no-verify'
    assert_match(/Verify in production/, checks.errors.map(&:message).join)
  end

  def test_a_build_order_with_no_pieces_is_reported
    checks = check(valid_spec.gsub('### Piece', '#### Piece'))

    assert_includes error_codes(checks), 'pieces-missing'
  end

  # --- language ----------------------------------------------------------

  def test_a_placeholder_phrase_is_reported
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                'Handle the edge cases at deploy time.'))

    assert_includes error_codes(checks), 'placeholder'
  end

  def test_a_self_reference_is_reported
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                'Same as the section above.'))

    assert_includes error_codes(checks), 'self-reference'
  end

  def test_a_banned_word_is_reported
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                'The refusal is keyed off the billing flag.'))

    assert_includes error_codes(checks), 'banned-word'
  end

  def test_jargon_is_a_warning
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                'One merge request. The rollout is robust.'))

    assert_includes warning_codes(checks), 'jargon'
    assert_empty checks.errors, describe(checks)
  end

  def test_a_long_sentence_is_a_warning
    long = (1..30).map { |n| "word#{n}" }.join(' ')
    checks = check(replace_once(valid_spec, 'Nothing special — one merge request, no migration, no flag.',
                                "#{long}."))

    assert_includes warning_codes(checks), 'long-sentence'
  end

  def test_a_fact_about_existing_code_with_no_citation_is_a_warning
    checks = check(replace_once(valid_spec,
                                '- Posting runs through the create service (`app/services/charges/create.rb:27`), which checks nothing about billing periods.',
                                '- Posting runs through the create service, which checks nothing about billing periods.'))

    assert_includes warning_codes(checks), 'uncited-fact'
  end

  def test_too_many_facts_in_section_3_is_a_warning
    extra = (1..6).map { |n| "- Another fact number #{n} (`app/models/account.rb:#{n}`)." }.join("\n")
    checks = check(replace_once(valid_spec, '## 4. Objects', "#{extra}\n\n## 4. Objects"))

    assert_includes warning_codes(checks), 'exists-today-too-long'
  end

  def test_a_document_with_no_citation_at_all_is_a_warning
    checks = check(<<~MD)
      # Something — change spec

      **Repo:** example-app · **Date:** 2026-08-17
      **Reviewed by:** self-check only
      **Prose words:** 4 / 1200
      **Requirements:** 0
    MD

    assert_includes warning_codes(checks), 'no-citations'
  end

  def test_a_document_with_no_repository_is_not_asked_for_citations
    checks = check(<<~MD)
      # Something — change spec

      **Repo:** none — new service · **Date:** 2026-08-17
      **Reviewed by:** self-check only
      **Prose words:** 4 / 1200
      **Requirements:** 0
    MD

    refute_includes warning_codes(checks), 'no-citations'
  end
end
