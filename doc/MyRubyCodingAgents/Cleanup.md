# Class MyRubyCodingAgents::Cleanup <a id="class-MyRubyCodingAgents-Cleanup"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/cleanup.rb |

Removes what older gem versions left behind: agent files under the old
underscore names, the Claude Code agent files and the hook script the gem
wrote before those agents moved to the my-agents plugin, and memory files in
the notes folder under the old names. Current Codex agent files stay. It plans
every step first, then prints and applies the plan, so a dry run prints the
same paths as a real run.

## Constants
### `HOOK_SCRIPT` <a id="constant-HOOK_SCRIPT"></a> <a id="HOOK_SCRIPT-constant"></a>
The hook script older versions wrote for the Claude Code agents, relative to
the folder that holds the Claude Code agents folder.

### `OLD_NAMES` <a id="constant-OLD_NAMES"></a> <a id="OLD_NAMES-constant"></a>
The agent names before they moved to hyphens. A fixed list: a file a person
named with underscores is never matched by a pattern.

### `RENAMES` <a id="constant-RENAMES"></a> <a id="RENAMES-constant"></a>
Old name => current name.

## Public Class Methods
### `leftover_note(dir:, user:)` <a id="method-c-leftover_note"></a> <a id="leftover_note-class_method"></a>
The line `install` and `status` print while a cleanup would still remove
Claude Code files of an older install, else nil. dir is the directory as the
user gave it, or nil.

## Public Instance Methods
### `initialize(dir:, targets:, user:, notes:)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
user: true cleans each tool's home folder instead of dir. notes is the notes
folder (NOTES_FOLDER); empty leaves memory files alone.
- **@return** [Cleanup] a new instance of Cleanup

### `removable()` <a id="method-i-removable"></a> <a id="removable-instance_method"></a>
The files a run would remove.

### `run(out:, dry_run:)` <a id="method-i-run"></a> <a id="run-instance_method"></a>
Prints one line per step and a summary. Changes nothing when dry_run is true.
Returns the steps.
