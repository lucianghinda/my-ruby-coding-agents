# Class MyRubyCodingAgents::Review::Error <a id="class-MyRubyCodingAgents-Review-Error"></a>

|  |  |
| --- | --- |
| **Inherits** | StandardError |
| **Defined in** | lib/my_ruby_coding_agents/review/git.rb |

A review step that cannot go on: a git or gh command failed, or the bundle is
not usable. The CLI prints the message and exits 1.
