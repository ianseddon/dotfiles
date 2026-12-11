import { exec, run, machines, spaces, panes, readTextFile, appHome } from "herdr";
import { config } from "./config.js";

const PATH_PRELUDE = 'export PATH="$HOME/.local/bin:$PATH";';
const CHECKOUT_PARENTS = ["workspace", "code", "dev", "src", "projects", "repos", "git", "github", "Documents", ""];

export function runnerMachine() {
  return config().runner?.machine || null;
}

export function machineAvailable(machine) {
  if (!machine) return true;
  return machines().some((entry) => entry.name === machine && entry.layout !== "unavailable");
}

export function runOn(machine, script, args = []) {
  return exec("bash", ["-lc", `${PATH_PRELUDE} ${script}`, "prs", ...args], machine ? { on: machine } : {});
}

export const onRunner = (script, args) => runOn(runnerMachine(), script, args);

const homes = new Map();

export async function homeOf(machine) {
  const key = machine ?? "";
  if (!homes.has(key)) {
    const result = await runOn(machine, 'printf %s "$HOME"');
    if (result.code !== 0 || !result.stdout.trim()) throw new Error(`Couldn't reach ${machine ?? "this computer"}.`);
    homes.set(key, result.stdout.trim());
  }
  return homes.get(key);
}

const expandHome = async (path, machine) => (path.startsWith("~") ? path.replace(/^~/, await homeOf(machine)) : path);

const FIND_CHECKOUT = `want="$1"; shift
for d in "$@"; do
  u=$(git -C "$d" remote get-url origin 2>/dev/null) || continue
  case "$u" in *[:/]"$want"|*[:/]"$want".git) git -C "$d" rev-parse --show-toplevel; exit 0;; esac
done
exit 1`;

const checkouts = new Map();

export async function checkoutFor(repo, machine = runnerMachine()) {
  const configured = config().checkouts?.[repo];
  if (configured) return expandHome(configured, machine);
  const key = `${machine ?? ""}|${repo}`;
  if (checkouts.has(key)) return checkouts.get(key);
  const home = await homeOf(machine);
  const name = repo.split("/")[1];
  // Local patch (Ian's dotfiles): every repository has one clone, where ghq
  // puts it: ~/src/github.com/<owner>/<repo>. It's looked for first and cloned
  // there when missing, instead of under ~/.herdr-prs/repos, so no second
  // clone appears.
  const primary = `${home}/src/github.com/${repo}`;
  const candidates = [
    ...new Set([
      primary,
      ...spaces().filter((space) => (space.machine ?? null) === machine && space.folder).map((space) => space.folder),
      ...CHECKOUT_PARENTS.map((parent) => (parent ? `${home}/${parent}/${name}` : `${home}/${name}`)),
    ]),
  ];
  const result = await runOn(machine, FIND_CHECKOUT, [repo, ...candidates]);
  const found = result.code === 0 && result.stdout.trim() ? result.stdout.trim().split("\n")[0] : primary;
  checkouts.set(key, found);
  return found;
}

export const forgetCheckouts = () => checkouts.clear();

export async function runsDir(machine = runnerMachine()) {
  return `${await homeOf(machine)}/.herdr-prs/runs`;
}

const assets = new Map();

export async function asset(name) {
  if (!assets.has(name)) assets.set(name, await readTextFile(`${appHome()}/mods/prs/${name}`));
  return assets.get(name) ?? "";
}

const trimSlash = (path) => path.replace(/(.)\/+$/, "$1");

function within(path, root) {
  if (!path || !root) return false;
  const [inner, outer] = [trimSlash(path), trimSlash(root)];
  return inner === outer || inner.startsWith(outer === "/" ? "/" : `${outer}/`);
}

const inPrTree = (path, prefix) =>
  Boolean(path && prefix) && path.startsWith(prefix) && (prefix.endsWith("/") || /^\d+(\/|$)/.test(path.slice(prefix.length)));

function liveFolder(space) {
  const tabs = new Set(space.tabs.map((tab) => tab.id));
  return panes().find((pane) => tabs.has(pane.tab) && pane.cwd)?.cwd || space.folder;
}

function repoSpace(machine, belongs) {
  const onMachine = spaces().filter((space) => (space.machine ?? null) === machine);
  const inRepo = (space) => belongs(space.folder) || belongs(liveFolder(space));
  return onMachine.find((space) => space.active && inRepo(space)) ?? onMachine.find(inRepo);
}

async function exists(path, machine) {
  return (await runOn(machine, '[ -d "$1" ]', [path])).code === 0;
}

export async function launchTab(name, argv, machine = runnerMachine(), { checkout = null, treePrefix = null } = {}) {
  const cloned = checkout && (await exists(checkout, machine));
  const folder = cloned ? checkout : await homeOf(machine);
  const belongs = (path) => within(path, checkout) || inPrTree(path, treePrefix);
  const space = cloned ? repoSpace(machine, belongs) : spaces().find((candidate) => (candidate.machine ?? null) === machine);
  if (space) run("tab.new", { name, space: space.id, folder, argv });
  else run("space.new", { tab: name, machine: machine ?? "", folder, argv });
}

// Local patch (Ian's dotfiles): every checkout is a worktrunk worktree, so the
// PR's worktree comes from `wt switch pr:<n>` (worktrunk's path and the repo's
// hooks) instead of `git worktree add` under ~/.herdr/worktrees/prs.
const PR_WORKTREE_SCRIPT = `set -e
checkout="$1"; repo="$2"; number="$3"; shift 3
give_up() { echo "$1"; read -r -p "Press Enter to close. " _ || true; exit 1; }
[ -d "$checkout/.git" ] || [ -f "$checkout/.git" ] || gh repo clone "$repo" "$checkout" -- --filter=blob:none
out=$(wt -C "$checkout" switch "pr:$number" --no-cd --format json) || {
  give_up "wt switch pr:$number failed (if the repo's hooks need approval, run: wt -C $checkout config approvals add)."
}
tree=$(printf '%s' "$out" | jq -r '.path // empty')
[ -n "$tree" ] && [ -d "$tree" ] || give_up "wt switch pr:$number gave no worktree path."
cd "$tree"
exec pi "$@"`;

const CHECKOUT_SCRIPT = `set -e
checkout="$1"; repo="$2"; shift 2
[ -d "$checkout/.git" ] || [ -f "$checkout/.git" ] || gh repo clone "$repo" "$checkout" -- --filter=blob:none
cd "$checkout"
exec pi "$@"`;

// pi at the root of the repo's checkout, cloning it first when the
// machine has none. No worktree: it works on whatever the checkout has out.
export async function launchClaudeInCheckout(pr, claudeArgs, tabName) {
  const machine = runnerMachine();
  const checkout = await checkoutFor(pr.repo, machine);
  const argv = ["bash", "-lc", `${PATH_PRELUDE} ${CHECKOUT_SCRIPT}`, "prs", checkout, pr.repo, ...claudeArgs];
  await launchTab(tabName, argv, machine, { checkout });
  return machine;
}

export async function launchClaudeOnPr(pr, claudeArgs, tabName) {
  const machine = runnerMachine();
  const home = await homeOf(machine);
  // worktrunk's worktree-path is ~/.worktrees/<repo>/<branch>.
  const treePrefix = `${home}/.worktrees/${pr.repo.split("/")[1]}/`;
  const checkout = await checkoutFor(pr.repo, machine);
  const argv = ["bash", "-lc", `${PATH_PRELUDE} ${PR_WORKTREE_SCRIPT}`, "prs", checkout, pr.repo, String(pr.number), ...claudeArgs];
  await launchTab(tabName, argv, machine, { checkout, treePrefix });
  return machine;
}

// Local patch (Ian's dotfiles): fixes go through the `pr-fix` hc template
// (herdr-core/.config/herdr-core/templates/pr-fix.md in the dotfiles), the same
// one the work board dispatches, so every route follows one fix policy. The
// worktree comes from `wt switch pr:<n>`; herdr.space/herdr.tab labels put the
// agent in the PR's space on the runner machine (else a new space), and the tab
// is named `tabName` so this mod finds the work again. A narrower template, such
// as `pr-conflicts` (conflicts only, on Sonnet), goes through the same route.
const WT_PR_SCRIPT = `set -eo pipefail
checkout="$1"; repo="$2"; number="$3"; branch="$4"
[ -d "$checkout/.git" ] || [ -f "$checkout/.git" ] || gh repo clone "$repo" "$checkout" -- --filter=blob:none >&2
# Several clones share worktrunk's folder, so the PR's worktree may already
# exist under another clone; wt then refuses. Reuse it when it is on the branch.
if out=$(wt -C "$checkout" switch "pr:$number" --no-cd --format json 2>/tmp/prs-wt.$$); then
  rm -f /tmp/prs-wt.$$; printf '%s' "$out" | jq -r '.path // empty'; exit 0
fi
err=$(cat /tmp/prs-wt.$$); rm -f /tmp/prs-wt.$$
dir=$(printf '%s' "$err" | sed -n 's/.*Directory already exists: //p' | head -n 1)
dir="\${dir/#\\~/$HOME}"
if [ -n "$dir" ] && [ -n "$branch" ] && [ "$(git -C "$dir" branch --show-current 2>/dev/null)" = "$branch" ]; then
  printf '%s\\n' "$dir"; exit 0
fi
printf '%s\\n' "$err" >&2; exit 1`;

const slug = (text, max) => text.toLowerCase().replace(/[^a-z0-9_-]+/g, "-").replace(/^-+|-+$/g, "").slice(0, max);
const localId = (id, machine) => (machine && id.startsWith(`${machine}/`) ? id.slice(machine.length + 1) : id);
const appId = (id, machine) => (machine ? `${machine}/${id}` : id);
const pause = (seconds) => exec("sleep", [String(seconds)]).catch(() => null);

export async function dispatchPrFix(pr, task, tabName, template = "pr-fix") {
  const machine = runnerMachine();
  const checkout = await checkoutFor(pr.repo, machine);
  const switched = await runOn(machine, WT_PR_SCRIPT, [checkout, pr.repo, String(pr.number), pr.headRef ?? ""]);
  const path = switched.stdout.trim().split("\n").pop();
  if (switched.code !== 0 || !path) {
    const why = (switched.stderr || "").trim().split("\n").slice(-3).join("\n");
    throw new Error(/needs approval/.test(why) ? `${pr.repo}'s worktrunk hooks need approval: run \`wt -C ${checkout} config approvals add\` on ${machine ?? "this computer"}.` : why || "wt switch failed.");
  }
  const existing = spaces().find((space) => (space.machine ?? null) === machine && within(liveFolder(space), path));
  const spaceId = existing ? localId(existing.id, machine) : slug(`pr-${pr.repo}-${pr.number}`, 64);
  const tabId = `fix-${pr.number}-${Date.now().toString(36)}`;
  const result = await exec("hc", [
    "run", "--bg", "--json", "--no-parent",
    "--name", slug(`${template.replace(/^pr-/, "")}-${pr.repo.split("/")[1]}-${pr.number}`, 32),
    "--cwd", path,
    "--label", `herdr.space=${spaceId}`,
    "--label", `herdr.tab=${tabId}`,
    ...(machine ? ["--on", machine] : []),
    template, task,
  ], { timeout: 120000 });
  let launched = null;
  try {
    launched = JSON.parse(result.stdout);
  } catch {}
  if (result.code !== 0 || !launched?.address) {
    let error = null;
    try {
      error = JSON.parse(result.stderr).error;
    } catch {}
    if (error?.kind === "spawn_failed" && error.message.includes(`"${template}"`)) throw new Error(`${machine ?? "This computer"} has no ${template} template. Stow the dotfiles' herdr-core package there.`);
    throw new Error(error ? [error.message, error.hint].filter(Boolean).join(". ") : (result.stderr || `hc exited with code ${result.code}`).trim());
  }
  // The window adopts labelled terminals as it hears of them: name the tab once it shows.
  const spaceAppId = appId(spaceId, machine);
  const tabAppId = appId(tabId, machine);
  for (let i = 0; i < 40 && !spaces().some((space) => space.tabs?.some((tab) => tab.id === tabAppId)); i++) await pause(0.25);
  if (!existing) run("space.rename", { id: spaceAppId, name: pr.headRef || `#${pr.number}` });
  run("tab.rename", { id: tabAppId, name: tabName });
  run("space.select", { id: spaceAppId });
  run("tab.select", { id: tabAppId });
  if (launched.first_message && !launched.first_message.sent) {
    throw new Error(`pi started, but its task was not sent (${launched.first_message.reason ?? "no reason given"}). Read its screen before sending it again.`);
  }
  return machine;
}

export async function startHeadless(id, args, machine = runnerMachine()) {
  const runner = await asset("runner.sh");
  const where = machine ? ["--on", machine] : [];
  const result = await exec("hc", ["run", ...where, "--bg", "--json", "--no-parent", "--name", `prs-${id.slice(-8)}`, "--", "bash", "-lc", `${PATH_PRELUDE} ${runner}`, "prs", ...args]);
  if (result.code !== 0) throw new Error(result.stderr.trim() || `hc run exited ${result.code}`);
  return JSON.parse(result.stdout).address;
}

export async function readRuns(machine, ids) {
  if (!ids.length) return {};
  const dir = await runsDir(machine);
  const script = `dir="$1"; shift; for id in "$@"; do d="$dir/$id"; printf '%s\\t%s\\t' "$id" "$(cat "$d/status" 2>/dev/null || echo missing)"; tr '\\n' ' ' < "$d/summary" 2>/dev/null; printf '\\n'; done`;
  const result = await runOn(machine, script, [dir, ...ids]);
  const out = {};
  for (const line of result.stdout.split("\n")) {
    const [id, status, summary] = line.split("\t");
    if (id) out[id] = { status, summary: (summary ?? "").trim() };
  }
  return out;
}

export async function readRunFile(machine, id, name) {
  const dir = await runsDir(machine);
  const result = await runOn(machine, 'cat "$1/$2/$3" 2>/dev/null', [dir, id, name]);
  return result.stdout;
}
