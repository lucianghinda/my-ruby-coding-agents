# Class MyRubyCodingAgents::Memory <a id="class-MyRubyCodingAgents-Memory"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/memory.rb |

Per-agent memory in the notes folder. Each agent file gets one line that names
its memory file, $NOTES_FOLDER/context/agents/<name>.md. A Claude agent file
also gets hooks that run the memory_check script: they deny other tools until
the memory and its @-imports are read in full, and send an agent back once
when it answers without reading them.

## Constants
### `HOOKS` <a id="constant-HOOKS"></a> <a id="HOOKS-constant"></a>
The hook events and the script mode each one runs.

### `SCRIPT_PATH` <a id="constant-SCRIPT_PATH"></a> <a id="SCRIPT_PATH-constant"></a>
Where the script goes, under the Claude hooks folder of the install.

### `SCRIPT_TEMPLATE` <a id="constant-SCRIPT_TEMPLATE"></a> <a id="SCRIPT_TEMPLATE-constant"></a>
Not documented.

## Attributes
### `notes` [R] <a id="attribute-i-notes"></a> <a id="notes-instance_method"></a>
Returns the value of attribute notes.

### `script` [R] <a id="attribute-i-script"></a> <a id="script-instance_method"></a>
Returns the value of attribute script.

## Public Class Methods
### `problems(notes)` <a id="method-c-problems"></a> <a id="problems-class_method"></a>
Import problems in the memory files and the shared index.

## Public Instance Methods
### `claude_hooks(agent)` <a id="method-i-claude_hooks"></a> <a id="claude_hooks-instance_method"></a>
The frontmatter lines of the hooks block for one Claude agent.

### `directive(agent)` <a id="method-i-directive"></a> <a id="directive-instance_method"></a>
Not documented.

### `index()` <a id="method-i-index"></a> <a id="index-instance_method"></a>
Not documented.

### `index_import()` <a id="method-i-index_import"></a> <a id="index_import-instance_method"></a>
The managed-block line that imports the shared context, when it exists.

### `initialize(notes:, script:)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
notes is the absolute notes folder; script is where the installed
memory_check.rb lives.
- **@return** [Memory] a new instance of Memory

### `path(agent)` <a id="method-i-path"></a> <a id="path-instance_method"></a>
Not documented.
