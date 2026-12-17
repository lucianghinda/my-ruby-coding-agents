# Class MyRubyCodingAgents::Review::Plan <a id="class-MyRubyCodingAgents-Review-Plan"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/review/plan.rb |

Which model check runs a bundle needs, and the brief for each. Size and safety
paths are decided in code and need no run.

logical_correctness runs up to logic_runs times in sequence, each run in a
fresh context and told what earlier runs found. The next run is due only when
the last one found something new.

## Constants
### `BUSINESS_RULES` <a id="constant-BUSINESS_RULES"></a> <a id="BUSINESS_RULES-constant"></a>
Not documented.

### `LOGIC` <a id="constant-LOGIC"></a> <a id="LOGIC-constant"></a>
Not documented.

### `MODEL_CHECKS` <a id="constant-MODEL_CHECKS"></a> <a id="MODEL_CHECKS-constant"></a>
Not documented.

## Attributes
### `bundle` [R] <a id="attribute-i-bundle"></a> <a id="bundle-instance_method"></a>
Returns the value of attribute bundle.

## Public Instance Methods
### `already_found(number)` <a id="method-i-already_found"></a> <a id="already_found-instance_method"></a>
Findings of the logical_correctness runs before number.

### `already_found_text(run)` <a id="method-i-already_found_text"></a> <a id="already_found_text-instance_method"></a>
The "already found" part of a later logical_correctness run's brief.

### `brief(run)` <a id="method-i-brief"></a> <a id="brief-instance_method"></a>
The task for one pr-reviewer run.

### `initialize(bundle)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
- **@return** [Plan] a new instance of Plan

### `path(run)` <a id="method-i-path"></a> <a id="path-instance_method"></a>
Not documented.

### `pending()` <a id="method-i-pending"></a> <a id="pending-instance_method"></a>
Runs whose result file does not exist yet. They can run in parallel.

### `result(run)` <a id="method-i-result"></a> <a id="result-instance_method"></a>
The validated Result, or raises ResultFile::Invalid.

### `runs()` <a id="method-i-runs"></a> <a id="runs-instance_method"></a>
Every run the review needs, given the results written so far. expert_guidance
runs only when there are guidance files, safety only when the config lists
change types.
