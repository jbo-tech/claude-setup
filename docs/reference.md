# Reference — claude-setup

What the code actually does (public surface), with **intent-vs-reality drift** flagged. Intent is
read from `.claude/context/decisions.md` + `status.md`. See [`architecture.md`](architecture.md)
for the mental model.

> Note: `.claude/` is git-ignored, so the intent record (`decisions.md`) is local scratch, not
> tracked history.
>
> **What changed since the 2026-09-30 generation.** On 2026-11-27 `/delegate` and sparring moved
> onto **callm**, a separate package (github.com/jbo-tech/callm). The llm-sparring MCP server was
> uninstalled, `delegate.yaml` and `delegate-parse-session.py` were deleted, and Vibe was dropped as
> a backend. The code is consistent with that move. The intent record is not: `decisions.md` still
> describes the old system, and the move itself has no entry. That is the whole drift list.

## Drift — to arbitrate

**Recorded but not applied**
- None open.

**Code diverged from a recorded decision**
- **Four decisions in `decisions.md` describe a system that no longer exists.**
  [→ scripts](#claudescripts)
  - *2026-06-04 "opencode-go, not OpenRouter"* maps tasks to DeepSeek models. The provider choice
    still holds, but the models do not: the user's opencode-go account only accepts models hosted
    in the EU or the US unless the "Global" region is enabled (it is since 2026-11-28). The routes
    now use qwen3.8-max (default), kimi-k2.7-code, minimax-m3, glm-5.3 and deepseek-v4.1-flash.
    Only the marketing route kept a DeepSeek model.
  - *2026-06-13 "usage tracking parses native backend logs"* named Vibe's `meta.json` and
    `delegate-parse-session.py`. callm now reads `opencode session export` itself, by session id,
    and prices API calls from a vendored LiteLLM table. The spirit holds for delegation (opencode
    cost comes from opencode); the mechanism is gone.
  - *2026-10-08 "the installed `delegate.yaml` owns model choice"* and vibe's fixed `--max-turns`.
    The file is gone; the same rule now applies to `~/.config/callm/catalog.yaml`, which the
    installer copies only when absent.
  - *"Delegate backend override", "--task routing", "model_flag defaulted in script"* describe
    `delegate.sh`'s old parser. The flags survive; the backend table they selected from does not.

  → *File:* `.claude/context/decisions.md`. *Question:* record one superseding decision (see
  below) and mark these four as superseded, or leave them as history?

**Significant choices with no traced decision** (silent drift)
- **The move to callm has no entry in `decisions.md`.** The reasoning exists, in the callm README's
  *Design choices* table: a library plus a command rather than an MCP server, transports as extras,
  the caller runs the tool loop, LiteLLM's price table as data but not its code, one global catalog
  overridden per project, a journal declared by the project with a global fallback. What is
  specific to this repo is not recorded anywhere: sparring became a skill rather than an MCP
  server, Vibe was dropped because Mistral restricts external harness use from 2026-12-01, and
  sparring's opencode partners always run with `--mode read_only`. → *File:*
  `.claude/context/decisions.md`. *Question:* write it at the next `/retro`.
- **The task → model mapping is recorded twice.** The catalog owns it (`delegate-<task>` entries,
  with the tier in `description`), and `claude/commands/delegate.md` repeats the model in its routing
  table so Claude can choose a task. The command now says the catalog wins when they disagree.
  *Question:* drop the model column from the table and keep only context → task, so a model change
  touches one file? → *Files:* `claude/commands/delegate.md`, `claude/config/callm-catalog.yaml`.

**Known debt**
- ⚠ **debt: the journal readers only read the global journal.** `delegate-status.py`,
  `extract-defects.py` and the sparring skill's cost snippet all read
  `~/.local/state/callm/runs.jsonl`. callm writes to a **project's** journal instead when that
  project's `callm.yaml` declares `journal:`. In such a project, its delegations and sparring calls
  vanish from `/delegate-status`, from `/retro` §7 and from the session cost, with nothing said.
  No project declares a journal today, so the cost is latent. [→ scripts](#claudescripts)
  → *Files:* the three readers. *Question:* teach them to also read the current project's journal
  (`callm.yaml` → `journal:`), or document that a project journal is invisible to them?
- ⚠ **debt: `settings.json` is shared by every project and this repo is public.** It is symlinked
  to `~/.claude/settings.json`, so anything written at user level lands here. On 2026-09-16 an
  `autoMode.environment` block describing another project arrived that way and was caught only by
  reading the diff before committing. §A.3 greps for foreign paths, but only when someone runs it.
  *Cost:* the next one is caught the same way, by a person who happens to look. → *File:*
  `claude/settings.json`. *Question:* a `pre-commit` refusing this file when it names a path
  outside the repo — rung 2 of the enforcement ladder — or keep relying on diff discipline? **This
  is the oldest open decision in the list.**
- ⚠ **debt: the briefing contract is unmeasured.** `orchestrator`/`builder`/`bootstrap`/the
  delegate skill now require every brief to carry a check command, reference files and the
  non-mechanical rules. Whether that actually reduces correction rates is unknown — the claim comes
  from a workshop REX, not from this repo. *Measurement:* defects per delegation, via
  `extract-defects.py`, over the next few sessions. → *Files:* `claude/agents/orchestrator.md`,
  `claude/agents/builder.md`.
- ⚠ **debt: `extract-defects.py` is a net, not a blanket.** It sees failed spawns, respawned tasks
  and non-zero delegations. A wrong answer accepted on the first try is invisible to it, and a
  background subagent leaves only a launch acknowledgement in the transcript. Documented in its own
  docstring. *Re-evaluate after three retros:* if it surfaces nothing usable, remove it rather than
  widen it. → *File:* `claude/scripts/extract-defects.py`.
- ⚠ **debt: `storage` persistence across `execute_code` calls is unmeasured.**
  `verifyPersistence.js` carries its baseline between two calls through a `storage` object; nothing
  confirms that object survives. *Partly mitigated 2026-08-29:* part B now returns
  `baselineLost: true` with a stray count instead of a naive `revn > undefined` comparison.
  *Remaining cost:* unusable across two separated calls until confirmed with `penpot_api_info`;
  run part A and part B back to back meanwhile. → *File:*
  `claude/skills/safe-penpot-writes/scripts/verifyPersistence.js`.
- ⚠ **debt: failure mode #8 is reported, not measured.** `remove()` on a component descendant is
  said to hide rather than delete. The skill's contract is *"each measured on a real file"* and this
  one is not — it carries the label and a probe that settles it. → *File:*
  `claude/skills/safe-penpot-writes/SKILL.md` §8.
- ⚠ **debt: no automated tests.** The whole framework is verified by a person, per the v1 scope.
  *Cost:* a silently-ignored frontmatter field is exactly the class of bug that went unnoticed for
  six months — three times now. The steps live in [`test-protocol.md`](test-protocol.md).

**Also worth watching (not strict drift)**
- **A declaration that looks right and never runs — three instances, and the defining failure of
  this repo.** `allowed-tools:` on three agents (six months); five commands created directly in
  `~/.claude/` and never linked; and the `ruff` hook's matcher `Write(*.py)` — a path pattern in a
  field that matches **tool names** — which meant the hook had never fired once in two months,
  while `README.md` advertised automatic Python formatting and `install.sh` warned when `ruff` was
  absent. All three are fixed. The pattern is what matters: **this framework is prose describing
  behaviour, and prose cannot fail loudly.** The defence is not more care at writing time, it is
  executing the thing once and reading the result. `test-protocol.md` §A now covers hooks (§A.3b);
  anything else declarative should get its own step there.
- **`data-rag-expert` has no paired knowledge skill.** Every other reviewer pairs with one
  (`infra-expert` ↔ `infra-containers`, `data-ml-expert` ↔ `ml-review`), and this is described as
  the most-solicited profile. An agent must be invoked; a skill loads on the words of the subject.
  The trigger recorded 2026-08-29 still stands: if you want the knowledge inline rather than as a
  review pass, add the skill. The 2026-09-18 pruning strengthens the case — it deleted three
  commands *in favour of* skills, for exactly this reason.
- ⚠ **Acted on 2026-09-30, and still not under budget.** The listing went from **36 skills /
  15 067 characters (×1.9 over)** to **24 / 11 171 (×1.40)** — 974 est. tokens freed per session.
  Removed: the `delegate` skill (folded into its command), the four `~/.agents` symlinks (vercel ×3,
  tailwind — 1 lifetime use between them), and seven third-party directories moved to
  `~/.claude/skills-retirees-20260930/` (`ml-review`, `karpathy-guidelines`, and the Stitch/design
  cluster). **The remaining overflow is one decision away:** the 12 Penpot skills carry 6 932
  characters for zero uses in 431 startups. **Applied 2026-09-30, router excluded:** eleven of the
  twelve are `name-only` in `skillOverrides`; `penpot-router` keeps its full description because the
  always-loaded Penpot block in `CLAUDE.md` names it as the dispatcher, and `safe-penpot-writes`
  keeps its own because that block says it adds to whatever the router picked. Final state: **24
  skills, 4 792 effective characters — ×0.60, under budget with margin**, and 6 379 characters still
  invocable by name. Path: 15 067 (×1.9) → 11 171 (×1.40) → 4 792 (×0.60).
  *Maintenance, and it is the real risk:* a kit update that **adds or renames** a `penpot-*` skill
  escapes the map and takes a full description back, silently. → *Check:*
  [`test-protocol.md`](test-protocol.md) §A.3c, to be run after every kit update.
  **§B.3 can now finally be re-run meaningfully** — for the first time the skills under test have
  their descriptions inside the budget.
- ⚠ **Two skill descriptions did not parse as YAML, and `claude plugin validate` passed anyway.**
  Found 2026-09-30 while specialising: a `: ` inside a description value (`…deployment: healthchecks…`,
  `…agent: use it…`) makes the YAML a mapping and the block invalid. Per the documentation a skill
  whose frontmatter fails to parse **still loads, with every field dropped** — name falls back to the
  directory, description to the first line of the body, and `allowed-tools`/`model`/`paths` silently
  stop applying. Both were self-inflicted, both fixed the same minute, and all 24 loaded skills now
  parse under a strict YAML reader. *The finding that matters is the tool's:* `claude plugin validate`
  reported **✔ passed** on the broken file. It is not a sufficient check — the repo's characteristic
  failure has a new instance, in the very command meant to catch it. → *Check:*
  [`test-protocol.md`](test-protocol.md) §A should gain a strict YAML parse of every loaded SKILL.md.
- ⚠ ~~**Only 8 of the 36 skills in `~/.claude/skills/` are ours.**~~ Measured 2026-09-29: the 8 symlinked from this repo carry 3 299 characters of
  description — **22 %** of the listing; the remaining 78 % belongs to third parties. Of those, 5 are
  symlinks to `~/.agents/skills/` (a separate source) and **23 are plain directories dropped straight
  into `~/.claude/skills/`** — 12 from the Penpot kit, plus `impeccable`, `ml-review`,
  `karpathy-guidelines`, the `stitch-*` and design cluster, `skill-factory`, `find-skills`,
  `stop-slop`, and the `synced` folder from claude.ai. Those 23 are unversioned, invisible to
  `install.sh`, and lost on a machine change — **the stray-command failure repeating on the skills
  axis**, one layer over. They also set the priority of the listing by accident rather than by
  decision. *Two questions, and they are different:* which of the 28 are still wanted (a namespace and
  budget call, answerable with `/skill-doctor`), and which deserve versioning somewhere rather than
  living as loose directories. → *Check:* [`test-protocol.md`](test-protocol.md) §A.1 covers commands
  and agents only; it does not look at `skills/`, and it should.
- ⚠ **2026-09-29: skills do not fire — but the diagnosis was wrong, and the remedy is the opposite
  of deletion.** The documentation names a mechanism that explains every failed run: Claude Code
  loads a listing of skill names and descriptions capped at **1% of the context window**, and when it
  overflows it **drops descriptions — starting with the skills you invoke least**, which "removes the
  keywords Claude needs to match your request". Measured here: **36 personal skills, 15 067
  characters** of `description` + `when_to_use`, against a default budget of roughly 8 000 characters
  — **about twice over, before counting plugin and bundled skills.** The three skills that failed to
  trigger have almost certainly never been invoked, so they are first in line to lose their
  descriptions. **Claude may never have seen their keywords at all.** Eliminated as a cause:
  malformed frontmatter (`claude plugin validate ./claude/skills` passes; note that validating
  `~/.claude/skills` silently skips ours, because 13 entries there are symlinks and it does not
  follow them). *Authoritative numbers need a session:* `/doctor` reports the listing's context cost
  and its biggest contributors, `/context` the Skills row after the budget applies, `/skill-doctor`
  the unused skills. *Remedies, all documented:* raise `skillListingBudgetFraction`; set
  low-priority entries to `name-only` in `skillOverrides` (the 12 Penpot skills alone carry ~5 800
  characters and matter only during Penpot work); trim descriptions at the source; add `paths` globs
  so a skill activates only on matching files. **Deletion is suspended** — three skills were within
  one decision of being removed on a cause that is probably not theirs.
- ⚠ ~~**Settled 2026-09-29 over four valid runs: skills do not fire on relevance, and their content
  would have been a downgrade.**~~ *Superseded above; the measurement stands, the explanation does
  not.* `data-engineering` on `veilleuse` and on `s3dedup`,
  `infra-containers` on `veilleuse`, `security-review` on `groovekeeper` — trigger words present
  **verbatim** each time ("ingestion"; "docker compose"; "pipeline" + "duckdb" + "idempotent"; the
  subject named outright), correct terrain each time, **no skill loaded once.** And each answer found specific defects no checklist in those skills
  holds: a compose header contradicting its own README about an abandoned deployment procedure, a
  healthcheck proving the port rather than readiness, and two reproduced DuckDB bugs — `LIKE` with
  `_` as a wildcard deleting neighbouring keys from the index, and stale media metadata surviving an
  ETag change. The sessions investigated the repository and its own docs; general guidance would have
  produced less. **The criterion follows: a skill earns its place only when it holds knowledge the
  model does not already have** — measured facts, project quirks, a convention against the default.
  `safe-penpot-writes` and `agent-builder` qualify (eight measured failure modes of a silently
  failing API; the `tools:` vs `allowed-tools:` trap). `data-engineering`, `infra-containers` and
  `security-review` do not, on this evidence — and `security-review` was widened two days earlier
  *specifically* on the premise that just failed. *Caveats, and the second is load-bearing:* four samples, all on subjects the model handles well in
  documented repositories, so an obscure-knowledge skill may still be used; and **both security runs
  were negatives** — nothing shows a session *catching* a real vulnerability as well as a checklist
  would, only that it correctly clears clean code. `claude plugin eval` with its no-plugin baseline
  arm is the A/B that would settle it. *Decision pending.* The superseded earlier note follows.
- ⚠ ~~**Measured 2026-09-25: skills do not fire on relevance.**~~ Two valid runs of [`test-protocol.md`](test-protocol.md) §B.3, both **outcome 2**:
  no skill was loaded, and the session answered well anyway. The decisive one is
  `data-engineering` on `veilleuse`, where the trigger word `"ingestion"` appeared **verbatim**, in
  the right terrain, on a project carrying an explicit idempotence constraint. It still did not load.
  So the failure is not vocabulary — **matching the description is not sufficient.** A skill is
  loaded when the model judges it needs guidance, and on a subject it handles it does not reach for
  one; in `veilleuse` it read the project's own `IMPLEMENTATION.md` instead, which is more specific
  than any generic skill could be.
  This cuts both ways, and the second half is the more useful finding: both answers surfaced real
  defects that **neither skill's checklist contains** — an upsert leaving orphaned points when a
  document re-chunks into fewer fragments, and an unescaped `file:` URI in three places. The
  argument for the September pruning ("a skill fires by itself") is false; its *outcome* is fine for
  a reason nobody tested — there was little there to lose.
  **The criterion this suggests:** a skill earns its place when it holds knowledge the model does
  **not** already have — measured facts, project quirks, a convention that runs against the default.
  `safe-penpot-writes` is the clean case: eight failure modes of an API that fails silently, seven
  measured on a real file. A skill that restates general good practice will not be invoked, because
  nothing needs it. *Open:* run `infra-containers` on `veilleuse/deploy` for a third data point, then
  decide whether `security-review` and `data-engineering` are themselves deletion candidates by
  their own rule. *Note:* `security-review` was widened only days earlier *specifically* to carry the
  axis `/code-review` does not cover — that reasoning now needs re-examining, not defending.
- **The namespace is at 11 commands, and there is still no counter.** 18 → 11 on 2026-09-18, on the
  criterion "Claude Code does this natively now". The standing rule *an artifact with 0 invocations
  in 60 days is a deletion candidate* has never once been applied mechanically, because nothing
  counts invocations. This round was judgment. *Question:* build the counter (rung 3), or accept a
  prune by hand each quarter?
- **A decision can be contradicted for two weeks before anything notices.** The 2026-08-28 decision
  keeps a model *alias* in `settings.json` rather than a pinned id; `883425e` pinned
  `claude-fable-5[1m]` three days later, and by the time it was caught (2026-09-17) Fable 5.1 had
  shipped, so the default had been pointing at the previous generation. Nothing detects this class
  except a `/document` run reading `decisions.md` against the code. The mechanism is *this
  document*, on demand, and nothing faster.
- **`claude/CLAUDE.md` carries vendored third-party content.** The Penpot AI kit block is
  installer-generated and rewritten in place through the symlink, so `git diff` on that file can
  show changes nobody here wrote. Committed on purpose.

**Docs inventory — does each doc earn its place?**
- `learning-loop-spec.md` → **keep** (complementary). It holds the reasoning the operational
  contract does not: the three axes, the enforcement ladder and what it costs, the mechanical
  defect source, the routing matrix, the risks to validate, the out-of-scope list. `retro.md` §7 is
  authoritative for behaviour. The overlap is real and the open option — pruning the spec to
  reasoning + risks only — stays deferred until it actually misleads someone.
- `architecture.md`, `reference.md`, `test-protocol.md` → owned and regenerated by `/document`.
  The protocol is the only one a reader is expected to *act* on, and the only one whose content
  changes without the code changing.
- No redundant or orphaned docs. The set is sharp.
- Outside `docs/`: `README.md` still lists `vibe-skill` as the ecosystem's delegation alternative.
  That is a pointer to a third-party project, not a claim about this repo, so it stays accurate;
  drop it only if Vibe is no longer worth recommending at all.

> **Since the 2026-09-30 generation:** three debt items closed with the callm move. `delegate.sh`
> now passes the run's exit code through (124 on a timeout, with a message saying the diff is
> partial); Vibe's no-op is gone with Vibe; and metrics are tied to a run by opencode's session id
> rather than by timestamp. One debt item is new, from the same move: the journal readers' blind
> spot. The pre-callm history (`delegate-runs.jsonl`, 51 runs) and the old `delegate.yaml` were
> deleted on 2026-11-28.

---

## Components

### install.sh
- **Invocation:** `./install.sh [-n|--dry-run] [-y|--backup-all] [-h|--help]`
- **Target:** `$CLAUDE_HOME` or `~/.claude` (`TARGET`). The config copy goes to `~/.config/callm/`.
- **What it links** (`claude/` → `~/.claude/`):
  - `ROOT_FILES=(CLAUDE.md settings.json)` — symlinked.
  - `FILE_DIRS=(commands agents scripts)` — each *file* symlinked individually (so new files are
    picked up on re-run).
  - `DIR_DIRS` (skills) — each *subfolder* symlinked atomically (one link per skill).
  - `config/callm-catalog.yaml` — **copied** to `~/.config/callm/catalog.yaml`, and only when that
    file is absent (`install_config_files`). The user edits the installed copy; a symlink would write
    back into the repo, and an overwrite would downgrade the models.
- **Manifest:** `$TARGET/.claude-setup-manifest`, TSV `dst\tsrc\ttimestamp` — every link logged for
  a safe uninstall.
- **Conflict handling:** existing non-matching file → backup (interactive prompt, or `-y` for all).
  Idempotent: an existing correct symlink is a no-op.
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
  A link the user replaced/edited is left alone.

### claude/CLAUDE.md
- The only **always-loaded** file. Sections: language rules (French conversation default, English
  code), problem-solving, code style, surgical-changes principles, communication and
  plain-writing rules,
  **Delegation** (explicit `/delegate` overrides the gate; auto-mode via `.claude/delegate-auto`;
  skip criteria must be verifiable).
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
- **`audit.md`** — restored 2026-09-30, 68 lines where the deleted one had 98. Reviews **state**
  (a file, a module, a component) on the three axes native `/code-review` does not carry: security,
  homogeneity, maintainability. `/code-review` reviews a **change** for correctness and cleanup, and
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
`safe-penpot-writes`, `security-review`, `sparring`. All eight symlinked; listing at ×0.65 of its
budget and every frontmatter parses (2026-11-28).

**Treat a skill as a library, not as something that arrives.** The September reasoning was
"a command has to be remembered, a skill fires on the words already being typed" — **measured false
on this machine.** Four valid routing tests failed with trigger words present verbatim, and the
lifetime counters explain why in one line: across 431 startups, every skill with real usage is one
typed as `/name`, while the ones only a model could reach sit at zero. So the skills stay, as depth
an invocable command points at — `/audit` names `security-review` explicitly and says plainly that
it will not load itself.

**Two are scoped rather than broad** (2026-09-30). `infra-containers` carries a `paths` glob
(`**/Dockerfile*`, `**/docker-compose*.y*ml`, `**/k8s/**`, `**/*.service`) so it activates only on
those file types. `data-engineering` could **not** be scoped that way — pipeline code is ordinary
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
  and callm turns any file change during such a run into an error. ⚠ **debt:** the session-cost
  snippet reads only the global journal — see the summary.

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
  Journal path: `$CALLM_STATE_DIR`, else `$XDG_STATE_HOME/callm`, else `~/.local/state/callm`.
  ⚠ **debt:** never reads a project journal — see the summary.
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
- Template of `~/.config/callm/catalog.yaml`; identical to the installed copy on 2026-11-28. The
  schema (strict: unknown and duplicate keys are rejected) is documented in callm's README.
- **Task routing is by name:** `/delegate --task T` calls `delegate-T`, no `--task` calls
  `delegate-default`. The header of the catalog states this convention and the meaning of each tag.
- **`delegate-*`** (tag `delegate`, opencode, timeout 900 s): `default` qwen3.8-max (medium),
  `coding` kimi-k2.7-code (easy), `python` minimax-m3 (complex), `architecture` glm-5.3 (complex),
  `marketing` deepseek-v4.1-flash (medium).
- **Sparring partners:** API models tagged `sparring` (and `panel` for one per family: gpt-5.4-mini,
  gemini-3-flash, mistral-medium, deepseek-v4-pro, grok, kimi-k2.6); opencode agents tagged
  `sparring-cli` (`oc-glm`, `oc-kimi`, `oc-deepseek`, `oc-gpt`, `oc-qwen`, timeout 600 s).
- **Check:** `callm models --check` verifies that each API key is set and each opencode model is
  still listed. Model ids on opencode-go change often (`qwen3.7-max` disappeared in November).
- ⚠ **Gotcha:** DeepSeek models need the "Global" region on the opencode-go account (enabled
  2026-11-28). Without it they fail with "hosted outside Europe and the United States".

### docs / specs
- `docs/learning-loop-spec.md` — full spec of the `/retro` capitalization loop (3 axes, candidate
  ledger, conservative cursor). `.claude/context/*` is the project-level source of truth.
  ⚠ **drift:** its status line still says *"pas encore implémentée"*. It is implemented and running.
- `docs/architecture.md`, `docs/reference.md` — these orientation docs.
