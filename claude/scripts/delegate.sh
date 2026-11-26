#!/usr/bin/env bash
set -euo pipefail

# Parse flags (position-independent)
BACKEND_OVERRIDE=""
TASK_OVERRIDE=""
POSITIONAL=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --backend) BACKEND_OVERRIDE="$2"; shift 2 ;;
    --task)    TASK_OVERRIDE="$2";    shift 2 ;;
    *) POSITIONAL+=("$1"); shift ;;
  esac
done
set -- "${POSITIONAL[@]+"${POSITIONAL[@]}"}"

WORKDIR="${1:-.}"
PROMPT="${2:?Usage: delegate.sh [--backend <name>] [--task <type>] <workdir> <prompt> [timeout]}"
TIMEOUT="${3:-}"

TASK="$TASK_OVERRIDE"

# Resolve the callm model name (catalog: ~/.config/callm/catalog.yaml).
if [ -n "$BACKEND_OVERRIDE" ]; then
  NAME="$BACKEND_OVERRIDE"
elif [ -n "$TASK" ]; then
  NAME="delegate-$TASK"
else
  NAME="delegate-default"
fi

# Make sure callm is installed.
if ! command -v callm >/dev/null 2>&1; then
  echo "[delegate] ERROR: callm not found in PATH. Install: uv tool install 'callm[api,cli] @ git+https://github.com/jbo-tech/callm'" >&2
  exit 1
fi

# Write prompt to temp file (avoids shell injection through sed/bash -c)
PROMPT_FILE=$(mktemp /tmp/delegate-prompt.XXXXXX)
trap 'rm -f "$PROMPT_FILE"' EXIT
printf '%s' "$PROMPT" > "$PROMPT_FILE"

echo "[delegate] Model: $NAME | Task: ${TASK:-default} | Timeout: ${TIMEOUT:-catalog}"
echo "[delegate] Workdir: $WORKDIR"
echo "[delegate] Running..."

# Run callm, capturing stdout and the exit code while letting stderr through.
TIMEOUT_ARGS=()
[ -n "$TIMEOUT" ] && TIMEOUT_ARGS=(--timeout "$TIMEOUT")
EXIT_CODE=0
RESULT_JSON=$(
  callm run "$NAME" --workdir "$WORKDIR" --prompt-file "$PROMPT_FILE" \
    --json --field caller=delegate --field task="${TASK:-default}" \
    "${TIMEOUT_ARGS[@]+"${TIMEOUT_ARGS[@]}"}"
) || EXIT_CODE=$?

if [ "$EXIT_CODE" -eq 2 ]; then
  echo "[delegate] ERROR: callm rejected the call (see message above)." >&2
  exit 2
fi

# Parse the JSON output without interpolating it into Python source.
CALLM_RESULT_JSON="$RESULT_JSON" python3 -c '
import json, os

raw = os.environ.get("CALLM_RESULT_JSON", "")
try:
    data = json.loads(raw) if raw else {}
except Exception:
    data = {}

print("[delegate] Agent report:")
print(data.get("text") or "")

status = data.get("status")
duration = data.get("duration_s")
files = data.get("files_changed")
files_count = len(files) if isinstance(files, list) else 0
print(f"[delegate] Status: {status} | Duration: {duration}s | Files changed: {files_count}")

error = data.get("error")
if error is not None:
    print(f"[delegate] Error: {error}")

billing = data.get("billing")
cost = data.get("cost")
usage = data.get("usage") or {}
input_tokens = usage.get("input_tokens")
output_tokens = usage.get("output_tokens")

if billing == "subscription":
    cost_str = "subscription"
elif cost is not None:
    cost_str = f"${float(cost):.4f}"
else:
    cost_str = "cost unknown"

if input_tokens is not None and output_tokens is not None:
    tokens_str = f"{input_tokens + output_tokens} tokens"
else:
    tokens_str = "tokens unknown"

print(f"[delegate] Usage: {cost_str} | {tokens_str}")
print("[delegate] Model: %s | Session: %s" % (data.get("model"), data.get("session_id")))
'

# Show repository state in the workdir.
(cd "$WORKDIR" && git status --short 2>/dev/null) || echo "(not a git repo)"

if [ "$EXIT_CODE" -eq 124 ]; then
  if [ -n "$TIMEOUT" ]; then
    echo "[delegate] TIMEOUT after ${TIMEOUT}s — the agent was still working. The diff above is partial."
  else
    echo "[delegate] TIMEOUT after the catalog timeout — the agent was still working. The diff above is partial."
  fi
  echo "[delegate] Review it, then re-run with a longer timeout (3rd argument) rather than splitting the task."
fi

echo "[delegate] Logged by callm (project journal, or ~/.local/state/callm/runs.jsonl)."

exit "$EXIT_CODE"
