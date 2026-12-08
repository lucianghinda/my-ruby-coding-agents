# Module MyRubyCodingAgents::Review::ResultFile <a id="module-MyRubyCodingAgents-Review-ResultFile"></a>

|  |  |
| --- | --- |
| **Defined in** | lib/my_ruby_coding_agents/review/result.rb |

Reads and validates result files. Anything off the schema is invalid, and an
invalid result never lets a review pass.

## Constants
### `FINDING_CHECKS` <a id="constant-FINDING_CHECKS"></a> <a id="FINDING_CHECKS-constant"></a>
The rules a finding must meet, each with the reason it is invalid.

### `FINDING_KEYS` <a id="constant-FINDING_KEYS"></a> <a id="FINDING_KEYS-constant"></a>
Not documented.

### `KEYS` <a id="constant-KEYS"></a> <a id="KEYS-constant"></a>
Not documented.

### `SEVERITIES` <a id="constant-SEVERITIES"></a> <a id="SEVERITIES-constant"></a>
Not documented.

### `STATUSES` <a id="constant-STATUSES"></a> <a id="STATUSES-constant"></a>
Not documented.

### `TEXT_FIELDS` <a id="constant-TEXT_FIELDS"></a> <a id="TEXT_FIELDS-constant"></a>
Not documented.

## Public Class Methods
### `expect(condition, reason)` <a id="method-c-expect"></a> <a id="expect-class_method"></a>
- **@raise** [Invalid]

### `finding(item)` <a id="method-c-finding"></a> <a id="finding-class_method"></a>
Not documented.

### `findings(list)` <a id="method-c-findings"></a> <a id="findings-class_method"></a>
Not documented.

### `load(path, check:, run:)` <a id="method-c-load"></a> <a id="load-class_method"></a>
Raises Invalid with the reason when the file is missing or off the schema.
- **@raise** [Invalid]

### `parse(text, check:, run:)` <a id="method-c-parse"></a> <a id="parse-class_method"></a>
rubocop:disable Metrics/AbcSize

### `result(data, findings)` <a id="method-c-result"></a> <a id="result-class_method"></a>
Not documented.
