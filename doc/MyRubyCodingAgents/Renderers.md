# Module MyRubyCodingAgents::Renderers <a id="module-MyRubyCodingAgents-Renderers"></a>

|  |  |
| --- | --- |
| **Defined in** | lib/my_ruby_coding_agents/renderers.rb |

Convert canonical agent definitions to tool-specific file formats. Each file
carries a Generated marker.

## Public Class Methods
### `claude(agent)` <a id="method-c-claude"></a> <a id="claude-class_method"></a>
The agent file of the my-agents plugin. `install` writes no Claude Code agent
files.

### `codex(agent, memory: nil)` <a id="method-c-codex"></a> <a id="codex-class_method"></a>
memory is a Memory, or nil when NOTES_FOLDER is not set. The memory line goes
first, so the agent reads its memory before anything else.
