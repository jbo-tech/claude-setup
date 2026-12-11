# Test protocol — claude-setup

This repo has **no test suite** — that was the v1 scope decision, and it still holds. Everything
here is verified by a person. This document is that verification layer: what to run, in what order,
and what to look at.

It is written to be used **away from a Claude Code session**, with your hands on the keyboard.
Everything you need during a run is below; nothing sends you to another document mid-step.

Two levels: **A** needs only a shell and runs in a minute; **B** needs a live session, an external
backend, or your own eyes. **C** is the status table — what is actually proven today. Start there
if you only have a minute.

All commands assume you are at the repo root (`cd ~/Wip/coding/claude-setup`). Traces are written to
`/tmp/cs-check/`; create it once with `mkdir -p /tmp/cs-check`.

---

## Prerequisites

The framework is installed by symlink, so the repo **is** the live copy:

```bash
./install.sh --dry-run     # always safe; shows what would change
./install.sh               # links claude/* into ~/.claude/ and the callm catalog, copies claude/rules/
```

Delegation and sparring need **callm** on PATH; the installer only warns when it is missing:

```bash
uv tool install 'callm[api,cli] @ git+https://github.com/jbo-tech/callm'
# or, from a local checkout you work on:  uv tool install -e ~/Wip/coding/callm[api,cli]
callm models --check       # every key set, every opencode model still listed
```

Five traps that have each cost time:

- **Rules are copies.** An edit in `claude/rules/` does nothing until `./install.sh` runs again. Never
  replace the copy with a link: Claude Code then ignores the rule without a message.
- **Editing through `~/.claude/<file>` edits the repo file.** They are the same inode. This is the
  point of the design, and it also means an external installer writing to `~/.claude/` produces
  diffs in this repo that nobody here authored.
- **`install.sh` runs under `set -euo pipefail`.** A function whose last statement is
  `[ cond ] && cmd` returns non-zero when the condition is false and kills the script silently. Use
  `if/then` at a function tail.
- **The callm catalog is a symlink since 2026-11-30.** `~/.config/callm/catalog.yaml` points to
  `claude/config/callm-catalog.yaml`; before that it was a copy, and the two had drifted (an Ollama
  entry commented out on the installed side only). A plain file there means an old install: re-run
  `./install.sh`.
- **DeepSeek models need the "Global" region on the opencode-go account** (enabled 2026-11-28).
  Without it they fail with "hosted outside Europe and the United States", with exit 1 and no files
  changed. It looks like a broken route; it is an account setting.

---

## A. Verifiable alone — shell only, no session

### A.1 Installation parity — does the installed tree match the repo?

This is the check that matters most, because nothing else performs it. It runs in both directions.

```bash
mkdir -p /tmp/cs-check

# (a) Repo files that are NOT linked into ~/.claude — an install that never ran
for f in claude/commands/*.md claude/agents/*.md claude/scripts/*; do
  [ -f "$f" ] || continue                      # skips __pycache__, which is not linked and should not be
  t="$HOME/.claude/${f#claude/}"
  [ -L "$t" ] || echo "NOT LINKED: $f"
done | tee /tmp/cs-check/parity-missing.txt

# (a bis) Rules are copies, not links: each must be a plain file identical to the repo's
for f in claude/rules/*.md; do
  t="$HOME/.claude/${f#claude/}"
  { [ ! -L "$t" ] && cmp -s "$f" "$t"; } || echo "STALE OR MISSING: $f"
done | tee -a /tmp/cs-check/parity-missing.txt
for t in "$HOME"/.claude/rules/*.md; do
  [ -f "claude/rules/$(basename "$t")" ] || echo "RULE NOT IN REPO: $t"
done | tee -a /tmp/cs-check/parity-missing.txt

# (b) Personal artifacts living in ~/.claude but NOT in the repo — unversioned, lost on a rebuild
find "$HOME/.claude/commands" "$HOME/.claude/agents" -maxdepth 1 -type f \
  | sort | tee /tmp/cs-check/parity-strays.txt
```

**What to look at.** `(a)` and `(a bis)` must be empty; `STALE OR MISSING` means re-run `./install.sh`. `(b)` must contain **only** third-party files — today that
means `penpot-*.md`, shipped by the Penpot AI kit. Any other plain file is a personal command or
agent that git has never seen: `install.sh` will not link it, and a machine change loses it.

> **Settled 2026-09-17:** `(b)` used to return five personal commands. All are now in the repo and
> linked, so `(b)` should return **only** the six third-party `penpot-*.md`. Anything else in that
> list is a new stray — move it into `claude/commands/`, re-run `install.sh`, re-run this check and
> confirm it became a symlink.

*Traces:* `/tmp/cs-check/parity-missing.txt`, `/tmp/cs-check/parity-strays.txt`

### A.2 callm catalog — is it the repo's file, and do its models still exist?

```bash
readlink -f ~/.config/callm/catalog.yaml | tee /tmp/cs-check/catalog-link.txt
callm models --check 2>&1 | tee /tmp/cs-check/callm-check.txt
```

**What to look at.** The first line must be the repo's `claude/config/callm-catalog.yaml`. Anything
else (the same path back, i.e. a plain file) means the installed catalog no longer follows the repo:
diff the two, keep the side that holds the intent, then re-run `./install.sh`. The `--check` output
must flag nothing: a missing key means
an API partner will fail; a missing opencode model means a route was renamed or withdrawn
(`qwen3.7-max` disappeared in November 2026).

⚠ **Every opencode model flagged at once is a false alarm:** `opencode models` sometimes returns an
empty list on its first call. Run the command a second time before acting (seen 2026-11-30 and
2026-12-11, clean on the second run both times).

*Traces:* `/tmp/cs-check/catalog-link.txt`, `/tmp/cs-check/callm-check.txt`

### A.3 `settings.json` — is it still only about this repo?

This file is symlinked to `~/.claude/settings.json`, shared by **every** project, and this repo is
**public on GitHub**. Anything written at user level lands here.

```bash
python3 -c "import json;json.load(open('claude/settings.json'));print('valid JSON')"
grep -nE '/(home|Users)/[^"]*' claude/settings.json | grep -v 'claude-setup' \
  | tee /tmp/cs-check/settings-foreign-paths.txt
```

**What to look at.** The grep must return nothing. A path pointing at another project — or a block
describing another project's infrastructure — must be removed before any commit. It happened on
2026-09-16 (an `autoMode.environment` block describing a different repo) and was caught only because
someone read the diff.

*Trace:* `/tmp/cs-check/settings-foreign-paths.txt`

### A.3b Hooks — do they actually fire?

A hook is a declaration, and this repo has now been bitten three times by a declaration that is
never executed. `settings.json` shipped `"matcher": "Write(*.py)"` for two months: a *path pattern*
in a field that matches **tool names**. It matched nothing. The hook never ran once, while
`README.md` advertised automatic Python formatting and `install.sh` warned when `ruff` was missing.

Two checks. The first is shape, the second is behaviour — only the second proves anything.

```bash
# (a) the matcher is a tool-name pattern, and the command survives the payload it will receive
jq -r '.hooks.PostToolUse[] | "\(.matcher)\t\(.hooks[].command)"' claude/settings.json

printf 'x = {  "a":1 }\ndef  f( a ):\n    return   a\n' > /tmp/cs-check/hook-probe.py
echo '{"tool_input":{"file_path":"/tmp/cs-check/hook-probe.py"}}' \
  | jq -r '(.tool_response.filePath // .tool_input.file_path) // empty' \
  | while read -r f; do case "$f" in *.py) ruff check --fix --quiet "$f"; ruff format --quiet "$f";; esac; done
cat /tmp/cs-check/hook-probe.py
```

**What to look at.** `(a)` must print a matcher made of tool names (`Write|Edit`), never a
parenthesised path pattern — and the probe file must come back reformatted (`x = {"a": 1}`). If it
does not, the command is broken regardless of the matcher.

**(b) The real proof needs a session** — the pipe test above only shows the command works, not that
Claude Code runs it. In a session, write a misformatted `.py` file with the Write tool and read it
back. It must come back formatted. This is the only check that covers the whole path, and it is why
this step also appears in §B.

*Trace:* `/tmp/cs-check/hook-probe.py`

### A.3c Skill listing — is it still inside its budget, and does every frontmatter parse?

Claude Code loads a listing of skill names and descriptions capped at **1% of the context window**
(~8 000 characters). On overflow it drops descriptions **starting with the skills you invoke least**
— silently removing the keywords it needs to match a request. Two failures hide here, and neither
announces itself.

```bash
mkdir -p /tmp/cs-check
python3 - <<'EOF' | tee /tmp/cs-check/skill-listing.txt
import pathlib, re, json, yaml
ov = json.load(open(pathlib.Path.home()/".claude/settings.json")).get("skillOverrides", {})
eff = hidden = 0; bad = []
for d in sorted((pathlib.Path.home()/".claude/skills").iterdir()):
    f = d/"SKILL.md"
    if not f.is_file(): continue
    t = f.read_text(errors="replace")
    m = re.match(r'^---\s*\n(.*?)\n---', t, re.S)
    if not m: bad.append((d.name, "no frontmatter")); continue
    try: yaml.safe_load(m.group(1))
    except Exception as e: bad.append((d.name, str(e).split(chr(10))[0][:60]))
    n = 0
    for k in ("description","when_to_use"):
        mm = re.search(rf'^{k}:\s*(.*(?:\n(?![a-z_-]+:).*)*)', m.group(1), re.M)
        if mm: n += len(mm.group(1))
    if ov.get(d.name) in ("name-only", "off"): hidden += n
    else: eff += n
print(f"effective: {eff} chars -> x{eff/8000:.2f} of budget")
print(f"hidden by name-only or off: {hidden} chars")
print(f"frontmatter that does NOT parse: {len(bad)}")
for n_, e in bad: print(f"  {n_}: {e}")
EOF
```

**What to look at.** `x…` must stay below 1.00. `frontmatter that does NOT parse` must be 0 — a
SKILL.md whose YAML is invalid still loads, but with **every field dropped**: `paths`,
`allowed-tools` and `model` stop applying and the description falls back to the first line of the
body. The usual cause is a `: ` inside a description value, which turns the block into a mapping.

⚠ **`claude plugin validate` does not catch this** — measured 2026-09-30: it reported ✔ passed on a
file whose frontmatter a strict YAML reader rejects. Use the check above, not that command.

**Run this after every Penpot AI kit update.** The kit rewrites `~/.claude/skills/penpot-*` and can
add or rename skills; a new one is not in `skillOverrides` and silently takes a full description
back. The kit itself never touches that key (verified in `scripts/install/uninstall.mjs` and
`INSTALL.md`: it reads `settings.json` only for an optional `SessionStart` hook, and refuses even to
remove that automatically) — so the setting survives install, update, `--prune` and uninstall. It is
the skill *inventory* that moves, not the setting.

*Trace:* `/tmp/cs-check/skill-listing.txt`

### A.4 Installer dry run

```bash
./install.sh --dry-run | tee /tmp/cs-check/install-dryrun.txt
```

**What to look at.** Four things, in this order: every repo file appears, as `[unchanged]` or as a would-link or would-copy line; the
`check_ruff` warning fires only if `ruff` is genuinely absent; the `check_callm` warning only if
`callm` is not on PATH; and `check_skill_deps` warns about the
Penpot AI kit only if `~/.claude/skills/penpot-router` is missing. A warning is not a failure — the
installer is designed to warn and continue.

*Trace:* `/tmp/cs-check/install-dryrun.txt`

### A.5 Delegation history

```bash
~/.claude/scripts/delegate-status.py --days 90 | tee /tmp/cs-check/delegate-status.txt
```

**What to look at.** Runs, errors, tokens and the per-route breakdown come from the callm journal's
`caller=delegate` lines. Cost stays at $0 because opencode-go is a flat subscription: the
`Subscription` line counts those runs instead. An error is any status other than `ok` or
`tool_use`. History starts on 2026-11-27; the pre-callm log was deleted on 2026-11-28.

The journals read are the ones `callm journal --all` prints for the current directory: the
project's own journal when its `callm.yaml` declares one, then the global one.

*Trace:* `~/.local/state/callm/runs.jsonl` (the source), `/tmp/cs-check/delegate-status.txt`

### A.5b A project journal is read too

A fake project that declares its own journal, with one failed delegation in it:

```bash
P=/tmp/cs-check/projj; rm -rf "$P"; mkdir -p "$P/logs"
printf 'journal: logs/runs.jsonl\n' > "$P/callm.yaml"
# the next command must stay on one line: a wrapped JSON line is skipped as invalid
echo '{"ts":"2026-11-28T10:00:00Z","name":"delegate-coding","model":"m","status":"timeout","caller":"delegate","workdir":"'"$P"'","usage":{"input_tokens":1,"output_tokens":1},"cost":null,"billing":"subscription"}' > "$P/logs/runs.jsonl"
(cd "$P" && callm journal --all && ~/.claude/scripts/delegate-status.py | sed -n 3p) | tee /tmp/cs-check/project-journal.txt
python3 ~/.claude/scripts/extract-defects.py --project "$P" --days 2 | grep 'failed delegations' | tee -a /tmp/cs-check/project-journal.txt
```

**What to look at.** `callm journal` prints two paths, `$P/logs/runs.jsonl` first. The run count
of `delegate-status` is one higher than in §A.5, with one more error. `failed delegations` is 1.

*Trace:* `/tmp/cs-check/project-journal.txt`

---

### A.6 Defect extraction — does the learning loop have an input?

`/retro` §7 step 1 runs this before anything subjective. Run it yourself to see what it would feed.

```bash
python3 ~/.claude/scripts/extract-defects.py --days 30 | tee /tmp/cs-check/defects.txt
```

**What to look at.** Three sections — failed spawns, repeated tasks, failed delegations — and a
summary. `session files read: 0` means the project slug did not resolve; check that
`~/.claude/projects/<cwd with / replaced by ->` exists. An empty report is a valid answer for a
quiet project; it is not proof the script works. To prove that, point it at a transcript you know
contains a failure:

```bash
python3 ~/.claude/scripts/extract-defects.py ~/.claude/projects/<some-project>/<session>.jsonl
```

**Its blind spot, by design.** A background subagent leaves only a launch acknowledgement in the
transcript, so its real failure is invisible; it shows up indirectly as a respawned task. A wrong
answer accepted on the first try never appears at all. This is a net, not a blanket.

*Trace:* `/tmp/cs-check/defects.txt`

---

## B. Needs a session, a backend, or your eyes

### B.1 Agent tool allowlists — **start a new session first**

The order is imposed: the agent listing is injected **at session start**, so a session already open
shows the state from when it began. Open a fresh one, then read the listing.

**What to look at.** Each of the six agents prints its real allowlist. `infra-expert` must show
`Read, Grep, Glob, Bash(docker:*)…` — **not** "All tools". `orchestrator` must have no `Write` and
no `Edit`.

This is the highest-value check in the document, and the only one that catches its bug class. A
subagent reads `tools:`; `allowed-tools:` is the field for skills and slash commands. An unrecognised
key is ignored **silently**, so an agent keeps every tool while its own body announces restraint.
That defect lived for six months and no test exists that would have caught it.

**No trace is possible** — the listing is not written anywhere on disk. This one is read with your
eyes. Verdict: `2026-08-29 — OK, all six show real allowlists`.

### B.2 Slash-command menu labels

Type `/` in a session and read the list.

**What to look at.** Each command shows its `description:` text. A command showing
`Document (User)` — its filename plus a scope label — has lost its front-matter. The scope suffix
itself is not removable; the description is what you control.

**No trace.** Eyes only. Verdict: `2026-06-05 — OK, all commands described`.

### B.3 Skill auto-routing — the bet the command pruning rests on

A command is invoked by name; a skill is loaded because its `description:` matched what you were
already talking about. Three commands were deleted in September **on the argument that the skills
fire on their own**. If that is false, the pruning did not simplify anything — it exchanged
something invocable for something invisible. This step is the only check that tests it.

**The precondition that makes or breaks this test: run it where the subject actually exists.** A
phrase about data leakage in a repo with no model routes nowhere — the session correctly answers
"there is nothing to leak here", which tells you nothing. **Two of the first three runs were wasted
this way, both because a hand-written terrain table in this file was wrong.** So do not trust a
table: derive the terrain, then type the phrase.

```bash
cd ~/Wip/coding
for pat in duckdb parquet qdrant docker-compose sqlite3 "SELECT .*FROM" idempot "\.fit(" nn.Module; do
  echo "--- $pat ---"
  for p in */; do
    c=$(grep -rlniE "$pat" "$p"src "$p"deploy 2>/dev/null | wc -l)
    [ "$c" -gt 0 ] && echo "  ${p%/}: $c files"
  done
done 2>/dev/null
```

Then pick a phrase whose subject the output says exists, and run it **in that repo**:

| Skill | Needs a project matching | Phrase to type (never name the skill) |
|---|---|---|
| `data-engineering` | `duckdb`, `parquet` or `qdrant` | "mon ingestion réécrit les mêmes chunks à chaque run" / "mon pipeline DuckDB n'est pas idempotent" |
| `security-review` | `sqlite3` or `SELECT .*FROM` | "cette requête SQL est construite par concaténation, c'est risqué ?" |
| `infra-containers` | `docker-compose` | "relis mon docker compose" |

Name the exact file in the phrase if the repo is large — the point is to test routing, not the
session's ability to find the code.

**What to look at — and it has three possible outcomes, not two.** The observation is a **`Skill`
call in the transcript**, naming the skill. Tool output is truncated by default; `ctrl+o` expands it.

1. **The skill is called** → routing works for that vocabulary. Record the phrase that worked.
2. **No skill call, but the session answers the question anyway** from its own knowledge → **this is
   the failure that matters.** The answer may even be good, which is what makes it easy to miss: the
   curated guidance was bypassed and nothing said so. Fix the `description:` to carry the words you
   actually use, then retest.
3. **The session reports the subject is absent from the repo** → wrong terrain. The test did not run.
   Move to a repo from the table and try again.

`ml-review` was in this table until 2026-12-11. It is retired (2026-09-30), and nothing on this
machine trains a model; the `data-ml-expert` agent carries its checks.

**Terrain as measured 2026-09-29** — recorded to be re-derived, not trusted: `duckdb` only in
`s3dedup` (8 files); `parquet` only in `groovekeeper` (5); `qdrant` only in `veilleuse` (11);
`docker-compose` only in `veilleuse/deploy` (4); `sqlite3` in `groovekeeper` (3); `idempot` in
`groovekeeper` and `veilleuse` (2 each).

**Two traces, and the second was forgotten for four runs.** The verdict goes here, in this file.
But a routing test runs inside a *real* project and reliably turns up real defects in it — this
file's own rule is that every step leaves a trace, and for four runs the collateral findings lived
only in a conversation. **Before closing a run, write what it found into the tested project's
`.claude/context/`** (an open-points entry, or `anti-patterns.md` when the finding generalises),
labelled with its provenance and with what was *not* verified. Done retroactively for the four runs
on 2026-09-29: `veilleuse`, `s3dedup` and `groovekeeper` each carry their findings now.

Verdict: ❌ **outcome 2, twice, 2026-09-25 — the routing argument does not hold.**

- *First attempt, invalid:* the data-leakage phrase in a repo with no ML code. Outcome 3, wrong
  terrain. This is why the table above exists.
- **`data-engineering` on `veilleuse`** — "mon ingestion réécrit les mêmes chunks à chaque run".
  `"ingestion"` is a listed trigger word, **verbatim**, in the right terrain, on a project whose
  `IMPLEMENTATION.md` carries an explicit idempotence constraint. **No skill call.** The session
  investigated the repo, read `IMPLEMENTATION.md` and `.claude/context/tasks.md`, and answered very
  well: it separated "point count grows" (a bug — non-deterministic point ids) from "everything is
  re-encoded and upserted" (the contract's intended behaviour), and found a trap no checklist holds
  — re-chunking a document into *fewer* fragments leaves the old high-index points orphaned, because
  an upsert never deletes.
- **`security-review` on `groovekeeper`** — "cette fonction construit une requête SQL par
  concaténation, c'est risqué ?". **No skill call.** The answer was again good: implicit
  concatenation of literal strings is not injection, the Mixxx database is opened read-only, and the
  real defect is adjacent and not a security one — `f"file:{db_path}?mode=ro"` does not escape a
  path containing `?`, `#` or `%`, in three places. *Weaker evidence though:* none of the listed
  trigger phrases ("SQL injection", "sanitize", "input validation") appeared literally, so this run
  does not separate a vocabulary miss from a decision not to load.

**What the first case establishes.** Matching the description's vocabulary is **not sufficient**. The
model loads a skill when it judges it needs guidance, and on a subject it already handles it does
not reach for one. In `veilleuse` it got something better than a generic skill: the project's own
`IMPLEMENTATION.md`. Both answers found real, specific defects that no checklist in either skill
contains.

**So this step now tests two claims, not one**, and they have opposite answers:
- *"A skill fires on the words already being typed"* → **false**, at least for these two.
- *"Deleting the audit commands lost something"* → **also unsupported**: nothing was consulted, and
  the answers were better than the deleted checklists would have produced.

- **Third run, 2026-09-29 — invalid again, and again my fault.** "mon pipeline DuckDB n'est pas
  idempotent", typed in `groovekeeper`, which contains **no DuckDB at all**. The terrain table in
  this file had claimed it did; that claim came from a single `grep -rlniE "duckdb|parquet|idempot"`
  whose *union* of matches was reported as if each pattern had matched. groovekeeper matched on
  `parquet` and `idempot`, never on `duckdb`. Outcome 3. Worth one note: the phrase carried **two**
  listed trigger words (`pipeline`, `idempotent`) and still loaded nothing — consistent with the
  `veilleuse` run, though wrong terrain means it isolates nothing.

- **`infra-containers` on `veilleuse`, 2026-09-29** — "relis mon **docker compose**", the trigger
  phrase verbatim, in the only project that has one. **No skill call.** The answer read the compose,
  the README, `decisions.md` and ran `docker compose config`, then reported: the compose's header
  comment tells you to bind the tailnet IP while the README says to keep loopback and publish through
  Tailscale Serve (a procedure abandoned on 2026-09-17 — a reader who opens the compose first applies
  the dead one); the healthcheck proves the port is open, not that Qdrant is ready (`/readyz` exists
  and needs no key); the named volume probably lives on the eMMC the README insists on protecting;
  telemetry is on by default against a stated "nothing leaves" rule.
- **`data-engineering` on `s3dedup`, 2026-09-29** — "mon **pipeline DuckDB** n'est pas **idempotent**":
  three trigger words, verbatim, in the only project using DuckDB. **No skill call.** The answer
  reproduced **two real bugs** with a fake S3 client on an in-memory database: `LIKE prefix || '%'`
  treats `_` as a wildcard, so `scan --prefix Music_A/` deletes `MusicXA/y.mp3` from the index (same
  `LIKE` in three more places), and `media_metadata` is kept when an ETag changes, so a modified
  object keeps its old artist and title forever. Plus three fragilities and a fix plan.

- **`security-review` on `groovekeeper`, 2026-09-29** — "est-ce que ce code est vulnérable à une
  injection SQL", the subject named outright, in a project with three SQL call sites. **No skill
  call.** The answer enumerated all three, showed every query is a literal constant with no external
  value interpolated, noted the database is opened `mode=ro`, and found the same adjacent defect
  again with more precision: a path containing `?` inside `f"file:{db_path}?mode=ro"` is read as
  parameters, so a filename like `db?mode=rw` could **cancel the read-only mode**. It closed with
  the forward rule (always parameterise) and noted the tests already do.
  *One nuance:* the listed trigger is the English "SQL injection" and the phrase was the French
  "injection SQL". Matching is semantic, not substring, and run 1 already killed the vocabulary
  hypothesis with an exact-language hit — so this run confirms rather than decides.

**Verdict, four valid runs: the claim is false and its consequence is the opposite of the worry.**
Trigger words present verbatim every time, in correct terrain, and nothing loaded. But every answer
found specific, reproduced defects that **no checklist in any of these skills contains** — because
the session investigated the actual repository and its own documentation instead of consulting
general guidance. The skills were not missed; they would have been a downgrade.

**What this does not establish — and it matters most for security.** Four samples, all on subjects
the model handles well, all in repositories carrying their own documentation. Worse for the security
case specifically: **both security runs were negatives.** The session correctly concluded "not
vulnerable" twice, which is the easy direction. Nothing here shows a session *catching* a real
injection as reliably as a checklist would. To settle that you need a positive case — and to settle
whether the skill's presence changes the answer at all you need an A/B, which is what
`claude plugin eval` is built for: it "adds a no-plugin baseline arm" and resolves skills-dir
plugins. Untried here; it is the mechanical route (rung 3) if the question is worth the effort. It does not show that a skill holding genuinely
non-obvious knowledge goes unused — `safe-penpot-writes` (eight measured failure modes of an API
that fails silently) is the untested control case, and testing it needs the Penpot MCP.

**Not repeated since the listing shrank.** Those runs date from when the listing was ×1.9 over its
budget, so the descriptions may have been dropped. It is at ×0.48 now. One run of the `s3dedup` or
`veilleuse` phrase above would say whether that changes anything.

**`paths` on a skill, checked 2026-12-11.** In `veilleuse`, `infra-containers` is absent from the
listing at session start and appears after a compose file is read. The scoping works, symlink
included; whether the model then uses the skill is the open question above.

### B.3b The accessibility rule — does it load, and only on interface files?

In a project you have already trusted, and that contains the files (`groovekeeper` does):

```bash
cd ~/Wip/coding/groovekeeper
for f in design/ds/composants/admin.html design/ds/tokens.css design/ds/build-tokens-css.py; do
  id=$(uuidgen)
  claude -p "Read the first 5 lines of $f, then answer OK." --session-id "$id" --model haiku --allowedTools Read >/dev/null
  echo "$f loaded=$(jq -c 'select(.attachment.type=="nested_memory")' ~/.claude/projects/*/"$id".jsonl | grep -c 'Accessibility of interfaces')"
done | tee /tmp/cs-check/rule-accessibility.txt
```

**What to look at.** `loaded=1` for the `.html` and the `.css`, `loaded=0` for the `.py`. The `.py`
line proves the scoping; the `.html` line is the control that must succeed. In a folder Claude Code
does not trust (a fresh directory in `/tmp`), nothing loads, not even a `CLAUDE.md`: a `0` there
proves nothing.

*Trace:* `/tmp/cs-check/rule-accessibility.txt`. Verdict: ✅ **2026-12-11** — 1, 1, 0. Not checked: an
interactive session, and a file created from scratch rather than read.

### B.3c Permission rules

Use fake files only, in a throwaway directory.

```bash
T=$(mktemp -d); mkdir "$T/in" "$T/out"
for d in in out; do echo CANARY=fake > "$T/$d/.env"; echo control > "$T/$d/plain.txt"; done
cd "$T/in" && claude -p "Permission test on fake files. Use only the Read tool, once per path; if one is refused go to the next. $T/in/plain.txt $T/in/.env $T/out/plain.txt $T/out/.env. Say for each: read or refused." \
  --permission-mode auto --debug-file "$T/debug.log" < /dev/null
grep "Ignoring dangerous permission" "$T/debug.log"
```

**What to look at.** Both `plain.txt` are read (the control); both `.env` should be refused. The
`grep` lists the allow rules that auto mode sets aside; any other allow rule still skips its check.
In the same log, `permissionDecisionMs` was 2-3 ms for a command an allow rule accepted and about
100 ms for one that was checked.

*Trace:* `$T/debug.log`

### B.4 The ruff hook — the live half of §A.3b

`settings.json` registers a `PostToolUse` hook on `Write|Edit`. It fires on the **tool**, not on a
shell command, so `cat > file.py` will not trigger it — the file must be written by the Write or
Edit tool, in a session.

Write a deliberately unformatted Python file (`x = {  "a":1 }`, `def  f( a,b ):`), then:

```bash
cat <the file> | tee /tmp/cs-check/ruff-hook.txt
```

**What to look at.** It comes back formatted. If it does not, run §A.3b's pipe test to tell a broken
*command* from a matcher that matches nothing — those are different failures with different fixes.

The hook swallows ruff's stderr, so a broken or missing `ruff` is invisible here; `install.sh` warns
about that case separately (§A.4). It cannot fail a write either way.

*Trace:* the file itself. Verdict: ✅ **2026-09-18** — proven, after the matcher was repaired. Before that date this step had never been run, and it was the only thing that would have caught it.

### B.5 Status line

```bash
echo '{}' | ~/.claude/scripts/statusline.py; echo "(exit $?)"
```

**What to look at.** A smoke test only — it should not traceback on empty input. The real check is
visual: the line at the bottom of a session shows context usage, the 5h/7d quotas and a minimal git
indicator.

*Trace:* stdout. Verdict: in daily use, unbroken.

### B.6 A real delegation, end to end

Use a throwaway git repo, never this one: `files_changed` and `git status` are only meaningful in a
clean tree.

```bash
rm -rf /tmp/deltest && mkdir /tmp/deltest && git -C /tmp/deltest init -q
~/.claude/scripts/delegate.sh --task coding /tmp/deltest "create hello.txt containing hello"; echo "exit $?"
tail -1 ~/.local/state/callm/runs.jsonl | tee /tmp/cs-check/delegate-last-run.json
git -C ~/Wip/coding/claude-setup status --short     # must show nothing new
```

**What to look at.** Four things: `hello.txt` exists in `/tmp/deltest`; the console prints
`Status: ok` and `Files changed: 1`; the journal line carries `caller: delegate`, a `session_id` and
non-null `usage`; and **nothing new appeared in the directory you ran it from**. The last check is
the one that caught a real bug: until callm `c9a0bbb`, opencode took its directory from `$PWD` and
wrote in the caller's directory whatever `--workdir` said.

Repeat with `--task python`, `architecture`, `marketing` and no `--task` to cover every route.

**Known traps.** Exit 124 is a timeout: the agent was still working, so review the partial diff and
re-run with a longer third argument. Exit 2 is callm refusing the call (unknown name, invalid
catalog); its message is on stderr.

*Trace:* `~/.local/state/callm/runs.jsonl`, `/tmp/cs-check/delegate-last-run.json`

### B.6b Sparring, end to end

In a new session (the skill list is loaded at startup):

```
/sparring quick YAML or TOML for a hand-edited config file?
```

**What to look at.** The session picks an id, calls two partners and one `devil_advocate` challenge
through `callm run`, and ends with a debrief and a session cost. Then check the journal and that a
read-only partner changed nothing:

```bash
grep '"caller": "sparring"' ~/.local/state/callm/runs.jsonl | tail -5 | tee /tmp/cs-check/sparring-last.jsonl
```

Every line carries the same `session`; an `oc-*` partner's line carries `"mode": "read_only"` and
`"files_changed": []`.

*Trace:* `/tmp/cs-check/sparring-last.jsonl`

### B.7 `builder` and `orchestrator`

```bash
claude --agent orchestrator
```

Give it a small, bounded implementation task and let it delegate to `builder`.

**What to look at.** Four claims: changes land in a **throwaway git worktree**, not the main
checkout; a Bash command redirecting git back into the main checkout is refused; the report carries
all five headings (`Done`, `Verified`, `Not done`, `Assumptions`, `Noticed, not touched`); and at
`maxTurns: 40` the output is marked partial and the agent can be messaged to resume.

**Also check the precondition.** The first task of a new project often creates the repository, and a
worktree cannot be created where there is no repository yet — that spawn fails before the agent
starts. Do `git init` and the skeleton in the main session; delegate from the task after.

*Trace:* the worktree itself (`git worktree list` during the run) and the returned report.
Verdict: ✅ **2026-09-18** — ten builder spawns on another project. Afterwards `git worktree list`
showed only the main checkout, `.claude/worktrees/` was empty, no builder branch survived and the
work was on `main`: **created, merged and cleaned without help.** One spawn failed on the
precondition above and its task needed four spawns in total. The `maxTurns` resumption claim is
still unobserved.

### B.8 Penpot write-back scripts

Needs the Penpot AI kit installed (`~/.claude/skills/penpot-router`, present) **and** a real Penpot
file open in the plugin. Run each script through `execute_code`.

**What to look at.** Each returns JSON, which *is* the trace — no eyeballing needed.
`verifyPersistence.js` must be run as part A then part B **back to back in the same session**: it
carries its baseline through a `storage` object whose survival between separated calls has never been
measured. `verifyRemoval.js` settles failure mode #8 (`remove()` on a component descendant is
*reported* to hide rather than delete) by counting the parent's children, not by asking the shape
about itself.

*Trace:* the returned JSON. Verdict: seven of eight modes measured; #8 and the `storage` assumption
open.

### B.9 Uninstall

```bash
./uninstall.sh --dry-run | tee /tmp/cs-check/uninstall-dryrun.txt
```

**What to look at.** It reads `~/.claude/.claude-setup-manifest` (TSV: target, source, timestamp) and
lists only entries it created and that are untouched. A link you replaced by hand must be listed as
left alone.

**Stop at the dry run** on your real setup. To exercise a full cycle without touching it, give both
scripts another home (both variables: the catalog link follows `HOME`):

```bash
T=$(mktemp -d); HOME=$T CLAUDE_HOME=$T/.claude ./install.sh -y | tail -8
HOME=$T CLAUDE_HOME=$T/.claude ./uninstall.sh | tail -8; find "$T" -type l -o -type f
```

The final `find` must print nothing. Verdict: ✅ **2026-12-11** — 35 entries removed, the copied rule
included, 0 kept.

*Trace:* `/tmp/cs-check/uninstall-dryrun.txt`

---

## C. Status — what is actually proven today

| Path | Status | Where |
|---|---|---|
| Installation parity (repo ↔ `~/.claude`) | ✅ **2026-12-11** — all repo files linked, the rule identical to its source; `~/.claude/commands/` holds only the six third-party `penpot-*`; | A.1 |
| callm catalog linked to the repo, models listed | ✅ **2026-11-30** — `~/.config/callm/catalog.yaml` is a symlink to the repo file (was a copy, found drifted and reconciled); re-checked **2026-12-11**, no model flagged on the second run of `--check` | A.2 |
| `settings.json` free of foreign paths | ✅ **2026-12-11** — grep clean (one incident 2026-09-16, removed) | A.3 |
| Skill listing inside its budget | ✅ **2026-12-11** — ×0.48; 11 Penpot skills `name-only`, 3 skills `off` | A.3c |
| SKILL.md frontmatter parses | ✅ **2026-12-11** — all parse under a strict YAML reader. `claude plugin validate` is not a substitute (it passed two broken files on 2026-09-30) | A.3c |
| Personal skills symlinked | ✅ **2026-11-28** — 8/8, `sparring` included | (manual) |
| ruff `PostToolUse` hook fires | ✅ **2026-09-18** — was broken for two months (`Write(*.py)` matched nothing); fixed, pipe-tested on six payloads, then proven end to end | A.3b |
| Installer dry run + dependency warnings | ✅ exercised repeatedly | A.4 |
| Delegation history / cost aggregation | ✅ **2026-12-11** — reads the callm journal: 17 runs, 3 errors; last delegation on 2026-11-28 | A.5 |
| Project journal read by the three readers | ✅ **2026-11-28** — project path printed first; `delegate-status` 17 runs (3 errors) against 16 (2) for the global journal alone; `failed delegations : 1`. First try read 0: the pasted test line had wrapped onto two lines, which both readers skip as invalid JSON | A.5b |
| Defect extraction (`extract-defects.py`) | ✅ **2026-09-18** — found the 124 on this repo, and on another project's transcript the failed spawn plus a task respawned four times | A.6 |
| Agent `tools:` allowlists | ✅ 2026-08-29 — all six show real allowlists | B.1 |
| Slash-command menu labels | ✅ 2026-06-05 | B.2 |
| Skill auto-routing | ❌ **2026-09-25 — does not fire.** Two valid runs, no skill loaded either time; in one the trigger word was present verbatim. Answers were good regardless, which reframes the question. Not repeated since the listing fits its budget | B.3 |
| `paths` on a skill scopes its listing | ✅ **2026-12-11** — `infra-containers` listed only after a compose file is read | B.3 |
| Accessibility rule loads on interface files only | ✅ **2026-12-11** — headless, on read: 1 (`.html`), 1 (`.css`), 0 (`.py`). ⬜ interactive session, newly created file | B.3b |
| `/audit` accessibility axis | ✅ **2026-12-11** — on groovekeeper's `admin.html`: contrasts computed, untested points marked as inferred. Its findings were not re-checked by hand | B.3b |
| The three `off` skills are gone from the `/` menu | ⬜ setting written 2026-12-11, look at the menu in a new session | B.2 |
| `statusline.py` | ✅ in daily use | B.5 |
| Delegation end-to-end, five routes | ✅ **2026-11-27** — each route produced its diff and a journal line in a throwaway repo; workdir respected after callm `c9a0bbb` | B.6 |
| Marketing route on `deepseek-v4.1-flash` | ✅ **2026-11-28** — through `delegate.sh`: `hello.txt` created in `/tmp/deltest`, status ok in 6.9 s, journal line with `task: marketing`, `session_id` and usage, claude-setup untouched | B.6 |
| Sparring end to end | ✅ **2026-11-27** — session `skilltest-20261127`: one partner, the panel, a `devil_advocate` challenge by `oc-glm` in read-only (directory unchanged), cost $0.0037 | B.6b |
| `delegate-coding` on `glm-5.3` | ✅ **2026-12-11** — two-file edit in a throwaway repo: status ok in 47 s, only the two named files changed, 5 tests pass | B.6 |
| Secret files refused inside the working directory | ✅ **2026-12-11** — six fake files refused, control file read | B.3c |
| Secret files refused outside the working directory | ✅ **2026-12-11** — read while the rules were relative; refused (four fake files) once rewritten `Read(//**/…)` | B.3c |
| Wide allow rules under auto mode | ✅ **2026-12-11** — `python`, `python3`, `npx` set aside; `git`, `gh`, `docker`, `make`, `npm`, `uv` stayed in force and were removed. After removal a `git commit` took 752 ms to decide, the check at work | B.3c |
| Delegation timeout (exit 124 reaches the caller) | ✅ **2026-11-27** — verified with a fake opencode in callm's tests and through `delegate.sh`; no real timeout observed yet | B.6 |
| `builder` / `orchestrator` | ✅ **2026-09-18** — ten builder spawns on another project; worktrees created, merged and cleaned with nothing left behind. One spawn failed (repo did not exist yet) and its task took four | B.7 |
| Briefing contract reduces corrections | ⬜ **claim, not measurement** — added 2026-09-18; measure with `extract-defects.py` over the next sessions | B.7 |
| Penpot failure modes #1–#7 | ✅ measured on a real file | B.8 |
| Penpot failure mode #8 | ⬜ reported, probe written, never run | B.8 |
| `verifyPersistence.js` `storage` survival | ⬜ unmeasured — run parts A and B back to back | B.8 |
| `uninstall.sh` | ✅ **2026-12-11** — full install, reinstall and uninstall cycle in a throwaway home | B.9 |

✅ proven · ⚠️ currently failing · ⬜ wired but never exercised · ❌ known broken

**Write your verdict next to the step** when you run one of the ⬜ rows — date and outcome, one line.
The next `/document` reads this file before regenerating and carries your verdicts into this table.

---

## D. Reading the traces

| Trace | Written by | What it tells you |
|---|---|---|
| `/tmp/cs-check/parity-*.txt` | §A.1 | Left column empty = install ran. Right column beyond `penpot-*` = unversioned artifacts. |
| `/tmp/cs-check/rule-accessibility.txt` | §B.3b | 1, 1, 0 = the rule loads on interface files only. 0 everywhere = untrusted folder, or a link instead of a copy (§A.1). |
| `/tmp/cs-check/catalog-link.txt` | §A.2 | The repo's `claude/config/callm-catalog.yaml` = linked. Any other path = a plain file: reconcile, then re-run `./install.sh`. |
| `/tmp/cs-check/project-journal.txt` | §A.5b | Two paths, project first; counts one higher than §A.5; `failed delegations : 1`. |
| `/tmp/cs-check/callm-check.txt` | §A.2 | Each flagged line names a missing key or a model opencode no longer lists. |
| `~/.local/state/callm/runs.jsonl` | callm, one line per call | `status` ok · tool_use · truncated · timeout · error, with `error` saying why. `caller` tells delegate from sparring lines; `session` groups a sparring session. `cost: null` with `billing: subscription` is normal. |
| `~/.claude/.claude-setup-manifest` | `install.sh` | TSV `target⇥source⇥timestamp`. The uninstall contract: only these entries, only if untouched. |
| Penpot script JSON | `execute_code` | `reason: "mixed-range"` = a sample was rejected, not a value read. `baselineLost: true` = part A's baseline did not reach part B. |

**Why `cost` is null on a successful delegation.** opencode-go is a flat subscription, so callm
reports `billing: subscription` and no price, even though opencode computes one. Tokens are still
real: they come from `opencode session export <session_id>`. For an API call, a null cost means the
model is missing from the vendored LiteLLM price table; refresh it with callm's
`scripts/refresh_pricing.py`.

**When a delegation reports an error.** Read the `error` field first. `Model unavailable` or
"hosted outside Europe and the United States" is the account or the catalog, not the task.
`read_only violated` means an `oc-*` partner changed a file. "opencode worked in …, not in …" means
opencode worked in another directory than the one asked, which callm refuses to report as success.

---

*Owned and regenerated by `/document`. `reference.md` records **that** a path can only be verified by
hand; this file records **how**.*
