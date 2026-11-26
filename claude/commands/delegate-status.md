---
description: Show the current delegation backend and status
---

# Delegate Status

Show current delegation status.

## Process

1. **Routes**: Show the `/delegate` routes from the `callm` catalog and verify their models are still listed by `opencode`:
   ```bash
   callm models --tag delegate --check
   ```
   This lists each route's name, transport, and model, and flags any model that `opencode` no longer lists.

2. **Auto-mode**: Check if `.claude/delegate-auto` exists in the project root.

3. **Usage dashboard**: Show the centralized cost/token summary aggregated
   from the native backend metrics (callm journal, caller=delegate):
   ```bash
   python3 ~/.claude/scripts/delegate-status.py
   ```
   Add `--days N` to scope to a recent window (e.g. `--days 7`).

   The dashboard reports total/today cost, total tokens, error count, and a
   per-backend·model breakdown. Subscription runs are counted separately because
   their cost is not priced (`cost: null`), and runs without backend metrics are
   counted as "untracked" — both still appear in run counts and token totals
   where available, while contributing $0 to cost.

4. **Recent runs** (optional, for the last few raw entries):
   ```bash
   python3 - <<'PY'
   import json, os

   path = os.path.expanduser("~/.local/state/callm/runs.jsonl")
   if not os.path.exists(path):
       print("  (no runs yet)")
       raise SystemExit(0)

   with open(path) as f:
       runs = [
           json.loads(line)
           for line in f
           if line.strip()
       ]
   delegate_runs = [r for r in runs if isinstance(r, dict) and r.get("caller") == "delegate"][-5:]
   if not delegate_runs:
       print("  (no runs yet)")
   for r in delegate_runs:
       ts = (r.get("ts") or "")[:16]
       name = r.get("name") or "unknown"
       status = r.get("status") or "unknown"
       duration = r.get("duration_s")
       files = r.get("files_changed")
       files_count = len(files) if isinstance(files, list) else 0
       if r.get("billing") == "subscription":
           cost_str = "subscription"
       elif r.get("cost") is not None:
           cost_str = f"${float(r['cost']):.4f}"
       else:
           cost_str = "—"
       print(f"  {ts} | {name} | {status} | {duration}s | {files_count} files | {cost_str}")
   PY
   ```

5. Present the information clearly to the user.
