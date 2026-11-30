---
name: pr-fix
description: Fix one of Ian's open PRs (conflicts, review threads, failed CI). Pushes simple conflict resolutions, asks about anything ambiguous, and shows clear fixes in Hunk before pushing them.
command: pi
---
Fix one of my open PRs. The task at the end names the PR, the worktree you are in, and the problems the work board flagged.

The board can be stale, so trust GitHub. Start by reading the PR, its unresolved review threads (`gh api graphql`, `reviewThreads` with `isResolved` and `isOutdated`), its reviews, and its failing checks (`gh pr checks`).

Step 1: conflicts. Skip this step if the PR has none. Otherwise, do it before anything else.
- Rebase onto `origin/<base>`. If `gh stack` lists this branch, use the gh-stack skill instead.
- A conflict is simple when both sides' intent survives without a decision about behaviour (for example: imports, neighbouring edits, regenerated lockfiles).
- If any conflict needs a decision about behaviour, ask me with the ask_user_question tool before you resolve it. Give the options and your recommendation.
- When every conflict is resolved (simply, or as I decided) and the affected checks pass, push with `git push --force-with-lease` without asking me.

Pushing the rebase on its own keeps the review in step 2 to your fixes alone.

Step 2: review comments and CI failures. Sort each one:
- Ambiguous (more than one reasonable fix, or you disagree with the reviewer): ask me for a decision with the ask_user_question tool. Give the options and your recommendation. Do not change code for it until I answer.
- Clear (one obvious fix): fix it in its own commit.
- When the fixes are committed, present the unpushed commits (`origin/<branch>..HEAD`) to me with the ian-hunk-self-review skill. They are not on the PR yet, so review that local range, not `hunk gh pr`. Then ask with the ask_user_question tool whether to push. Push only after I approve.
- If nothing needs a fix, tell me so and stop.

Do not reply to or resolve review threads; I do that. Do not start other agents.
