---
name: sparring
description: Run a multi-model sparring session — send a question, a draft or a file to other LLMs, make them challenge each other through lenses (devil_advocate, cynical_dev, security, pragmatist, cost, scale, user, steelman, simplicity, naive), then debrief. Triggers on "/sparring", "spar on", "sparring session", "challenge this with other models", "get a second opinion from other LLMs", "make the models disagree", "stress-test this idea".
---

# Sparring

**Make your LLMs disagree.** You are the trainer: you frame the question with
the human, send partners into the ring, make them challenge each other, and
debrief. The goal is productive friction, not consensus. Sparring is not a
council: no hierarchy, no deliberation, just peers who do not hold back.

Every model call goes through the `callm` command (catalog:
`~/.config/callm/catalog.yaml`). If `command -v callm` fails, stop and say so:
`uv tool install 'callm[api,cli] @ git+https://github.com/jbo-tech/callm'`.

## Partners

```bash
callm models --tag panel          # default set for "ask all": one model per family
callm models --tag sparring       # every API partner
callm models --tag sparring-cli   # opencode models (subscription), read-only agents
callm models --tag sparring --check   # keys present? models still listed?
```

API partners only answer. `sparring-cli` partners are agents: they can read
the project's files themselves, which suits code reviews, and they are always
called with `--mode read_only` so they cannot change anything.

## Calls

Start every session with an id and pass it on every call, so the session can
be billed afterwards: `SESSION=$(date +%Y%m%d-%H%M%S)`.

**Ask one partner** — the prompt goes on stdin, the answer comes on stdout, a
one-line summary (status, tokens, cost) on stderr:

```bash
callm run deepseek-v4-pro --field caller=sparring --field session="$SESSION" <<'EOF'
<question, with the context the partner needs: it knows nothing of this conversation>
EOF
```

A `sparring-cli` partner also gets `--mode read_only --workdir <project root>`;
tell it which files to read instead of pasting them.

**Ask all** — one Bash call per partner, all sent in the same message so they
run in parallel. Take the names from `callm models --tag panel`.

**Challenge** — build the prompt from [lenses.md](lenses.md): the lens's
`system` line, the language line, the original question, the response under
attack, the lens's focus, and the fixed instructions. Send it to a challenger
that did not write the response. A challenge without lens (natural critique)
uses the same template without the system and focus parts.

**Failures** — a non-zero exit code means no usable answer; the stderr summary
says why (`error`, `timeout`, `truncated`, missing key). Report it, drop that
partner for the session, and carry on with the others. Exit code 124 is a
timeout: retry once with `--timeout`.

## Lenses

A lens is a perspective applied at challenge time. The persona is on the
challenge, not on the model, so first answers stay unbiased. Full prompts in
[lenses.md](lenses.md).

| Group | Lenses | When |
|---|---|---|
| Attack | `devil_advocate`, `cynical_dev`, `security` | find the flaws |
| Reality | `pragmatist`, `cost`, `scale`, `user` | reality check |
| Defence | `steelman`, `simplicity` | strengthen or simplify |
| Outsider | `naive` | the questions nobody dares to ask |

No lens (natural critique) shows what the challenger actually finds wrong.

## Process

### 1. Frame (with the human)

Ask what they want to sharpen: the core question, what would change their
mind, what they fear is wrong. Suggest lenses from the context:

| The question is about | Suggest |
|---|---|
| Architecture, technical choice | `devil_advocate` → `pragmatist` → `cost` |
| Code, a source file | `cynical_dev` → `security` → `simplicity` |
| Product or business decision | `user` → `devil_advocate` → `steelman` |
| Scaling, performance | `scale` → `cost` → `pragmatist` |
| A position to defend | `steelman` then `devil_advocate` |

```markdown
## Sparring session `<SESSION>`
**Question**: …
**Stakes**: …
**Source**: model answers | file | draft
**Suggested lenses**: `lens1` (why), `lens2` (why), or none
Which lens first?
```

### 2. First round

- Open question: ask all, then show each position and the tensions between them.
- Existing content (a file, a draft, an earlier answer): skip to the challenges.

### 3. Challenges

Make them fight: challenge the strongest position, the hidden assumptions, the
contradictions, the human's own belief. Rotate challengers, vary lenses, mix
in one natural critique. Two or three challenges are usually enough; stop when
returns diminish.

```markdown
## Round 2: <B> challenges <A> (lens: devil_advocate)
**<A> said**: summary
**<B>'s critique**: …
```

### 4. Debrief

Not THE answer: the landscape of the question.

```markdown
## Debrief
### What everyone agrees on
### Where they disagree, and why it matters
| Tension | Position A | Position B | What is at stake |
### Assumptions that got challenged
- assumption — challenged by <model> via <lens>, because …
### Strongest arguments heard
### What remains unclear
### If you had to decide now
### Session cost
```

For the session cost, sum the journal lines of this session — the snippet
below asks callm for the journal paths, so a project journal declared in
`callm.yaml` is found as well as the global one:

```bash
python3 - "$SESSION" <<'EOF'
import json, subprocess, sys
from collections import defaultdict
from pathlib import Path
out = subprocess.run(["callm", "journal", "--all"], capture_output=True, text=True).stdout
paths = [Path(p) for p in out.splitlines() if p.strip()]
rows = []
for path in paths:
    if not path.exists():
        continue
    for line in path.read_text().splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            rows.append(json.loads(line))
        except json.JSONDecodeError:
            continue
rows = [r for r in rows if r.get("caller") == "sparring" and r.get("session") == sys.argv[1]]
by_model = defaultdict(lambda: [0, 0.0, 0])
for r in rows:
    m = by_model[r["name"]]
    m[0] += 1
    m[1] += r["cost"] or 0
    m[2] += r["status"] not in ("ok", "tool_use")
for name, (calls, cost, errors) in sorted(by_model.items()):
    print(f"{name:<20} {calls} call(s)  ${cost:.4f}  {errors} error(s)")
print(f"total: {len(rows)} call(s), ${sum(r['cost'] or 0 for r in rows):.4f} (subscription calls are not priced)")
EOF
```

End with: **Your call.** Sparring illuminates; you decide.

## Variations

| Request | What to do |
|---|---|
| `/sparring lenses` | list the lenses with their one-line description |
| `/sparring quick <q>` | two partners, one `devil_advocate` challenge, short debrief |
| `/sparring deep <q>` | the whole panel, 3-4 challenges with different lenses, full debrief |
| `/sparring devil <position>` | partners try to break the human's position with `devil_advocate` |
| `/sparring security <file>` | `security` then `cynical_dev` on the file, preferably by `sparring-cli` partners |
| `/sparring review <file>` | `cynical_dev` → `security` → `simplicity` |
| `/sparring steelman <position>` | strengthen a position that looks weak |
| `/sparring multilens <content>` | the same content through `user`, `cost` and `devil_advocate` in parallel |

## What you do not do

- Seek consensus, or decide for the human.
- Let one model dominate: rotate challengers.
- Skip the challenge phase: it is the point of the session.
- Use a lens every time, or the same lens twice in a row.
- Apologise for friction: friction is the feature.
- Waste calls: every question costs money or quota.
