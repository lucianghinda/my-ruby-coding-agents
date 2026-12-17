# Class MyRubyCodingAgents::Review::Verdict <a id="class-MyRubyCodingAgents-Review-Verdict"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/review/verdict.rb |

Decides the verdict from the bundle and the check results, in code.

    request_changes  a blocking finding in problem_statement, alignment,
                     logical_correctness, business_rules or
                     expert_guidance, also when
                     another result is missing or invalid: a known
                     blocker is never hidden
    needs_human      otherwise, when a result is missing or invalid (fail
                     closed), a safety path or change type was hit, or the
                     size is over the limit (not with size_mode: report)
    approve          otherwise: every check passed within the size limit

The verdict is local only; nothing is posted anywhere.

## Constants
### `BLOCKING` <a id="constant-BLOCKING"></a> <a id="BLOCKING-constant"></a>
Not documented.

### `SKIP_NOTES` <a id="constant-SKIP_NOTES"></a> <a id="SKIP_NOTES-constant"></a>
Not documented.

## Public Instance Methods
### `initialize(bundle)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
- **@return** [Verdict] a new instance of Verdict

### `rows()` <a id="method-i-rows"></a> <a id="rows-instance_method"></a>
Not documented.

### `to_h()` <a id="method-i-to_h"></a> <a id="to_h-instance_method"></a>
Not documented.

### `to_markdown()` <a id="method-i-to_markdown"></a> <a id="to_markdown-instance_method"></a>
Not documented.

### `verdict()` <a id="method-i-verdict"></a> <a id="verdict-instance_method"></a>
Not documented.

### `write()` <a id="method-i-write"></a> <a id="write-instance_method"></a>
Writes verdict.json and verdict.md into the bundle. Returns the markdown.
