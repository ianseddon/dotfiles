// Local patch (Ian's dotfiles): "Review in tuicr" on the Findings tab. It opens
// the PR in tuicr (the review tool Ian uses for other people's PRs) and adds the
// open findings to its session as draft comments by "pi reviewer". Ian reads the
// diff, edits or deletes the drafts, adds his own and submits from tuicr with his
// verdict; nothing reaches GitHub from here.
//
// tuicr creates the PR session when the TUI opens and watches it, so comments
// added with `tuicr review add` show up live (tuicr docs/REVIEW_CLI.md). A line
// comment only renders on a line the diff shows, so findings on other lines
// become file comments, and findings outside the diff become review comments.

import { exec, run } from "herdr";
import { store, updateStore, prKey } from "./store.js";

const AUTHOR = "pi reviewer";
const OPEN_TIMEOUT_S = 90;

const pause = (seconds) => exec("sleep", [String(seconds)]).catch(() => null);
const slugOf = (pr) => `gh:${pr.repo}/pr/${pr.number}`;

async function tuicr(args) {
  return exec("tuicr", args, { timeout: 25000 });
}

async function sessionOf(pr) {
  const result = await tuicr(["review", "list", "--repo", pr.repo]);
  if (result.code !== 0) return null;
  try {
    return JSON.parse(result.stdout).find((session) => session.slug === slugOf(pr)) ?? null;
  } catch {
    return null;
  }
}

async function commentIds(pr) {
  const result = await tuicr(["review", "comments", "--session", slugOf(pr)]);
  try {
    return new Set(JSON.parse(result.stdout).map((comment) => comment.id));
  } catch {
    return new Set();
  }
}

// New-side lines the PR diff shows, per file.
async function diffLines(pr) {
  const result = await exec("gh", ["pr", "diff", String(pr.number), "-R", pr.repo], { timeout: 25000 });
  const files = new Map();
  let file = null;
  let line = 0;
  let previous = "";
  for (const text of (result.stdout ?? "").split("\n")) {
    if (text.startsWith("+++ ") && previous.startsWith("--- ")) {
      file = text === "+++ /dev/null" ? null : text.slice(4).replace(/^b\//, "");
      if (file) files.set(file, new Set());
    } else {
      const hunk = /^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@/.exec(text);
      if (hunk) line = Number(hunk[1]);
      else if (file && (text.startsWith("+") || text.startsWith(" "))) files.get(file).add(line++);
    }
    previous = text;
  }
  return files;
}

function draftFor(finding, shown) {
  const content = finding.comment || `${finding.title}: ${finding.body}`;
  const lines = finding.path ? shown.get(finding.path) : null;
  if (lines && finding.line && lines.has(finding.line)) return { file: finding.path, line: finding.line, side: "new", content };
  if (lines) return { file: finding.path, content: finding.line ? `(line ${finding.line}) ${content}` : content };
  const where = finding.path ? `\`${finding.path}${finding.line ? `:${finding.line}` : ""}\`: ` : "";
  return { content: `${where}${content}` };
}

async function add(pr, draft) {
  const result = await tuicr(["review", "add", "--session", slugOf(pr), "--username", AUTHOR, "--input", JSON.stringify(draft)]);
  if (result.code !== 0) return null;
  try {
    return JSON.parse(result.stdout).id ?? null;
  } catch {
    return null;
  }
}

export async function reviewInTuicr(pr, findings, showWork) {
  let session = await sessionOf(pr);
  if (!session?.active) {
    showWork();
    run("tab.new", { name: `tuicr #${pr.number}`, argv: ["tuicr", "pr", pr.url] });
    for (let waited = 0; waited < OPEN_TIMEOUT_S && !session?.active; waited++) {
      await pause(1);
      session = await sessionOf(pr);
    }
    if (!session?.active) return { ok: false, message: "tuicr didn't open this PR in time. Once it shows the PR, press Review in tuicr again to add the drafts." };
  }

  const key = prKey(pr.repo, pr.number);
  const seeded = { ...(store().tuicrSeeded?.[key] ?? {}) };
  const present = await commentIds(pr);
  const shown = await diffLines(pr);
  let added = 0;
  let failed = 0;
  for (const finding of findings) {
    if (seeded[finding.id] && present.has(seeded[finding.id])) continue;
    const draft = draftFor(finding, shown);
    // tuicr refuses a file its session doesn't hold; fall back to a review comment.
    const id = (await add(pr, draft)) ?? (draft.file ? await add(pr, draftFor({ ...finding, path: null, comment: `\`${finding.path}${finding.line ? `:${finding.line}` : ""}\`: ${draft.content}` }, shown)) : null);
    if (id) {
      seeded[finding.id] = id;
      added++;
    } else failed++;
  }
  await updateStore((state) => {
    state.tuicrSeeded = { ...(state.tuicrSeeded ?? {}), [key]: seeded };
  });
  if (failed) return { ok: false, message: `Added ${added} draft comment(s) to tuicr; ${failed} could not be added.` };
  return { ok: true, message: added ? `Added ${added} draft comment(s) to tuicr. Edit them there and submit with your verdict.` : "tuicr already has these findings as drafts." };
}
