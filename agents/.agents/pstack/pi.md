# pstack in pi

pstack skills use Cursor names. In pi, read this file once per session, then map each Cursor name in a skill with the tables below. pstack is in `~/.agents/pstack/upstream/`: the skills in `skills/`, the guide in `docs/guide/`, and upstream's `README.md`. If a Cursor field has no row, drop it and say so. Never pass a field or value the tool schema rejects.

Where pstack and an `AGENTS.md` (Ian's `~/AGENTS.md` or the project's) disagree, `AGENTS.md` wins.

This file is written by hand. `pstack-pi` regenerates `upstream/` and fails when upstream's Claude Code adapter maps a Cursor name that has no row here. The first column of each row below is copied from that adapter so the check can match it.

## Tools

| Cursor | pi |
| --- | --- |
| `Task` | `subagent`, from pi-subagents. One child is `subagent({ agent, task, model })`. Several independent children, such as an arena, swarm, or interrogate panel, are one call: `subagent({ workflow: "parallel", args: { tasks: [{ agent, task, model }, ...] } })`. |
| `AskQuestion` | `ask_user_question`. In print mode (`pi -p`) it is absent, so ask in plain text. |
| Open a todolist, or copy steps into the todolist tool | pi has no todo tool. Keep the list in your reply and update it at each phase. |
| Run another pstack skill (`/name` or "the **name** skill") | `read` `~/.agents/pstack/upstream/skills/<name>/SKILL.md` and follow it. Most pstack skills are left out of the skills list in your system prompt, so a missing entry does not mean the skill is absent. When you tell the user to type it, write `/skill:<name>`. |
| `Grep`, `Glob` | `bash` with `rg` and `fd`. |
| `Await`, or waiting for a background subagent | A background child wakes this session when it finishes, so end your turn. Use `bg_wait` only when you need the result in the same turn. |
| `WebSearch`, `WebFetch` | `web_search`, `fetch_content`. |
| Cursor's built-in `create-skill` | The **skill-creator** skill. Write the prose with the **writing-for-agents** skill. |

## Subagent fields

| Cursor | pi |
| --- | --- |
| `subagent_type: generalPurpose` | `agent: "delegate"`. |
| `poteto-agent`, `comment-sicko` | `agent: "poteto-agent"`, `agent: "comment-sicko"`. Both are generated into `~/.agents/pstack/upstream/agents/`. |
| The `model:` line in `poteto-agent`'s file | Already mapped. `poteto-agent` defaults to `cpa/claude-opus-5-5` at `xhigh`. Still pass `model` on every launch, as the skill says. |
| `readonly: true` | `agent: "delegate"`, and the brief also says "do not edit files". Check `git status` afterward. |
| `readonly: false` | `agent: "delegate"`. A background child loads the parent's extensions. |
| `environment: "cloud"` | `worktree: true`. pi-subagents creates the worktree with worktrunk. Name the base the worker starts from with `options.baseRef`. |
| `environment: "local"` | Omit. |
| `cloud_base_branch: <b>` | `options: { baseRef: "origin/<b>" }`, or `refs/heads/<b>` for a local branch. |
| `run_in_background: true` | `async: true`. Children of a `workflow` call run in the background already. |
| `resume` | `subagent({ action: "resume", id, message })`, when `subagent({ action: "children.list" })` reports the child as resumable. Otherwise spawn a new agent and paste the earlier result into its brief. |
| `file_attachments` | List the paths in the brief. |
| A Project worker | A `subagent` child with `worktree: true`. |

## Models

| Cursor | pi |
| --- | --- |
| `claude-<family>-<version>-<effort>[-fast]`, such as `claude-opus-5-5-xhigh` | `model: "cpa/claude-<family>-<version>:<effort>"`, such as `cpa/claude-opus-5-5:xhigh`. Drop `-fast`: pi has no fast variant, so "Opus 5.5 always runs its `-fast` slug" does not apply. |
| A `gemini-*` or other non-Claude slug | A `gemini-*` slug is `google-ai-ultra/gemini-4-neon:<effort>` (Gemini 4 Neon through the google-ai-ultra provider). For any other slug, omit `model` so the child runs on the session model, and say so. |
| `auto` or `inherit-parent` | Omit `model`. Spawn `delegate`, not `poteto-agent`, whose default is Opus. |
| The `pstack-models.mdc` rule, `~/.cursor/rules/pstack-models.mdc` | `~/.agents/pstack/models.md`. Read it before the first subagent launch of the session. If the file or the role's line is missing, map the skill's default slug with the rows above. |
| A role value `<model> <effort>`, such as `opus high` | A role value is already a pi model, `<provider>/<model>:<effort>`, such as `cpa/claude-opus-5-5:high`. Pass it as `model` unchanged. Where a skill changes the effort token of a slug, change the part after `:`. |
| Vendors, as in arena's cross-judge rule | `cpa/claude-*` models are one vendor, Anthropic. `opencode/gpt-*` and `cpa/gpt-*` models are another, OpenAI. `google-ai-ultra/gemini-*` models are a third, Google. |

## setup-pstack

pi loads no rule files, so `setup-pstack` writes `~/.agents/pstack/models.md`, and the Models table points skills at it. Follow its steps with these changes:

- Detect. The detected models are the ones `pi --list-models` prints, written `<provider>/<model>`. Each takes the effort `low`, `medium`, `high`, or `xhigh` after a `:`, such as `cpa/claude-opus-5-5:xhigh`. The effort is the part after `:`, so the budget step works as written.
- Defaults. Map each default slug with the Models table: `claude-opus-5-5-xhigh-fast` is `cpa/claude-opus-5-5:xhigh`, `claude-opus-5-5-high-fast` is `cpa/claude-opus-5-5:high`, `claude-fable-5-2-high` is `cpa/claude-fable-5-2:high`, and `gemini-4-neon-xhigh` is `google-ai-ultra/gemini-4-neon:high`.
- Write. Write `~/.agents/pstack/models.md` with no frontmatter, then the comment lines, the `# defaults: 3` line, the `# budget` line, and one line per role. Overwrite the whole file. `~/.agents` is a link into `~/dotfiles`, so tell the user the change is in the dotfiles repository.

## Paths

| Cursor | pi |
| --- | --- |
| `.cursor/skills/`, `~/.cursor/skills/` | A project skill goes in `.agents/skills/<name>/`. A user skill goes in `~/dotfiles/skills/<name>/`, linked from `~/.agents/skills/<name>` as `../../../skills/<name>`, like Ian's other skills. |
| `~/.cursor/plugins/`, `.cursor-plugin/plugin.json` | `~/.agents/pstack/upstream/`, so poteto-mode is `~/.agents/pstack/upstream/skills/poteto-mode/SKILL.md`. Its `plugin.json` holds the version. |
| `.cursor/rules/*.mdc`, always-applied rules | The project's `AGENTS.md`, or `CLAUDE.md` where the project uses it. The model rule is the exception. See Models. |
| `.cursor/worktrees/`, Cursor's worktrees | worktrunk worktrees, at `~/.worktrees/<repo>/<branch>`. Create and remove them with `wt`, as the **worktrunk** skill says. |
| `https://github.com/cursor/plugins/blob/main/pstack/<path>` | `~/.agents/pstack/upstream/<path>` when that file exists. Read the local copy and never fetch it. Give the user the URL when they need a link. |
| Transcripts in `~/.cursor/projects/<slug>/agent-transcripts/` | pi sessions, in `~/.pi/agent/sessions/<slug>/*.jsonl`. The slug is the working directory with each `/` changed to `-`, between `--` and `--`, so `/home/ian/dotfiles` is `--home-ian-dotfiles--`. `$PI_SESSION_FILE` is the current session. Read only this workspace's folder. |

## Cursor-only features

pi has no Cursor Automations, Bugbot, Cursor cloud agents, or built-in PR tool. When a step needs one, put one line in your reply, `Skipped in pi: <step>. <reason>.`, then go on to the next step. Do not stop, ask, or retry. When a later step needs what the skipped step made, such as a URL or a key, leave a placeholder and name it in the line.

| Cursor | pi |
| --- | --- |
| Cursor Automations: routines, `update_state` routine calls, `api2.cursor.sh/automations` webhooks, routine wakes, and `SendToUser` secret requests | Skip with the line. |
| Bugbot | Bugbot comments on a GitHub PR are ordinary review threads, so triage them with the forge command that the step gives. Skip a step that starts, waits for, or configures Bugbot when the PR has no Bugbot check or comment. |
| Cursor cloud agents | `environment: "cloud"` maps to a worktree, as in Subagent fields. Skip a step that needs the cloud agent itself, such as its dashboard status or its own machine. |
| A built-in PR tool | Use the forge command that the step gives, such as `gh pr create`, with the **gh** skill. That is not a skip, so write no line. |
| `/loop` and custom modes | pi has neither. For "keep going until done", follow the Autonomous run playbook in this session. |
| `/deslop` from `cursor-team-kit` | The **deslop** skill, `~/.agents/skills/deslop/SKILL.md`. `read` it and follow it. When you tell the user to type it, write `/skill:deslop`. |
| `control-ui` from `cursor-team-kit` | The **agent-browser** skill. |
| `control-cli` from `cursor-team-kit` | Not installed. Drive a CLI with `bash`. For a full-screen TUI, skip with the line. |
