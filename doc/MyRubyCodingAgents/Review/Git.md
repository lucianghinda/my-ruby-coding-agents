# Class MyRubyCodingAgents::Review::Git <a id="class-MyRubyCodingAgents-Review-Git"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/review/git.rb |

Runs read-only git and gh commands in the repository.

## Constants
### `RUNNER` <a id="constant-RUNNER"></a> <a id="RUNNER-constant"></a>
Runs argv in dir. Returns [stdout, success], or nil when the executable is not
on PATH.

## Attributes
### `root` [R] <a id="attribute-i-root"></a> <a id="root-instance_method"></a>
Returns the value of attribute root.

## Public Instance Methods
### `initialize(root, runner: RUNNER)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
- **@return** [Git] a new instance of Git

### `run(*argv)` <a id="method-i-run"></a> <a id="run-instance_method"></a>
stdout of the command; raises Error when it fails.
- **@raise** [Error]

### `try(*argv)` <a id="method-i-try"></a> <a id="try-instance_method"></a>
stdout of the command, or nil when it fails or is missing.
