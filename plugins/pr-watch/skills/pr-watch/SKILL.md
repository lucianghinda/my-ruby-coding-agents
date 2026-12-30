---
name: pr-watch
description: Use when the user wants to know what happened on their open pull requests — "watch my PRs", "anything new on my PRs", "did CI fail anywhere", "who commented", "check my PRs every 10 minutes". Runs a script that compares your open PRs with the last run and reports new comments, reviews and review-thread replies from other people, CI turning red or green, merge conflicts, review decisions, commits pushed by someone else, and PRs merged or closed; then reads each event and says what it needs from you. Read-only on GitHub. NOT for reviewing a PR's code (coherence-reviewer, security-reviewer) and NOT for checking whether other people's PRs are ready to merge (pr-readiness-checker).
argument-hint: "[--search \"org:acme\"] — limit to some repositories"
allowed-tools: [Read, Grep, Glob, "Bash(ruby *)", "Bash(gh pr view *)", "Bash(gh pr checks *)", "Bash(gh run view *)"]
---

# pr-watch — what changed on your open pull requests

The script does the watching; you explain what it found. It needs `gh` logged in (`gh auth status`) and `ruby` on PATH.

## 1. Run the script

```bash
ruby <this skill's base directory>/scripts/pr_watch.rb --json $ARGUMENTS
```

It searches `is:pr is:open author:@me`, so it covers every repository you can see. `--search "org:acme"` narrows it. It keeps the last snapshot in `~/.local/state/my-ruby-coding-agents/pr-watch.json` (`$XDG_STATE_HOME` moves it; `--state FILE` picks another file, for example one per employer).

- The first run prints a summary line and records the baseline; there are no events yet. Say so, and give the summary.
- `[]` means nothing changed: reply in one line.
- Otherwise each event has `kind`, `repo`, `title`, `url`, `pr` and `text`.

Your own comments, reviews and pushes are never events.

## 2. Say what each event needs

Group the events by PR. For each PR, one line on what happened, then what it needs from you:

- `comments`, `replies`, `review`: read the new text (`gh pr view <pr> --comments`; the event `url` links to it). Say whether it asks a question, requests a change, or only acknowledges. A `changes requested` review lists what to change.
- `ci` failing: find the failed run and its first real error (`gh pr checks <pr>`, then `gh run view <run-id> --log-failed`). Name the job, the failing test or step, and the error line. Do not guess a cause the log does not show.
- `conflict`: say which base branch moved, if `gh pr view <pr> --json baseRefName` makes it clear.
- `push`: someone else pushed to your branch; say who, and to pull before you push again.
- `decision` and `closed`: report as they are.

Order the PRs by what blocks you most: failing CI and changes requested first, then questions, then the rest. End with the one thing to do first.

## 3. Never write to GitHub

No comments, reviews, re-runs, merges, pushes, labels or closes. When a reply is needed, draft it in your answer for the user to post.

## Running it on a schedule

- **In Claude Code:** `/loop 10m /pr-watch` runs this skill every ten minutes in the session.
- **In AGY CLI:** `/schedule` (e.g. every 10 minutes with `*/10 * * * *`) runs this skill on a recurring schedule in the session.
- **Without a model** (no tokens): run the script from cron or launchd with `--notify`, which shows a desktop notification (macOS `osascript`, Linux `notify-send`) when something changed:
  ```cron
  */10 * * * * PATH=/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin ruby /path/to/pr_watch.rb --notify --state ~/.local/state/my-ruby-coding-agents/pr-watch-scheduled.json >> ~/.local/state/my-ruby-coding-agents/pr-watch.log 2>&1
  ```
  On macOS, prefer a LaunchAgent: it runs in your login session, so `gh` reads its token from the keychain and no `GH_TOKEN` is needed. In `~/Library/LaunchAgents/<label>.plist`, set `ProgramArguments` to `/usr/bin/ruby`, the script path, `--notify`, `--state` and an absolute state path (launchd does not expand `~`). Also set `EnvironmentVariables` `PATH` to include the folder with `gh`, `StartInterval` to `600`, and `StandardOutPath`/`StandardErrorPath` to log files. Then run `launchctl bootstrap gui/$(id -u) <plist>`. To stop it, run `launchctl bootout gui/$(id -u)/<label>` and delete the plist.
  Give the scheduled run its own `--state` file, as above. Each run moves its snapshot forward, so a shared file would leave nothing for `/pr-watch` to explain when the notification arrives.
