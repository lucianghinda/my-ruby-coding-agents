# Class MyRubyCodingAgents::Review::Command <a id="class-MyRubyCodingAgents-Review-Command"></a>

|  |  |
| --- | --- |
| **Inherits** | Object |
| **Defined in** | lib/my_ruby_coding_agents/review/command.rb |

The `review` command: prepare a bundle, list the check runs still due, and
decide the verdict.

## Constants
### `PROGRAM` <a id="constant-PROGRAM"></a> <a id="PROGRAM-constant"></a>
How the gem runs this command. The chief-of-staff plugin's script passes its
own `ruby <path>` instead.

### `USAGE` <a id="constant-USAGE"></a> <a id="USAGE-constant"></a>
Not documented.

## Public Instance Methods
### `initialize(argv, out:, err:, runner: Git::RUNNER, program: PROGRAM, guidance_fallback: nil)` <a id="method-i-initialize"></a> <a id="initialize-instance_method"></a>
guidance_fallback is a folder with copies of the guidance files, read when
neither the notes folder nor the repository has one.
- **@return** [Command] a new instance of Command

### `run()` <a id="method-i-run"></a> <a id="run-instance_method"></a>
Not documented.
