---
name: modernize
description: Brings an old PR up to date and decides whether it should still exist. Use when asked to modernize, rebase, or revive a PR.
---

# Modernize

Modernize the idea, not just the branch. A clean rebase does not prove that the PR still belongs in the product.

## Guardrails

- Fetch first: the PR's base branch, its head, and any branch it depends on. Work from `origin/<base>`, never a local copy of it.
- Treat existing worktree changes as the user's. If the worktree is dirty or another agent works in it, ask before touching it.
- Modernizing authorizes rebasing and updating the PR branch. Merging, closing, changing the base branch and expanding scope each need the user's explicit permission.
- Push a rebased branch only with `--force-with-lease=<branch>:<sha>`, where `<sha>` is the head you recorded before rebasing.
- Leave the PR's conversation to the user: post no comments, and reply to or resolve no review threads.
- If `gh stack` lists the branch, rebase with the `gh-stack` skill.

## 1. Establish the PR's intent

Record the PR's URL, state, base, head repository and branch, head SHA, checks and review state. Read its title, body, linked issues, commits, review threads and complete diff. Then state the smallest coherent goal the PR was trying to reach, before judging how it reaches it.

Record the merge base, so the PR's own changes and the base branch's later changes can be compared separately.

## 2. Check what changed around it

Read the commits and diffs that landed on the base branch since the merge base. Search merged and open PRs whenever titles, code paths or behaviour suggest a replacement or a competing implementation.

Look past overlapping lines:

- Has the same user-facing problem already been solved?
- Did APIs, types, schemas, dependencies or architectural boundaries change?
- Do both sides now claim the same behaviour or invariant?
- Was the code the PR changes deleted, moved, or deliberately simplified?
- Would landing the PR restore an old behaviour, or create a second way to do one thing?
- Is the original benefit still worth its maintenance cost?

A PR with no Git conflicts can still be out of date.

## 3. Choose a disposition

Pick one before you push anything:

- **MODERNIZE**: the goal is still useful and the implementation is still the right shape. Go to step 4.
- **REWORK**: the goal is still useful, but a mechanical rebase would keep the wrong implementation. Go to step 5.
- **CLOSE**: the PR is superseded, obsolete, wrong in direction, or no longer worth its cost. Cite the concrete evidence and go to step 6. Leave closing it to the user.

Age alone is not evidence, and past effort is no reason to keep a PR alive.

## 4. MODERNIZE: rebase without losing intent

1. Rebase the PR's commits onto the freshly fetched `origin/<base>`.
2. Resolve each conflict by the PR's intent and the base branch's newer invariants. If a conflict reveals a product or architecture disagreement, return to step 3. If the disposition is still MODERNIZE but the conflict needs a decision about behaviour, ask the user with the ask_user_question tool. Give the options and your recommendation.
3. Compare the old and new commit series with `git range-diff <merge-base>..<old-head> origin/<base>..HEAD`, then read the final diff. Confirm that no intended behaviour disappeared and no behaviour the base already has came back.
4. Run the repository's focused checks for the touched area. Tell real failures apart from ones already on the base branch or caused by infrastructure.
5. Push with the lease from the guardrails, without asking. If the lease fails, fetch and reassess; never overwrite the new remote work.

Go to step 6.

## 5. REWORK: propose the smallest credible rewrite

Explain the rewrite: what changes, what stays, and why a mechanical rebase is not enough. Then ask the user with the ask_user_question tool whether to do it now.

If they say yes, rebase as in step 4 (items 1 and 2) and make the rewrite in its own commits. Run the focused checks. Present the unpushed commits (`origin/<branch>..HEAD`) with the `ian-hunk-self-review` skill, then ask whether to push. Push with the lease only after the user approves.

## 6. Report

Lead with the disposition and its reason. Then cover:

- the meaningful changes on the base branch;
- conceptual conflicts, or that none were found;
- the rebase and push result, if any;
- the checks run and their results;
- the decision or work that remains, with a link to the PR.

Keep observed facts apart from judgement, and name what you could not verify.
