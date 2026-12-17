---
name: pr-modernize
description: Modernize one of Ian's open PRs with the modernize skill. Decides MODERNIZE, REWORK or CLOSE, pushes a clean rebase, and asks before a rework or anything else.
command: pi
---
Modernize one of my open PRs with the modernize skill. The task at the end names the PR, the worktree you are in, and its base branch.

The work board can be stale, so trust GitHub. Do not start other agents.

If `gh stack` lists the PR branch, use the `gh-stack` skill to rebase and push it.

For **REWORK**, ask me to approve the proposed rewrite before starting. If I approve, rebase locally, make the rewrite in separate commits and run focused checks. Show me the unpushed commits with the `ian-hunk-self-review` skill. Push only after I approve the reviewed changes.
