# frozen_string_literal: true

module MyRubyCodingAgents
  # Usage text for the command line interface.
  module CLIHelp
    TEXT = <<~HELP.freeze
      Usage: my-ruby-coding-agents <command> [options]

      Commands:
        install [DIR]  Install or refresh agents and delegation instructions (default DIR: .)
        status [DIR]   Show which files are missing, outdated, edited, or up to date
        cleanup [DIR]  Remove files that older versions left behind (default DIR: .)
        list           List bundled agents
        notes          Check the NOTES_FOLDER setup for the skills and
                       chief-of-staff (--init creates its subfolders)
        review         Local pull request review for pr-reviewer: prepare,
                       next, verdict (see `review --help`)

      Options:
        --codex        Use Codex files only
        --claude       Use Claude Code files only
        --user         Use your home folders (~/.codex, ~/.claude; CODEX_HOME and
                       CLAUDE_CONFIG_DIR move them) instead of a project, so
                       nothing is written into the repository
        --force        install: overwrite agent files, including edited ones
        --dry-run      install, cleanup: show the planned changes without changing files
        --advisor      install: also install the advisor plugin into Codex and Claude Code
        --skills       install: also install the change-workflow skills plugin
                       (codebase-research, open-decision, change-spec)
      --pr-watch     install: also install the pr-watch plugin (reports new
                     comments, reviews and CI failures on your open PRs)
        --plugin-source SOURCE
                       install: marketplace source for the plugin flags
                       (default: #{PluginInstaller::DEFAULT_SOURCE};
                       --advisor-source is an alias)
        -v, --version  Show version
        -h, --help     Show this help

      install writes missing files and refreshes generated agent files nobody
      edited. It skips edited agent files unless --force is given.
      status exits 0 when everything is up to date and 1 otherwise.
      cleanup removes agent files under the old underscore names
      (chief_of_staff.md) that nobody edited, and keeps edited files, files it
      did not write, and symlinks. With NOTES_FOLDER set it renames memory files
      from the old names and reports @-imports that still name them.
      install --advisor, --skills or --pr-watch runs `plugin marketplace add` and the
      plugin install command of each selected tool. A tool missing from PATH is skipped, and
      a failed command exits 1.
    HELP
  end
end
