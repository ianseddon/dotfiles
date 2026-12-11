# PR and agent-authored review

Hunk reviews my own agents' changes; tuicr reviews other people's PRs. The herdr TUI's review flow (herdr-pickr link actions and herdr-hunk-diff) was retired with the TUI on 2026-11-26 and remains in Git history.

## Other people's PRs

In gh-dash, `T` opens the selected PR in tuicr, which submits the review to GitHub. `C` or space checks the PR out as a worktrunk worktree and opens it as a Herdr space (`gh-dash/.config/gh-dash/bin/checkout-pr`).

The trial PostHog PR panel adds an agent review that prepares, and I decide. "Start review" runs the `pr-review` hc template on the runner machine, read-only. It reviews the PR on five axes (correctness, readability, architecture, security, performance) and files each issue as a finding, then goes through the change again with my lens from the `ian-reviewer` skill, drops what the code doesn't support, and drafts a comment in my voice for every finding that's left, plus a one-sentence review body. The Findings tab shows each draft beside its category (Critical, Required, Optional or Nit) and technical claim, for triage; I dismiss what I don't want. "Review in tuicr" opens the PR in tuicr and adds the open findings as draft comments by `pi reviewer`; I edit them, add my own and submit with my verdict there. "Post N to PR" posts the drafts directly as a comment review, through the `ian-reviewer` skill's `post-review` script: each comment sits on its line or file, and the script refuses the review, saying why, rather than writing a location into the text. Nothing runs automatically.

## Agent-authored changes

The agent that wrote the change opens Hunk beside itself, annotates the key areas, and collects my notes, as the `ian-hunk-self-review` skill describes. Hunk opens through hc, so it works the same for agents on the desktop and on the M75q.

## My own PRs

The work board (`herdr-app/.config/herdr-app/mods/work-board`) lists my open PRs. On a PR with conflicts, unresolved threads, requested changes or failed CI, "Dispatch Pi to fix" starts the `pr-fix` hc template in the PR's worktree, on the machine I pick. It rebases onto the base branch when needed, asks about anything ambiguous, and pushes clear fixes without asking. It may reply to and resolve bot comments; replies to people need my approval. `pr-fix` is the one fix policy: every route that starts a fixer runs it, including the trial PostHog PR panel's "Fix with pi", its findings fix and its fix-session workflow action. The one exception is the panel's conflict workflow. When one of my PRs starts to conflict, it starts the narrower `pr-conflicts` template on Sonnet. That template rebases, resolves the conflicts, asks about any that need a decision about behaviour, and pushes with a lease. It leaves review threads and CI alone.

On any PR, "Dispatch Pi to modernize" starts the `pr-modernize` template, which follows the `modernize` skill (adapted from [t3dotgg/tstack](https://github.com/t3dotgg/tstack)). It checks whether the PR still belongs on top of its base and decides MODERNIZE, REWORK or CLOSE. On MODERNIZE it rebases, checks and pushes with a lease. On REWORK it proposes the smallest rewrite and asks before making it. On CLOSE it cites the evidence and leaves the PR open.
