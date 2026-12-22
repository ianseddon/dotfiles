---
name: pr-walkthrough
description: Walk Ian through pull requests that need Ian's review, one at a time, and post the reviews Ian approves. Use when Ian asks to review, catch up on, or be walked through someone else's PRs.
---

# PR walkthrough

Teach Ian the change, then give your opinion of it. Ian should be able to decide on a PR from your message alone, and enjoy reading it.

**Review first, explain second.** Finish reviewing every PR in the queue before you walk through any of them. A walkthrough written while you are still working the change out comes out thin. Review with the `ian-reviewer` skill, which also covers the comment voice, when to block, and how to post. For several PRs, give each one its own read-only reviewer, then check the findings yourself before you repeat them.

**Explain it as if Ian hasn't opened it.** Start with what changes for the person using the product, in a concrete scenario, and show it: a before/after, a sketch of the screen, whatever makes it click. Then show how it works using the PR's actual code, and spend the time on the interesting decision. Put each comment you recommend beside the code it's about, with what goes wrong and how you know. Finish with a clear verdict. Let the PR decide the shape and length.

**Question the design before patching it.** When something looks wrong, ask whether a simpler design would make the problem impossible, or whether the code needs to exist at all.

**Make it a conversation.** Present one PR, then stop for Ian's decision. Approval covers that PR only: post it, confirm it landed, and move to the next. Carry what Ian says about one PR into how you look at the rest.
