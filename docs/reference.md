# Reference — claude-setup

What the code actually does (public surface), with **intent-vs-reality drift** flagged. Intent is
read from `.claude/context/decisions.md` + `status.md`. See [`architecture.md`](architecture.md)
for the mental model.

> Note: `.claude/` is git-ignored, so the intent record (`decisions.md`) is local scratch, not
> tracked history.
>
> **What changed since the 2026-11-28 generation.** The callm catalog became a symlink
> (2026-11-30). On 2026-12-11 a `/doctor` pass turned off three skills and two plugins and made auto
> mode the default, and accessibility moved to a path-scoped rule plus an `/audit` axis. The move to
> callm now has its decision entry, so that drift is closed. Later the same day the README and `data-engineering`
> stopped naming the retired `ml-review`, `delegate-coding` ran once on `glm-5.3`, and the permission
> rules were tightened after a test on fake files (secret rules now cover the whole disk, eight wide
> allow rules removed).

## Drift — to arbitrate

**Code diverged from a recorded decision**
- **Three decisions describe a delegation system that no longer exists**, and nothing marks them as
  superseded: *"opencode-go, not OpenRouter"* (2026-06-04, its model table), *"usage tracking parses
  native backend logs"* (2026-06-13), and the backend-table half of *"--backend flag"* / *"--task
  routing"* / *"model_flag"*. The entries of 2026-11-28 and 2026-11-30 replace them in fact.
  → *File:* `.claude/context/decisions.md`. *Question:* add a "superseded by" line to each, or
  leave them as history? [→ scripts](#claudescripts)

**Significant choices with no traced decision** (silent drift)
- **`delegate-coding` runs on `glm-5.3`, the same model as `delegate-architecture`.** The edit is
  uncommitted, replaces `kimi-k2.7-code` (unavailable upstream on 2026-11-30) and has no decision
  entry. The route works: a bounded two-file edit passed on 2026-12-11. Its description says "easy
  tier" while the same model is "complex tier" two entries below.
  → *File:* `claude/config/callm-catalog.yaml`. *Question:* temporary until kimi returns, or the
  choice? If it stays, two task names now lead to one model. [→ catalog](#claudeconfigcallm-catalogyaml)

**Known debt**
- ⚠ **debt: `settings.json` is shared by every project and this repo is public.** It is symlinked
  to `~/.claude/settings.json`, so anything written at user level lands here. On 2026-09-16 an
  `autoMode.environment` block describing another project arrived that way and was caught only by
  reading the diff before committing. §A.3 greps for foreign paths, but only when someone runs it.
  → *File:* `claude/settings.json`. *Question:* a `pre-commit` refusing this file when it names a
  path outside the repo — rung 2 of the enforcement ladder — or keep relying on diff discipline?
  **This is the oldest open decision in the list**, and the file was edited again on 2026-12-11.
- ⚠ **debt: a rule is a copy, so it can go stale.** Editing `claude/rules/*.md` changes nothing
  until `install.sh` runs again, and a rule deleted from the repo stays installed. Only §A.1
  notices. [→ install.sh](#installsh)
- ⚠ **debt: the briefing contract is unmeasured.** `orchestrator`, `builder`, `bootstrap` and
  `/delegate` require every brief to carry a check command, reference files and the non-mechanical
  rules. Whether that reduces corrections is unknown. *Measurement:* defects per delegation, via
  `extract-defects.py`. → *Files:* `claude/agents/orchestrator.md`, `claude/agents/builder.md`.
- ⚠ **debt: `extract-defects.py` is a net, not a blanket.** It sees failed spawns, respawned tasks
  and failed delegations. A wrong answer accepted on the first try is invisible to it, and a
  background subagent leaves only a launch acknowledgement in the transcript. *Re-evaluate after
  three retros:* if it surfaces nothing usable, remove it rather than widen it. The 2026-12-11 retro
  got nothing from it. → *File:* `claude/scripts/extract-defects.py`.
- ⚠ **debt: `storage` persistence across `execute_code` calls is unmeasured.**
  `verifyPersistence.js` carries its baseline between two calls through a `storage` object; nothing
  confirms that object survives. Part B returns `baselineLost: true` when it does not. Run part A
  and part B back to back meanwhile. → *File:*
  `claude/skills/safe-penpot-writes/scripts/verifyPersistence.js`.
- ⚠ **debt: failure mode #8 is reported, not measured.** `remove()` on a component descendant is
  said to hide rather than delete. It carries the label and a probe that settles it. → *File:*
  `claude/skills/safe-penpot-writes/SKILL.md` §8.
- ⚠ **debt: no automated tests.** The whole framework is verified by a person, per the v1 scope.
  The steps live in [`test-protocol.md`](test-protocol.md).

**Also worth watching (not strict drift)**
- **A declaration that looks right and never runs is the defining failure of this repo.** Four
  instances: `allowed-tools:` on three agents (six months); five commands created directly in
  `~/.claude/` and never linked; the `ruff` hook's matcher `Write(*.py)` (two months); and, caught
  before shipping on 2026-12-11, a path-scoped rule behind a symlink. The defence is executing the
  thing once and reading the result, with a control that must succeed.
- **Skills do not fire on relevance here.** Four valid runs in September, trigger words present
  verbatim, no skill loaded, and answers that were good without them; the runs are recorded in
  [`test-protocol.md`](test-protocol.md) §B.3. The listing was ×1.9 over its budget at the time,
  which may explain part of it, and the runs have not been repeated since it dropped to ×0.48.
  Two consequences hold either way: a skill earns its place when it holds knowledge the model does
  **not** already have, and guidance tied to a file type belongs in a rule.
- **Several of our own skills fail that criterion.** `data-engineering`, `infra-containers` and
  `security-review` mostly restate general practice. `data-engineering`, `agent-builder` and
  `provider-keys` were kept by the owner on 2026-12-11 after an item-by-item review.
- **`data-rag-expert` has no paired knowledge skill**, and since `ml-review` was retired neither
  does `data-ml-expert`. Only `infra-expert` ↔ `infra-containers` remains a pair.
- **Third-party skills are unversioned.** The Penpot kit, `impeccable`, `skill-factory`,
  `find-skills` and `stop-slop` are plain directories in `~/.claude/skills/`, and
  `web-design-guidelines` links to `~/.agents/`. `install.sh` does not know them, they are lost on a
  machine change, and §A.1 does not look at `skills/`. A Penpot kit update that adds or renames a
  skill takes a full description back silently: run §A.3c after each one.
- **`/doctor` now answers "what is unused".** Lifetime counters live in `~/.claude.json`
  (`skillUsage`, `pluginUsage`). They say nothing about who *refers* to an unused item: on
  2026-12-11 two skills were turned off while README still named them as a replacement.
- **`claude/CLAUDE.md` carries vendored third-party content.** The Penpot AI kit block is
  installer-generated and rewritten in place through the symlink, so `git diff` on that file can
  show changes nobody here wrote. Committed on purpose.

**Docs inventory — does each doc earn its place?**
- `learning-loop-spec.md` → **keep** (complementary). It holds the reasoning the operational
  contract does not; `retro.md` §7 is authoritative for behaviour, and the spec says so.
- `architecture.md`, `reference.md`, `test-protocol.md` → owned and regenerated by `/document`.
- No redundant or orphaned docs.

---

## Components

### install.sh
- **Invocation:** `./install.sh [-n|--dry-run] [-y|--backup-all] [-h|--help]`
- **Target:** `$CLAUDE_HOME` or `~/.claude` (`TARGET`). The callm catalog link goes to `~/.config/callm/`.
- **What it links** (`claude/` → `~/.claude/`):
  - `ROOT_FILES=(CLAUDE.md settings.json)` — symlinked.
  - `FILE_DIRS=(commands agents scripts)` — each *file* symlinked individually (so new files are
    picked up on re-run).
  - `DIR_DIRS` (skills) — each *subfolder* symlinked atomically (one link per skill).
  - `COPY_DIRS` (rules) — each file **copied**. Measured 2026-12-11 in headless sessions: a rule with
    `paths` loads from a plain file in `~/.claude/rules/`, and not when the file or the directory is
    a symlink, with no message. Re-run `install.sh` after editing a rule; `test-protocol.md` §A.1
    catches a stale copy.
  - `config/callm-catalog.yaml` — **symlinked** to `~/.config/callm/catalog.yaml`
    (`install_config_files`, through `install_link`: an existing plain file is a conflict, backed
    up). Editing either path edits the repo file; a machine-only setting goes in a project
    `callm.yaml`.
- **Manifest:** `$TARGET/.claude-setup-manifest`, TSV `dst\tsrc\ttimestamp` — every link and copy
  logged for a safe uninstall.
- **Conflict handling:** existing non-matching file → backup (interactive prompt, or `-y` for all).
  Idempotent: an existing correct symlink is a no-op, and so is an identical copy. A copy that
  differs is backed up and replaced without a prompt.
- **Gotcha (resolved):** runs under `set -euo pipefail`; past silent deaths came from `read </dev/tty`
  without a TTY and from `[ ] && cmd` as a function's last statement. Use `if/then` at function tails.
- **Side checks:** warns if the `ruff` Python-format hook in `settings.json` can't run
  (`check_ruff`), warns when `callm` is not in PATH and prints its install command (`check_callm`;
  the installer never installs it), and warns when a skill's **external dependency** is absent (`check_skill_deps`).
  The latter is table-driven — `SKILL_DEPS` holds `<skill>|<expected path>|<label>|<url>` rows and
  is skipped for any skill not present in the repo. Currently one row: `safe-penpot-writes` expects
  the Penpot AI kit at `~/.claude/skills/penpot-router`. It **warns, never fails**: without the kit
  the skill still reads as documentation, only its scripts can't run.

### uninstall.sh
- Reverses install from the manifest. Contract: **only removes what we created, only if untouched.**
  A link the user replaced/edited is left alone. A copied rule is removed only if it is still
  identical to its source. Full run verified in a throwaway `CLAUDE_HOME` on 2026-12-11.

### claude/CLAUDE.md
- The only **always-loaded** file. Sections: language rules (French conversation default, English
  code), problem-solving, code style, surgical-changes principles, communication and
  plain-writing rules,
  **Delegation** (auto-mode via `.claude/delegate-auto`; commit before delegating; skip criteria
  must be verifiable). The rule that an explicit `/delegate` overrides the gate lives in
  `delegate.md` only since 2026-12-11.
- **Two trailing sections added 2026-08:** `## Penpot — local complement` (locally authored: declares
  `safe-penpot-writes` as an addition to whatever the Penpot router picked, since the router's rule 3
  says "pick exactly ONE"), then the vendored `<!-- penpot-ai-kit:begin/end -->` block.
- ⚠ **Gotcha:** the vendored block is rewritten in place by the kit's installer, which writes to
  `~/.claude/CLAUDE.md` — a symlink to this file. Edits between the markers are destroyed on the next
  install. Local rules go in an owning section *outside* them.

### claude/commands/ (12)
Explicit, user-invoked. **Twelve**: 18 → 11 on 2026-09-18 (six deleted as natively covered,
`/git-pr` folded into `/git-commit`), then **`/audit` restored on 2026-09-30**. The load-bearing ones:
- **`scope.md`** — the entry point: what, why, and success criteria as a machine-readable checklist.
  Sizes itself (micro / small / medium / large) so a bug fix does not get a ten-page treatment.
- **`decompose.md`** — turns a scope into **vertical slices**: a thin sequential foundation first
  (only what two or more slices share), then slices that each end in something observable, sized by
  counting data movements across the task boundary. Rewritten 2026-09-17 from a layer-based
  decomposition, because a layer has no observable outcome and therefore no criterion `builder` can
  verify. §6 carries the worktree precondition.
- **`delegate.md`** + `delegate-on/off/status.md` — hand a bounded task to a cheaper model through
  callm; Claude decomposes and reviews the diff. `--task` routes to one of five `delegate-*` catalog
  entries. `delegate-status` shows the routes **and** the usage dashboard over the callm journal.
  On exit 124 the command says to review the partial diff and re-run with a longer timeout, never to
  split the task for that reason.
  The decompose step now requires the **briefing contract**: check command, reference files, and
  the rules no linter can express.
- **`audit.md`** — restored 2026-09-30. Reviews **state**
  (a file, a module, a component) on the axes native `/code-review` does not carry: security,
  homogeneity, maintainability, and accessibility when the target is an interface (2026-12-11, with a
  WCAG 2.2 AA / RGAA 4 checklist). `/code-review` reviews a **change** for correctness and cleanup, and
  this command says so and defers rather than competing. It requires every finding to name a file
  and a line and to declare whether it was **reproduced** or **inferred**, and it tells the reader
  to read `CLAUDE.md` and `.claude/context/` — half the real findings of the September routing tests
  were contradictions between code and the project's own docs. For depth on security it names
  `/security-review` and states plainly that the skill will not load itself.
- **`retro.md`** — end-of-session retrospective: rewrites `status.md`, appends `anti-patterns.md`/
  `decisions.md`, applies `CLAUDE.md`/`README.md`. §7 runs the **learning loop**, which since
  2026-09-17 starts with a *mechanical* read of session defects (`extract-defects.py`) before the
  subjective pass, and picks the **form** of a rule down a four-rung enforcement ladder before
  picking its destination. §8 flags doc staleness on **both** channels — the commit diff since the
  `generated_from_commit` stamp, and `git status --porcelain` for work never committed.
- **`document.md`** — this command: regenerates `architecture.md` + `reference.md` on demand, plus
  `test-protocol.md` **when the project has verification paths a test suite cannot cover** (this one
  does — it has no test suite at all). The first two are descriptive and terminal; the protocol is
  prescriptive and cyclical, self-contained by contract, and closes its own loop by re-reading its
  previous version and the traces its steps declare. `/retro` is not involved.
- **`git-commit.md`** — conventional commits, and since 2026-09-18 the pull request too
  (`/git-commit pr`), absorbed from the deleted `/git-pr`: refuses on `main`, warns on secrets in
  the diff, supports `draft` and an alternate base.
- **`bootstrap.md`**, **`explore.md`** — project context scaffolding, and tagged exploration. Kept
  deliberately: `bootstrap` does more than the native `/init` (it scaffolds `.claude/context/`), and
  its `## Conventions` section now produces the briefing contract's three items instead of a
  placeholder.

### claude/skills/ (8)
`agent-builder`, `creative-direction`, `data-engineering`, `infra-containers`, `provider-keys`,
`safe-penpot-writes`, `security-review`, `sparring`. All eight symlinked; listing at ×0.48 of its
budget, third-party skills included, and every frontmatter parses (2026-12-11).

**Treat a skill as a library, not as something that arrives.** The September reasoning was
"a command has to be remembered, a skill fires on the words already being typed" — **measured false
on this machine.** Four valid routing tests failed with trigger words present verbatim, and the
lifetime counters explain why in one line: across 492 startups, nearly every skill with real usage is one
typed as `/name`, while the ones only a model could reach sit at zero or one. So the skills stay, as depth
an invocable command points at — `/audit` names `security-review` explicitly and says plainly that
it will not load itself.

**Two are scoped rather than broad** (2026-09-30). `infra-containers` carries a `paths` glob
(`**/Dockerfile*`, `**/docker-compose*.y*ml`, `**/k8s/**`, `**/*.service`) so it enters the
listing only once such a file is read (verified 2026-12-11: absent at start, listed after reading a
compose file; `paths` on a *skill* works through a symlink). Being listed is not being used. `data-engineering` could **not** be scoped that way — pipeline code is ordinary
Python under any layout, and a glob would have silenced it rather than sharpened it — so its
description was narrowed instead, to the one failure it genuinely knows: a step that is not safe to
replay. Descriptions shrank 512→355 and 502→278 characters, which also buys listing budget.

**`delegate` was folded into its command** the same day. It existed only for relevance-triggering;
its 150-line body — task routing, usage tracking, the briefing contract, the scope-lock rule —
moved into `/delegate` (the 45-line command it duplicated), and the directory was archived to
`~/.claude/skills-retirees-20260930/`.

Four carry more than guidance:

- **`sparring`** — multi-model sparring, invoked as `/sparring` (variants `quick`, `deep`, `devil`,
  `security`, `review`, `steelman`, `multilens`, `lenses`). Replaced the llm-sparring MCP server on
  2026-11-27. Every call is `callm run <partner> --field caller=sparring --field session=$SESSION`;
  partners come from catalog tags: `panel` (one per model family, the default "ask all"),
  `sparring` (every API partner) and `sparring-cli` (opencode agents that can read the project).
  Ten lenses in `lenses.md`, applied at challenge time, never on the first answer.
  ⚠ **Gotcha:** a `sparring-cli` partner must be called with `--mode read_only`; the skill says so,
  and callm turns any file change during such a run into an error. The session-cost snippet
  asks `callm journal --all` for the journal paths.

- **`agent-builder`** — creates agents from two templates (`expert-template.md`,
  `creative-template.md`). **Step 5** is the load-bearing part: an agent's allowlist is `tools:`,
  never `allowed-tools:` (the field for skills and slash commands). An unrecognized key is ignored
  silently, so the agent keeps every tool while its body claims restraint. Also documents that
  `tools:` *replaces* the inherited pool (so `WebSearch`/`WebFetch`/`Skill` vanish unless listed),
  that each tool needs its own parenthesis — `Bash(docker:*), Bash(podman:*)`, not
  `Bash(docker:*, podman:*)` — and that `Agent(a, b)` only binds in the main thread.
- **`safe-penpot-writes`** — read-back discipline for the Penpot plugin API, whose write path fails
  silently. **Eight** failure modes — seven measured on a real file, #8 reported and explicitly
  labelled as unmeasured. Complements the external Penpot AI kit rather than duplicating it, and is
  deliberately **not** named `penpot-*` because the kit installer's `--prune` removes any `penpot-*`
  skill it does not ship. Five `execute_code` scripts: `inventoryConsumers.js` (baseline before),
  `verifyBindings.js` (the read-back), `rebuildCopy.js` (rebuild a component copy, replaying
  interactions), `verifyPersistence.js` (two-part pre-flight proving writes reach the *server*, not
  just the tab), `verifyRemoval.js` (proves a deletion inside a component removed rather than hid).
  ⚠ **debt:** two open items — see the drift summary.

### claude/rules/ (1)
Guidance loaded by Claude Code itself when a matching file is read or edited. No model judgement is
involved, which is the difference with a skill.
- **`accessibility.md`** — `paths`: HTML, CSS, SCSS, JSX, TSX, Vue, Svelte, Astro. WCAG 2.2 AA and
  RGAA 4 as targets, five rules while building, and what must be measured before claiming a page is
  accessible. Points to `/audit` for a full review.
- ⚠ **Gotcha:** installed as a **copy** (see `install.sh`). Re-run the installer after an edit.

### claude/agents/ (6)
Three families. All six declare `tools:` — the field a subagent definition actually reads.

| Agent | Family | `tools:` | Notes |
|---|---|---|---|
| `data-ml-expert` | domain review | `Read, Grep, Glob, Bash(python:*), Bash(pytest:*), Bash(duckdb:*)` | ETL, feature engineering, leakage, model validation, serving. |
| `data-rag-expert` | domain review | `Read, Grep, Glob, WebSearch, WebFetch` | Hybrid retrieval + RAG evaluation. **No Bash** — it cannot run an eval, only read one. |
| `infra-expert` | domain review | `Read, Grep, Glob, Bash(docker:*), Bash(podman:*), Bash(kubectl:*), Bash(systemctl status:*)` | Read-only by allowlist, not just by prompt. |
| `creative-director` | role | `Read, Write, Edit, Grep, Glob, WebSearch, WebFetch` | Produces artifacts; the web tools are needed to check a name is free. |
| `orchestrator` | workflow | `Agent(builder, data-ml-expert, data-rag-expert, infra-expert, creative-director, general-purpose, Explore, Plan), Read, Grep, Glob, Bash, Skill, TodoWrite` | Main-thread pilot. |
| `builder` | workflow | `Read, Grep, Glob, Edit, Write, Bash, TodoWrite, Skill` | Worker. |

**`orchestrator`** — start a session with `claude --agent orchestrator`. Has **no `Write`/`Edit`**,
which turns the delegation rule in `CLAUDE.md` from a paragraph into the shape of the agent.
- ⚠ **Gotcha:** the `Agent(a, b)` allowlist binds **only** when the agent runs as the main thread.
  Spawned as an ordinary subagent, the parenthesised list is ignored.
- ⚠ **Honest limit, stated in its own body:** `Bash` can still write (`sed -i`, a heredoc, a
  redirection). A redirection is a single command whose prefix is the reading command, so no
  `permissions.deny` prefix rule catches it, and the set of file writers is not enumerable —
  sandboxing, not deny rules, is the mechanism for that. The constraint is that writing is no longer
  the shortest path, not that it is impossible.

**`builder`** — the worker `orchestrator` cannot be. Containment is mechanical:
- `isolation: worktree` — changes land in a temporary git worktree branched from the **default
  branch** (not the parent's `HEAD`), auto-cleaned if nothing changed. Bash is confined to it, and a
  command redirecting git into the main checkout is refused.
- `permissionMode: acceptEdits`, `maxTurns: 40`, `model: sonnet`. At the turn limit the output is
  marked **partial** and the agent can be messaged to resume — a budget, not a wall.
- No `Agent` (the delegation tree stays flat), no web tools (it implements against a spec).
- `background` is deliberately **unset** so the caller chooses: background to walk away, foreground
  to watch. Its result then arrives as a completion notification in a later turn.
- **Report contract:** five headings — `Done`, `Verified`, `Not done`, `Assumptions`,
  `Noticed, not touched`. The last four are mandatory; an empty one is information, a missing one
  reads as a claim.
- ⚠ **debt:** exercised 2026-09-18 (ten spawns, worktrees created/merged/cleaned), but the
  `maxTurns: 40` resumption claim is still unobserved, and the report contract was not checked
  heading by heading. See the drift summary.

### claude/scripts/
- **`delegate.sh`** — `delegate.sh [--backend <name>] [--task <type>] <workdir> <prompt> [timeout]`.
  The task → model choice lives only in the catalog; the routing tables in `/delegate` and the README
  name tasks, never models (since 2026-11-28).
  Flags are position-independent. The callm name is `--backend` as given, else `delegate-<task>`,
  else `delegate-default`. Writes the prompt to a temp file (no shell injection), runs
  `callm run NAME --workdir … --prompt-file … --json --field caller=delegate --field task=…`
  (plus `--timeout` when given), then prints the agent's report and the `Status`, `Error`, `Usage`,
  `Model`/`Session` lines, and `git status --short` in the workdir.
  - **Exit code:** callm's, passed through: 0 ok, 124 timeout (with a "the diff above is partial"
    message), 1 other failure, 2 callm refused the call (unknown name, bad catalog).
  - **Injection safety:** callm's JSON reaches the formatting Python through an **environment
    variable**, never interpolated into the source string.
  - ⚠ **Gotcha:** callm runs opencode with `PWD` set to the workdir. Before that fix (callm
    `c9a0bbb`) opencode worked in the caller's directory whatever `--workdir` said, and four test
    files landed in this repo.
- **`delegate-status.py`** — `delegate-status.py [--log <path>] [--days N]`. Read-only aggregator of
  the callm journal's `caller=delegate` lines: run and error counts, cost (always $0 on the
  subscription, shown as a "Subscription" line), tokens, and a per-`name · model` breakdown.
  Without `--log`, it reads every path `callm journal --all` prints for the current directory (the
  project's journal, then the global one) and exits 1 if callm cannot answer.
- **`extract-defects.py`** — `extract-defects.py [PATH ...] [--project PATH] [--days N]`.
  Read-only; it never writes. Reads Claude Code session transcripts (`~/.claude/projects/<slug>/
  *.jsonl`, the slug being the project's absolute path with `/` → `-`) plus the callm journal, and
  reports three defect signals: **failed subagent spawns**, **tasks respawned more than once**
  (grouped by a task id such as `T0.2a` when present, else the first three words), and
  **delegations whose callm status is not `ok` or `tool_use`**. Positional paths bypass `--project`/`--days`. Exit 1 only on
  a missing positional path; otherwise always 0, so it is safe as a `/retro` step. Feeds `/retro`
  §7 step 1. ⚠ **debt:** it is a net, not a blanket — see the summary.
- **`statusline.py`** — default status line: context usage, 5h/7d rate-limit quotas, minimal git.
- **`context-bar.sh`** — legacy bash status line (theme color configurable).

**Journal line** (written by callm, one per call): `ts, name, transport, model, status, error,
duration_s, usage, cost, billing, session_id, files_changed, project_dir, workdir, mode`, plus the
caller's `--field` values (`caller`, `task`, `session`). Answer text, messages and tool calls are not
logged.

### claude/config/callm-catalog.yaml
- Target of the `~/.config/callm/catalog.yaml` symlink (a copy until 2026-11-30). The
  schema (strict: unknown and duplicate keys are rejected) is documented in callm's README.
- **Task routing is by name:** `/delegate --task T` calls `delegate-T`, no `--task` calls
  `delegate-default`. The header of the catalog states this convention and the meaning of each tag.
- **`delegate-*`** (tag `delegate`, opencode, timeout 900 s): `default` qwen3.8-max (medium),
  `coding` glm-5.3 (easy; kimi-k2.7-code until
  2026-11-30), `python` minimax-m3 (complex), `architecture` glm-5.3 (complex),
  `marketing` deepseek-v4.1-flash (medium).
  ⚠ **drift:** `coding` and `architecture` share one model — see the summary.
- **Sparring partners:** API models tagged `sparring` (and `panel` for one per family: gpt-5.4-mini,
  gemini-3-flash, mistral-medium, deepseek-v4-pro, grok, kimi-k2.6); opencode agents tagged
  `sparring-cli` (`oc-glm`, `oc-kimi`, `oc-deepseek`, `oc-gpt`, `oc-qwen`, timeout 600 s).
- **Check:** `callm models --check` verifies that each API key is set and each opencode model is
  still listed. Model ids on opencode-go change often (`qwen3.7-max` disappeared in November).
  ⚠ **Gotcha:** if it flags **every** opencode model at once, run it again: `opencode models`
  sometimes returns an empty list on the first call (seen 2026-11-30 and 2026-12-11).
- ⚠ **Gotcha:** DeepSeek models need the "Global" region on the opencode-go account (enabled
  2026-11-28). Without it they fail with "hosted outside Europe and the United States".

### claude/settings.json
- Symlinked to `~/.claude/settings.json`: global to every project.
- **`permissions`** — `defaultMode: auto` (2026-12-11; a project can override it with another mode),
  8 allow rules, 11 deny rules (secrets, `rm -rf`, `sudo`, `chmod 777`). Since 2026-12-11 the
  secret rules are written `Read(//**/…)`: the relative form only covered the working directory, and
  the allow rules for `git`, `gh`, `docker`, `make`, `npm`, `uv` and `pip` are gone because auto mode
  kept them and they skipped its check ([test](test-protocol.md#b3c-permission-rules)).
- **`skillOverrides`** — eleven `penpot-*` at `name-only` (invocable, description not loaded); three
  at `off`: `impeccable`, `web-design-guidelines`, `find-skills`.
- **`enabledPlugins`** — `frontend-design` on; `telegram@synced` and `morning-briefing@synced` off.
- **`hooks`** — `ruff check --fix` then `ruff format` after `Write|Edit` on a `.py` file.

### docs / specs
- `docs/learning-loop-spec.md` — full spec of the `/retro` capitalization loop (3 axes, candidate
  ledger, conservative cursor). `.claude/context/*` is the project-level source of truth.
