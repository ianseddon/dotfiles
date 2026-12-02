// Work Board: stable 5-column SDLC pipeline for your own Jira tickets,
// GitHub PRs, and live Herdr agent sessions, paired with a zoom-in stack
// so the board stays out of sight while you focus on a single task.
//
// Roles (via props().role):
//   "bar"       Always-visible 28px bottom pulse bar. Owns the background
//               poller and handles key commands ("work-board.toggle", "work-board.refresh").
//   "board"     Full-window 5-column board inside view-stack.
//   "card-menu" Pointer popup for per-card actions.

import { View, div, svg, image } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import {
  agents,
  appHome,
  checking,
  closeOverlay,
  exec,
  keys,
  layout,
  machines,
  nextCommand,
  notify,
  openOverlay,
  panes,
  props,
  readTextFile,
  run,
  setAgentOrder,
  setShared,
  shared,
  spaces,
  theme,
  window,
  writeTextFile,
} from "herdr";

const STACK_ID = "view-stack";
const POLL_MS = 90_000;
const CLOCK_MS = 30_000;
const STALE_WARN_DAYS = 1;
const STALE_HOT_DAYS = 3;
const JIRA_KEY_RE = /\b([A-Z][A-Z0-9]{1,9}-\d+)\b/i;
const DEFAULT_BRANCHES = new Set(["main", "master", "develop", "HEAD"]);
const AGENT_RANK = { blocked: 4, done: 3, working: 2, idle: 1 };
// Creating a worktree runs worktrunk's blocking pre-start hooks; exec caps at 10 minutes.
const WORKTREE_TIMEOUT_MS = 600_000;

// Runs on the machine that will host the space: finds a checkout of
// <owner>/<repo> (its remote URL must match), then lets worktrunk switch to the
// target's worktree, creating it at the configured worktree-path when needed.
// Checkouts have no fixed home, so it tries the usual places, then the
// folders of that machine's open spaces.
// Several clones (mine, firstmate's homes) share worktrunk's folder, so the
// worktree may already exist under another clone; wt then refuses with
// "Directory already exists". That worktree is reused when it is on the branch.
// Args: owner, repo, target (a branch or pr:<N>), branch, extra candidate folders.
// stdout: `wt switch --format json` ({ action, branch, path }).
// stderr: "checkout: <dir>" first, then wt's own messages.
const WT_SWITCH_SCRIPT = `
owner=$1 repo=$2 target=$3 branch=$4
shift 4
want=$(printf '%s/%s' "$owner" "$repo" | tr '[:upper:]' '[:lower:]')
is_checkout() {
  git -C "$1" config --get-regexp '^remote\\..*\\.url$' 2>/dev/null | {
    while read -r _ url; do
      url=$(printf '%s' "$url" | tr '[:upper:]' '[:lower:]')
      url=\${url%/}
      url=\${url%.git}
      case $url in */"$want" | *:"$want") exit 0 ;; esac
    done
    exit 1
  }
}
for dir in "$HOME/src/$owner/$repo" "$HOME/dev/github.com/$owner/$repo" "$HOME/dev/$repo" "$HOME"/dev/*/"$repo" "$HOME/$repo" "$HOME/.worktrees/$repo"/* "$@"; do
  [ -d "$dir" ] && is_checkout "$dir" || continue
  printf 'checkout: %s\\n' "$dir" >&2
  err=$(mktemp)
  wt -C "$dir" switch "$target" --no-cd --format json 2>"$err" && { rm -f "$err"; exit 0; }
  status=$?
  existing=$(sed -n 's/.*Directory already exists: //p' "$err" | head -n 1)
  case $existing in "~"/*) existing="$HOME\${existing#\\~}" ;; esac
  if [ -n "$existing" ] && [ -n "$branch" ] && [ "$(git -C "$existing" branch --show-current 2>/dev/null)" = "$branch" ]; then
    rm -f "$err"
    printf '{"action":"existing","branch":"%s","path":"%s"}\\n' "$branch" "$existing"
    exit 0
  fi
  cat "$err" >&2; rm -f "$err"
  exit $status
done
echo "No checkout of $owner/$repo found on this machine." >&2
exit 3
`;

const COLUMNS = [
  {
    key: "spec_build",
    label: "Spec & Build",
    subtitle: "Local worktrees & agents",
    ball: "me",
    accentKey: "working",
  },
  {
    key: "self_review",
    label: "Self-Review",
    subtitle: "Drafts & no reviewers",
    ball: "me",
    accentKey: "blocked",
  },
  {
    key: "needs_action",
    label: "Needs Action",
    subtitle: "Unresolved · CI · conflicts",
    ball: "me",
    accentKey: "ansi1",
  },
  {
    key: "in_review",
    label: "In Review",
    subtitle: "Waiting on reviewers",
    ball: "others",
    accentKey: "muted",
  },
  {
    key: "ready_to_merge",
    label: "Ready to Merge",
    subtitle: "Approved & green CI",
    ball: "me",
    accentKey: "done",
  },
];

function findNode(node, id) {
  if (!node) return null;
  if (node.id === id) return node;
  for (const child of node.children ?? []) {
    const found = findNode(child, id);
    if (found) return found;
  }
  return null;
}

function activeView() {
  return findNode(layout(), STACK_ID)?.active ?? "workspace";
}

function setView(child) {
  run("layout.select", { stack: STACK_ID, child });
}

function toggleView() {
  setView(activeView() === "board" ? "workspace" : "board");
}

// The PR details drawer beside the board's columns: a branch-pr copy in the
// layout's hidden `board-pr` column (layouts/work-board.json).
const PR_DRAWER_ID = "board-pr";

function prDrawerShown() {
  const node = findNode(layout(), PR_DRAWER_ID);
  return Boolean(node && !node.hidden);
}

// branch-pr opens a PR asked for through shared `branch-pr.open` when the ask
// names the shown space and is under 10 seconds old; `repo` lets it show a PR
// from any repository, whatever that space's checkout is.
function showPrDetails(item) {
  const space = spaces().find((s) => s.active);
  setShared("branch-pr.open", { space: space?.id ?? null, number: item.number, repo: item.repo, at: Date.now() });
  run("layout.show", { id: PR_DRAWER_ID });
}

function cachePath() {
  return `${appHome()}/work-board-cache.json`;
}

function dataBinPath() {
  return `${appHome()}/mods/work-board/bin/work-board-data`;
}

function openExternal(url) {
  if (!url) return;
  const opener = window()?.platform === "macos" ? "open" : "xdg-open";
  exec(opener, [url]).catch(() => {});
}

function ageMs(iso) {
  if (!iso) return 0;
  const t = Date.parse(iso);
  return Number.isFinite(t) ? Math.max(0, Date.now() - t) : 0;
}

function ageDays(iso) {
  return ageMs(iso) / 86_400_000;
}

function formatAge(iso) {
  if (!iso) return "";
  const mins = Math.floor(ageMs(iso) / 60_000);
  if (mins < 1) return "<1m";
  if (mins < 60) return `${mins}m`;
  const hours = Math.floor(mins / 60);
  if (hours < 48) return `${hours}h`;
  return `${Math.floor(hours / 24)}d`;
}

function cleanPrTitle(title, jiraKey) {
  if (!title) return "";
  if (!jiraKey) return title;
  const escaped = jiraKey.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  return title
    .replace(new RegExp(`\\s*\\(${escaped}\\)\\s*$`, "i"), "")
    .replace(new RegExp(`^${escaped}[:\\s-]+`, "i"), "")
    .trim();
}

function extractJiraKey(text) {
  const m = text?.match(JIRA_KEY_RE);
  return m ? m[1].toUpperCase() : null;
}

function lastLines(text, count) {
  return (text ?? "").trim().split("\n").slice(-count).join("\n");
}

// The problems on a PR that an agent can fix, as short labels.
function fixProblems(item) {
  if (item.kind !== "pr") return [];
  const problems = [];
  if (item.mergeable === "CONFLICTING") problems.push("conflicts");
  if (item.unresolvedNeedsMe > 0) {
    problems.push(`${item.unresolvedNeedsMe} ${item.unresolvedNeedsMe === 1 ? "thread" : "threads"}`);
  }
  if (item.reviewDecision === "CHANGES_REQUESTED") problems.push("changes requested");
  if (item.ciState === "FAILURE" || item.ciState === "ERROR") problems.push("CI failed");
  return problems;
}

// The PR's facts, which start every dispatched agent's task.
function prFacts(item) {
  return [
    `PR #${item.number} in ${item.repo}: ${item.rawTitle}`,
    item.url,
    `You are in its worktree, on branch \`${item.branch}\`. Its base is \`${item.baseBranch}\`.`,
  ].join("\n");
}

// The task for the pr-fix template: the PR's facts and the problems flagged.
function fixTask(item) {
  const threads = item.unresolvedNeedsMe;
  const flagged = [
    item.mergeable === "CONFLICTING" && `- Merge conflicts with \`${item.baseBranch}\`.`,
    threads > 0 && `- ${threads} unresolved review ${threads === 1 ? "thread" : "threads"} waiting on me.`,
    item.reviewDecision === "CHANGES_REQUESTED" && "- A reviewer requested changes.",
    (item.ciState === "FAILURE" || item.ciState === "ERROR") && "- CI failed on the latest commit.",
  ].filter(Boolean);

  return [prFacts(item), "The work board flags:", ...flagged].join("\n");
}

// What the board can dispatch Pi to do to a PR, by request kind: the hc
// template and its task. The templates (herdr-core/.config/herdr-core/templates
// in the dotfiles) hold the policy, so other agents can dispatch the same
// agent with `hc run <template>`.
/** @type {Record<string, { template: string, task: (item: any) => string }>} */
const DISPATCHES = {
  fix: { template: "pr-fix", task: fixTask },
  modernize: { template: "pr-modernize", task: prFacts },
};

// Machines are named as in `hc machine ls`; null is this computer.
function machineLabel(machine) {
  return machine ?? "this computer";
}

// The app prefixes remote space and tab ids with "<machine>/"; labels and hc
// use the id as that machine knows it.
function appId(id, machine) {
  return machine ? `${machine}/${id}` : id;
}

function localId(id, machine) {
  return machine && id.startsWith(`${machine}/`) ? id.slice(machine.length + 1) : id;
}

// An hc terminal name or Herdr id: lowercase letters, digits, "-" and "_".
function slug(text, max) {
  return text
    .toLowerCase()
    .replace(/[^a-z0-9_-]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, max);
}

// A command that opens a tab running `argv` in `folder` on `machine`: in a
// space there (the shown one first), else in a new space.
function tabOn(machine, folder, name, argv) {
  const onMachine = spaces().filter((s) => (s.machine ?? null) === machine);
  const space = onMachine.find((s) => s.active) ?? onMachine[0];
  if (space) return { name: "tab.new", args: { space: space.id, name, folder, argv } };
  return { name: "space.new", args: { name, folder, argv, machine: machine ?? "" } };
}

// Switches to (or creates) a worktree with worktrunk on `machine`. Returns its
// path, or null after reporting why as a notification.
async function switchWorktree({ repo, number, branch, machine }) {
  const [owner, repoName] = repo.split("/");
  const target = number ? `pr:${number}` : branch;
  const folders = spaces()
    .filter((s) => (s.machine ?? null) === machine && s.folder)
    .map((s) => s.folder);

  let res;
  try {
    res = await exec("sh", ["-c", WT_SWITCH_SCRIPT, "sh", owner, repoName, target, branch ?? "", ...folders], {
      on: machine,
      timeout: WORKTREE_TIMEOUT_MS,
    });
  } catch (err) {
    notify({ title: `Could not open ${branch}`, body: String(err?.message ?? err), level: "error" });
    return null;
  }

  // wt prints its JSON result even when a later step (such as a hook) fails,
  // and the worktree it created stays in place.
  let path = null;
  try {
    path = JSON.parse(res.stdout).path ?? null;
  } catch {
    // No result: wt failed before it had a worktree.
  }

  const checkout = res.stderr.match(/^checkout: (.+)$/m)?.[1] ?? null;
  const stderr = res.stderr.replace(/^checkout: .+\n?/m, "");

  // Project hooks run only once the user approves them, and wt can't ask
  // without a terminal. Approving is their trust decision, so never pass
  // --yes: open the review in a tab instead.
  if (!path && checkout && /needs approval/.test(stderr)) {
    notify({
      title: `${repo} hooks need your approval`,
      body: `Click to review them in a new tab on ${machineLabel(machine)}, then try again.`,
      level: "warning",
      timeout: 30_000,
      action: tabOn(machine, checkout, "wt approvals", ["wt", "config", "approvals", "add"]),
    });
    return null;
  }

  if (res.code !== 0) {
    notify({
      title: path ? `${branch}: worktree opened with errors` : `Could not open ${branch}`,
      body: lastLines(stderr, 6) || `wt exited with code ${res.code}`,
      level: path ? "warning" : "error",
      timeout: 15_000,
    });
  }
  return path;
}

// Opens the PR's worktree on `machine` as a new space, with `argv` (an agent)
// in its first tab when the request names one (branch-pr's Open with).
async function openWorktree(request) {
  const path = await switchWorktree(request);
  if (!path) return;
  run("space.new", {
    name: request.name,
    folder: path,
    machine: request.machine ?? "",
    ...(request.argv ? { argv: request.argv } : {}),
  });
  setView("workspace");
}

// Starts the request's template (DISPATCHES) in the PR's worktree on
// `machine`. It goes through hc, not space.new, so the template's policy is
// shared with other dispatchers and hc confirms the task arrived. Herdr labels
// put the agent in the window: in a new tab of the PR's space on that machine,
// else in a new space.
async function dispatchAgent(cx, request) {
  const { kind, repo, number, name, machine, task } = request;
  const { template } = DISPATCHES[kind];
  const path = await switchWorktree(request);
  if (!path) return;

  const existing = spaces().find((s) => s.id === request.space && (s.machine ?? null) === machine);
  const spaceId = existing ? localId(existing.id, machine) : slug(`pr-${repo}-${number}`, 64);
  const tabId = `${kind}-${number}-${Date.now().toString(36)}`;
  const args = [
    "run", "--bg", "--json", "--no-parent",
    "--name", slug(`${kind}-${repo.split("/")[1]}-${number}`, 32),
    "--cwd", path,
    "--label", `herdr.space=${spaceId}`,
    "--label", `herdr.tab=${tabId}`,
    ...(machine ? ["--on", machine] : []),
    template, task,
  ];

  // hc waits up to 60 seconds for the agent to be ready for its task.
  let res;
  try {
    res = await exec("hc", args, { timeout: 120_000 });
  } catch (err) {
    notify({ title: `Could not dispatch Pi to #${number}`, body: String(err?.message ?? err), level: "error" });
    return;
  }

  let launched = null;
  try {
    launched = JSON.parse(res.stdout);
  } catch {
    // No launch record: hc failed before starting anything.
  }
  if (res.code !== 0 || !launched?.address) {
    let error = null;
    try {
      error = JSON.parse(res.stderr).error;
    } catch {
      // Not hc's JSON error shape.
    }
    const noTemplate = error?.kind === "spawn_failed" && error.message.includes(`"${template}"`);
    notify({
      title: `Could not dispatch Pi to #${number}`,
      body: noTemplate
        ? `${machineLabel(machine)} has no ${template} template. Stow the dotfiles' herdr-core package there.`
        : error
        ? [error.message, error.hint].filter(Boolean).join(". ")
        : lastLines(res.stderr, 6) || `hc exited with code ${res.code}`,
      level: "error",
      timeout: 15_000,
    });
    return;
  }
  if (launched.first_message && !launched.first_message.sent) {
    notify({
      title: `Pi started for #${number}, but its task was not sent`,
      body: `${launched.first_message.reason ?? "No reason given"}. Read its screen before sending the task again.`,
      level: "warning",
      timeout: 30_000,
    });
  }

  // The window adopts labelled terminals as it hears of them. Name the new
  // space and tab once the tab appears.
  const spaceAppId = appId(spaceId, machine);
  const tabAppId = appId(tabId, machine);
  for (let i = 0; i < 40; i++) {
    if (spaces().some((s) => s.tabs?.some((tab) => tab.id === tabAppId))) break;
    await cx.sleep(250);
  }
  if (!existing) run("space.rename", { id: spaceAppId, name });
  run("tab.rename", { id: tabAppId, name: `${kind} #${number}` });
  run("space.select", { id: spaceAppId });
  run("tab.select", { id: tabAppId });
  setView("workspace");
}

// The machines a PR's worktree can open on: the machine of the PR's space
// first, then the shown space's, then the rest.
function machineChoices(item) {
  const prMachine = item.space ? item.space.machine ?? null : undefined;
  const shown = spaces().find((s) => s.active);
  const shownMachine = shown ? shown.machine ?? null : undefined;
  const rank = (name) => (name === prMachine ? 0 : name === shownMachine ? 1 : 2);
  return machines()
    .map(({ name, layout }) => ({
      name,
      layout,
      note: [
        name === prMachine && "PR's space",
        name === shownMachine && "shown",
        layout === "loading" && "connecting",
        layout === "unavailable" && "offline",
      ]
        .filter(Boolean)
        .join(" \u00b7 "),
    }))
    .sort((a, b) => rank(a.name) - rank(b.name));
}

// Hands an open-worktree or dispatch request to the bar, which outlives the menu.
function requestWorktree(item, kind, machine) {
  setShared("work-board.worktreeRequest", {
    kind,
    repo: item.repo,
    number: item.number,
    branch: item.branch,
    name: item.jiraKey ? `${item.jiraKey} ${item.branch}` : item.branch,
    machine,
    space: item.space?.id ?? null,
    label: DISPATCHES[kind]
      ? `Dispatching Pi to ${kind} #${item.number} on ${machineLabel(machine)}`
      : `Opening ${item.branch} on ${machineLabel(machine)}`,
    task: DISPATCHES[kind]?.task(item) ?? null,
  });
  run("work-board.open-worktree");
}

function sanitizeBranchSlug(branch) {
  return (branch ?? "").replace(/\//g, "-").toLowerCase();
}

function programIcon(program, size, color) {
  if (!program?.icon) return null;
  return program.tint
    ? svg(program.icon).size(size).flex_none().text_color(color)
    : image(program.icon).w(size).h(size).flex_none();
}

function statusDot(t, status, size = 7) {
  const color = t[status] ?? t.dim;
  if (status === "working") {
    return svg("mods/workspace-chrome/spinner.svg").size(size + 3).flex_none().text_color(t.working).spin(900);
  }
  if (status === "idle") {
    return div().size(size).flex_none().rounded(size).border(1.5).border_color(t.idle ?? t.dim);
  }
  return div().size(size).flex_none().rounded(size).bg(color);
}

// Joins live Herdr spaces/panes/agents onto PR items, and produces Spec & Build
// cards for active local spaces that do not yet have an open PR.
function buildBoardModel(snapshot) {
  const allSpaces = spaces();
  const allPanes = panes();
  const allAgents = agents();

  const agentsBySpace = new Map();
  for (const a of allAgents) {
    const list = agentsBySpace.get(a.space) ?? [];
    list.push(a);
    agentsBySpace.set(a.space, list);
  }

  // Collect all branches seen per space (from space.branch + panes in its tabs).
  const branchesBySpace = new Map();
  const spaceByTab = new Map();
  for (const s of allSpaces) {
    const set = new Set();
    if (s.branch) set.add(s.branch);
    branchesBySpace.set(s.id, set);
    for (const tab of s.tabs ?? []) spaceByTab.set(tab.id, s.id);
  }
  for (const p of allPanes) {
    const sid = spaceByTab.get(p.tab);
    if (sid && p.branch) branchesBySpace.get(sid)?.add(p.branch);
  }

  const matchedSpaces = new Set();
  const prs = snapshot?.prs ?? [];
  const jiraMap = snapshot?.jira ?? {};

  const prCards = prs.map((pr) => {
    const slug = sanitizeBranchSlug(pr.branch);
    const matches = allSpaces.filter((s) => {
      const branches = branchesBySpace.get(s.id);
      if (branches?.has(pr.branch)) return true;
      if (slug && s.folder?.toLowerCase().endsWith(`/${slug}`)) return true;
      return false;
    });

    for (const s of matches) matchedSpaces.add(s.id);

    const linkedAgents = matches
      .flatMap((s) => agentsBySpace.get(s.id) ?? [])
      .sort((a, b) => (AGENT_RANK[b.status] ?? 0) - (AGENT_RANK[a.status] ?? 0));

    const topAgent = linkedAgents[0] ?? null;
    const primarySpace = matches[0] ?? null;

    return {
      kind: "pr",
      id: pr.id,
      column: pr.column,
      ball: pr.ball,
      parked: pr.parked,
      repo: pr.repo,
      repoShort: pr.repoShort,
      number: pr.number,
      url: pr.url,
      branch: pr.branch,
      isStacked: pr.isStacked,
      baseBranch: pr.baseBranch,
      reviewDecision: pr.reviewDecision,
      title: cleanPrTitle(pr.title, pr.jiraKey),
      rawTitle: pr.title,
      reason: pr.reason,
      waitingSince: pr.waitingSince,
      ciState: pr.ciState,
      mergeable: pr.mergeable,
      additions: pr.additions,
      deletions: pr.deletions,
      unresolvedNeedsMe: pr.unresolvedNeedsMe,
      unresolvedTotal: pr.unresolvedTotal,
      siblingPrCount: pr.siblingPrCount,
      jiraKey: pr.jiraKey,
      jira: pr.jira ?? (pr.jiraKey ? jiraMap[pr.jiraKey] ?? null : null),
      space: primarySpace,
      agents: linkedAgents,
      topAgent,
    };
  });

  // Unmatched live spaces with either an agent or a feature branch go into Spec & Build.
  const localCards = [];
  for (const s of allSpaces) {
    if (matchedSpaces.has(s.id)) continue;
    const spaceAgents = (agentsBySpace.get(s.id) ?? []).sort(
      (a, b) => (AGENT_RANK[b.status] ?? 0) - (AGENT_RANK[a.status] ?? 0)
    );
    const hasFeatureBranch = Boolean(s.branch && !DEFAULT_BRANCHES.has(s.branch));
    if (spaceAgents.length === 0 && !hasFeatureBranch) continue;

    const jiraKey = extractJiraKey(s.branch) ?? extractJiraKey(s.name);
    const jira = jiraKey ? jiraMap[jiraKey] ?? null : null;
    const topAgent = spaceAgents[0] ?? null;
    const repoGuess = inferRepoFromFolder(s.folder);
    const changedMs = Math.max(0, ...(s.tabs ?? []).map((tb) => tb.changed_at ?? 0));

    localCards.push({
      kind: "local",
      id: `space:${s.id}`,
      column: "spec_build",
      ball: topAgent?.status === "working" ? "others" : "me",
      parked: false,
      repo: repoGuess.full,
      repoShort: repoGuess.short,
      number: null,
      url: null,
      branch: s.branch ?? "",
      isStacked: false,
      title: jira?.summary || s.name || s.branch || "Workspace",
      rawTitle: s.name,
      reason: topAgent
        ? `${topAgent.program?.name ?? "Agent"} · ${topAgent.status}`
        : s.branch || "Local branch",
      waitingSince: changedMs ? new Date(changedMs).toISOString() : null,
      ciState: null,
      mergeable: null,
      additions: null,
      deletions: null,
      unresolvedNeedsMe: 0,
      unresolvedTotal: 0,
      siblingPrCount: 0,
      jiraKey,
      jira,
      space: s,
      agents: spaceAgents,
      topAgent,
    });
  }

  return [...localCards, ...prCards];
}

function inferRepoFromFolder(folder) {
  if (!folder) return { full: "local", short: "local" };
  // Matches ~/src/<owner>/<repo>, ~/.worktrees/<repo>/<branch> (no owner) or
  // ~/dev/github.com/<owner>/<repo>
  const srcMatch = folder.match(/\/src\/([^/]+\/[^/]+)/);
  if (srcMatch) return { full: srcMatch[1], short: srcMatch[1].split("/")[1] };
  const wtMatch = folder.match(/\/\.worktrees\/([^/]+)\//);
  if (wtMatch) return { full: wtMatch[1], short: wtMatch[1] };
  const ghMatch = folder.match(/\/github\.com\/([^/]+\/[^/]+)/);
  if (ghMatch) return { full: ghMatch[1], short: ghMatch[1].split("/")[1] };
  const parts = folder.replace(/\/+$/, "").split("/").filter(Boolean);
  const last = parts[parts.length - 1] ?? "local";
  return { full: last, short: last };
}

function sortColumnCards(cards) {
  return [...cards].sort((a, b) => {
    // 1. Blocked agents always float to the very top.
    const aBlocked = a.topAgent?.status === "blocked" ? 1 : 0;
    const bBlocked = b.topAgent?.status === "blocked" ? 1 : 0;
    if (aBlocked !== bBlocked) return bBlocked - aBlocked;

    // 2. Non-parked above parked.
    if (Boolean(a.parked) !== Boolean(b.parked)) return a.parked ? 1 : -1;

    // 3. Oldest waiting time (stalest) first.
    const aTime = a.waitingSince ? Date.parse(a.waitingSince) : Infinity;
    const bTime = b.waitingSince ? Date.parse(b.waitingSince) : Infinity;
    if (aTime !== bTime) return aTime - bTime;

    return (a.id ?? "").localeCompare(b.id ?? "");
  });
}

function focusItem(item) {
  if (item.topAgent) {
    run("agent.focus", { terminal: item.topAgent.address });
    setView("workspace");
    return true;
  }
  if (item.space) {
    run("space.select", { id: item.space.id });
    setView("workspace");
    return true;
  }
  return false;
}

export default class WorkBoard extends View {
  init(_props, cx) {
    const role = props()?.role ?? "board";
    this.role = role;
    this.loading = false;
    this.lastCacheRaw = null;

    if (checking()) return;

    // Periodic UI tick to keep relative age labels fresh.
    cx.timer.every(CLOCK_MS, (cx) => cx.notify());

    if (role === "bar") {
      // Shared state outlives the app; a switch cut short by a restart is not running.
      setShared("work-board.opening", []);

      // Load persisted cache immediately so the UI never waits on the network.
      cx.spawn(async (cx) => {
        try {
          const raw = await readTextFile(cachePath());
          if (raw) {
            this.lastCacheRaw = raw;
            const parsed = JSON.parse(raw);
            if (!shared("work-board.snapshot")) {
              setShared("work-board.snapshot", parsed);
            }
          }
        } catch {
          // Ignore malformed or absent cache.
        }
        cx.notify();
        this.refresh(cx);
      });

      cx.timer.every(POLL_MS, (cx) => this.refresh(cx));

      // Handle global key commands ("work-board.toggle", "work-board.refresh").
      cx.spawn(async (cx) => {
        for (;;) {
          const cmd = await nextCommand();
          if (cmd === "toggle") toggleView();
          else if (cmd === "refresh") this.refresh(cx);
          else if (cmd === "open-worktree") this.openWorktree(cx);
          cx.notify();
        }
      });
    }
  }

  refresh(cx) {
    if (this.loading) return;
    this.loading = true;
    setShared("work-board.loading", true);
    cx.notify();

    cx.spawn(async (cx) => {
      try {
        const res = await exec(dataBinPath(), ["--json"], { timeout: 45_000 });
        if (res.code === 0 && res.stdout) {
          const parsed = JSON.parse(res.stdout);
          setShared("work-board.snapshot", parsed);
          setShared("work-board.error", null);
          const nextRaw = JSON.stringify(parsed);
          try {
            await writeTextFile(cachePath(), nextRaw, this.lastCacheRaw);
            this.lastCacheRaw = nextRaw;
          } catch {
            // Stale expected snapshot; re-read on next write.
            this.lastCacheRaw = await readTextFile(cachePath()).catch(() => null);
          }
        } else {
          setShared("work-board.error", (res.stderr || `exit ${res.code}`).trim().slice(0, 160));
        }
      } catch (err) {
        setShared("work-board.error", String(err?.message ?? err).slice(0, 160));
      } finally {
        this.loading = false;
        setShared("work-board.loading", false);
        cx.notify();
      }
    });
  }

  // Runs in the bar, which outlives the card menu that asked for it.
  openWorktree(cx) {
    const request = shared("work-board.worktreeRequest");
    setShared("work-board.worktreeRequest", null);
    if (!request) return;
    const opening = shared("work-board.opening") ?? [];
    if (opening.includes(request.label)) return;
    setShared("work-board.opening", [...opening, request.label]);

    cx.spawn(async (cx) => {
      try {
        if (DISPATCHES[request.kind]) await dispatchAgent(cx, request);
        else await openWorktree(request);
      } finally {
        setShared(
          "work-board.opening",
          (shared("work-board.opening") ?? []).filter((label) => label !== request.label)
        );
        cx.notify();
      }
    });
  }

  paletteHint() {
    const mac = window()?.platform === "macos";
    const mod = {
      cmd: mac ? "⌘" : "Ctrl+",
      ctrl: mac ? "⌃" : "Ctrl+",
      shift: mac ? "⇧" : "Shift+",
      alt: mac ? "⌥" : "Alt+",
      option: mac ? "⌥" : "Alt+",
    };
    const b = keys().find((k) => k.section === "global" && k.action === "app.palette");
    if (!b) return "commands";
    const parts = b.keys.endsWith("--") ? [...b.keys.slice(0, -2).split("-"), "-"] : b.keys.split("-");
    const key = parts.map((p) => mod[p.toLowerCase()] ?? p.toUpperCase()).join("");
    return `${key}  commands`;
  }

  // ---- Role: "bar" (always-shown 28px pulse strip) ----
  renderBar(t) {
    const snap = shared("work-board.snapshot");
    const isLoading = Boolean(shared("work-board.loading"));
    const opening = shared("work-board.opening") ?? [];
    const inBoard = activeView() === "board";
    const allAgents = agents();
    const blockedCount = allAgents.filter((a) => a.status === "blocked").length;
    const space = spaces().find((s) => s.active);

    const counts = snap?.counts ?? null;
    const activePr = space?.branch ? snap?.prs?.find((p) => p.branch === space.branch) : null;

    const pill = (id, label, count, color, filterPreset) =>
      h_flex()
        .id(id)
        .h(20)
        .px(7)
        .gap(5)
        .rounded(5)
        .items_center()
        .cursor_pointer()
        .hover((s) => s.bg(t.hover))
        .on_click(() => {
          if (filterPreset) setShared("work-board.filter", filterPreset);
          setView("board");
        })
        .child(div().size(6).rounded(3).bg(color).flex_none())
        .child(div().text_size(11.5).text_color(t.foreground).font_semibold().child(String(count)))
        .child(div().text_size(11).text_color(t.muted).child(label));

    return h_flex()
      .size_full()
      .px(10)
      .gap(10)
      .items_center()
      .bg(t.chrome)
      .border_t(1)
      .border_color(t.border)
      .text_size(11.5)
      .text_color(t.muted)
      // Board / Workspace toggle button
      .child(
        h_flex()
          .id("wb-toggle")
          .h(20)
          .px(8)
          .gap(6)
          .rounded(5)
          .items_center()
          .cursor_pointer()
          .bg(inBoard ? t.accent : t.raised)
          .text_color(inBoard ? t.accent_foreground : t.foreground)
          .hover((s) => s.bg(inBoard ? t.accent : t.hover))
          .tooltip("Toggle Work Board (bind work-board.toggle in keys.json)")
          .on_click(() => toggleView())
          .when(blockedCount > 0 && !inBoard, (el) =>
            el.child(div().size(6).rounded(3).bg(t.blocked).flex_none())
          )
          .child(div().font_semibold().text_size(11).child(inBoard ? "← Workspace" : "Board"))
      )
      // Live pipeline summary pills
      .when(Boolean(counts), (el) =>
        el
          .child(pill("bar-self", "self-review", counts.self_review, t.blocked, "mine"))
          .child(pill("bar-act", "action", counts.needs_action, t.ansi1 ?? t.blocked, "mine"))
          .child(pill("bar-merge", "merge", counts.ready_to_merge, t.done, "mine"))
          .child(pill("bar-rev", "review", counts.in_review, t.dim, "all"))
      )
      .when(!counts, (el) =>
        el.child(div().text_color(t.dim).child(isLoading ? "Loading GitHub & Jira..." : "No snapshot yet"))
      )
      // Divider + active space context when zoomed into workspace
      .when(!inBoard && Boolean(space), (el) =>
        el
          .child(div().w(1).h(12).bg(t.border))
          .child(
            div()
              .max_w(220)
              .truncate()
              .text_color(t.muted)
              .child(space.branch ? `${space.name} · ${space.branch}` : space.name)
          )
          .when(Boolean(activePr), (e2) =>
            e2.child(
              h_flex()
                .id("bar-active-pr")
                .h(19)
                .px(6)
                .gap(5)
                .rounded(4)
                .bg(t.raised)
                .items_center()
                .cursor_pointer()
                .hover((s) => s.bg(t.hover))
                .on_click(() => openExternal(activePr.url))
                .when(Boolean(activePr.jiraKey), (e3) =>
                  e3.child(div().text_size(10.5).font_semibold().text_color(t.accent).child(activePr.jiraKey))
                )
                .child(div().text_size(10.5).text_color(t.foreground).child(`#${activePr.number}`))
            )
          )
      )
      .child(div().flex_1())
      // Worktrees that worktrunk is still switching to or creating
      .when(opening.length > 0, (el) =>
        el.child(
          h_flex()
            .gap(6)
            .items_center()
            .max_w(260)
            .child(svg("mods/workspace-chrome/spinner.svg").size(11).flex_none().text_color(t.working).spin(900))
            .child(div().truncate().child(`${opening.join(", ")}…`))
        )
      )
      // Right side: agent count + refresh status + command palette
      .child(
        h_flex()
          .gap(6)
          .items_center()
          .child(div().size(6).rounded(3).bg(blockedCount > 0 ? t.blocked : t.dim))
          .child(`${allAgents.length} ${allAgents.length === 1 ? "agent" : "agents"}`)
          .when(blockedCount > 0, (el) =>
            el.child(div().text_color(t.blocked).font_semibold().child(`· ${blockedCount} blocked`))
          )
      )
      .when(isLoading, (el) =>
        el.child(svg("mods/workspace-chrome/spinner.svg").size(11).text_color(t.muted).spin(900))
      )
      .child(
        div()
          .id("bar-palette")
          .text_color(t.dim)
          .cursor_pointer()
          .hover((s) => s.text_color(t.foreground))
          .on_click(() => run("app.palette"))
          .child(this.paletteHint())
      );
  }

  menuRow(t, overlay, id, label, sub, action, { accent = false, disabled = false } = {}) {
    return h_flex()
      .id(id)
      .h(30)
      .px(10)
      .gap(8)
      .rounded(6)
      .items_center()
      .text_color(disabled ? t.dim : accent ? t.accent : t.foreground)
      .when(!disabled, (el) =>
        el
          .cursor_pointer()
          .hover((s) => s.bg(t.hover))
          .on_click(() => {
            closeOverlay(overlay);
            action();
          })
      )
      .child(div().flex_1().truncate().text_size(12).child(label))
      .when(Boolean(sub), (el) => el.child(div().max_w(140).truncate().text_size(10.5).text_color(t.dim).child(sub)));
  }

  menuHeader(t, text) {
    return div().px(10).pt(4).pb(6).text_size(11).text_color(t.muted).truncate().child(text);
  }

  // ---- Role: "card-menu" (pointer popup) ----
  renderCardMenu(t) {
    const { item, overlay } = props();
    if (!item) return div();
    const row = (...args) => this.menuRow(t, overlay, ...args);

    const canOpenWorktree = Boolean(item.repo?.includes("/") && item.branch);
    const problems = canOpenWorktree ? fixProblems(item) : [];
    const choices = machineChoices(item);
    // With one machine there is nothing to pick: act at once.
    const onMachine = (kind) => () => {
      if (choices.length === 1) requestWorktree(item, kind, choices[0].name);
      else openOverlay({ mod: "work-board", props: { role: "machine-menu", item, kind }, kind: "popup", at: "pointer", width: 240 });
    };
    const more = choices.length > 1 ? " \u203a" : "";

    return v_flex()
      .w_full()
      .p(6)
      .gap(2)
      .bg(t.popover)
      .child(
        this.menuHeader(
          t,
          [item.jiraKey, item.number ? `#${item.number}` : null, item.repoShort].filter(Boolean).join(" \u00b7 ")
        )
      )
      .when(Boolean(item.space || item.topAgent), (el) =>
        el.child(row("cm-focus", "Zoom into workspace", item.space?.name ?? "", () => focusItem(item), { accent: true }))
      )
      .when(canOpenWorktree && Boolean(item.number), (el) =>
        el.child(row("cm-details", "PR details", `#${item.number}`, () => showPrDetails(item), { accent: !item.space }))
      )
      .when(Boolean(item.url), (el) =>
        el.child(row("cm-pr", "Open PR in browser", `#${item.number}`, () => openExternal(item.url)))
      )
      .when(Boolean(item.jira?.url), (el) =>
        el.child(row("cm-jira", "Open Jira ticket", item.jiraKey, () => openExternal(item.jira.url)))
      )
      .when(!item.space && canOpenWorktree, (el) =>
        el.child(row("cm-wt", `Open worktree space${more}`, "", onMachine("open")))
      )
      .when(problems.length > 0, (el) =>
        el.child(row("cm-fix", `Dispatch Pi to fix${more}`, problems.join(" \u00b7 "), onMachine("fix")))
      )
      .when(canOpenWorktree && item.kind === "pr", (el) =>
        el.child(row("cm-modernize", `Dispatch Pi to modernize${more}`, `onto ${item.baseBranch}`, onMachine("modernize")))
      )
      .child(div().h(1).my(3).bg(t.border))
      .child(row("cm-close", "Dismiss", "Esc", () => {}));
  }

  // ---- Role: "machine-menu" (pointer popup from the card menu) ----
  renderMachineMenu(t) {
    const { item, kind, overlay } = props();
    if (!item) return div();
    const verb = /** @type {Record<string, string>} */ ({ fix: "Fix", modernize: "Modernize" })[kind] ?? "Open";

    return v_flex()
      .w_full()
      .p(6)
      .gap(2)
      .bg(t.popover)
      .child(this.menuHeader(t, `${verb} #${item.number} on\u2026`))
      .children(
        machineChoices(item).map((m, i) =>
          this.menuRow(t, overlay, `mm-${i}`, machineLabel(m.name), m.note, () => requestWorktree(item, kind, m.name), {
            disabled: m.layout === "unavailable",
          })
        )
      );
  }


  // ---- Role: "board" (full-window 5-column pipeline) ----
  renderChip(t, id, label, active, onClick) {
    return h_flex()
      .id(id)
      .h(24)
      .px(9)
      .gap(5)
      .rounded(6)
      .items_center()
      .cursor_pointer()
      .border(1)
      .border_color(active ? t.accent : t.border)
      .bg(active ? t.accent + "22" : t.surface)
      .text_size(11.5)
      .text_color(active ? t.accent : t.muted)
      .hover((s) => s.bg(active ? t.accent + "30" : t.hover).text_color(t.foreground))
      .on_click(onClick)
      .child(label);
  }

  renderCard(t, item, col, showRepoTag) {
    const days = ageDays(item.waitingSince);
    const staleHot = col.ball === "me" && days >= STALE_HOT_DAYS;
    const staleWarn = col.ball === "me" && days >= STALE_WARN_DAYS && !staleHot;

    const stripeColor =
      item.topAgent?.status === "blocked"
        ? t.blocked
        : item.column === "needs_action"
        ? t.ansi1 ?? t.blocked
        : item.column === "ready_to_merge"
        ? t.done
        : item.column === "self_review"
        ? t.blocked
        : item.topAgent?.status === "working"
        ? t.working
        : t.border;

    const ageColor = staleHot
      ? t.ansi1 ?? t.blocked
      : staleWarn
      ? t.blocked
      : t.dim;

    const ciGlyph =
      item.ciState === "SUCCESS"
        ? { text: "✓", color: t.done }
        : item.ciState === "FAILURE" || item.ciState === "ERROR"
        ? { text: "✗", color: t.ansi1 ?? t.blocked }
        : item.ciState === "PENDING" || item.ciState === "EXPECTED"
        ? { text: "⋯", color: t.blocked }
        : null;

    const openMenu = () =>
      openOverlay({
        mod: "work-board",
        props: { role: "card-menu", item },
        kind: "popup",
        at: "pointer",
        width: 260,
      });

    return v_flex()
      .id(`card-${item.id}`)
      .w_full()
      .flex_none()
      .rounded(7)
      .overflow_hidden()
      .bg(item.parked ? t.chrome : t.surface)
      .border(1)
      .border_color(item.topAgent?.status === "blocked" ? t.blocked : t.border)
      .cursor_pointer()
      .hover((s) => s.border_color(stripeColor).bg(t.raised))
      .on_click(() => {
        if (!focusItem(item)) openMenu();
      })
      .child(
        v_flex()
          .w_full()
          .min_w(0)
          .px(9)
          .py(7)
          .gap(4)
          .border_l(3)
          .border_color(stripeColor)
          // Row 1: Jira key · PR # · Repo · Multi-PR/Stack · Age · Menu button
          .child(
            h_flex()
              .gap(5)
              .items_center()
              .text_size(10.5)
              .when(Boolean(item.jiraKey), (el) =>
                el.child(
                  div()
                    .id(`jira-${item.id}`)
                    .px(5)
                    .py(1)
                    .rounded(4)
                    .bg(t.accent + "20")
                    .text_color(t.accent)
                    .font_semibold()
                    .cursor_pointer()
                    .hover((s) => s.bg(t.accent + "38"))
                    .tooltip(item.jira?.summary || item.jiraKey)
                    .on_click((_e, cx) => {
                      cx.stop_propagation();
                      if (item.jira?.url) openExternal(item.jira.url);
                    })
                    .child(item.jiraKey)
                )
              )
              .when(Boolean(item.number), (el) =>
                el.child(
                  div()
                    .id(`pr-${item.id}`)
                    .text_color(t.muted)
                    .font_semibold()
                    .cursor_pointer()
                    .hover((s) => s.text_color(t.foreground))
                    .tooltip("Open PR in browser")
                    .on_click((_e, cx) => {
                      cx.stop_propagation();
                      openExternal(item.url);
                    })
                    .child(`#${item.number}`)
                )
              )
              .when(showRepoTag && Boolean(item.repoShort), (el) =>
                el.child(div().text_color(t.dim).truncate().child(item.repoShort))
              )
              .when(item.siblingPrCount > 1, (el) =>
                el.child(
                  div()
                    .px(4)
                    .rounded(3)
                    .bg(t.raised)
                    .text_color(t.muted)
                    .text_size(9.5)
                    .child(`${item.siblingPrCount} PRs`)
                )
              )
              .when(item.isStacked, (el) =>
                el.child(
                  div()
                    .px(4)
                    .rounded(3)
                    .bg(t.raised)
                    .text_color(t.dim)
                    .text_size(9.5)
                    .child("stack")
                )
              )
              .child(div().flex_1())
              .when(Boolean(item.waitingSince), (el) =>
                el.child(
                  div()
                    .flex_none()
                    .px(4)
                    .rounded(3)
                    .bg(staleHot ? (t.ansi1 ?? t.blocked) + "22" : staleWarn ? t.blocked + "1e" : t.chrome + "00")
                    .text_color(ageColor)
                    .font_semibold()
                    .child(formatAge(item.waitingSince))
                )
              )
              .child(
                div()
                  .id(`more-${item.id}`)
                  .px(3)
                  .rounded(3)
                  .text_color(t.dim)
                  .cursor_pointer()
                  .hover((s) => s.bg(t.hover).text_color(t.foreground))
                  .on_click((_e, cx) => {
                    cx.stop_propagation();
                    openMenu();
                  })
                  .child("⋯")
              )
          )
          // Row 2: Title
          .child(
            div()
              .text_size(12.2)
              .font_semibold()
              .text_color(item.parked ? t.muted : t.foreground)
              .truncate()
              .child(item.title || item.branch)
          )
          // Row 3: Reason · CI · Jira status · Live agents
          .child(
            h_flex()
              .gap(6)
              .items_center()
              .text_size(10.5)
              .when(Boolean(ciGlyph), (el) =>
                el.child(div().flex_none().font_bold().text_color(ciGlyph.color).child(ciGlyph.text))
              )
              .child(div().truncate().text_color(t.muted).child(item.reason))
              .when(Boolean(item.jira?.status), (el) =>
                el.child(
                  div()
                    .flex_none()
                    .px(4)
                    .rounded(3)
                    .bg(t.chrome)
                    .text_color(t.dim)
                    .text_size(9.5)
                    .child(item.jira.status)
                )
              )
              .child(div().flex_1())
              // Live agent pills when an agent is attached to this branch/space
              .when(item.agents.length > 0, (el) =>
                el.child(
                  h_flex()
                    .gap(4)
                    .items_center()
                    .flex_none()
                    .children(
                      item.agents.slice(0, 2).map((a) =>
                        h_flex()
                          .px(5)
                          .py(1)
                          .gap(4)
                          .rounded(4)
                          .bg(t.raised)
                          .items_center()
                          .child(statusDot(t, a.status, 6))
                          .when(Boolean(programIcon(a.program, 11, t.foreground)), (e2) =>
                            e2.child(programIcon(a.program, 11, t.foreground))
                          )
                          .child(div().text_size(10).text_color(t.foreground).child(a.program?.key ?? "agent"))
                      )
                    )
                    .when(item.agents.length > 2, (e2) =>
                      e2.child(div().text_size(9.5).text_color(t.dim).child(`+${item.agents.length - 2}`))
                    )
                )
              )
              .when(item.agents.length === 0 && Boolean(item.space), (el) =>
                el.child(
                  div()
                    .flex_none()
                    .px(4)
                    .rounded(3)
                    .bg(t.raised)
                    .text_size(9.5)
                    .text_color(t.dim)
                    .child("open")
                )
              )
          )
      );
  }

  renderColumnBody(t, col, items, groupByRepo, showRepoTag) {
    if (items.length === 0) {
      return div()
        .w_full()
        .py(18)
        .px(10)
        .rounded(7)
        .border(1)
        .border_color(t.border)
        .text_size(11)
        .text_color(t.dim)
        .child("Nothing here");
    }

    if (!groupByRepo) {
      return v_flex()
        .flex_1()
        .min_h(0)
        .overflow_y_scrollbar()
        .gap(7)
        .children(items.map((item) => this.renderCard(t, item, col, showRepoTag)));
    }

    // Repo swimlanes inside each column (for comparing chip filtering vs grouping).
    const byRepo = new Map();
    for (const item of items) {
      const key = item.repoShort || "local";
      const list = byRepo.get(key) ?? [];
      list.push(item);
      byRepo.set(key, list);
    }

    return v_flex()
      .flex_1()
      .min_h(0)
      .overflow_y_scrollbar()
      .gap(10)
      .children(
        [...byRepo.entries()].map(([repoName, group]) =>
          v_flex()
            .w_full()
            .gap(6)
            .child(
              h_flex()
                .px(3)
                .gap(6)
                .items_center()
                .child(div().text_size(10.5).font_semibold().text_color(t.muted).child(repoName))
                .child(div().text_size(10).text_color(t.dim).child(String(group.length)))
                .child(div().flex_1().h(1).bg(t.border))
            )
            .children(group.map((item) => this.renderCard(t, item, col, false)))
        )
      );
  }

  renderBoard(t, cx) {
    const snap = shared("work-board.snapshot");
    const isLoading = Boolean(shared("work-board.loading"));
    const error = shared("work-board.error");

    const filter = shared("work-board.filter") ?? "all";
    const repoFilter = shared("work-board.repo") ?? "all";
    const showParked = Boolean(shared("work-board.showParked"));
    const groupByRepo = Boolean(shared("work-board.groupByRepo"));

    const allItems = buildBoardModel(snap);

    // Keep agent.next / agent.prev aligned with pipeline urgency order.
    const orderedAgentAddrs = COLUMNS.flatMap((col) =>
      sortColumnCards(allItems.filter((i) => i.column === col.key)).flatMap((i) =>
        i.agents.map((a) => a.address)
      )
    );
    if (orderedAgentAddrs.length > 0) setAgentOrder(orderedAgentAddrs);

    // Compute available repos from items.
    const repoCounts = new Map();
    for (const item of allItems) {
      if (!showParked && item.parked) continue;
      const key = item.repoShort || "local";
      repoCounts.set(key, (repoCounts.get(key) ?? 0) + 1);
    }
    const repoList = [...repoCounts.entries()].sort((a, b) => b[1] - a[1]);

    const visibleItems = allItems.filter((item) => {
      if (!showParked && item.parked) return false;
      if (repoFilter !== "all" && (item.repoShort || "local") !== repoFilter) return false;
      if (filter === "mine" && item.ball !== "me") return false;
      if (filter === "agents" && item.agents.length === 0) return false;
      if (filter === "stale" && ageDays(item.waitingSince) < STALE_HOT_DAYS) return false;
      return true;
    });

    const parkedCount = allItems.filter((i) => i.parked).length;
    const mineCount = allItems.filter((i) => !i.parked && i.ball === "me").length;
    const withAgentCount = allItems.filter((i) => !i.parked && i.agents.length > 0).length;
    const staleCount = allItems.filter((i) => !i.parked && ageDays(i.waitingSince) >= STALE_HOT_DAYS).length;

    const showRepoTag = repoFilter === "all" && !groupByRepo;

    return v_flex()
      .size_full()
      .bg(t.canvas)
      // Header + filter strip
      .child(
        v_flex()
          .w_full()
          .flex_none()
          .px(18)
          .py(12)
          .gap(8)
          .bg(t.chrome)
          .border_b(1)
          .border_color(t.border)
          // Row 1: Title, counts, refresh, back to workspace
          .child(
            h_flex()
              .items_center()
              .gap(10)
              .child(div().text_size(17).font_semibold().text_color(t.foreground).child("Work Board"))
              .child(
                div()
                  .text_size(11.5)
                  .text_color(t.muted)
                  .child(
                    snap?.fetchedAt
                      ? `${visibleItems.length} shown · synced ${formatAge(snap.fetchedAt)} ago`
                      : "Syncing..."
                  )
              )
              .when(Boolean(error), (el) =>
                el.child(div().text_size(11).text_color(t.ansi1 ?? t.blocked).truncate().child(`· ${error}`))
              )
              .child(div().flex_1())
              .child(
                this.renderChip(t, "wb-group-repo", groupByRepo ? "Swimlanes: Repo" : "Group by repo", groupByRepo, () => {
                  setShared("work-board.groupByRepo", !groupByRepo);
                  cx.notify();
                })
              )
              .child(
                this.renderChip(t, "wb-pr-panel", "PR panel", prDrawerShown(), () => {
                  run(prDrawerShown() ? "layout.hide" : "layout.show", { id: PR_DRAWER_ID });
                })
              )
              .child(
                this.renderChip(t, "wb-refresh", isLoading ? "Refreshing..." : "↻ Refresh", false, () => {
                  run("work-board.refresh");
                })
              )
              .child(
                h_flex()
                  .id("wb-back")
                  .h(24)
                  .px(10)
                  .rounded(6)
                  .items_center()
                  .cursor_pointer()
                  .bg(t.solid)
                  .text_size(11.5)
                  .font_semibold()
                  .text_color(t.solid_foreground)
                  .on_click(() => setView("workspace"))
                  .child("← Workspace")
              )
          )
          // Row 2: State filter chips + Repo filter chips
          .child(
            h_flex()
              .gap(6)
              .items_center()
              .child(
                this.renderChip(t, "flt-all", `All (${allItems.length - (showParked ? 0 : parkedCount)})`, filter === "all", () => {
                  setShared("work-board.filter", "all");
                })
              )
              .child(
                this.renderChip(t, "flt-mine", `Waiting on me (${mineCount})`, filter === "mine", () => {
                  setShared("work-board.filter", "mine");
                })
              )
              .child(
                this.renderChip(t, "flt-agents", `Has agent (${withAgentCount})`, filter === "agents", () => {
                  setShared("work-board.filter", "agents");
                })
              )
              .child(
                this.renderChip(t, "flt-stale", `Stale >3d (${staleCount})`, filter === "stale", () => {
                  setShared("work-board.filter", "stale");
                })
              )
              .when(parkedCount > 0, (el) =>
                el.child(
                  this.renderChip(
                    t,
                    "flt-parked",
                    showParked ? `Showing parked (${parkedCount})` : `Parked (${parkedCount})`,
                    showParked,
                    () => setShared("work-board.showParked", !showParked)
                  )
                )
              )
              .child(div().w(1).h(14).mx(4).bg(t.border))
              .child(
                this.renderChip(t, "repo-all", "All repos", repoFilter === "all", () => {
                  setShared("work-board.repo", "all");
                })
              )
              .children(
                repoList.map(([name, count]) =>
                  this.renderChip(t, `repo-${name}`, `${name} (${count})`, repoFilter === name, () => {
                    setShared("work-board.repo", repoFilter === name ? "all" : name);
                  })
                )
              )
          )
      )
      // 5 Pipeline Columns
      .child(
        h_flex()
          .flex_1()
          .min_h(0)
          .w_full()
          .px(14)
          .py(12)
          .gap(10)
          .children(
            COLUMNS.map((col) => {
              const colItems = sortColumnCards(visibleItems.filter((i) => i.column === col.key));
              const accent = t[col.accentKey] ?? t.muted;
              const isMutedCol = col.ball === "others";

              return v_flex()
                .flex_1()
                .min_w(0)
                .h_full()
                .gap(8)
                // Column header
                .child(
                  v_flex()
                    .flex_none()
                    .px(8)
                    .py(6)
                    .gap(2)
                    .rounded(7)
                    .bg(isMutedCol ? t.chrome : t.surface)
                    .border(1)
                    .border_color(isMutedCol ? t.border : accent + "55")
                    .child(
                      h_flex()
                        .items_center()
                        .gap(7)
                        .child(div().size(7).rounded(4).bg(accent).flex_none())
                        .child(
                          div()
                            .text_size(12.5)
                            .font_semibold()
                            .text_color(isMutedCol ? t.muted : t.foreground)
                            .truncate()
                            .child(col.label)
                        )
                        .child(div().flex_1())
                        .child(
                          div()
                            .px(6)
                            .py(1)
                            .rounded(4)
                            .bg(accent + "22")
                            .text_size(10.5)
                            .font_semibold()
                            .text_color(accent)
                            .child(String(colItems.length))
                        )
                    )
                    .child(div().text_size(10).text_color(t.dim).truncate().child(col.subtitle))
                )
                // Scrollable column cards (flat or grouped by repo)
                .child(this.renderColumnBody(t, col, colItems, groupByRepo, showRepoTag));
            })
          )
      );
  }

  render(cx) {
    const t = theme();
    if (this.role === "bar") return this.renderBar(t);
    if (this.role === "card-menu") return this.renderCardMenu(t);
    if (this.role === "machine-menu") return this.renderMachineMenu(t);
    return this.renderBoard(t, cx);
  }
}
