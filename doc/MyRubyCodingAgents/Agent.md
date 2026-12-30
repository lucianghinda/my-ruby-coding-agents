# Class MyRubyCodingAgents::Agent <a id="class-MyRubyCodingAgents-Agent"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/agent.rb |

Parsed metadata and shared instruction body for one agent template. Models and
efforts come from the agent's tier in the Models table.

## Constants
### `FIELDS` <a id="constant-FIELDS"></a> <a id="FIELDS-constant"></a>
Not documented.

### `PLACEHOLDER` <a id="constant-PLACEHOLDER"></a> <a id="PLACEHOLDER-constant"></a>
Not documented.

### `REQUIRED_FIELDS` <a id="constant-REQUIRED_FIELDS"></a> <a id="REQUIRED_FIELDS-constant"></a>
Not documented.

## Attributes
### `body` [R] <a id="attribute-i-body"></a> <a id="body-instance_method"></a>
Returns the value of attribute body.

### `description` [R] <a id="attribute-i-description"></a> <a id="description-instance_method"></a>
Returns the value of attribute description.

### `name` [R] <a id="attribute-i-name"></a> <a id="name-instance_method"></a>
Returns the value of attribute name.

### `tier` [R] <a id="attribute-i-tier"></a> <a id="tier-instance_method"></a>
Returns the value of attribute tier.

### `tools` [R] <a id="attribute-i-tools"></a> <a id="tools-instance_method"></a>
Returns the value of attribute tools.

## Public Class Methods
### `fill(source, text)` <a id="method-c-fill"></a> <a id="fill-class_method"></a>
source with each {{placeholder}} replaced by its words from text. Raises
ArgumentError for a placeholder that text has no words for.

### `load(path, models:, text: {})` <a id="method-c-load"></a> <a id="load-class_method"></a>
Not documented.

### `parse(source, models:, text: {})` <a id="method-c-parse"></a> <a id="parse-class_method"></a>
text maps each {{placeholder}} in the description and the body to the words
that replace it.

## Public Instance Methods
### `agy_model()` <a id="method-i-agy_model"></a> <a id="agy_model-instance_method"></a>
Not documented.

### `claude_effort()` <a id="method-i-claude_effort"></a> <a id="claude_effort-instance_method"></a>
Not documented.

### `claude_model()` <a id="method-i-claude_model"></a> <a id="claude_model-instance_method"></a>
Not documented.

### `codex_effort()` <a id="method-i-codex_effort"></a> <a id="codex_effort-instance_method"></a>
Not documented.

### `codex_model()` <a id="method-i-codex_model"></a> <a id="codex_model-instance_method"></a>
Not documented.

### `initialize(name:, description:, tier:, tools:, body:)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
tier is a Models::Tier.
- **@return** [Agent] a new instance of Agent

### `list_line()` <a id="method-i-list_line"></a> <a id="list_line-instance_method"></a>
The agent's line in the `list` command.
