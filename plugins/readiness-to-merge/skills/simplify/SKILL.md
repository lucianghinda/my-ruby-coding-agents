---
name: simplify
description: Review changed code for reuse, clarity and efficiency, then apply the smallest fixes without changing behavior. Use when the user asks to simplify a diff or branch, or as Step 1 of readiness-to-merge in AGY CLI, Codex, or Claude Code.
argument-hint: "[base-ref or focus area]"
---

# simplify — review changed code and make it simpler

Inspect the diff, run three focused review passes in parallel, drop false positives, and apply only the smallest fixes that keep behavior identical and do not raise file complexity.

## 1. Identify the diff

- With a base ref (for example `origin/main`): `git diff <base>...HEAD` and `git diff --name-only <base>...HEAD`.
- Otherwise: uncommitted changes (`git diff` and `git diff --cached`); if the working tree is clean, use the latest commit (`git diff HEAD~1..HEAD`).
- Note any focus hint the caller passed (for example `error handling` or `reduce duplication`).

## 2. Run three parallel review passes

Start three fresh read-only reviewers (or one `run_workflow` parallel stage in AGY CLI), each given the diff and the list of changed files:

1. **Code reuse**: find new helpers, queries, or formatting logic that duplicate utilities, standard library / ActiveSupport methods, or patterns that already exist in the repository. Search the codebase before claiming reuse.
2. **Clarity and quality**: find dead code, needless indirection, redundant wrappers, overly deep nesting, repeated conditionals, or unclear names introduced by the diff. Never flag deliberate simplicity or idiomatic code.
3. **Efficiency**: find redundant work introduced by the diff — repeated queries, N+1 lookups, unnecessary allocations, duplicate file reads, or repeated loops over the same collection.

Each pass returns only concrete items with `path:line`, what to simplify, and why behavior stays identical.

## 3. Filter, fix, and verify

1. Merge and deduplicate the three lists. Re-read each cited `path:line` and drop anything speculative, out of scope, or likely to change behavior.
2. Apply the smallest fix for each real item. Do not refactor untouched code outside the diff.
3. For Ruby projects, re-check complexity (Skunk or Flog) when a baseline was taken; reject any "simplification" that raises a file's score.
4. Run the covering tests for every changed file.
5. Report what was simplified (and what was skipped as a false positive). Only commit when asked (or when running inside `readiness-to-merge`).
