// Checkouts of a PR: those that exist, and making a new one as a new space.
//
// Patched in the dotfiles (see UPSTREAM.md): a new checkout goes through
// worktrunk, not `git worktree add`. The work board's bar runs
// `wt switch pr:<N>` on the space's machine (herdr-app/.config/herdr-app/mods/
// work-board), so the PR's own branch is checked out at worktrunk's
// worktree-path with the repository's hooks, and opens as a space.
import { spaces, run, knownAgents, setShared } from "herdr";

export const worktreeMethods = {
  worktreeKey() {
    return `${this.pr?.repository}#${this.pr?.number}`;
  },

  // Worktrees already checked out for this PR: those on its head branch, as when the
  // PR was opened from one, and branches bound through `branch.<name>.herdr-pr`.
  loadWorktrees(cx) {
    const { sp, pr } = this;
    if (!sp || !pr) return;
    const repo = pr.repository;
    const key = this.worktreeKey();
    cx.spawn(async (cx) => {
      const options = { cwd: sp.folder, on: sp.machine };
      const bound = await exec(
        "git",
        ["config", "--get-regexp", "^branch\\..*\\.herdr-pr$"],
        options,
      );
      const branches = new Set();
      for (const line of (bound.stdout ?? "").split("\n")) {
        const match = /^branch\.(.+)\.herdr-pr (.+)$/.exec(line.trim());
        if (match && match[2].toLowerCase() === key.toLowerCase()) branches.add(match[1]);
      }
      // shortcut: matches the head branch by name, so a fork's same-named branch counts too.
      branches.add(pr.headRefName);
      const list = [];
      const out = await exec("git", ["worktree", "list", "--porcelain"], options);
      for (const block of (out.stdout ?? "").split("\n\n")) {
        const path = /^worktree (.+)$/m.exec(block)?.[1];
        const branch = /^branch refs\/heads\/(.+)$/m.exec(block)?.[1];
        if (path && branch && branches.has(branch))
          list.push({ path, branch, name: path.split(/[\\/]/).pop() });
      }
      if (this.pr?.number === pr.number && this.pr?.repository === repo)
        this.worktrees = { key, list };
      cx.notify();
    });
  },

  currentWorktrees() {
    return this.worktrees?.key === this.worktreeKey() ? this.worktrees.list : [];
  },

  worktreeSpace(worktree) {
    const machine = this.sp?.machine ?? null;
    return spaces().find((s) => s.folder === worktree.path && (s.machine ?? null) === machine);
  },

  showWorktree(cx) {
    if (!this.pr || !this.sp) return;
    const form = {
      pr: this.pr,
      repo: this.pr.repository,
      sp: { ...this.sp },
      launch: this.settings.worktrees.open_with, // terminal or an installed agent's program key
      agents: [],
    };
    this.worktreeForm = form;
    cx.spawn(async (cx) => {
      try {
        const agents = await knownAgents({ on: form.sp.machine ?? null });
        if (this.worktreeForm === form) form.agents = agents.filter((a) => a.installed);
      } catch {}
      cx.notify();
    });
    cx.notify();
  },

  // Terminal plus each installed agent; the chosen one starts in the worktree's first tab.
  launchChoices(form) {
    return [{ key: "terminal", name: "Terminal" }, ...form.agents];
  },

  // Hands the checkout to the work board's bar, which outlives this panel's
  // reads and reports progress and failures (hook approvals included).
  createWorktree(cx) {
    const form = this.worktreeForm;
    if (!form) return;
    const { pr, repo, sp } = form;
    const agent = form.agents.find((a) => a.key === form.launch);
    const machine = sp.machine ?? null;
    setShared("work-board.worktreeRequest", {
      kind: "open",
      repo,
      number: pr.number,
      branch: pr.headRefName,
      name: `${repo.split("/")[1]}#${pr.number} ${pr.headRefName}`,
      machine,
      space: sp.id ?? null,
      label: `Opening ${pr.headRefName} on ${machine ?? "this computer"}`,
      ...(agent ? { argv: agent.run } : {}),
    });
    run("work-board.open-worktree");
    this.worktreeForm = null;
    this.notice = `Checking out #${pr.number} with worktrunk.`;
    cx.notify();
  },
};
