---
generated_from_commit: be0d3d7
generated_on: 2026-12-11
---

# Architecture — claude-setup

> Orientation doc, not a README. For the maintainer who steers this framework and needs to see
> how it fits together. Usage/install lives in [`README.md`](../README.md).
>
> Generated at `be0d3d7` **plus uncommitted work** that these docs describe: the catalog symlink, the
> `/doctor` clean-up and `claude/rules/`. Expect `/retro` to report drift until it is committed.

## What & why

`claude-setup` is a **personal Claude Code framework**, packaged as a dotfiles-style repo. It
holds a curated set of slash commands, skills, agents, scripts and config, and an **installer
that links them into `~/.claude/`** so the working copy *is* the repo — edit here, it's live
everywhere. The guiding tension throughout is **leverage vs. namespace cost**: every command/skill
added is paid for in a flat menu the maintainer has to scan, so the bar to add is deliberately high.

## Reading order

To understand the system, read in this order:

1. **`install.sh`** — the heart. It decides *what* gets linked where and *how* (symlink vs copy).
   Understand `FILE_DIRS`, `DIR_DIRS`, `COPY_DIRS`, `ROOT_FILES`, and the manifest, and you understand the whole
   distribution model.
2. **`claude/CLAUDE.md`** — the always-loaded behavioral contract (preferences, writing rules,
   delegation rules). This is the only file of ours loaded in full into *every* session.
3. **`claude/agents/`** — six personas in three families. Read `orchestrator.md` and `builder.md`
   together: they are the one place where a rule in `CLAUDE.md` is turned into a *mechanism*.
4. **`claude/commands/`** — the slash commands (explicit, user-invoked workflows). Start with
   `retro.md`, `document.md`, `delegate.md` — they carry most of the design. Twelve, deliberately:
   anything the harness does natively was deleted rather than wrapped.
5. **`claude/skills/`** and **`claude/rules/`** — two ways to carry expertise. A skill is loaded if
   the model chooses it, and measurement says it rarely does here. A rule is loaded by Claude Code
   itself when a matching file is touched. Read `rules/accessibility.md` next to
   `skills/infra-containers/` to see the difference.
6. **`claude/scripts/delegate.sh`** + **`claude/skills/sparring/`** + the catalog template
   **`claude/config/callm-catalog.yaml`** — the two layers that call other models. Since
   2026-11-27 neither holds runtime logic of its own: both call **callm**, a separate package
   (`~/Wip/coding/callm`, public at github.com/jbo-tech/callm) that owns routing, transports, cost
   and the journal. Read callm's README first; what stays here is *which* model, *how* to brief it
   and *how* to review what comes back.
7. **`claude/commands/retro.md` §7** + **`claude/scripts/extract-defects.py`** +
   [`learning-loop-spec.md`](learning-loop-spec.md) — the other one: how the framework is supposed
   to improve itself. The command is the contract, the script is its mechanical input, the spec
   holds the reasoning. Read last, because it only makes sense once the rest is familiar.

## What costs context, and when (a key mental model)

Not everything costs the same in context. This distinction governs most design decisions here:

- **Always-loaded surface** — `CLAUDE.md` + the `description:` front-matter of every skill/agent.
  Cheap per item but paid *every session*. **It has a hard cap, and overflow is silent** — the skill
  listing is budgeted at ~1% of the context window, and past it Claude Code drops descriptions,
  starting with the skills invoked least. A dropped description is a skill that can no longer be
  matched, with nothing said. Measured 2026-09-30 at **×1.9 over**, brought to ×0.60 by setting the
  third-party skills nobody invokes to `name-only`, then to ×0.48 on 2026-12-11 by turning three off. The lesson generalises: on this surface, adding
  something does not just cost tokens — past the cap it *evicts* something else, and you do not
  choose which.
- **On-demand surface** — command bodies, skill bodies, agent bodies, scripts. Loaded only when
  invoked/routed. Can be richer.
- **File-triggered surface** — `claude/rules/*.md` with `paths`. Free until a matching file is read or
  edited, then loaded without anyone choosing it.
- **UX surface** — the flat slash-command namespace. A cost even when tokens are free: too many
  commands and the useful ones become invisible.

One fact cuts across all of them: **automatic skill routing does not happen here.** Over 492
startups, nearly every skill with real usage is one typed as `/name`; the ones only a model could
reach are at zero or one. Design accordingly: a skill is a library an invocable command points at,
and guidance that must arrive by itself goes in a rule.

## Advisory vs. mechanical (the second mental model)

Most of this framework is **advisory**: `CLAUDE.md` states rules, and a session follows them
because it is a well-behaved reader. That is enough for preferences and style. It is not enough
where the cost of a slip is real.

Some places make a rule **mechanical** — enforced by the harness, not by good faith:

| Rule | Advisory form | Mechanical form |
|---|---|---|
| "Delegate implementation" | a paragraph in `CLAUDE.md` | `orchestrator` has no `Write`/`Edit` |
| "Don't damage the working tree" | a careful prompt | `builder` runs under `isolation: worktree` |
| "This agent is read-only" | a sentence in its body | its `tools:` allowlist |
| "Python is formatted" | a convention in `CLAUDE.md` | the `ruff` hook on `Write\|Edit` |
| "Interfaces are accessible" | a skill nobody loads | `rules/accessibility.md`, loaded on interface files (the loading is mechanical, following it is not) |
| "Standards are followed" | "match the surrounding style" | the brief carries the check command and reference files |

Two of these rows are repaired defects, and they share one shape. Three agents declared
`allowed-tools:` — the field for *skills and slash commands*; a subagent definition reads `tools:`,
and an unrecognized key is ignored silently, so the agents kept every tool while their bodies
announced restraint. The `ruff` hook declared `"matcher": "Write(*.py)"` — a path pattern in a field
that matches **tool names** — so it matched nothing and had never run once in two months, while the
README advertised it. **A capability stated only in a declaration is a wish.** The defence is not
more care at writing time; it is executing the thing once and reading the result — which is what
[`test-protocol.md`](test-protocol.md) §A exists for, and why it now covers hooks (§A.3b).

There is also a **fourth rung, newer than this table**: the enforcement *ladder* in `/retro` §7,
which says to pick the form of a rule — tool constraint, hook/linter, scripted check, prose — before
picking where it lives. This table is that ladder applied backwards, to rules that already exist.

## Components

| Component | Responsibility |
|---|---|
| `install.sh` | Symlink commands/agents/scripts/skills + `CLAUDE.md`/`settings.json` into `~/.claude`; **copy** `rules/`; symlink the callm catalog to `~/.config/callm/catalog.yaml`; warn when `ruff`, `callm` or an external skill dependency is missing; record every link and copy in a TSV manifest; back up conflicts. |
| `uninstall.sh` | Reverse the install using the manifest — remove only what we created, only if untouched. |
| `claude/CLAUDE.md` | Always-loaded global preferences: language, problem-solving, code style, communication and writing rules, **delegation rules**, plus the vendored Penpot AI kit block (installer-generated — never edit between its markers). |
| `claude/commands/*.md` (12) | Slash commands — explicit, user-invoked workflows (scope, explore, decompose, audit, bootstrap, document, the delegate quartet, git-commit, retro). Six were deleted 2026-09-18 as natively covered; **`/audit` was restored 2026-09-30** once usage counters showed 28 lifetime invocations, narrowed to the axes `/code-review` does not carry: security, homogeneity, maintainability, and accessibility for interfaces. |
| `claude/skills/*/` (8) | Domain expertise, loaded on relevance **in theory** — measured 2026-09-30, automatic routing effectively never fires here, so treat a skill as a library an invocable command points at, not as something that arrives on its own (agent-builder, creative-direction, data-engineering, infra-containers, provider-keys, safe-penpot-writes, security-review, **sparring**). `sparring` is the exception in practice: it is typed as `/sparring`, and it replaced the llm-sparring MCP server on 2026-11-27. |
| `claude/rules/*.md` (1) | Guidance Claude Code loads **by itself** when a matching file is read or edited (`paths` frontmatter) — no routing judgement, unlike a skill. `accessibility.md` covers interface files. |
| `claude/agents/*.md` (6) | Personas in three families — see below. |
| `claude/scripts/` | Runtime helpers: `delegate.sh` (resolves a `delegate-*` name, calls `callm run`, prints the report and `git status`), `delegate-status.py` (usage dashboard over the callm journal), `statusline.py` (default status line), `context-bar.sh` (legacy status line), `extract-defects.py` (read-only defect report feeding `/retro` §7). |
| `claude/config/callm-catalog.yaml` | The callm catalog: the `delegate-*` routes and the sparring partners. `~/.config/callm/catalog.yaml` is a symlink to it, so model choice is versioned here. |
| callm (external) | Not in this repo. Resolves a logical name to a model, calls it through an OpenAI-compatible API or the opencode CLI, returns one result envelope and writes one journal line per call. |
| `.claude/context/*` | **This repo's own** session memory (status, decisions, anti-patterns). Git-ignored — local scratch, project source of truth for retros. |
| `docs/` | Maintainer-facing docs: specs, these orientation docs, and the manual test protocol. Tracked, unlike `.claude/`. |

### The three agent families

| Family | Agents | Shape |
|---|---|---|
| Domain review | `data-ml-expert`, `data-rag-expert`, `infra-expert` | Read-only reviewers. Named `<domain>-<specialty>-expert`, so the `data-*` family is visible at a glance. |
| Role | `creative-director` | A stance, not a reviewer — it produces artifacts and argues back. |
| Workflow | `orchestrator`, `builder` | The pair that runs the work: one decides and never writes, the other writes and never decides. |

One reviewer still pairs with a knowledge skill (`infra-expert` ↔ `infra-containers`). The two
`data-*` agents carry their knowledge themselves: `ml-review` was retired on 2026-09-30, and
`data-rag-expert` never had a pair. See the drift summary in [`reference.md`](reference.md).

## How it fits

```
        repo (source of truth)                    ~/.claude (live)
   ┌──────────────────────────┐   install.sh   ┌─────────────────────┐
   │ claude/CLAUDE.md          │ ─ symlink ───▶ │ CLAUDE.md           │
   │ claude/commands/*.md      │ ─ symlink ───▶ │ commands/*.md        │
   │ claude/skills/*/          │ ─ symlink ───▶ │ skills/*/            │
   │ claude/agents/*.md        │ ─ symlink ───▶ │ agents/*.md          │
   │ claude/scripts/*          │ ─ symlink ───▶ │ scripts/*            │
   │ claude/rules/*.md         │ ─ COPY ──────▶ │ rules/*.md           │
   │ claude/config/            │                │ .claude-setup-manifest (TSV)
   │   callm-catalog.yaml      │ ─ symlink┐     └─────────────────────┘
   └──────────────────────────┘           │
                                           └──▶ ~/.config/callm/catalog.yaml

   Runtime (a session):  CLAUDE.md (always) ──┐
                         skills/agents desc ──┼─▶ Claude Code context
                         rules with paths ────┤   (when a matching file is read or edited)
                         /command invoked ────┘
                              │
              /delegate ──▶ delegate.sh ──▶ callm run delegate-<task> --field caller=delegate
              /sparring ──▶ callm run <partner> --field caller=sparring --field session=…
                                        │
                                        ▼  callm (external package)
                              catalog.yaml ──▶ openai_compat (API)  |  opencode (agent, write or read_only)
                                        │ one result envelope: status, text, files_changed, usage, cost
                                        ▼
                              ~/.local/state/callm/runs.jsonl   (or the project's journal: in callm.yaml)
                                        │                  │
          (paths given by `callm journal --all`, never guessed by the readers)
                     delegate-status.py ┘                  └─ status not ok/tool_use
                     ──▶ /delegate-status                          ▼
   ~/.claude/projects/<slug>/*.jsonl ──▶ extract-defects.py ──▶ /retro §7 ──▶ _candidates.jsonl
        (session transcripts)            failed spawns,          promote by     (ledger, out of
                                         respawned tasks         form then      MEMORY.md, so it
                                                                 destination    costs no context)
```

Two delegation chains coexist, and they are not interchangeable:

```
   claude --agent orchestrator
            │  no Write/Edit — cannot implement, by construction
            │
            ├──▶ builder (subagent)          in-process, Claude-native
            │      isolation: worktree ──▶ throwaway copy of the repo
            │      returns Done / Verified / Not done / Assumptions / Noticed
            │
            ├──▶ data-* | infra-expert       read-only review, results return
            │
            └──▶ /delegate ──▶ callm ──▶ opencode   cheaper, out-of-process, no worktree
                                                    review the diff yourself
```

`builder` is chosen when the task is Claude-native and must be contained; `/delegate` when the task
is cheap enough that an external model earns the round trip. Both end at the same place: the
orchestrator reads the diff.

## Boundaries & extension points

- **Add a command** → drop a `.md` in `claude/commands/`; `install.sh` globs `FILE_DIRS`, so a
  re-run (or a manual symlink) picks it up. Bar is high — see namespace cost above.
- **Add a skill** → a folder under `claude/skills/` with a `SKILL.md`. Do not count on it triggering
  by relevance: give it a name worth typing, or a command that points at it.
- **Add guidance tied to a file type** → a `.md` in `claude/rules/` with `paths` in its front-matter,
  then **re-run `install.sh`**, and again after each edit: it is copied.
- **Remove or disable anything** → first search the repo for its name (README included) and say what
  stops being covered. `ml-review` and the accessibility skills were both dropped without that.
- **Add an agent** → a `.md` in `claude/agents/`, then **re-run `install.sh`** — an agent created
  directly in `~/.claude/agents/` is unversioned and lost on a machine change (this happened to
  `data-ml-expert` for six months). Use `tools:`, never `allowed-tools:`, and check the result
  against the session's agent listing. `/agent-builder` step 5 covers the traps.
- **Add an external-dependency skill** → register it in `install.sh`'s `SKILL_DEPS` table so the
  installer warns when the dependency is absent, instead of the skill failing at use time.
- **Change a delegation route or a sparring partner** → edit `claude/config/callm-catalog.yaml`
  (the installed catalog is a symlink to it), check it with `callm models --check`, and commit.
- **Add a delegation route** → a `delegate-<task>` entry in the catalog plus a row in
  `/delegate`'s routing table. Nothing in `delegate.sh` changes.
- **Change how models are called** (a transport, the envelope, the journal, pricing) → that is
  callm's code, in its own repo, with its own tests. Do not re-implement it in a script here.
- **Don't** put durable artifacts in `.claude/` — it's git-ignored scratch. Tracked docs go in `docs/`.
- **Don't** edit between an external installer's markers (the `<!-- penpot-ai-kit:begin/end -->`
  block in `CLAUDE.md`). It is rewritten in place on every install, through the symlink, so edits
  there are destroyed and reappear as diffs nobody authored. Put local rules in an owning section
  outside the markers.
- **Symlink rule**: everything the repo owns is symlinked, the callm catalog included. `claude/rules/`
  is the only exception: copied, because a path-scoped rule behind a symlink is silently ignored.
  (`paths` on a *skill* does work through a symlink.)
- **Usage tracking lives in callm**: one journal line per call, with tokens from the backend and
  a cost from LiteLLM's price table (API) or `null` on the opencode-go subscription. This repo only
  reads the journal, at the paths `callm journal --all` prints; it never computes a price or
  resolves a journal path itself.
- **The installed tree is not a mirror — check it, both directions.** The symlink model makes the
  repo authoritative *for what it contains*, and says nothing about what else lives in `~/.claude/`.
  Three ways they diverge: a rule edited in the repo but not re-installed; an artifact created directly in `~/.claude/` is a plain
  file the installer never links and git never sees (none today — the last four were repatriated
  2026-09-17); and a callm catalog left as a plain file by an older install (a symlink since
  2026-11-30). They were all found by hand and will recur. The check is mechanical and belongs to
  [`test-protocol.md`](test-protocol.md) §A.
- **Docs freshness is checked on two channels, and flags rather than fixes**: `/retro` §8 compares
  this file's `generated_from_commit` stamp to `HEAD` **and** runs `git status --porcelain`, naming
  which fired. The second channel was added 2026-09-18 to close a real blind spot — the commit diff
  alone stays silent exactly when a long uncommitted session makes the docs stale. Regeneration is
  still `/document`'s job and an explicit choice: the flag is a reminder, not a guarantee.

## Related docs

- [`learning-loop-spec.md`](learning-loop-spec.md) — the specification behind `/retro`'s
  capitalization step. Complementary, not superseded by these two files.
- [`reference.md`](reference.md) — the public surface of each component, plus the drift and debt
  the owner has to arbitrate.
- [`test-protocol.md`](test-protocol.md) — what only a person can verify in this framework, and how.
  This repo has no test suite, so that document is the whole verification layer.
