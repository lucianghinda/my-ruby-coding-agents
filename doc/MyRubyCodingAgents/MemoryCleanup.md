# Class MyRubyCodingAgents::MemoryCleanup <a id="class-MyRubyCodingAgents-MemoryCleanup"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/memory_cleanup.rb |

Plans the cleanup of the memory files in the notes folder: a file under an old
agent name is renamed to the current name, and each @-import that still names
an old file is reported. Notes content is never rewritten.

## Public Instance Methods
### `initialize(notes)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
- **@return** [MemoryCleanup] a new instance of MemoryCleanup

### `steps()` <a id="method-i-steps"></a> <a id="steps-instance_method"></a>
The renames and skips, then the import warnings.
