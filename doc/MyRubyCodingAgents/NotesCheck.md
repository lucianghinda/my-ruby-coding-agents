# Class MyRubyCodingAgents::NotesCheck <a id="class-MyRubyCodingAgents-NotesCheck"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/notes_check.rb |

Checks that the notes folder works for the selected tools. The skills and
chief-of-staff write research, specs, open decisions and the work log to
NOTES_FOLDER, a folder outside every repository. Each check returns the
problems it found as plain sentences with the fix.

## Constants
### `SKILLS` <a id="constant-SKILLS"></a> <a id="SKILLS-constant"></a>
Not documented.

### `STARTERS` <a id="constant-STARTERS"></a> <a id="STARTERS-constant"></a>
Starter files init writes when they are missing.

### `SUBFOLDERS` <a id="constant-SUBFOLDERS"></a> <a id="SUBFOLDERS-constant"></a>
Not documented.

## Public Instance Methods
### `agy_problems()` <a id="method-i-agy_problems"></a> <a id="agy_problems-instance_method"></a>
Not documented.

### `claude_problems()` <a id="method-i-claude_problems"></a> <a id="claude_problems-instance_method"></a>
Not documented.

### `codex_problems()` <a id="method-i-codex_problems"></a> <a id="codex_problems-instance_method"></a>
Not documented.

### `init()` <a id="method-i-init"></a> <a id="init-instance_method"></a>
Creates the notes folder, its standard subfolders and the starter files.
Returns the paths created.

### `initialize(targets:, env: ENV, home: Dir.home)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
env and home are injectable for tests.
- **@return** [NotesCheck] a new instance of NotesCheck

### `problems()` <a id="method-i-problems"></a> <a id="problems-instance_method"></a>
Not documented.
