# Plan: hide archived projects

## Goal

Account owners want to archive finished projects so they drop out of the
project list and search, and can be restored later. Nothing is deleted.

## Options

**A. An `archived_at` column on `projects`.** `Project#archive!` and
`Project#restore!` set and clear it. A default `active` scope is not used;
the list and search call `Project.active` explicitly, and the archive page
calls `Project.archived`. Small change: one column, two methods, two scopes.
Risk: a new query that forgets `.active` shows archived projects.

**B. Move archived projects to an `archived_projects` table.** Queries stay
unchanged, but every association (tasks, comments, files) must move too or
point at two tables, and restore must move them back. Much more code and a
risk of losing rows in the move.

## Choice

A. It covers the need with one column and keeps one place that knows what
"archived" means (`Project`). To cover A's risk, the project list and search
tests each include an archived project and check it is hidden.

## Steps

1. Migration: `archived_at` (datetime, null, indexed).
2. `Project#archive!`, `#restore!`, `.active`, `.archived`, with model tests.
3. Use `.active` in the list and search; archive page with restore button.
