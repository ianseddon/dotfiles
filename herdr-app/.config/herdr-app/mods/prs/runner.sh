# shellcheck shell=bash
# Run by runner.js as `bash -lc "<PATH prelude> <this file>" prs <args>`.
#
# Local patch (Ian's dotfiles): an agent review is the `pr-review` hc template
# (herdr-core/.config/herdr-core/templates/pr-review.md in the dotfiles), not
# upstream's lenses and judge. This prepares its inputs (the PR head on a
# detached worktree, diff.patch, pr.json), starts it as an interactive pi in hc,
# waits for it to write `status`, then ends it and removes the worktree. The
# template writes findings.jsonl, body.md, summary and status itself.
set -u
dir="$1"
repo="$2"
number="$3"
checkout="$4"
mkdir -p "$dir"
echo running >"$dir/status"
date -u +%FT%TZ >"$dir/started"
tree=""
agent=""
head_ref="refs/herdr-prs/$(basename "$dir")"
# The template's run may take a while on a large PR; past this it has failed.
deadline=$(($(date +%s) + 90 * 60))

cleanup() {
  if [ -n "$agent" ]; then
    hc kill "$agent" >/dev/null 2>&1
    hc rm "$agent" >/dev/null 2>&1
  fi
  [ -n "$tree" ] && git -C "$checkout" worktree remove --force "$tree" >/dev/null 2>&1
  git -C "$checkout" update-ref -d "$head_ref" >/dev/null 2>&1
}

finish() {
  echo "$2" >"$dir/summary"
  echo "$1" >"$dir/status"
  date -u +%FT%TZ >"$dir/finished"
  cleanup
  exit 0
}

# hc reads templates on the machine it runs on. Without this one, `hc run
# pr-review` would try to start a program called pr-review.
hc templates 2>/dev/null | jq -e 'any(.templates[]; .name == "pr-review")' >/dev/null ||
  finish failed "No pr-review template on $(hostname): pull the dotfiles there and stow the herdr-core package."

[ -e "$checkout/.git" ] || gh repo clone "$repo" "$checkout" -- --filter=blob:none >"$dir/clone.log" 2>&1 || finish failed "Couldn't clone $repo on the devbox."
tree="$HOME/.herdr/worktrees/prs/review-${repo//\//-}-$number-$(basename "$dir")"
git -C "$checkout" fetch -q origin "+pull/$number/head:$head_ref" >"$dir/fetch.log" 2>&1 || {
  tree=""
  finish failed "Couldn't fetch the PR head."
}
git -C "$checkout" worktree add -q --detach "$tree" "$head_ref" >>"$dir/fetch.log" 2>&1 || {
  tree=""
  finish failed "Couldn't create the review worktree."
}
cd "$tree" || finish failed "Couldn't enter the review worktree."
head=$(git rev-parse HEAD 2>>"$dir/fetch.log")
echo "$head" >"$dir/head"
gh pr diff "$number" -R "$repo" >"$dir/diff.patch" 2>>"$dir/fetch.log" || finish failed "Couldn't read the PR diff."
gh pr view "$number" -R "$repo" --json title,body,baseRefName,headRefName,author,url >"$dir/pr.json" 2>>"$dir/fetch.log" || finish failed "Couldn't read the PR."

task="Review ${repo}#${number}, $(jq -r .url "$dir/pr.json"), at its head commit ${head}.
Output folder: ${dir}"
name="prs-review-$(basename "$dir" | tail -c 9)"
hc run --bg --json --no-parent --no-notify --name "$name" --cwd "$tree" pr-review "$task" >"$dir/agent.json" 2>"$dir/agent.err" ||
  finish failed "Couldn't start the pr-review template; see agent.err in $dir."
agent=$(jq -r .address "$dir/agent.json")
[ "$(jq -r .first_message.sent "$dir/agent.json")" = true ] ||
  finish failed "The pr-review agent didn't receive its task; see agent.json in $dir."

while :; do
  case "$(cat "$dir/status" 2>/dev/null)" in
  done | failed)
    date -u +%FT%TZ >"$dir/finished"
    cleanup
    exit 0
    ;;
  esac
  [ "$(hc get "$agent" --json 2>/dev/null | jq -r .state)" = live ] ||
    finish failed "The pr-review agent exited before it finished."
  [ "$(date +%s)" -lt "$deadline" ] ||
    finish failed "The pr-review agent didn't finish within 90 minutes."
  sleep 10
done
