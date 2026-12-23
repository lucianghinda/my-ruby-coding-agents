# Class MyRubyCodingAgents::Memory <a id="class-MyRubyCodingAgents-Memory"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/memory.rb |

Per-agent memory in the notes folder. Each Codex agent file gets one line that
names its memory file, $NOTES_FOLDER/context/agents/<name>.md. Claude Code
agents come from the my-agents plugin, which gives each one its memory when it
starts, so the gem writes nothing for them.

## Attributes
### `notes` [R] <a id="attribute-i-notes"></a> <a id="notes-instance_method"></a>
Returns the value of attribute notes.

## Public Class Methods
### `problems(notes)` <a id="method-c-problems"></a> <a id="problems-class_method"></a>
Import problems in the memory files and the shared index.

## Public Instance Methods
### `directive(agent, tool: "Read")` <a id="method-i-directive"></a> <a id="directive-instance_method"></a>
Not documented.

### `index()` <a id="method-i-index"></a> <a id="index-instance_method"></a>
Not documented.

### `index_import()` <a id="method-i-index_import"></a> <a id="index_import-instance_method"></a>
The managed-block line that imports the shared context, when it exists.

### `initialize(notes:)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
notes is the notes folder.
- **@return** [Memory] a new instance of Memory

### `path(agent)` <a id="method-i-path"></a> <a id="path-instance_method"></a>
Not documented.
