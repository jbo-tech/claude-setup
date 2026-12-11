# Claude Setup

Personal configuration for Claude Code: commands, agents and skills. Designed to **complement** the public ecosystem (superpowers, astronomer-data, vercel-*, etc.) rather than duplicate it.

## Installation

```bash
# Clone the repo
git clone https://github.com/jbo-tech/claude-setup.git
cd claude-setup

# Preview what would be installed (no changes)
./install.sh --dry-run

# Install — creates symlinks from ~/.claude/ to this repo
./install.sh

# Auto-backup all conflicts without prompting
./install.sh -y
```

The installer uses **symlinks**, not copies. Editing files in the repo applies immediately to your `~/.claude/` setup — and `git pull` updates everything in place. One exception: `claude/rules/` is **copied**, because Claude Code silently ignores a path-scoped rule behind a symlink. Re-run `./install.sh` after changing a rule.

On conflict (existing file at a target path), the installer asks per file :
- `[v]iew diff` — show what differs
- `[b]ackup` — save the existing file, then symlink
- `backup-[a]ll` — backup this and all remaining conflicts without prompting
- `[s]kip` — leave the existing file alone
- `[q]uit` — stop the run, keep everything done so far

Backups are stored in `.backups/<timestamp>/` at the repo root (gitignored). A manifest is written at `~/.claude/.claude-setup-manifest` listing every symlink created. The installer never touches `~/.claude/plugins/` (third-party plugins) and never removes files not in the manifest.

### Uninstall

```bash
./uninstall.sh --dry-run    # preview
./uninstall.sh              # remove our symlinks
```

Safety: only symlinks that still point to this repo are removed. Anything you modified (replaced with a regular file, re-pointed elsewhere) is preserved with a warning. Backups under `.backups/` are never removed automatically.

### Custom install location

Set `CLAUDE_HOME` if your config lives elsewhere :

```bash
CLAUDE_HOME=/path/to/.claude ./install.sh
```

### Ruff (Python formatting hook)

The `settings.json` ships a hook that runs `ruff check --fix` and `ruff format` when a `.py` file is written or edited **through the Write or Edit tool** — a `cat > file.py` from the shell does not trigger it. The installer warns if `ruff` is not in `PATH`, but does not install it for you.

**With pipx (recommended)**

```bash
brew install pipx
pipx ensurepath
source ~/.zshrc
pipx install ruff
which ruff   # → ~/.local/bin/ruff
```

**With uv (modern alternative)**

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
uv tool install ruff
which ruff   # → ~/.local/bin/ruff
```

**With pip**

```bash
pip install ruff
```

## Structure

```
claude/
├── CLAUDE.md              # Global preferences
├── settings.json          # Permissions, hooks and status line
├── commands/              # Slash commands
├── agents/                # Specialized agents
├── skills/                # Skills with templates
├── rules/                 # Guidance loaded only on matching files (copied, not linked)
└── scripts/               # Status line and utility scripts
```

## Commands

Twelve commands, deliberately. Anything Claude Code now does natively was removed rather than
wrapped — see [What was removed, and where it went](#what-was-removed-and-where-it-went).

| Command | Description |
|---------|-------------|
| `/scope` | Entry point — what, why, and the success criteria |
| `/explore [tag]` | Exploration (tags: `technical`, `architecture`, `business`, `user`) |
| `/decompose` | Break a scope into vertical slices — thin foundation first, then parallel slices |
| `/audit` | Audit existing code — security, homogeneity, maintainability, accessibility of interfaces (the axes `/code-review` does not cover) |
| `/bootstrap` | Initialize project context (`.claude/context/` + CLAUDE.md) |
| `/document` | Generate orientation docs (architecture + reference, plus a test protocol when warranted) |
| `/delegate [--task <type>]` | Delegate a coding task to a cheaper agent CLI |
| `/delegate-on` / `-off` / `-status` | Auto-delegation for this project, and the usage dashboard |
| `/git-commit [pr]` | Conventional commits — and open the pull request when the branch is done |
| `/retro` | End-of-session retrospective and learning loop |

### Delegate — task routing

`/delegate` routes to a specialized model based on task type, through [callm](https://github.com/jbo-tech/callm). Claude injects `--task` automatically — no manual flag needed. Models use the **opencode-go** provider, ventilated by difficulty tier.

| `--task` | Best for |
|----------|----------|
| `coding` | Simple, bounded edits in any language |
| `python` | Python files, data scripts, ML code |
| `architecture` | Architecture and brainstorming work |
| `marketing` | README, docs, copywriting |
| _(omit)_ | Complex / multi-file / unclear |

Each task is the `delegate-<task>` entry of the callm catalog, `~/.config/callm/catalog.yaml` (a symlink to `claude/config/callm-catalog.yaml`, so every model change is versioned), which alone names the model and its tier: `callm models --tag delegate` lists them. Add or swap models without touching the command; `callm models --tag delegate --check` says whether each model still exists. A run is killed after the entry's `timeout` (900 s); exit code 124 means the agent ran out of time, not that the task was too large — re-run with a longer timeout rather than splitting it.

## Workflow

### The spine

Three commands carry every session. The rest are occasional.

```
/scope  ─────────▶  work  ─────────▶  /retro
  what & why      (delegate when         what the session
                   it pays)              taught the setup
```

A one-line fix needs none of them. A day of work needs all three. **`/retro` closes anything that
ran more than an hour** — it is the only step that makes the setup improve instead of just persist.

### By kind of session

| Session | Entry | Loop | Exit |
|---|---|---|---|
| **Quick fix** | none | code; `/code-review` if it touches anything sensitive | `/git-commit` |
| **A feature** | `/scope` | code, or `/delegate` when the task is bounded | `/git-commit` → `/retro` |
| **A new project** | `/scope` → `/decompose` | foundation in the main session, then slices in parallel | `/git-commit` → `/retro` |
| **Taking over an existing codebase** | `/document` to understand, then `/bootstrap` | `/audit` on the parts you will have to change | `/retro` |
| **Exploration / R&D** | plan mode, or `/explore` | conversation, domain agents | `/retro` |
| **Data / ML** | `/scope` | name the `data-engineering` skill for a pipeline; `@data-ml-expert` to review a model | `/retro` |
| **This framework** | — | `docs/test-protocol.md` §A | `/document` → `/retro` |

### The full run — orchestrator-driven

For a project big enough to decompose. Start the session in the pilot seat:

```bash
claude --agent orchestrator     # no Write/Edit — it cannot implement, by construction
```

```
 1. /scope                  what, why, success criteria as a checklist
 2. /explore                only if questions remain
 3. /decompose              thin shared foundation, then vertical slices
 4. foundation              in the main session — never a builder: a worktree
                            cannot be created in a directory that is not yet a repo
 5. per slice               builder (its own worktree, created and cleaned for you)
                            or /delegate (cheaper CLI, no worktree)
 6. read the diff           always, and never delegated
 7. /code-review            the diff — correctness and cleanup
    /audit                  the state — security, homogeneity, maintainability, when the
                            slice touches input handling, auth or secrets; accessibility
                            when it touches an interface. Skills do NOT fire on their own
                            (measured); /audit is what reaches them
 8. /git-commit [pr]
 9. /document               only if the architecture actually moved
10. /retro                  defects → ledger → rules, at the right level
```

Steps 1-3 are the plan, 4-6 the build, 7-8 the validation, 10 the improvement of the setup itself.
The loop only pays from the second slice onward — that is what makes it a loop and not a checklist.

### What was removed, and where it went

Six commands were deleted once Claude Code covered them natively. Nothing was lost silently — this
is where each went:

| Removed | Use instead |
|---|---|
| `/audit` | **restored 2026-09-30, narrowed.** Deleting it was the one mistake of that round: usage counters later showed 28 invocations, 7th of the whole history. `/code-review` is narrower on two axes — it reviews a *change*, not *state*, and covers correctness and cleanup, not security, homogeneity or maintainability. The new `/audit` owns those three, plus accessibility for interfaces since 2026-12-11, and defers the rest |
| `/audit-ml` | the **`@data-ml-expert` agent** — same four checks (leakage, validation, reproducibility, serving). The `ml-review` skill named here before was retired on 2026-09-30 |
| `/audit-accessibility` | the accessibility axis of `/audit` for a review, and `claude/rules/accessibility.md` while working: it loads by itself on interface files. The `web-design-guidelines` and `impeccable` skills named here before are `off` in `skillOverrides` since 2026-12-11; delete their line there to reactivate them |
| `/worktree-setup`, `/worktree-merge` | `builder` runs under `isolation: worktree` — created, merged and cleaned automatically. `EnterWorktree` is native for a single session |
| `/history` | `claude --resume` |
| `/git-pr` | folded into `/git-commit pr` |

**How to run a domain audit now.** Three routes, in increasing weight:

- **`/audit`**, or a skill called by name (`/security-review`, `/data-engineering`) — a checklist
  applied in the current session.
- **A reviewer agent** — `@data-ml-expert`, `@data-rag-expert`, `@infra-expert`. Read-only, returns
  a verdict. This is the deliberate audit pass.
- **`/code-review high`** (native) on the diff, for correctness and cleanup at depth.

**Name the skill you want**: skills did not fire on the words of a request when this was measured.
What does load without being named is tied to a file type: `infra-containers` becomes available once
a container file is read, and the accessibility rule loads on interface files.

## Agents

Agents are grouped by domain: `data-*` and `infra-*` review, `creative-director` is a role,
and `orchestrator`/`builder` run the work itself.

| Agent | Family | Triggers |
|-------|--------|----------|
| `data-ml-expert` | domain review | pipeline, model, data leakage, cross-validation, pytorch, tensorflow |
| `data-rag-expert` | domain review | hybrid search, reranking, MMR, golden set, recall@k / MRR / nDCG, Opik, eval in CI |
| `infra-expert` | domain review | container, dockerfile, compose, deploy, kubernetes, systemd |
| `creative-director` | role | brainstorm, naming, concept, creative, branding, vision |
| `orchestrator` | workflow | session pilot — delegates all implementation, never writes code |
| `builder` | workflow | implementation worker — one bounded task, isolated git worktree, reports what it verified |

`orchestrator` is meant for the pilot seat, not for delegation: start a session with
`claude --agent orchestrator`. It has no `Write`/`Edit`, which turns the delegation policy in
`CLAUDE.md` from a written rule into the shape of the agent. Its `Agent(...)` allowlist only
applies when it runs as the main thread — spawned as an ordinary subagent, the list is ignored.

Every agent declares `tools:` — the field a subagent definition actually reads. `allowed-tools:`
is the field for skills and slash commands; used on an agent it is ignored silently, and the agent
keeps every tool while its prompt claims otherwise. Check against the agent listing printed at the
start of a session: a restricted agent must not read `(Tools: All tools)`.

## Skills

| Skill | Description |
|-------|-------------|
| `agent-builder` | Create specialized agents — and the harness traps that make one silently powerless |
| `creative-direction` | Naming, brand identity, tone of voice — the method, usable without the `creative-director` agent |
| `data-engineering` | Ingestion and transform steps that must be safe to replay: idempotent writes, deterministic ids, DuckDB/Parquet layout |
| `infra-containers` | Dockerfiles, compose files, k8s manifests, systemd units — scoped by `paths` to those file types |
| `provider-keys` | Centralized LLM provider key management (XDG config, `.env.example`, install section) |
| `safe-penpot-writes` | Read-back discipline for the Penpot plugin API — the writes that fail silently ⚠ |
| `sparring` | Multi-model sparring sessions through callm: ask, challenge with lenses, debrief — replaces the llm-sparring MCP server |
| `security-review` | The security checklist `/code-review` does not carry — application code and infrastructure |

**Eight.** `sparring` was added on 2026-11-27, replacing the llm-sparring MCP server. The `delegate` skill was folded into the `/delegate` command on
2026-09-30: it existed only to trigger on relevance, and measurement showed that never happens here
(see below). Its body — task routing, usage tracking, the briefing contract, the scope-lock rule —
now lives in the command, which is the half that was actually used.

**Two are scoped rather than broad.** `infra-containers` carries a `paths` glob so it only activates
on container and unit files; `data-engineering` could not be scoped that way — pipeline code is
ordinary Python under any layout — so its description was narrowed instead, to the one failure it
really knows (a step that is not safe to replay).

⚠ **External dependency.** `safe-penpot-writes` complements the [Penpot AI kit](https://github.com/penpot/penpot-ai-kit)
rather than duplicating it: the kit's `penpot-*` skills know *what* to build, this one knows *how a
write goes wrong*. It expects the kit installed (`~/.claude/skills/penpot-router`) and the Penpot MCP
reachable — `install.sh` warns if the kit is missing. Without it the skill still reads as
documentation, but its scripts cannot run: `penpotUtils` comes from the MCP plugin context.

Its name deliberately does **not** start with `penpot-`: the kit's installer offers a `--prune` flag
that removes any `penpot-*` skill it does not ship, and would take ours with it.

## Composition with the public ecosystem

This setup is **intentionally minimal**. Many workflows are already covered by public skills and plugins — duplicating them locally only adds noise.

| Need | This setup | Public coverage |
|------|------------|-----------------|
| TDD red/green/refactor | — | `superpowers:test-driven-development` |
| Plan a multi-step feature | — | `superpowers:writing-plans` |
| Execute a plan | `/goal` (native) | `superpowers:executing-plans` / `subagent-driven-development` |
| Worktrees / isolated workspace | — | `superpowers:using-git-worktrees` |
| Finish a branch (merge / PR) | — | `superpowers:finishing-a-development-branch` |
| Brainstorm / ideation | `creative-direction` skill | `superpowers:brainstorming` |
| Airflow / dbt / Snowflake | — | `astronomer-data:*` |
| Vercel / Next.js | — | `vercel-*` |
| Frontend design / UI generation | — | `frontend-design`, `taste-design`, `stitch-*` |
| Designing in Penpot | `safe-penpot-writes` (the write path only) | `penpot-ai-kit` (`penpot-*`, 12 skills) |
| Delegate to cheaper models | `/delegate` + `/delegate-on` | `vibe-skill` (Mistral Vibe) |

What this setup **adds** : the `/scope` → `/goal` handoff with structured success criteria, auto-delegation to task-specialized cheaper models via `/delegate` (one backend, five routes picked by `--task`), open-source-focused `data-engineering` and `infra-containers` skills, the `creative-director` agent, and `safe-penpot-writes` — the one Penpot concern the official kit
does not cover. Everything else is delegated.

### Recommended companions

Install these plugins and skills from within Claude Code to unlock the workflows listed above.

**Plugins** (via `/install-plugin`):

| Plugin | Source | Provides |
|--------|--------|----------|
| `superpowers` | `anthropics/claude-plugins-official` | TDD, plans, worktrees, branch finishing, brainstorming |
| `frontend-design` | `anthropics/claude-plugins-official` | UI/UX generation and design review |
| `remember` | `anthropics/claude-plugins-official` | Persistent memory across conversations |

**Third-party skills** (clone + symlink into `~/.claude/skills/`):

| Skill | Repo | Provides |
|-------|------|----------|
| `vibe-skill` | [`pcx-wave/vibe-skill`](https://github.com/pcx-wave/vibe-skill) | Delegate coding tasks to Mistral Vibe — saves tokens and context window |

All plugins from `anthropics/claude-plugins-official` can be browsed and installed interactively with `/install-plugin` inside Claude Code. Third-party skills require manual installation — see each repo's README for instructions.

## Status line

`statusline.py` displays context window usage, 5-hour and 7-day rate limit quotas with color-coded alerts (green/yellow/red) and remaining time. Requires Python 3.

```
Opus | project:main ● | ctx ▓░░░░░░░░░ 7% | 5h ░░░░░ 3% ~4h46 | 7d ▓▓░░░ 49% ~3d
```

The previous `context-bar.sh` (bash/jq) is still available — switch in `settings.json` :

```json
"statusLine": { "command": "~/.claude/scripts/context-bar.sh" }
```

## Configuration

### settings.json

- **Model**: opus
- **Permissions**: 8 allow rules (`Read`, `Write`, python, pytest, ruff, duckdb, npx), 11 deny
  rules (`.env` and secret paths anywhere on disk, written `Read(//**/…)`, plus `rm -rf`, `sudo`,
  `chmod 777`). `defaultMode` is `auto`:
  a safety classifier approves routine actions instead of asking each time
- **Ruff hook**: `ruff check --fix` then `ruff format`, on a **`Write` or `Edit`** of a `.py` file.
  The matcher reads the tool name and the path comes from the hook's stdin JSON — it was
  `"Write(*.py)"` until 2026-09-18, a path pattern in a field that matches tool names, so it had
  never fired once. `docs/test-protocol.md` §A.3b is the check that would have caught it.
- **`skillOverrides`**: eleven `penpot-*` skills set to `name-only` (2026-09-30). They stay in the
  `/` menu and stay invocable; only their description leaves the always-loaded listing, which was
  ×1.9 over its budget and is now ×0.60. `penpot-router` deliberately keeps its description — the
  Penpot block in `CLAUDE.md` names it as the dispatcher. Re-check with §A.3c after a kit update.
  Three unused skills are `off` (2026-12-11): `impeccable`, `web-design-guidelines`, `find-skills`.
- **`enabledPlugins`**: `telegram` and `morning-briefing`, synced from claude.ai, are disabled.
- **Status line**: `statusline.py` with 60s refresh interval

## License

MIT
