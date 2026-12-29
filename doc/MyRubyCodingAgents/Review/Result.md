# Class MyRubyCodingAgents::Review::Result <a id="class-MyRubyCodingAgents-Review-Result"></a>

|  |  |
| --- | --- |
| **Inherits** | Data |
| **Defined in** | lib/my_ruby_coding_agents/review/result.rb |

The JSON result one check run writes. Its fixed schema:

    { "check": "<check name>", "run": 1, "status": "pass" | "fail",
      "summary": "<one line>",
      "findings": [{ "path": "app/models/user.rb", "line": 12,
                     "severity": "blocker" | "should" | "nit",
                     "problem": "...", "fix": "<optional>",
                     "failure_scenario": "...",
                     "evidence": "<the quoted code or text>",
                     "rule": "<rule 4, a change type, or null>" }] }

status must be "fail" exactly when a finding is a blocker.

## Attributes
### `check` [R] <a id="attribute-i-check"></a> <a id="check-instance_method"></a>
Returns the value of attribute check
- **@return** [Object] the current value of check

### `findings` [R] <a id="attribute-i-findings"></a> <a id="findings-instance_method"></a>
Returns the value of attribute findings
- **@return** [Object] the current value of findings

### `run` [R] <a id="attribute-i-run"></a> <a id="run-instance_method"></a>
Returns the value of attribute run
- **@return** [Object] the current value of run

### `status` [R] <a id="attribute-i-status"></a> <a id="status-instance_method"></a>
Returns the value of attribute status
- **@return** [Object] the current value of status

### `summary` [R] <a id="attribute-i-summary"></a> <a id="summary-instance_method"></a>
Returns the value of attribute summary
- **@return** [Object] the current value of summary

## Public Instance Methods
### `pass?()` <a id="method-i-pass-3F"></a> <a id="pass?-instance_method"></a>
- **@return** [Boolean]
