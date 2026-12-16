# Module MyRubyCodingAgents::PluginAgents <a id="module-MyRubyCodingAgents-PluginAgents"></a>

|  |  |
| --- | --- |
| **Defined in** | lib/my_ruby_coding_agents/plugin_agents.rb |

The Claude Code agent files a plugin ships, rendered from the bundled
templates: models from models.yml and no hooks. `install` writes no Claude
Code agent files, so these are the only ones. Each body starts with a line
that names the agent's memory file, for when the plugin's SubagentStart hook
gave the agent no memory. An agent name in backticks gets the plugin prefix.
`rake plugin_agents` writes them; a test checks the committed copies.

## Constants
### `PLUGIN` <a id="constant-PLUGIN"></a> <a id="PLUGIN-constant"></a>
Claude Code names a plugin's agent `<plugin>:<agent>` and rejects the short
name, so a plugin agent names another agent in full.

### `PREFIX` <a id="constant-PREFIX"></a> <a id="PREFIX-constant"></a>
Not documented.

### `ROOT` <a id="constant-ROOT"></a> <a id="ROOT-constant"></a>
Not documented.

### `TEXT` <a id="constant-TEXT"></a> <a id="TEXT-constant"></a>
The plugin's words for the template placeholders: the review command is the
plugin's script, and each checklist falls back to the plugin's copy. Claude
Code replaces ${CLAUDE_PLUGIN_ROOT} in a plugin agent's body.

## Public Class Methods
### `files(models = Templates.models)` <a id="method-c-files"></a> <a id="files-class_method"></a>
File name => content for every bundled agent, sorted by name.

### `full_names(text, names)` <a id="method-c-full_names"></a> <a id="full_names-class_method"></a>
text with the plugin prefix before each agent name in backticks:
<code>rails-implementer</code> becomes
<code>my-agents:rails-implementer</code>.

### `memory_line(name)` <a id="method-c-memory_line"></a> <a id="memory_line-class_method"></a>
The first line of a plugin agent's body. The path is not absolute as in the
gem's memory line: a plugin is the same on every machine, so the agent
resolves NOTES_FOLDER itself.

### `with_memory_line(agent)` <a id="method-c-with_memory_line"></a> <a id="with_memory_line-class_method"></a>
agent with the memory line before its body.

### `write(dir, models = Templates.models)` <a id="method-c-write"></a> <a id="write-class_method"></a>
Writes every agent file into dir and removes the .md files no template
produces any more. Returns the names of the removed files.
