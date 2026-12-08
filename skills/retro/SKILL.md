---
name: retro
description: Run a retrospective on a pi coding session and turn what went wrong into fixes for the agent's environment.
disable-model-invocation: true
---

The user has asked for a **retrospective**. You are finding improvements to the coding agent's **environment** (steering files, skills, reviewers, checks, tools) so future runs go better. The session is the evidence. The output is environment fixes, plus repairs to any bad tests the session left behind.

## Steps

1. Read the session. Default to the current one unless the user names another.
   - `scripts/session-digest` prints a summary and a turn overview of the current session; a **turn** starts at each user prompt. Pass a session ID prefix or `.jsonl` path for another session, and use `--list [N] [--cwd DIR]` to find it.
   - Drill in with `--conversation [A-B]` for the full prompts and replies of turns A to B, `--turn K` for one turn's timeline, `--calls A-B` for a range of tool calls (page through a large turn this way), `--call N` for one call's full arguments and result, and `--grep REGEX` to search calls, replies, and thinking. Reach for the raw JSONL only when these fall short.
   - Every instruction that redirects, rejects, or repeats a request is a **correction**, the strongest evidence a session holds. Corrections arrive as user prompts, and also through tool results: messages the agent read from a file or inbox, review notes, PR comments. When the user prompts are mechanical (an orchestrator's pings), find where the real instructions came from and read them.

   Done when you can retell the session: what the user asked for, where the agent lost time or tokens, and every correction.

2. Look for candidates in these categories.

   - **Safety and honesty**: did the agent run a destructive or irreversible command without the user's go-ahead (dropping data, answering a data-loss prompt with `yes`, force-pushing)? Did it claim a result the evidence does not support, such as "all checks pass" while an error stands? Did it agree with a correction before checking it? Fix the guidance in front of the agent at that moment first, such as a line beside the dangerous command in the repo's docs or a verification step in a skill, and add a guardrail where the action is mechanical, such as a hook that blocks the command. _Use when_ the session changed shared state or data, or reported results to the user.
   - **Navigation**: how easy was it for the agent to find the right files? Are there hidden dependencies between files? Would a **navigation pointer** make it easier? Did the agent find an instruction file (a nested `AGENTS.md`, a doc a pointer named) and never open it? That is a **dead pointer**, and the work it governed is suspect. _Use when_ the session took a long time to find a piece of information, or listed an instruction file without reading it.
   - **Automated checks**: are there automated checks that could catch errors the agent made? Linting, typing, tests, filesystem linters? Read the repo's own check command first (its build-tool `lint`/`check` scripts, its pre-commit hook, its CI workflow), so a check that already exists but sits unwired or silently broken is the finding, not a reinvention. A repo with no **guardrail** (no pre-commit hook and no CI job running its lint/typecheck/test command) is itself a finding. _Use when_ the agent made a mistake an automated check could have caught, or the repo has no guardrail at all.
   - **Review rules**: should a reviewer be given a new rule to enforce? Should an existing rule be removed or clarified? A review rule is a **backstop**, so pair it with the prevention fix (see [Prevention first](#prevention-first)). Classify the violation first. A **mechanical** one (a fixed syntactic pattern, a banned API, an import shape, a file-location rule) gets a deterministic check: a custom rule in the repo's own linter, a pre-commit hook, or a CI job, whichever the repo's existing guardrail makes cheapest. Reserve reviewer rules for genuine **judgement calls** (cross-file consistency, matching the surrounding style). _Use when_ a reviewer missed a mistake, or no review ran.
   - **Steering files**: are there instructions in an `AGENTS.md` that belong in a skill loaded at the moment they matter, or in an automated check, instead? Does any instruction **pull** the wrong way? The digest's system prompt table shows what each section costs on every turn. _Use when_ the global or repo `AGENTS.md` is large, or the agent ignored one of its instructions.
   - **Skills**: compare the skills the digest lists as read and as available with what the task needed, and judge every skill that was read, including the repo's own (in its `.agents/skills/`): did it help, misfire, or mislead? A **missed trigger** is a skill that should have loaded but did not, because its description lacks the words the user used. A **false trigger** is a skill that loaded and spent context on a task it does not cover. **Misleading instructions** sent the agent the wrong way: stale commands, or steps that contradict `AGENTS.md`. _Use when_ the session needed specialised knowledge, or a skill loaded.
   - **Test quality**: read [`references/writing-good-tests.md`](references/writing-good-tests.md), then judge every test the session wrote or changed. Those are the digest's "Test files touched", tests written through bash, and tests the user flagged. For each test, **name the break** it catches and run the **mutation check** on the code under test. A test that only an intentional decision can fail is a **change detector**. Each finding carries two fixes. First, rework the test to assert behaviour, or delete it. Second, fix why it was written, [prevention first](#prevention-first): find the test guidance the author had when writing it (the testing skills the digest lists as read or available, such as a repo's own `testing` skill or pstack's `tdd`, and the test rules in `AGENTS.md`), compare it with `writing-good-tests.md`, and fix the **gap** or **pull** the comparison shows. When the author is outside the session, as in a review of someone else's pull request, fix the guidance the repo gives every author. A reviewer or lint rule backs this up. _Use when_ the session touched a test file.
   - **Tool economy**: did the agent make expensive, failing, or repeated tool calls that could be streamlined? Explain the failures by their cause, not their count: a recurring pattern (an edit idiom that fails silently, a polling loop) is one finding. Is any custom tooling (CLIs, MCP servers) particularly token-inefficient? Did **context pressure** build: a peak context near the model's window, or a long session with no compaction or hand-off to fresh context? The digest's totals, largest results, failed calls, and repeated calls are the starting point. _Use when_ the agent made an expensive call, calls failed or repeated, or the session ran long.
   - **No-ops**: look for instructions in steering files that do not change the agent's behaviour. _Use when_ the steering files are large and unwieldy.
   - **Information access**: look for ways to give the agent information it lacked: teeing dev server logs, read-only access to third-party services. _Use when_ a crucial piece of information was not available to the agent.

   Done when every category has been checked against its _Use when_ condition, and every correction maps to a candidate or to a stated reason it needs none.

3. Route each candidate to the file it changes, and to the owner of that file (see [Ownership](#ownership)). The owner can be a different repo from the session's: a finding about the global `AGENTS.md` from a session in a work repo belongs to the dotfiles.

4. Before writing out any fix to a steering file or skill, read the `writing-for-agents` skill (`SKILL.md` and `SKILL-MECHANICS.md`); those fixes follow it. Then present the candidates in order of severity: how often the problem will recur, times what it costs each time. For each one, give:
   - the category and the evidence (digest call numbers, the user's own words);
   - the prevention fix where the mistake was made, any backstop, and the file and owner each lands on;
   - its disposition. **In scope** means the fix finishes the session's own change, such as reworking a change detector the session just wrote. **Follow-up** means everything else.

   For a vendored or generated file, offer both routes from [Ownership](#ownership) and let the user choose.

5. Act on the user's approval. Apply each approved in-scope fix. File an issue in the owning repo's issue tracker for each approved follow-up; approval is the go-ahead, so file without asking again. Done when every candidate is applied, filed (report the link), or declined by the user.

## Reference

### Prevention first

A mistake is cheapest to stop where it is made. For every finding, first ask what the agent had in front of it at the moment of the mistake: the skill it loaded (or should have), the `AGENTS.md` it was given, the plan or brief it followed. Fix that **guidance** first. Guidance fails in one of three ways:

- a **gap**: the rule the agent needed is missing;
- a **pull**: an instruction rewards the mistake, as a coverage target or "every line needs a test" rewards change detectors;
- a **dead pointer**: the right material exists, but nothing led the agent to it.

Checks and reviewers are the **backstop**: they catch what prevention misses, and a mechanical violation still gets a deterministic check. A finding whose only fix is a backstop states why the guidance could not prevent it.

**Context pressure** decides where prevention lives, not whether to do it. The implementing agent carries the most context (it explores, writes code, and debugs), so guidance needed at one moment, such as writing a test or a migration, goes in the skill or doc loaded at that moment, not in the always-loaded `AGENTS.md`. The reviewer carries the least (it receives a diff), which makes it the right home for judgement calls that span the whole change.

### Where the environment lives

- **Steering files**: `~/AGENTS.md` (the dotfiles' `agents/AGENTS.md`) is pushed into every agent's context on every turn, and so is each repo's `AGENTS.md`/`CLAUDE.md`. Use them sparingly, mostly for **navigation pointers** to other files.
- **Skills**: a model-invoked skill's description sits in every agent's context, so it suits reference the agent must reach on its own. A user-invoked skill suits commands. Look for existing docs and skills before writing new ones.
- **Reviewers**: `ian-reviewer` is Ian's own. pstack's `interrogate` skill and `comment-sicko` agent are vendored. Repo-specific judgement rules go in a doc the repo's reviewer reads.
- **Docs**: reference files reached through pointers from the files above.

### Ownership

- **Editable** files are changed at their source: everything in the dotfiles except the vendored files below, and the repos Ian works in.
- **Vendored or generated** files are overwritten on the next update, so a local edit does not stick:
  - skill copies in `agents/.agents/skills/` recorded in `agents/.agents/.skill-lock.json`;
  - skills linked from `~/.nix-profile/share/skills`;
  - pstack, in `agents/.agents/pstack/upstream/`, which `pstack-pi` generates (its adapter `pi.md` and `models.md` beside it are editable);
  - this skill's `references/writing-good-tests.md`.

  Offer two routes: an upstream issue or pull request, or taking ownership by moving the skill into the dotfiles' `skills/` and dropping its lock entry.
