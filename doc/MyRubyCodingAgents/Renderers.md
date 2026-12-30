# Module MyRubyCodingAgents::Renderers <a id="module-MyRubyCodingAgents-Renderers"></a>

|  |  |
| --- | --- |
| **Defined in** | lib/my_ruby_coding_agents/renderers.rb |

Convert canonical agent definitions to tool-specific file formats. Each file
carries a Generated marker.

## Constants
### `AGY_ALL_TOOLS` <a id="constant-AGY_ALL_TOOLS"></a> <a id="AGY_ALL_TOOLS-constant"></a>
For an agent without a `tools` line, which means every tool in Claude Code.
AGY gives such an agent a small set that cannot edit files or run commands.

### `AGY_SEARCH_ONLY` <a id="constant-AGY_SEARCH_ONLY"></a> <a id="AGY_SEARCH_ONLY-constant"></a>
For an agent that has the shell only to search. An instruction, not a block.

### `AGY_TOOLS` <a id="constant-AGY_TOOLS"></a> <a id="AGY_TOOLS-constant"></a>
Canonical template tool names mapped to AGY CLI tool names. AGY 1.5.14 drops
grep_search and find_by_name without an error, so the shell is the only way to
search.

### `MAIN_AGENT_ONLY` <a id="constant-MAIN_AGENT_ONLY"></a> <a id="MAIN_AGENT_ONLY-constant"></a>
Not documented.

### `SUBAGENT_ONLY` <a id="constant-SUBAGENT_ONLY"></a> <a id="SUBAGENT_ONLY-constant"></a>
Not documented.

## Public Class Methods
### `agy(agent, memory: nil)` <a id="method-c-agy"></a> <a id="agy-class_method"></a>
The agent file for AGY CLI (.agents/agents/<name>.md or
~/.gemini/config/agents/<name>.md). Uses YAML array tools and AGY model tiers
(inherit, flash_lite, flash, pro).

### `claude(agent)` <a id="method-c-claude"></a> <a id="claude-class_method"></a>
The agent file of the my-agents plugin. `install` writes no Claude Code agent
files.

### `codex(agent, memory: nil)` <a id="method-c-codex"></a> <a id="codex-class_method"></a>
memory is a Memory, or nil when NOTES_FOLDER is not set. The memory line goes
first, so the agent reads its memory before anything else.
