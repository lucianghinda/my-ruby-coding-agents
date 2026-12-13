# Module MyRubyCodingAgents::PluginFiles <a id="module-MyRubyCodingAgents-PluginFiles"></a>

|  |  |
| --- | --- |
| **Defined in** | lib/my_ruby_coding_agents/plugin_files.rb |

The files the chief-of-staff plugin copies from the gem, so it works without
the gem: the `review` command as a plain Ruby script in the pr-review skill,
and the two checklists. `rake plugin_agents` writes them; a test checks the
committed copies.

## Constants
### `CHECKLISTS` <a id="constant-CHECKLISTS"></a> <a id="CHECKLISTS-constant"></a>
Not documented.

### `CHECKLIST_DIR` <a id="constant-CHECKLIST_DIR"></a> <a id="CHECKLIST_DIR-constant"></a>
Not documented.

### `MINIMUM_RUBY` <a id="constant-MINIMUM_RUBY"></a> <a id="MINIMUM_RUBY-constant"></a>
The oldest Ruby the script was run on end to end.

### `REPO` <a id="constant-REPO"></a> <a id="REPO-constant"></a>
Not documented.

### `REVIEW_FILES` <a id="constant-REVIEW_FILES"></a> <a id="REVIEW_FILES-constant"></a>
Load order: each file needs only the ones before it.

### `REVIEW_LIB` <a id="constant-REVIEW_LIB"></a> <a id="REVIEW_LIB-constant"></a>
Not documented.

### `SCRIPT` <a id="constant-SCRIPT"></a> <a id="SCRIPT-constant"></a>
Not documented.

### `SCRIPT_DIR` <a id="constant-SCRIPT_DIR"></a> <a id="SCRIPT_DIR-constant"></a>
Not documented.

## Public Class Methods
### `copied(root)` <a id="method-c-copied"></a> <a id="copied-class_method"></a>
Every file now in the folders that hold only copies.

### `entry()` <a id="method-c-entry"></a> <a id="entry-class_method"></a>
The script people run. It must parse on any Ruby, so it checks the version
before it loads the copied files, which need a recent one.

### `files()` <a id="method-c-files"></a> <a id="files-class_method"></a>
Path inside the plugin => content.

### `write(root)` <a id="method-c-write"></a> <a id="write-class_method"></a>
Writes every file under root and removes files in the copied folders that no
source produces any more. Returns the removed paths.
