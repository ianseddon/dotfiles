import { exec, notify, window } from "herdr";
import { gh, fetchDetail, graphql, RESOLVE_THREAD } from "./github.js";
import { updateStore, prKey } from "./store.js";
import { enqueue, trunkRepo, TrunkUnavailable } from "./trunk.js";

export const isTrunkPr = (pr) => Boolean(trunkRepo()) && pr.repo === trunkRepo();
export const usesTrunk = (pr) => pr.queue?.provider === "trunk";
export const mergesThroughQueue = (pr) => isTrunkPr(pr) || usesTrunk(pr) || pr.queue?.provider === "github";

const commentTrunkMerge = (pr) => gh(["pr", "comment", String(pr.number), "-R", pr.repo, "-b", "/trunk merge"]);

export async function mergePr(pr) {
  if (isTrunkPr(pr)) {
    try {
      return await enqueue(pr.number);
    } catch (error) {
      if (!(error instanceof TrunkUnavailable)) throw error;
    }
    return commentTrunkMerge(pr);
  }
  if (usesTrunk(pr)) return commentTrunkMerge(pr);
  if (!pr.headSha) return { ok: false, message: "The PR's head commit isn't known yet; refresh and try again." };
  return gh(["pr", "merge", String(pr.number), "-R", pr.repo, "--squash", "--match-head-commit", pr.headSha]);
}

export function markReady(pr) {
  return gh(["pr", "ready", String(pr.number), "-R", pr.repo]);
}

export function updateBranch(pr) {
  return gh(["pr", "update-branch", String(pr.number), "-R", pr.repo]);
}

export async function rerunFailed(pr, detail) {
  const checks = (detail ?? (await fetchDetail(pr))).checks.filter((check) => check.bucket === "failed");
  const runIds = [...new Set(checks.map((check) => /\/actions\/runs\/(\d+)/.exec(check.url ?? "")?.[1]).filter(Boolean))];
  if (!runIds.length) return { ok: false, message: "No failed GitHub Actions runs to rerun." };
  const results = await Promise.all(runIds.map((id) => gh(["run", "rerun", id, "--failed", "-R", pr.repo])));
  const failed = results.filter((result) => !result.ok);
  return failed.length ? { ok: false, message: failed[0].message } : { ok: true, message: `Reran failed jobs in ${runIds.length} workflow run(s).` };
}

export function approvePr(pr) {
  if (!pr.headSha) return { ok: false, message: "The PR's head commit isn't known yet; refresh and try again." };
  return gh(["api", "--method", "POST", `repos/${pr.repo}/pulls/${pr.number}/reviews`, "-f", "event=APPROVE", "-f", `commit_id=${pr.headSha}`, "--jq", '"Approved " + .commit_id[0:7] + "."']);
}

// Local patch (Ian's dotfiles): a posted review is the template's review body
// and one comment per finding, each the comment drafted in Ian's voice, on the
// line or file it's about. The ian-reviewer skill's post-review script posts it:
// it checks every anchor against the PR's diff and refuses the review, saying
// why, rather than writing locations into the text. Upstream built the request
// from mixed `gh api -f`/`-F` fields, which gh reorders, so every review with two
// or more inline comments failed and fell back to a list in the review body.
const POST_REVIEW = '"$HOME/.agents/skills/ian-reviewer/scripts/post-review" "$1" "$2" -';

export async function postFindingsReview(pr, findings, headSha, body = "") {
  if (!headSha) return { ok: false, message: "This review's head commit isn't known. Review again, then post." };
  const review = {
    commit_id: headSha,
    event: "COMMENT",
    body: body ?? "",
    comments: findings.map((finding) => ({ path: finding.path, line: finding.line, body: finding.comment || finding.body || finding.title })),
  };
  const result = await exec("sh", ["-c", `printf %s "$3" | ${POST_REVIEW}`, "sh", pr.repo, String(pr.number), JSON.stringify(review)]);
  if (result.code === 0) return { ok: true, message: `Posted a review with ${findings.length} comment${findings.length === 1 ? "" : "s"}.` };
  return { ok: false, message: (result.stderr || result.stdout).trim() || `post-review exited ${result.code}.` };
}

export async function resolveThread(threadId) {
  await graphql(RESOLVE_THREAD, { threadId });
  return { ok: true, message: "Thread resolved." };
}

// Local patch (Ian's dotfiles): the upstream calls are macOS-only (`open`, `osascript`).
const mac = () => window()?.platform === "macos";

export async function openUrl(url) {
  await exec(mac() ? "open" : "xdg-open", [url]);
  return { ok: true, quiet: true };
}

export async function copyText(text, what = "Copied") {
  const result = mac()
    ? await exec("osascript", ["-e", `set the clipboard to ${JSON.stringify(text)}`])
    // wl-copy forks a process that keeps serving the clipboard. Left on exec's
    // pipes, it holds them open until something else is copied, and the copy
    // never returns.
    : await exec("sh", ["-c", 'printf %s "$1" | wl-copy >/dev/null 2>&1', "sh", text]);
  return { ok: result.code === 0, message: result.code === 0 ? what : result.stderr.trim() };
}

export const markdownLink = (pr) => `[${pr.title} (${pr.repo}#${pr.number})](${pr.url})`;

export function toggleWatch(pr) {
  const key = prKey(pr.repo, pr.number);
  return updateStore((state) => {
    state.watched = state.watched.includes(key) ? state.watched.filter((item) => item !== key) : [...state.watched, key];
  });
}

export function toggleHidden(pr) {
  const key = prKey(pr.repo, pr.number);
  return updateStore((state) => {
    const hidden = state.hiddenReviews.find((item) => item.key === key);
    state.hiddenReviews = hidden ? state.hiddenReviews.filter((item) => item.key !== key) : [...state.hiddenReviews, { key, at: new Date().toISOString() }];
  });
}

export async function report(title, work) {
  try {
    const result = await work();
    if (result && !result.quiet) notify({ title, body: result.message, level: result.ok ? "success" : "error", timeout: result.ok ? 5000 : 12000 });
    return result;
  } catch (error) {
    notify({ title, body: String(error?.message ?? error), level: "error", timeout: 12000 });
    return { ok: false, message: String(error?.message ?? error) };
  }
}
