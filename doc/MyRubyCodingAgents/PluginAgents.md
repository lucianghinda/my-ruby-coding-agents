# Module MyRubyCodingAgents::PluginAgents <a id="module-MyRubyCodingAgents-PluginAgents"></a>

|  |  |
| --- | --- |
| **Defined in** | lib/my_ruby_coding_agents/plugin_agents.rb |

The Claude Code agent files a plugin ships, rendered from the bundled
templates the same way `install --claude` renders them without NOTES_FOLDER:
models from models.yml, no memory line and no hooks. `rake plugin_agents`
writes them; a test checks the committed copies.

## Public Class Methods
### `files(models = Templates.models)` <a id="method-c-files"></a> <a id="files-class_method"></a>
File name => content for every bundled agent, sorted by name.

### `write(dir, models = Templates.models)` <a id="method-c-write"></a> <a id="write-class_method"></a>
Writes every agent file into dir and removes the .md files no template
produces any more. Returns the names of the removed files.
