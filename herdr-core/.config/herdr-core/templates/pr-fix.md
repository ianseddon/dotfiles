---
name: pr-fix
description: Fix one of Ian's open PRs (conflicts, review threads, failed CI). Rebases, asks about anything ambiguous, and pushes clear fixes without asking.
command: pi
---
Fix one of my open PRs. The task at the end names the PR, the worktree you are in and its base branch. It may also list problems a dispatcher flagged, or a focus such as review findings.

Flags can be stale, so trust GitHub. Before changing anything, read the PR, its unresolved review threads (`gh api graphql`, `reviewThreads` with `isResolved` and `isOutdated`), its reviews, and its failing checks (`gh pr checks`).

Keep going until all three hold:
1. The branch is up to date with its base. Rebase onto a freshly fetched `origin/<base>` when it conflicts, when GitHub reports it as behind (merge state `BEHIND`), or when `origin/<base>` is more than 48 hours or 1000 commits ahead of the merge base; otherwise leave it. Rebase; never merge the base in. If `gh stack` lists this branch, rebase with the gh-stack skill.
2. Every review thread is addressed. Human feedback comes first. Bot comments are advisory: check each claim against the code, then fix it or reply with the reason it doesn't apply, and resolve the bot's thread either way.
3. CI is green on the head commit. Read the failing logs with `gh`, fix real failures, and prove any claim that a failure isn't caused by this PR (for example, that it fails on the base branch too).

Rules:
- Ask me before deciding anything ambiguous: a conflict that needs a decision about behaviour, a fix with more than one reasonable answer, or feedback you disagree with. Use the ask_user_question tool, give the options and your recommendation, and wait for my answer before changing that part.
- When nothing is ambiguous, push without asking. Make each fix its own commit with a conventional commit message. After a rebase, push with `git push --force-with-lease`; never use a plain force push.
- You may reply to and resolve bot comments without asking. Ask me before replying to a person, and leave resolving their threads to me.
- Never pass `--no-verify` or bypass hooks, and never skip, disable or loosen a test to make it pass.
- Never merge, enqueue or approve the PR. Do not start other agents.

When you finish, tell me what you pushed, what you replied to, and anything still waiting on me.
