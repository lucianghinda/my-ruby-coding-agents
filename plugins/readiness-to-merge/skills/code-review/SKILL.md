---
name: code-review
description: Multi-angle bug-hunting code review with a confidence filter to drop false positives. Use when the user asks for a thorough bug-hunting review of a branch or diff, or as Step 2.2 of readiness-to-merge in AGY CLI, Codex, or Claude Code. Never posts to GitHub.
argument-hint: "[base-ref]"
---

# code-review — multi-angle bug hunt with confidence filtering

Find real bugs, silent failures, and rule violations in a diff while filtering out speculative noise.

## 1. Gather the change

- Diff against the base ref (default: `git diff origin/<base>...HEAD`, or uncommitted changes when no base is given) and the PR title/body when reviewing a pull request.
- Do not pass your own conclusions or hypotheses to the reviewers.

## 2. Run parallel fresh reviewers

Start fresh read-only reviewers in parallel (via `invoke_subagent` / `run_workflow` in AGY CLI, or subagents in Claude Code / Codex):

1. **Logic & edge-case bug hunter**: nil/empty values, boundary conditions, off-by-one errors, broken callers outside the diff, state-transition bugs, concurrency/retry races, and tests that do not assert what they claim.
2. **Silent-failure hunter**: swallowed exceptions, broad `rescue`, missing error propagation, misleading fallbacks that hide real failures, and missing logs/signals on failure paths.
3. **Coherence & rules reviewer**: `coherence-reviewer` against the repo's `AGENTS.md` / `CLAUDE.md` and established patterns — plus `security-reviewer` whenever the diff touches auth, permissions, tenant isolation, inputs, secrets, or persistence boundaries.

Each reviewer returns candidate findings with `path:line`, `problem`, `failure_scenario`, `evidence` (quoted code), and a confidence score (`0–100`).

## 3. Verify and filter

Before reporting:
1. Re-read the actual `path:line` and surrounding callers for every candidate finding.
2. Drop any finding with confidence below `80`, any style/nit preference, or any claim the code contradicts.
3. Deduplicate overlapping findings across reviewers and order by severity (data loss / security / crash first).

## 4. Report

Present only verified findings, each with `path:line`, what breaks, and the smallest fix. Never post comments or reviews to GitHub.
