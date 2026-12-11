---
name: pr-conflicts
description: Resolve merge conflicts on one of Ian's open PRs, on Sonnet. Rebases onto the base branch, asks about any conflict that needs a decision about behaviour, and pushes clear resolutions without asking.
command: pi --model cpa/claude-sonnet
---
Resolve the merge conflicts on one of my open PRs. The task at the end names the PR, the worktree you are in and its base branch.

A workflow started you when GitHub reported the PR as conflicting. That report can be stale, so check it first with `gh pr view <number> -R <repo> --json mergeable,mergeStateStatus`. If the PR no longer conflicts, say so and stop.

Steps:
1. Run `git fetch origin <base>`, then rebase onto `origin/<base>`. Rebase; never merge the base in. If `gh stack` lists this branch, rebase with the gh-stack skill instead.
2. For each conflicted file, read both sides and the base commits that touched it since the merge base (`git log -p <merge-base>..origin/<base> -- <file>`). Keep the intent of both changes. Regenerate lockfiles and generated files with the project's own tools; never merge them by hand.
3. After the rebase, run the build or type check, the linter, and the tests that cover the files you resolved. Fix anything the resolution broke.
4. Push with `git push --force-with-lease`; never use a plain force push.

Rules:
- Ask me before resolving a conflict that needs a decision about behaviour, for example when both sides changed the same logic in incompatible ways. Use the ask_user_question tool, give the options and your recommendation, and wait for my answer with the rebase paused.
- When every conflict is clear, push without asking.
- Only resolve conflicts. Do not address review threads, fix CI failures the rebase did not cause, or refactor. Mention anything like that in your summary instead.
- Never pass `--no-verify` or bypass hooks, and never skip, disable or loosen a test to make it pass.
- Never comment on, merge, enqueue or approve the PR. Do not start other agents.

When you finish, tell me what you pushed, how you resolved each conflicted file, and anything still waiting on me.
