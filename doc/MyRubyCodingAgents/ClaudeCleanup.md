# Class MyRubyCodingAgents::ClaudeCleanup <a id="class-MyRubyCodingAgents-ClaudeCleanup"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/claude_cleanup.rb |

Plans the cleanup of what older gem versions wrote for Claude Code, before
those agents moved to the my-agents plugin: the agent files under the old and
the current names, the hook script, and its folder when that is left empty.

## Constants
### `HOOK_SCRIPT` <a id="constant-HOOK_SCRIPT"></a> <a id="HOOK_SCRIPT-constant"></a>
The hook script, relative to the folder that holds the agents folder.

## Public Instance Methods
### `initialize(dir)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
dir is the Claude Code agents folder.
- **@return** [ClaudeCleanup] a new instance of ClaudeCleanup

### `steps()` <a id="method-i-steps"></a> <a id="steps-instance_method"></a>
Not documented.
