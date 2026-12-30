# Class MyRubyCodingAgents::Review::Finding <a id="class-MyRubyCodingAgents-Review-Finding"></a>

|  |  |
| --- | --- |
| **Inherits** | Data |
| **Defined in** | lib/my_ruby_coding_agents/review/result.rb |

One finding of a check, at path:line. path is relative to the repository root,
or description.md for the pull request text. fix is nil when the reviewer
proposed none.

## Attributes
### `evidence` [R] <a id="attribute-i-evidence"></a> <a id="evidence-instance_method"></a>
Returns the value of attribute evidence
- **@return** [Object] the current value of evidence

### `failure_scenario` [R] <a id="attribute-i-failure_scenario"></a> <a id="failure_scenario-instance_method"></a>
Returns the value of attribute failure_scenario
- **@return** [Object] the current value of failure_scenario

### `fix` [R] <a id="attribute-i-fix"></a> <a id="fix-instance_method"></a>
Returns the value of attribute fix
- **@return** [Object] the current value of fix

### `line` [R] <a id="attribute-i-line"></a> <a id="line-instance_method"></a>
Returns the value of attribute line
- **@return** [Object] the current value of line

### `path` [R] <a id="attribute-i-path"></a> <a id="path-instance_method"></a>
Returns the value of attribute path
- **@return** [Object] the current value of path

### `problem` [R] <a id="attribute-i-problem"></a> <a id="problem-instance_method"></a>
Returns the value of attribute problem
- **@return** [Object] the current value of problem

### `rule` [R] <a id="attribute-i-rule"></a> <a id="rule-instance_method"></a>
Returns the value of attribute rule
- **@return** [Object] the current value of rule

### `severity` [R] <a id="attribute-i-severity"></a> <a id="severity-instance_method"></a>
Returns the value of attribute severity
- **@return** [Object] the current value of severity

## Public Instance Methods
### `blocker?()` <a id="method-i-blocker-3F"></a> <a id="blocker?-instance_method"></a>
- **@return** [Boolean]

### `initialize(fix: nil)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
- **@return** [Finding] a new instance of Finding

### `location()` <a id="method-i-location"></a> <a id="location-instance_method"></a>
Not documented.

### `near?(other)` <a id="method-i-near-3F"></a> <a id="near?-instance_method"></a>
True when other points at the same path within two lines.
- **@return** [Boolean]

### `to_h()` <a id="method-i-to_h"></a> <a id="to_h-instance_method"></a>
Not documented.

### `to_markdown(number)` <a id="method-i-to_markdown"></a> <a id="to_markdown-instance_method"></a>
A heading and labelled blocks, so each part can be found at a glance.
