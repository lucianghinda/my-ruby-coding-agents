# Class MyRubyCodingAgents::Review::Config <a id="class-MyRubyCodingAgents-Review-Config"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/review/config.rb |

The review settings from .pr-review.yml at the repository root, with defaults
for every missing key. Read from the base commit, so a change cannot loosen
the rules it is reviewed by.

## Constants
### `DEFAULTS` <a id="constant-DEFAULTS"></a> <a id="DEFAULTS-constant"></a>
Not documented.

### `FILE` <a id="constant-FILE"></a> <a id="FILE-constant"></a>
Not documented.

### `GLOB_FLAGS` <a id="constant-GLOB_FLAGS"></a> <a id="GLOB_FLAGS-constant"></a>
Not documented.

### `GUIDANCE` <a id="constant-GUIDANCE"></a> <a id="GUIDANCE-constant"></a>
Not documented.

### `SAFETY_CHANGE_TYPES` <a id="constant-SAFETY_CHANGE_TYPES"></a> <a id="SAFETY_CHANGE_TYPES-constant"></a>
Not documented.

### `SAFETY_PATHS` <a id="constant-SAFETY_PATHS"></a> <a id="SAFETY_PATHS-constant"></a>
Paths a reviewer never approves alone. Each group is a kind of change that is
hard to undo or reaches outside the code:

### `SIZE_MODES` <a id="constant-SIZE_MODES"></a> <a id="SIZE_MODES-constant"></a>
gate: a diff over size_limit needs a person. report: the size is only shown.

## Attributes
### `guidance` [R] <a id="attribute-i-guidance"></a> <a id="guidance-instance_method"></a>
Returns the value of attribute guidance.

### `logic_runs` [R] <a id="attribute-i-logic_runs"></a> <a id="logic_runs-instance_method"></a>
Returns the value of attribute logic_runs.

### `safety_change_types` [R] <a id="attribute-i-safety_change_types"></a> <a id="safety_change_types-instance_method"></a>
Returns the value of attribute safety_change_types.

### `safety_paths` [R] <a id="attribute-i-safety_paths"></a> <a id="safety_paths-instance_method"></a>
Returns the value of attribute safety_paths.

### `size_limit` [R] <a id="attribute-i-size_limit"></a> <a id="size_limit-instance_method"></a>
Returns the value of attribute size_limit.

### `size_mode` [R] <a id="attribute-i-size_mode"></a> <a id="size_mode-instance_method"></a>
Returns the value of attribute size_mode.

## Public Class Methods
### `parse(text)` <a id="method-c-parse"></a> <a id="parse-class_method"></a>
text is the YAML file content, or nil when the file does not exist. Raises
ArgumentError on unknown keys or values of the wrong type.

## Public Instance Methods
### `initialize(size_limit:, logic_runs:, safety_paths:, safety_change_types:, guidance:, size_mode: "gate")` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
guidance is the list of extra guidance files, on top of GUIDANCE. size_mode
defaults to gate, so a bundle written before the key reads.
- **@return** [Config] a new instance of Config

### `safety_pattern(path)` <a id="method-i-safety_pattern"></a> <a id="safety_pattern-instance_method"></a>
The first safety pattern that matches path, or nil.

### `to_h()` <a id="method-i-to_h"></a> <a id="to_h-instance_method"></a>
Not documented.
