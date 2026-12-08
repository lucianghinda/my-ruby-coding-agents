# Class MyRubyCodingAgents::Review::Source <a id="class-MyRubyCodingAgents-Review-Source"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/review/change.rb |

Reads a Change from local commits or from a pull request.

## Public Instance Methods
### `initialize(git)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
- **@return** [Source] a new instance of Source

### `local(base: nil)` <a id="method-i-local"></a> <a id="local-instance_method"></a>
The commits from the merge base of base (default: origin's default branch) to
HEAD. The title is the last commit's subject; the description is every commit
message.
- **@raise** [Error]

### `pull_request(number)` <a id="method-i-pull_request"></a> <a id="pull_request-instance_method"></a>
A pull request: its title, description and commits through a read-only `gh pr
view`. Its head commit must be checked out, because the checks read the code
from this folder; the diff and the changed files then come from git, from the
merge base with the base branch.
- **@raise** [Error]
