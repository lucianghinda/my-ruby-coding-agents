# Class MyRubyCodingAgents::Cleanup::Step <a id="class-MyRubyCodingAgents-Cleanup-Step"></a>

|  |  |
| --- | --- |
| **Inherits** | Data |
| **Defined in** | lib/my_ruby_coding_agents/cleanup.rb |

action is :remove, :remove_folder, :rename (path to target), :skip or :warn;
note is the reason of a skip or the text of a warning.

## Attributes
### `action` [R] <a id="attribute-i-action"></a> <a id="action-instance_method"></a>
Returns the value of attribute action
- **@return** [Object] the current value of action

### `note` [R] <a id="attribute-i-note"></a> <a id="note-instance_method"></a>
Returns the value of attribute note
- **@return** [Object] the current value of note

### `path` [R] <a id="attribute-i-path"></a> <a id="path-instance_method"></a>
Returns the value of attribute path
- **@return** [Object] the current value of path

### `target` [R] <a id="attribute-i-target"></a> <a id="target-instance_method"></a>
Returns the value of attribute target
- **@return** [Object] the current value of target

## Public Instance Methods
### `initialize(action:, path:, target: nil, note: nil)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
- **@return** [Step] a new instance of Step
