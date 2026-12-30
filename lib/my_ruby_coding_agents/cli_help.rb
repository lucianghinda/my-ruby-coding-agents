# frozen_string_literal: true

module MyRubyCodingAgents
  # Usage text for the command line interface.
  module CLIHelp
    TEXT = <<~HELP.freeze
      Usage: my-ruby-coding-agents <command> [options]

      Commands:
        install [DIR]  Install or refresh the Codex agent files, the delegation
                       instructions and the Claude Code my-agents plugin (default DIR: .)
        status [DIR]   Show which files are missing, outdated, edited, or up to date
        cleanup [DIR]  Remove files that older versions left behind (default DIR: .)
        list           List bundled agents
        notes          Check the NOTES_FOLDER setup for the skills and
                       chief-of-staff (--init creates its subfolders)
        review         Local pull request review for pr-reviewer: prepare,
                       next, verdict (see `review --help`)

      Options:
        --codex        Use Codex only
        --claude       Use Claude Code only
        --agy          Use AGY CLI (.agents/agents/*.md and AGENTS.md)
        --user         Use your home folders (~/.codex, ~/.claude, ~/.gemini/config;
                       CODEX_HOME, CLAUDE_CONFIG_DIR and AGY_CONFIG_DIR move them)
                       instead of a project, so nothing is written into the repository
        --force        install: overwrite Codex agent files, including edited ones
        --no-plugin    install: do not install the my-agents plugin into Claude Code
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

      For Codex, install writes the agent files (.codex/agents/*.toml) and the
      delegation block in AGENTS.md. It refreshes generated agent files nobody
      edited and skips edited ones unless --force is given.
      For Claude Code, install writes no agent files. It writes the delegation
      block in CLAUDE.md, which names the agents as `my-agents:<name>`, and
      installs the my-agents plugin, which ships the agents: it runs
      `claude plugin marketplace add` and `claude plugin install` (project
      scope, or user scope with --user). --no-plugin skips these commands.
      --advisor, --skills and --pr-watch add their plugin to the same run, for
      each selected tool. A tool missing from PATH is skipped, and a failed
      command exits 1.
      status exits 0 when everything is up to date and 1 otherwise. It does not
      check that the plugin is installed.
      cleanup removes what older versions left behind when nobody edited it:
      agent files under the old underscore names (chief_of_staff.md), every
      Claude Code agent file this gem wrote (.claude/agents/*.md) and its hook
      script. It keeps edited files, files it did not write, symlinks and the
      current Codex agent files. With NOTES_FOLDER set it renames memory files
      from the old names and reports @-imports that still name them. install
      and status print a note when such Claude Code files are still in place;
      only cleanup removes them.
    HELP
  end
end
