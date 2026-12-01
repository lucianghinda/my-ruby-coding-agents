# What the checker reports

`scripts/spec_check.rb` prints each finding as `L<line> <code> <message>`. The code is the exact
string below. Errors fail the run (exit 1); warnings do not, they are places to look.

**Errors. These fail the run.**

| Code | It means | Do this |
|---|---|---|
| `missing-title` | There is no `# ` title line. | Add one. |
| `header-missing` | The header block has no Repo, Date, Reviewed by, Prose words, or Requirements line. | Add the line it names. |
| `reviewed-by-blank` | Reviewed by has no value. | Write `self-check`, or `self-check + <tool>` naming the tool that gave the second opinion. |
| `missing-section` | A required section number is not in the document. | Add it. If it is genuinely empty, add the heading and one line saying why. |
| `section-order` | The section numbers do not run upwards. | Put them back in order. |
| `prose-over-budget` | The explaining sentences exceed the budget. Tables and code blocks are not counted. | Something is explained twice, evidence is in the body, or the change is too big. Say which. |
| `summary-missing` | Section 1 has no "1.1 In plain words" block. | Write it. It is the part that leaves the document. |
| `summary-over-budget` | Section 1.1 is over 200 words. | It has stopped being a summary. |
| `code-in-summary` | Section 1.1 contains a backtick, a `::`, a `#method`, a file path, or a code block. | Rewrite the sentence without it. If you cannot, you are describing the implementation, not the change. |
| `empty-cell` | A table cell is blank, or holds a dash, a question mark, `TBD`, or a bare `n/a`. | Fill it: a value, `any`, `not applicable because ...`, or an `OPEN-n` id. |
| `open-unanswered` | An `OPEN-n` id is used but has no entry in section 10. | Add the entry: the question, the owner, what we assume meanwhile, the cost if that is wrong. |
| `requirements-table-missing` | Section 2 has no table with `R1`, `R2`, ... in the first column. | Write the requirement table. Nothing else can be traced without it. |
| `requirement-duplicate` | The same `R` id is used for two requirements. | Renumber. Ids are how the rest of the document refers back. |
| `requirement-not-mapped` | An `R` id never appears in section 6, so no decision or table row serves it. | Add it to the map, or say on the row that it needs no decision. |
| `requirement-not-tested` | An `R` id appears in no case in the section 8 table's requirement column. | Add the case, or say in 8.2 why it needs none. |
| `requirement-unknown` | An `R` id is referenced in section 6 or 8 but not defined in section 2. | Fix the id, or write the requirement. |
| `unknown-case-reference` | A `C` id is referenced but section 8 has no case with that id. | Fix the id, or write the case. A dangling id in the map makes the map useless. |
| `object-no-interface` | An object created in 4.1 has no interface block in section 5. | Write its initializer arguments, its public methods and returns, and its readers. |
| `contract-column-missing` | Section 4.2 has no "Public interface change?" column. | Add it. Every changed object needs an explicit yes or no. |
| `contract-not-answered` | An interface-change cell holds something other than yes, no, or an `OPEN-n` id — `unknown`, or a description with no verdict. | Answer yes or no. If nobody knows yet, use an `OPEN-n` id and give it an entry in section 10. |
| `case-strength-not-answered` | A case answers the strength question with something other than yes or no. | Answer it. The column is the reason the table is worth writing. |
| `contract-not-detailed` | An object marked as an interface change has no row in 5.2. | Say what it was, what it becomes, whether it is backwards compatible, and what changes with it. |
| `table-too-long` | A decision table is over 12 rows. | Two rules are tangled together. Split the table. |
| `unknown-table-reference` | Section 7 names a `T` id that section 6 does not define. | Fix the id, or add the table. |
| `interface-too-long` | An interface listing is over 15 lines. | The object does more than one thing. Split it. |
| `pseudocode-too-many` | Section 7 has more than 3 blocks. | This is an implementation with headings. |
| `pseudocode-too-long` | A block is over 25 lines. | Cut the plumbing until only the decisions are left. |
| `call-tree-missing` | Section 7 has no call tree subsection, or the subsection has no fenced block in it. | Draw the tree: the entry point, then one line per call it makes. |
| `call-tree-too-long` | A call tree is over 30 lines. | You are drawing the application rather than the change. Stop at the objects the change touches and the ones they call. |
| `call-tree-unmarked` | A line in the tree does not end with `NEW`, `CHANGED` or `unchanged`. | Mark it. An unmarked call is one nobody decided about, and which objects the change touches is why the tree is here. |
| `call-tree-marking` | A marking disagrees with section 4 — marked `NEW` and not created in 4.1, marked `CHANGED` and not changed in 4.2, or marked `unchanged` and listed in either. | One of the two is wrong. Fix whichever it is. |
| `object-not-in-call-tree` | An object created in 4.1 or changed in 4.2 appears nowhere in the call tree. | Put it in the tree. If it is genuinely reached another way, write that one line under the tree. |
| `scenarios-missing` | Section 7 has no scenario traces subsection, or the subsection has no scenario in it. | Write one trace per path through the tree, labelled `S1`, `S2` and so forth. |
| `scenarios-too-many` | There are more than 8 scenarios. | Group the cases that take the same path, or the change is too big for one document. |
| `scenario-untraced` | A scenario label names no decision-table row, or no test case. | Put the rows it walks and the cases that prove it on the label. Without them nobody can tell whether the path is tested. |
| `scenario-no-diagram` | A scenario label has no fenced diagram under it. | Draw it. A scenario with no diagram is a sentence claiming an order of calls that nobody drew. |
| `scenario-diagram-too-long` | A scenario diagram is over 20 lines. | It is two paths drawn as one. Split the scenario. |
| `case-table-missing` | Section 8 has no "Would a wrong implementation fail it?" column. | Add it. It is the column that makes the table worth writing. |
| `weak-case` | A case answers `no` to "would a wrong implementation fail it?". | Delete the case. |
| `pieces-missing` | Section 9 has no `### ` pieces. | Each piece is its own heading with its own verify steps. |
| `piece-no-verify` | A piece has no "Verify in development" or no "Verify in production" line. | Add it, or merge the piece into one that can be verified. |
| `placeholder` | One of the phrases listed in full under "No placeholder phrases" in `document-shape.md`. | Each one is a decision handed to whoever implements, without telling them. Make it. |
| `self-reference` | "as described above", "same as the row above", "see section 4". | Restate the condition where it is used. |
| `banned-word` | A word that hides which thing does what. | Name the mechanism instead. |

**Warnings. These do not fail the run — they are places to look.**

| Code | It means |
|---|---|
| `section-title` | A section number is there but titled something else. Check it is the same section. |
| `missing-appendix` | There is no appendix, so the evidence is either in the body or nowhere. |
| `summary-question` | Section 1.1 does not answer one of its five questions. |
| `open-unused` | Section 10 lists an `OPEN-n` that nothing depends on. Either it is resolved, or you forgot to mark the cell. |
| `open-no-owner` | An `OPEN-n` entry names no owner, so nobody is chasing the answer. |
| `open-no-assumption` | An `OPEN-n` entry does not say what we assume meanwhile, so work cannot continue. |
| `open-no-cost` | An `OPEN-n` entry does not say what it costs if the assumption is wrong, so nobody knows whether to chase it. |
| `no-decision-table` | No table in section 6 carries a `T` id. Any rule with more than one condition needs one. |
| `table-not-covered` | A `T` id is never mentioned in section 8, so no case is tied to its rows. |
| `table-not-in-scenario` | A `T` id has no scenario in 7.2, so nothing shows the path the code takes for its rows. |
| `scenario-diagram-not-mermaid` | A scenario diagram is not marked as a mermaid block, so it stays as text wherever the document is rendered. |
| `table-empty` | A table has a header and no rows. Write the sentence instead. |
| `table-row-columns` | A row has more cells than the header. A row with fewer is an `empty-cell` error. |
| `objects-tables-unlabelled` | No table in section 4 sits under a heading naming 4.1 Created or 4.2 Changed, so the interface and contract checks cannot run. |
| `exists-today-too-long` | Section 3 states more than 5 facts. The change probably spans two areas. |
| `uncited-fact` | A fact about current behaviour with no `path:line` and no `UNVERIFIED` or `ASSUMPTION` label. |
| `no-citations` | The document has no `path:line` anywhere. |
| `long-sentence` | Over twenty-five words. Usually two sentences and a missing decision. |
| `jargon` | A word with a plainer alternative. |
