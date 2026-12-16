# Module MyRubyCodingAgents::CLIOptions <a id="module-MyRubyCodingAgents-CLIOptions"></a>

|  |  |
| --- | --- |
| **Defined in** | lib/my_ruby_coding_agents/cli_options.rb |

Parses the options of the install, status, notes and cleanup commands. Removes
them from argv, leaving at most the target directory.

## Constants
### `DRY_RUN` <a id="constant-DRY_RUN"></a> <a id="DRY_RUN-constant"></a>
The --dry-run text of each command that has the option.

## Public Class Methods
### `add_command_options(opts, options, command)` <a id="method-c-add_command_options"></a> <a id="add_command_options-class_method"></a>
Not documented.

### `add_install_options(opts, options)` <a id="method-c-add_install_options"></a> <a id="add_install_options-class_method"></a>
Not documented.

### `parse(command, argv, out:)` <a id="method-c-parse"></a> <a id="parse-class_method"></a>
Raises OptionParser::ParseError on bad options. Prints the command's help to
out and sets :help when asked for it.
- **@raise** [OptionParser::InvalidArgument]

### `parser(command, options, out)` <a id="method-c-parser"></a> <a id="parser-class_method"></a>
Not documented.

### `show_help(opts, options, out)` <a id="method-c-show_help"></a> <a id="show_help-class_method"></a>
Not documented.

### `user_with_dir?(options, argv)` <a id="method-c-user_with_dir-3F"></a> <a id="user_with_dir?-class_method"></a>
- **@return** [Boolean]
