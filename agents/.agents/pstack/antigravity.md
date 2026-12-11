# pstack in Antigravity

pstack skills use Cursor names. In the Antigravity CLI (`agy`), read this file once per session, then map each Cursor name in a skill with the tables below. pstack is in `~/.agents/pstack/upstream/`: the skills in `skills/`, the guide in `docs/guide/`, and upstream's `README.md`. `~` is the home directory. Expand it to an absolute path wherever a tool needs one, such as `read_file`. If a Cursor field has no row, drop it and say so. Never pass a field or value the tool schema rejects.

Where pstack and an `AGENTS.md` (Ian's `~/AGENTS.md` or the project's) disagree, `AGENTS.md` wins.

This file is written by hand. `pstack-pi` regenerates `upstream/` and fails when upstream's Claude Code adapter maps a Cursor name that has no row here. The first column of each row below is copied from that adapter so the check can match it.

## Tools

| Cursor | Antigravity |
| --- | --- |
| `Task` | `invoke_subagent`, with `TypeName`, a 2 to 5 word `Role`, and the brief as `Prompt`. Every subagent runs in the background. For several independent children, such as an arena, swarm, or interrogate panel, make one `invoke_subagent` call per child in the same turn. |
| `AskQuestion` | `ask_question`. When it is unavailable, as in print mode (`agy -p`), ask in plain text. |
| Open a todolist, or copy steps into the todolist tool | `update_steps`. Each call replaces the whole list, which holds at most 12 steps. |
| Run another pstack skill (`/name` or "the **name** skill") | `read_file` `~/.agents/pstack/upstream/skills/<name>/SKILL.md` and follow it. Most pstack skills are hidden from your skills list, so a missing entry does not mean the skill is absent. When you tell the user to type it, write `/<name>`. pstack's **swarm** skill is the exception: `/swarm` runs Antigravity's own swarm, so tell the user to ask for pstack's swarm by name. |
| `Grep`, `Glob` | `run_command` with `rg` and `fd`. |
| `Await`, or waiting for a background subagent | A subagent sends its result to you as a message when it finishes. End your turn, or do other work until it arrives. `manage_subagents` with `Action: "list"` shows which are still running. |
| `WebSearch`, `WebFetch` | `search_web`. Antigravity has no fetch tool, so fetch a page with `run_command` and `curl -sL <url>`. |
| Cursor's built-in `create-skill` | The **skill-creator** skill. Write the prose with the **writing-for-agents** skill. |

## Subagent fields

| Cursor | Antigravity |
| --- | --- |
| `subagent_type: generalPurpose` | `TypeName: "self"`. |
| `poteto-agent`, `comment-sicko` | Before the first launch of either in a session, register it with `define_subagent`. Take `Name` and `Description` from the frontmatter of `~/.agents/pstack/upstream/agents/<name>.md`, and `SystemPrompt` from the text below its frontmatter. Set `EnableWriteTools: true`, because both edit files. Then launch it with `invoke_subagent` and `TypeName: "<name>"`. |
| The `model:` line in `poteto-agent`'s file | Ignore it. It names a pi model. Choose `Model` with the Models table. |
| `readonly: true` | `TypeName: "self"`, and the brief also says "do not edit files". Check `git status` afterward. |
| `readonly: false` | `TypeName: "self"`. |
| `environment: "cloud"` | `Workspace: "branch"`, which gives the subagent its own Git worktree. Antigravity creates it under `~/.gemini/antigravity-cli/worktrees/` and removes it when the subagent is killed. |
| `environment: "local"` | Omit `Workspace`. The subagent shares your workspace. |
| `cloud_base_branch: <b>` | Tell the worker to check out `<b>` first. |
| `run_in_background: true` | Omit. Subagents always run in the background. |
| `resume` | `send_message` to the subagent's conversation ID. An idle subagent wakes with its earlier context. A killed one cannot resume, so spawn a new agent and paste the earlier result into its brief. |
| `file_attachments` | List the paths in the brief. |
| A Project worker | A subagent with `Workspace: "branch"`. |

## Models

`invoke_subagent` takes a model tier, not a named model: `inherit`, `flash_lite`, `flash`, or `pro`. So a pstack subagent runs on your own model, and its role model and effort do not apply.

| Cursor | Antigravity |
| --- | --- |
| `claude-<family>-<version>-<effort>[-fast]`, such as `claude-opus-5-5-xhigh` | Omit `Model`, so the subagent runs on your model. When the slug names a different model, say so once. |
| A `gemini-*` or other non-Claude slug | Omit `Model`, and say so once. |
| `auto` or `inherit-parent` | Omit `Model`. Spawn `self`, not `poteto-agent`. |
| The `pstack-models.mdc` rule, `~/.cursor/rules/pstack-models.mdc` | `~/.agents/pstack/models.md`, which holds pi models. Read it before the first subagent launch of the session, but use it only for counts: a panel role with three values launches three subagents. If the file or the role's line is missing, use the count in the skill. |
| A role value `<model> <effort>`, such as `opus high` | A role value is a pi model, such as `cpa/claude-opus-5-5:high`. Omit `Model` for it. Where a skill raises or lowers effort, tell the subagent in its brief how hard to think instead. |
| Vendors, as in arena's cross-judge rule | Every subagent runs on your model, so a rule that needs another vendor cannot be met. Put one line in your reply, `Skipped in Antigravity: <rule>. Every subagent runs on the session model.`, and go on with the same model. |

## setup-pstack

`~/.agents/pstack/models.md` holds pi models, and Antigravity cannot pick a model per role. Do not follow `setup-pstack` in Antigravity. Tell the user to run `/skill:setup-pstack` in pi, and stop.

## Paths

| Cursor | Antigravity |
| --- | --- |
| `.cursor/skills/`, `~/.cursor/skills/` | A project skill goes in `.agents/skills/<name>/`. A user skill goes in `~/dotfiles/skills/<name>/`, linked from `~/.agents/skills/<name>` as `../../../skills/<name>`, like Ian's other skills. Antigravity loads both folders. |
| `~/.cursor/plugins/`, `.cursor-plugin/plugin.json` | `~/.agents/pstack/upstream/`, so poteto-mode is `~/.agents/pstack/upstream/skills/poteto-mode/SKILL.md`. Its `plugin.json` holds the version. |
| `.cursor/rules/*.mdc`, always-applied rules | The project's `AGENTS.md` or `GEMINI.md`. The model rule is the exception. See Models. |
| `.cursor/worktrees/`, Cursor's worktrees | worktrunk worktrees, at `~/.worktrees/<repo>/<branch>`. Create and remove them with `wt`, as the **worktrunk** skill says. Antigravity manages its own subagent worktrees, so leave those alone. |
| `https://github.com/cursor/plugins/blob/main/pstack/<path>` | `~/.agents/pstack/upstream/<path>` when that file exists. Read the local copy and never fetch it. Give the user the URL when they need a link. |
| Transcripts in `~/.cursor/projects/<slug>/agent-transcripts/` | Antigravity stores conversations as binary SQLite files in `~/.gemini/antigravity-cli/conversations/`, which you cannot read as text. Skip a step that reads transcripts with the line in Cursor-only features, and use what is in this conversation. |

## Cursor-only features

Antigravity has no Cursor Automations, Bugbot, Cursor cloud agents, or built-in PR tool. When a step needs one, put one line in your reply, `Skipped in Antigravity: <step>. <reason>.`, then go on to the next step. Do not stop, ask, or retry. When a later step needs what the skipped step made, such as a URL or a key, leave a placeholder and name it in the line.

| Cursor | Antigravity |
| --- | --- |
| Cursor Automations: routines, `update_state` routine calls, `api2.cursor.sh/automations` webhooks, routine wakes, and `SendToUser` secret requests | Skip with the line. |
| Bugbot | Bugbot comments on a GitHub PR are ordinary review threads, so triage them with the forge command that the step gives. Skip a step that starts, waits for, or configures Bugbot when the PR has no Bugbot check or comment. |
| Cursor cloud agents | `environment: "cloud"` maps to a subagent worktree, as in Subagent fields. Skip a step that needs the cloud agent itself, such as its dashboard status or its own machine. |
| A built-in PR tool | Use the forge command that the step gives, such as `gh pr create`, with the **gh** skill. That is not a skip, so write no line. |
| `/loop` and custom modes | For "keep going until done", follow the Autonomous run playbook in this session. |
| `/deslop` from `cursor-team-kit` | The **deslop** skill, `~/.agents/skills/deslop/SKILL.md`. `read_file` it and follow it. When you tell the user to type it, write `/deslop`. |
| `control-ui` from `cursor-team-kit` | The **agent-browser** skill. |
| `control-cli` from `cursor-team-kit` | Not installed. Drive a CLI with `run_command`. For a full-screen TUI, skip with the line. |
