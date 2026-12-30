# Class MyRubyCodingAgents::PluginInstaller <a id="class-MyRubyCodingAgents-PluginInstaller"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/plugin_installer.rb |

Installs plugins from this repository's marketplace (my-agents, advisor,
change-workflow, pr-watch) into Codex and Claude Code by running each tool's
own marketplace and plugin commands. Both tools accept repeated runs, so an
install can be rerun safely.

## Constants
### `COMMANDS` <a id="constant-COMMANDS"></a> <a id="COMMANDS-constant"></a>
For each tool: the command that adds the marketplace (given its source) and
the command that installs one plugin (given its name, scope and source). Codex
plugins are always per user, so Codex ignores the scope. AGY knows no
marketplace by our name, so it installs each plugin from the source.

### `DEFAULT_RUNNER` <a id="constant-DEFAULT_RUNNER"></a> <a id="DEFAULT_RUNNER-constant"></a>
Runs a command in dir. Returns [output, success] or nil when the executable is
not on PATH.

### `DEFAULT_SOURCE` <a id="constant-DEFAULT_SOURCE"></a> <a id="DEFAULT_SOURCE-constant"></a>
Not documented.

### `GITHUB_REPO` <a id="constant-GITHUB_REPO"></a> <a id="GITHUB_REPO-constant"></a>
Not documented.

### `MARKETPLACE` <a id="constant-MARKETPLACE"></a> <a id="MARKETPLACE-constant"></a>
Not documented.

## Public Class Methods
### `agy_base(source)` <a id="method-c-agy_base"></a> <a id="agy_base-class_method"></a>
Where AGY finds the plugins folder: <code>owner/repo</code> becomes its GitHub
URL, a checkout path or a URL stays as it is.

## Public Instance Methods
### `initialize(dir:, targets:, plugins:, source: DEFAULT_SOURCE, runner: DEFAULT_RUNNER)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
plugins maps each target to the names of its plugins. A target with no plugin
runs no command.
- **@return** [PluginInstaller] a new instance of PluginInstaller

### `install(out:, dry_run: false, scope: "project")` <a id="method-i-install"></a> <a id="install-instance_method"></a>
Runs the commands for every target. Returns true when none failed. A tool
missing from PATH is skipped, not failed, and the commands to run once it is
there are printed. scope is "project" (Claude Code installs into dir) or
"user".
