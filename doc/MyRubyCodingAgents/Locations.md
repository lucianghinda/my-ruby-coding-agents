# Module MyRubyCodingAgents::Locations <a id="module-MyRubyCodingAgents-Locations"></a>

|  |  |
| --- | --- |
| **Defined in** | lib/my_ruby_coding_agents/locations.rb |

Where each tool's agent files and guide file go. A project install keeps them
in the project. A user install puts them in each tool's home folder, so
nothing is written into the repository; use it for repositories you do not
own, such as an employer's.

## Public Class Methods
### `project(root)` <a id="method-c-project"></a> <a id="project-class_method"></a>
Not documented.

### `tool_home(value, default)` <a id="method-c-tool_home"></a> <a id="tool_home-class_method"></a>
Not documented.

### `user(env: ENV, home: Dir.home)` <a id="method-c-user"></a> <a id="user-class_method"></a>
CODEX_HOME and CLAUDE_CONFIG_DIR move the homes, as they do for the tools.
