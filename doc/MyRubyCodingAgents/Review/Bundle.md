# Class MyRubyCodingAgents::Review::Bundle <a id="class-MyRubyCodingAgents-Review-Bundle"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/review/bundle.rb |

The review folder `review prepare` writes. Every input of the checks is in it,
and each check run writes its result into results/:

    bundle.json      base, head, size, changed files, safety path hits,
                     guidance files, and the config used
    description.md   the title and the description
    diff.patch       the diff from base to head
    guidance/        the guidance files, as of the base commit
    results/         <check>.<run>.json, one per check run
    verdict.json, verdict.md   written by `review verdict`

## Constants
### `DESCRIPTION` <a id="constant-DESCRIPTION"></a> <a id="DESCRIPTION-constant"></a>
Not documented.

### `DIFF` <a id="constant-DIFF"></a> <a id="DIFF-constant"></a>
Not documented.

### `FILE` <a id="constant-FILE"></a> <a id="FILE-constant"></a>
Not documented.

### `OUTPUTS` <a id="constant-OUTPUTS"></a> <a id="OUTPUTS-constant"></a>
Not documented.

## Attributes
### `data` [R] <a id="attribute-i-data"></a> <a id="data-instance_method"></a>
Returns the value of attribute data.

### `dir` [R] <a id="attribute-i-dir"></a> <a id="dir-instance_method"></a>
Returns the value of attribute dir.

## Public Class Methods
### `open(dir)` <a id="method-c-open"></a> <a id="open-class_method"></a>
Raises Error when dir holds no bundle.
- **@raise** [Error]

### `write(dir, data:, files:)` <a id="method-c-write"></a> <a id="write-class_method"></a>
Writes a new bundle into dir. A folder that holds something other than a
bundle is refused; an earlier bundle there loses its results.

## Public Instance Methods
### `config()` <a id="method-i-config"></a> <a id="config-instance_method"></a>
Not documented.

### `guidance()` <a id="method-i-guidance"></a> <a id="guidance-instance_method"></a>
Not documented.

### `initialize(dir, data)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
- **@return** [Bundle] a new instance of Bundle

### `result_path(check, run)` <a id="method-i-result_path"></a> <a id="result_path-instance_method"></a>
Not documented.

### `root()` <a id="method-i-root"></a> <a id="root-instance_method"></a>
Not documented.

### `safety_hits()` <a id="method-i-safety_hits"></a> <a id="safety_hits-instance_method"></a>
Not documented.

### `shown_dir()` <a id="method-i-shown_dir"></a> <a id="shown_dir-instance_method"></a>
dir relative to the repository root when it is inside it.

### `size()` <a id="method-i-size"></a> <a id="size-instance_method"></a>
Not documented.
