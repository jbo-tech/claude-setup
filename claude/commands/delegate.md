---
description: Hand off a coding task to a cheaper agent CLI; you orchestrate and review
argument-hint: [--backend <name>] [--task <type>] <instruction>
---

# Delegate

Delegate implementation tasks to a cheaper coding agent. You orchestrate (decompose, write a focused prompt) and review (read the git diff). The agent executes autonomously.


## Syntax

```
/delegate [--backend <name>] [--task <type>] <instruction>
```

- `--backend <name>` forces a specific catalog entry from `~/.config/callm/catalog.yaml`
- Without `--backend`, `--task <type>` routes to `delegate-<type>` (or `delegate-default` when omitted)
- `--task` is chosen by Claude from the table below — you never need to type it

## Explicit invocation overrides the gate

If the user invoked `/delegate` (or said "delegate this", "hand off", "offload this"), the decision is **already made** — delegate. The "When NOT to delegate" criteria below govern only *proactive* delegation (auto-mode, or deciding on your own whether to hand off). Do not re-litigate an explicit request.

The only valid reasons to refuse an explicit `/delegate` are **hard blockers**:
- No backend is installed/available, or
- The task genuinely requires an MCP tool the delegate agent cannot call.

In those cases, **say so and stop** — do not silently do the task yourself. "This feels complex / I'd do it better / it's faster if I handle it" is **not** a valid reason to override an explicit `/delegate`.

## When to delegate

- Well-defined implementation tasks ("add validation to this function", "write tests for X")
- File edits where the intent is clear and the scope is bounded
- Repetitive changes across multiple files

## When NOT to delegate (proactive mode only)

These criteria apply when **you** are deciding whether to hand off. They do **not** override an explicit `/delegate` (see above). Each must be **verifiable** — if you can't point to a concrete reason, the task is delegable.

- **Requires an MCP tool** — the delegate agent has none.
- **Touches more than ~5 files _and_ needs cross-file design decisions** that can't be written into the prompt as a flat spec. (Many-file mechanical edits are *ideal* delegation targets — count is not enough on its own.)
- **Security-sensitive code**: auth, crypto, secret handling, permissions, access control.
- **The goal itself is undefined** — open-ended exploration or debugging where you don't yet know what change to make. (Once the change is known, it's delegable.)

"Feels complex", "context matters", or "I'd do it better" are **not** criteria. If none of the above is concretely true, delegate.

## How to delegate

### Step 1 — Decompose

Break the user's request into a focused, self-contained prompt. The delegate agent has NO context from this conversation. Include:
- Exact file paths to modify
- What to change and why (be specific)
- **The check command** — the one command that says whether the result is acceptable, and that you will run yourself when reviewing
- **Reference files** — 2-3 existing files, by path, the new code should read like. The cheapest way to make a cheap model write consistent code is to show it what consistent looks like
- **The rules no linter can express** — naming, layering, error handling. Anything a linter *can* express belongs in its config, not in this prompt

### Step 2 — Select task type

Before running the script, pick the right `--task` flag based on context:

| Context | `--task` | Model used | Tier |
|---|---|---|---|
| Python files, data scripts, ML code | `python` | `opencode-go/minimax-m3` | complex |
| Architecture, brainstorming | `architecture` | `opencode-go/glm-5.3` | complex |
| Simple edits in any other language | `coding` | `opencode-go/kimi-k2.7-code` | easy |
| README, docs, copywriting, descriptions | `marketing` | `opencode-go/deepseek-v4.1-flash` | medium |
| Complex / multi-file / unclear | _(omit)_ | `opencode-go/qwen3.8-max` | medium |

When in doubt, omit `--task` — the default generalist backend handles all cases.

Each row is a `delegate-<task>` entry of `~/.config/callm/catalog.yaml`, which owns the model: if this table and `callm models --tag delegate` disagree, the catalog is what runs. To add a task, add the entry there and a row here.

### Step 3 — Execute

Run the delegate script:

```bash
~/.claude/scripts/delegate.sh [--task <type>] <workdir> "<prompt>" [timeout]
```

- `--task`: optional — maps to the `delegate-<type>` entry in `~/.config/callm/catalog.yaml`
- `workdir`: the project root (usually the current working directory)
- `prompt`: the focused instruction for the delegate agent
- `timeout`: optional, in seconds (default: per catalog entry, 900 s for delegate routes)

The script routes through `callm` (`~/.config/callm/catalog.yaml`): `--task <type>` maps to `delegate-<type>`, omitting `--task` maps to `delegate-default`, and `--backend <name>` passes any catalog name as-is.
`callm` must be installed (`uv tool install 'callm[api,cli] @ git+https://github.com/jbo-tech/callm'`).

### Step 4 — Review

After the script returns, read the output. It includes:
- The agent's final report
- `Status | Duration | Files changed` (files the run created, modified, or deleted), plus an optional `Error:` line
- `Usage: subscription | N tokens` (or `$cost | N tokens` for token-billed models)
- Model and session ID
- `git status --short` in the working directory

If exit code is 0 and the diff looks reasonable:
1. Run `git diff` to inspect the actual changes
2. Summarize what was done to the user
3. Flag any concerns (style issues, missing edge cases)

If exit code is 124, the run hit the timeout: the agent was killed while still working. This says nothing about the task being too large for the model, so do not split it into smaller tasks for that reason:
1. Review the partial `git diff` — keep what is correct
2. Re-run with a longer timeout (third argument, e.g. `1800`), telling the agent what is already done

If exit code is any other non-zero value:
1. Report the failure
2. Offer to retry with a refined prompt or handle it directly

## Usage tracking

`callm` logs one JSON line per run to the project's `journal:` path when the project has a `callm.yaml` declaring it, or to `~/.local/state/callm/runs.jsonl` otherwise. Delegate lines carry `caller: "delegate"` and `task`. Metrics come directly from `opencode`'s own session record by session ID; runs on the `opencode-go` subscription have `billing: "subscription"` and `cost: null`.

For the centralized usage summary across delegate runs, run the dashboard:

```bash
python3 ~/.claude/scripts/delegate-status.py [--days N]
```

To list the delegate routes and check that their models still exist in `opencode`:

```bash
callm models --tag delegate --check
```

This is also what `/delegate-status` surfaces.

## Auto-mode

When auto-mode is active (`.claude/delegate-auto` file exists in project root), delegate ALL implementation tasks automatically without asking. Still review every diff.

Check auto-mode: `test -f .claude/delegate-auto`

## Prompt writing guidelines

Good delegate prompts are:
- **Imperative**: "Add email validation to signup.py" not "Could you maybe look at..."
- **Specific**: Include exact file paths, function names, line references
- **Self-contained**: The agent knows nothing about our conversation
- **Bounded**: One clear task, not "improve the codebase"
- **Non-interactive** (mandatory): The agent runs headless and has no way to ask a question. Always include: "Do not ask questions. When something is ambiguous, make the most reasonable choice and list it in your final report."
- **Scope-locked** (mandatory): Always end with an explicit scope boundary

### Scope-lock rule

Every delegate prompt MUST end with a scope boundary line:

> You must ONLY edit the file(s) at: [list exact paths]. Do not create, delete, or modify any other file.

This prevents the delegate agent from "helpfully" refactoring adjacent files. Cheap models have weak instruction-following on scope boundaries — the explicit constraint is the only reliable guard.

### Example prompts

Good:
> In src/auth/signup.py, add email format validation to the `validate_email()` function (line 42). Use a regex pattern. Return False for invalid emails. Add 3 test cases in tests/test_signup.py. Do not ask questions. When something is ambiguous, make the most reasonable choice and list it in your final report. You must ONLY edit the files at: src/auth/signup.py, tests/test_signup.py. Do not create, delete, or modify any other file.

Bad:
> Fix the email thing we discussed earlier.


---

$ARGUMENTS
