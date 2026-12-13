# Class MyRubyCodingAgents::Review::Prepare <a id="class-MyRubyCodingAgents-Review-Prepare"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/review/prepare.rb |

Deterministic prep: reads the change, the config and the guidance files, works
out the size and the safety path hits, and writes the bundle. Runs only
read-only git and gh commands.

## Constants
### `DEFAULT_DIR` <a id="constant-DEFAULT_DIR"></a> <a id="DEFAULT_DIR-constant"></a>
Where bundles go by default, under the repository root. A .gitignore in it
keeps every bundle out of commits.

### `NOTES_GUIDANCE` <a id="constant-NOTES_GUIDANCE"></a> <a id="NOTES_GUIDANCE-constant"></a>
Guidance kept in the notes folder, read before the repository's copy.

## Public Instance Methods
### `call(pr_number: nil, base: nil, title: nil, description: nil, out: nil)` <a id="method-i-call"></a> <a id="call-instance_method"></a>
Writes the bundle for pull request pr_number, or for local commits from base
to HEAD. title and description replace the ones read. out is the bundle
folder. Returns the Bundle.

### `initialize(root:, runner: Git::RUNNER, notes: ENV.fetch("NOTES_FOLDER", ""), fallback: nil)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
fallback is a folder with copies of NOTES_GUIDANCE, or nil. A copy is read
only when neither the notes folder nor the repository has that file.
- **@return** [Prepare] a new instance of Prepare
