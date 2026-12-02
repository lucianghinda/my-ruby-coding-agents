# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../scripts/lib', __dir__)

require 'minitest/autorun'
require 'change_spec/checks'

module ChangeSpecTestHelpers
  # A complete document that passes every check. Each test breaks exactly one
  # thing in it and asserts that the one thing is reported.
  #
  # It is written out in full rather than assembled from parts because the checks
  # are almost all cross-references between sections, and a fixture built from
  # independent fragments cannot exercise those. When this fixture stops producing
  # zero findings, either a check gained a rule the document shape does not
  # describe, or the shape changed and this has to change with it.
  VALID = <<~'MARKDOWN'
    # Period cut-off — change spec

    **Repo:** example-app · **Base:** origin/main @ abc123def456 · **Date:** 2026-08-17
    **Reviewed by:** self-check only
    **Prose words:** 240 / 1200
    **Requirements:** 1, of which 0 still OPEN

    ## 1. Summary and scope

    ### 1.1 In plain words

    **What is the problem?**
    Accounts that pay by invoice can post charges into a billing period we have already billed. Finance then fixes it
    by hand. It happened eleven times last month.

    **What are we going to do about it?**
    Check whether the billing period is still open before a charge is accepted. Refuse the charge when the billing period
    is closed, and say why.

    **Who will notice the difference, and what will they see?**
    Account owners who pay by invoice. They get a clear refusal instead of a charge finance has to undo.

    **What is the risk if we get it wrong?**
    Refusing a billing period that is still open. That blocks real work, so the check allows the post when it
    cannot tell.

    **How big is it?**
    Two pieces of work. No database change and no feature flag. About one day.

    ### 1.2 Scope

    **In scope:** the posting path.

    **Out of scope:**
    - The monthly statement — it reads the same data and needs its own decision table.

    ## 2. Requirements

    | Id | Requirement | Where it comes from | How we tell it is met |
    |---|---|---|---|
    | R1 | An account that pays by invoice cannot post a charge into a billed period. | request description, line 2 | Posting into a billed period is refused and writes no charge row. |

    ## 3. What exists today

    - Posting runs through the create service (`app/services/charges/create.rb:27`), which checks nothing about billing periods.

    ## 4. Objects

    ### 4.1 Created

    | Object | File | Responsibility | Serves |
    |---|---|---|---|
    | `Billing::PeriodCutOff` | `app/services/billing/period_cut_off.rb` | Says whether a billing period is open for posting. | R1 |

    ### 4.2 Changed

    | Object | File:line | What changes | Public interface change? |
    |---|---|---|---|
    | `Charges::Create` | `app/services/charges/create.rb:27` | Refuses the charge when the billing period is closed. | no |

    ### 4.3 Deleted

    Nothing is deleted.

    ## 5. Interfaces

    ### 5.1 Public interface of each new object

    #### `Billing::PeriodCutOff` (new)

    ```
    new(account:, period_start:)
      account:       Account, required
      period_start:  Date, required, must be the first day of a month

    #open?          -> true | false
    #closed_reason  -> String, or nil when the billing period is open

    attr_reader :account, :period_start
    private: #billed?
    ```

    ### 5.2 Contract changes to existing objects

    No existing contract changes.

    ## 6. Decisions

    ### 6.1 The decision list

    **D1 — the rule lives in a service** · serves R1

    - **Chosen:** a service the posting path calls.
    - **Rejected:** a validation on the charge record, because the rule runs before that record exists.
    - **Flips if:** the bulk preview is dropped from scope.

    ### 6.2 Decision tables

    #### T1 — may this account post into this billing period?

    4 combinations, 3 rows after collapsing.

    | # | Pays by invoice? | Period billed? | Action | Requirement |
    |---|---|---|---|---|
    | 1 | no | any | Allow the post. | R1 |
    | 2 | yes | no | Allow the post. | R1 |
    | 3 | yes | yes | Refuse, reason `period_billed`. | R1 |

    ### 6.3 Requirements, decisions and tests

    | Requirement | Decisions | Decision-table rows | Test cases |
    |---|---|---|---|
    | R1 | D1 | T1 rows 1, 2, 3 | C1, C2, C3 |

    ## 7. Main logic and call flow

    ### 7.1 Call tree

    Entry point: an account owner posts a charge from the customer portal.

    ```
    Api::V2::Charges#create                      unchanged
    └── Charges::Create#call                     CHANGED
        ├── Billing::PeriodCutOff#open?          NEW
        │   └── Invoice#sent_at                  unchanged
        └── Charge#save!                         unchanged
    ```

    ### 7.2 Scenario traces

    **S1 — the account does not pay by invoice** (T1 row 1, proved by C1)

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

    **S2 — the billing period is already billed** (T1 rows 2 and 3, proved by C2 and C3)

    ```mermaid
    sequenceDiagram
        participant A as Api::V2::Charges
        participant S as Charges::Create
        participant W as Billing::PeriodCutOff
        A->>S: call
        S->>W: open?
        W-->>S: false, the invoice is sent
        S--xA: refused with reason period_billed, no charge row
    ```

    ### 7.3 Pseudocode

    ```
    Billing::PeriodCutOff#open?

      return true unless account.pays_by_invoice? # T1 row 1
      return false if billed?                     # T1 row 3, reason period_billed
      true                                        # T1 row 2
    ```

    ## 8. Test cases

    ### 8.1 The cases

    | Id | What it proves | Level | Given | Expect | Requirement | Would a wrong implementation fail it? |
    |---|---|---|---|---|---|---|
    | C1 | An account that does not pay by invoice is unaffected. | unit | pays by card, billing period billed | posting succeeds | R1 | yes — a guard that ignores the setting blocks this |
    | C2 | An open period accepts a post. | unit | pays by invoice, billing period not billed | posting succeeds | R1 | yes |
    | C3 | A billed period is refused. | request | pays by invoice, billing period billed | 422, reason `period_billed`, no charge row | R1 | yes |

    ### 8.2 Coverage against the decision tables

    - T1 rows 1, 2 and 3 are covered by C1, C2 and C3.

    ### 8.3 Deliberately not tested

    - Two posts at once. The unique index makes it a database error (`db/schema.rb:540`).

    ## 9. Build order and verification

    ### Piece 1 — the cut-off service

    - **Changes:** `app/services/billing/period_cut_off.rb` — new service.
    - **Why this way:** the rule runs before a charge record exists.
    - **Follows:** `app/services/billing/invoice_window.rb:9` — the same shape.
    - **Verify in development:** run the service spec. The three cases pass.
    - **Verify in production:** nothing yet. This piece has no caller.
    - **When it fails for one record:** not reachable yet.
    - **Done when:** the service exists and nothing calls it.

    ### Piece 2 — refuse the post

    - **Changes:** `app/services/charges/create.rb:27` — call the service and refuse.
    - **Why this way:** the two callers already handle a refusal from this point.
    - **Follows:** `app/services/charges/create.rb:48` — the plan-limit refusal.
    - **Verify in development:** run the request spec. A billed period returns 422 and writes no row.
    - **Verify in production:** the `charge_rejected` structured log line (`app/services/charges/create.rb:63`) with reason `period_billed`. It answers whether it works, how often it runs, and how many fail.
    - **When it fails for one record:** search that line for the account id and the billing period.
    - **Done when:** posting into a billed period returns 422 with the reason.

    ## 10. Risks, corrections and open questions

    **Risks**
    - Refusing an open period. Low. The check allows the post when it cannot tell.

    **Corrections**
    - none

    **Open questions**
    - none

    ## 11. Rollout and undo

    Nothing special — one merge request, no migration, no flag.

    ## Appendix — evidence

    - Guideline read: `docs/guidelines/index.md`.
  MARKDOWN

  def valid_spec
    VALID.dup
  end

  def check(text, **options)
    ChangeSpec::Checks.new(ChangeSpec::Document.new(text), **options).run
  end

  def error_codes(checks)
    checks.errors.map(&:code)
  end

  def warning_codes(checks)
    checks.warnings.map(&:code)
  end

  def describe(checks)
    checks.findings.map { |f| "#{f.severity} L#{f.line} #{f.code}: #{f.message}" }.join("\n")
  end

  # A change that creates nothing has to lose the new object from the call tree as
  # well as from the 4.1 table. Dropping only one of the two leaves a document that
  # really is inconsistent, and the call-tree check is right to say so.
  def drop_the_new_object_from_the_call_tree(text)
    replace_once(text,
                 "    ├── Billing::PeriodCutOff#open?          NEW\n" \
                 "    │   └── Invoice#sent_at                  unchanged\n",
                 "    ├── Invoice#sent_at                      unchanged\n")
  end

  # Replaces exactly one occurrence and fails loudly when the anchor has drifted,
  # so an edited fixture never silently turns a test into a no-op that passes.
  def replace_once(text, from, to)
    count = text.scan(Regexp.new(Regexp.escape(from))).size
    raise "fixture anchor #{from.inspect} appears #{count} times, expected 1" unless count == 1

    text.sub(from, to)
  end
end
