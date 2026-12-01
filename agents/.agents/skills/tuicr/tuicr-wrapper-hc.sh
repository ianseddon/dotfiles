#!/usr/bin/env bash
# Local addition to the upstream tuicr skill (agavra/tuicr): launches tuicr in
# a pane of the Herdr app (herdr-app), through its core, hc. It replaces
# upstream's tuicr-wrapper-herdr.sh, which drove the retired herdr TUI.
set -e -u -o pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/_tuicr-common.sh"

HC_BIN="${HC_BIN:-hc}"
JQ_BIN="${JQ_BIN:-jq}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
  printf "%b[tuicr]%b %s\n" "$GREEN" "$NC" "$*"
}

log_warn() {
  printf "%b[tuicr]%b %s\n" "$YELLOW" "$NC" "$*"
}

log_error() {
  printf "%b[tuicr]%b %s\n" "$RED" "$NC" "$*" >&2
}

usage() {
  cat <<EOF
Usage: $(basename "$0") [directory] [-- tuicr-args...]

Launch tuicr in a Herdr pane beside the calling terminal, and wait for it to exit.

Arguments:
  directory    Repository directory to review (default: current directory)
  tuicr-args   Extra arguments passed through to tuicr (e.g. -w, -r <revset>)

Environment variables:
  HC_BIN       Path to herdr-core's CLI (default: hc)
  JQ_BIN       Path to the jq executable (default: jq)

Examples:
  $(basename "$0")
  $(basename "$0") ~/project
  $(basename "$0") . -- -w
EOF
}

require_command() {
  local command_name="$1"
  local display_name="$2"

  if ! command -v "$command_name" &>/dev/null; then
    log_error "$display_name not found on PATH"
    return 1
  fi
}

review_terminal=""

cleanup() {
  local status=$?

  if [[ -n "$review_terminal" ]]; then
    "$HC_BIN" kill "$review_terminal" >/dev/null 2>&1 || true
    "$HC_BIN" rm "$review_terminal" >/dev/null 2>&1 || true
  fi

  return "$status"
}

# Herdr shows a terminal wherever its herdr.space and herdr.tab labels say,
# so one started with the caller's labels opens as a pane beside the caller.
placement_labels() {
  local self space tab
  self=$("$HC_BIN" get "$HC_TERMINAL_ID" --json)
  space=$("$JQ_BIN" -r '.labels["herdr.space"] // empty' <<<"$self")
  tab=$("$JQ_BIN" -r '.labels["herdr.tab"] // empty' <<<"$self")

  if [[ -n "$space" && -n "$tab" ]]; then
    printf '%s\n' --label "herdr.space=$space" --label "herdr.tab=$tab"
  else
    # A terminal Herdr doesn't know of yet becomes a new space.
    log_warn "This terminal has no Herdr pane; tuicr opens in a new space"
    printf '%s\n' --label "herdr.space=tuicr-$$"
  fi
}

launch_tuicr_pane() {
  local target_dir="$1"
  shift
  local tuicr_args=("$@")

  local tuicr_bin
  tuicr_bin=$(command -v tuicr)

  local tuicr_command
  printf -v tuicr_command '%q' "$tuicr_bin"
  tuicr_command="$tuicr_command$(tuicr_quote_args "${tuicr_args[@]+"${tuicr_args[@]}"}")"

  # Optional --stdout capture: skips tuicr's save & copy confirm dialog on
  # exit and writes the exported review straight to a file we print below.
  # The file arrives as bash's $1, so its path needs no quoting here.
  local output_file=""
  local use_stdout=false
  if tuicr_stdout_supported; then
    output_file=$(mktemp /tmp/tuicr-output.XXXXXX)
    tuicr_command="$tuicr_command --stdout > \"\$1\""
    use_stdout=true
    log_info "Using --stdout mode (output will be captured)"
  else
    log_warn "tuicr --stdout not supported, output will be copied to clipboard"
  fi

  local labels=()
  mapfile -t labels < <(placement_labels)

  log_info "Launching tuicr in a Herdr pane"
  log_info "Directory: $target_dir"

  # --no-notify: this script reports the exit itself, so the calling agent
  # gets no separate note about it.
  local launched
  launched=$("$HC_BIN" run --bg --json --no-notify --name "tuicr-$$" --cwd "$target_dir" "${labels[@]}" \
    -- bash -c "$tuicr_command" bash "$output_file")
  review_terminal=$("$JQ_BIN" -er '.address' <<<"$launched")

  # On the desktop, move focus to the review. Elsewhere there is no herdr-app,
  # and the person clicks the new pane.
  if command -v herdr-app &>/dev/null; then
    herdr-app "do" pane.focus --terminal "$review_terminal" >/dev/null 2>&1 || true
  fi

  log_info "tuicr is running in terminal $review_terminal"
  log_info "Waiting for tuicr to exit..."

  # hc wait checks in every few minutes, and a message to the caller also
  # ends it; wait again until tuicr has exited.
  local state
  while :; do
    "$HC_BIN" wait "$review_terminal" >/dev/null 2>&1 || true
    state=$("$HC_BIN" get "$review_terminal" --json | "$JQ_BIN" -r '.state')
    [[ "$state" == finished ]] && break
  done

  local tuicr_status
  tuicr_status=$("$HC_BIN" get "$review_terminal" --json | "$JQ_BIN" -r '.exit_code // empty')
  if [[ ! "$tuicr_status" =~ ^[0-9]+$ ]]; then
    log_error "Could not read tuicr's exit status from hc"
    return 1
  fi

  "$HC_BIN" rm "$review_terminal" >/dev/null
  review_terminal=""

  if [[ "$tuicr_status" -eq 0 ]]; then
    log_info "tuicr finished"
  else
    log_error "tuicr exited with status $tuicr_status"
  fi

  tuicr_report_stdout_output "$use_stdout" "$output_file"

  return "$tuicr_status"
}

main() {
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 0
  fi

  if [[ -z "${HC_TERMINAL_ID:-}" ]]; then
    log_error "Not running inside a Herdr terminal (HC_TERMINAL_ID is unset)"
    echo "Run your coding agent inside Herdr, then invoke the tuicr skill again."
    exit 1
  fi

  require_command "$HC_BIN" "hc (herdr-core)"
  require_command "$JQ_BIN" "jq"
  require_command "tuicr" "tuicr"

  tuicr_parse_args "$@"
  local target_dir="$TUICR_TARGET_DIR"
  if [[ ! -d "$target_dir" ]]; then
    log_error "Directory not found: $target_dir"
    exit 1
  fi
  target_dir=$(cd "$target_dir" && pwd)

  trap cleanup EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM

  launch_tuicr_pane "$target_dir" "${TUICR_PASSTHROUGH_ARGS[@]+"${TUICR_PASSTHROUGH_ARGS[@]}"}"
}

main "$@"
