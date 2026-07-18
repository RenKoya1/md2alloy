---
name: md2alloy
version: 0.1.0
description: Markdown docs (+ optional code) → RFC 2119 spec → machine-checked Alloy 6 model, verified headlessly with counterexamples. Any repo; outputs to ./alloy-specs/. Use for /md2alloy, "formalize X in Alloy", "verify the spec of X".
---

# md2alloy pipeline (portable)

Args: `/md2alloy <name> <doc-or-code paths...>`. Paths may be anywhere on disk
(the user's own repo). **All artifacts go to `./alloy-specs/<name>/` in the
user's current working directory** — never inside this skill's own folder.

## Resolve the skill's tools (do this first)

This skill ships its own scripts. Resolve `SKILL_DIR` to the directory holding
THIS `SKILL.md`, then call scripts by absolute path:

- Running as a **plugin**: `SKILL_DIR="$CLAUDE_PLUGIN_ROOT/skills/md2alloy"`.
- Running as a **personal/project skill**: `SKILL_DIR` is the `skills/md2alloy`
  folder under `~/.claude/` (or the project's `.claude/`). If unsure, find it:
  `SKILL_DIR="$(dirname "$(find ~/.claude "$PWD/.claude" -name SKILL.md -path '*md2alloy*' 2>/dev/null | head -1)")"`.

Ensure the Alloy jar exists (self-healing — safe to run every time):
`"$SKILL_DIR/scripts/fetch-alloy.sh"` (downloads `org.alloytools.alloy.dist.jar`
into `$SKILL_DIR/.alloy/` on first run; no-op after). Requires a JRE (Java 17+)
and `curl` or `gh`.

Set `OUT="./alloy-specs/<name>"` and `mkdir -p "$OUT"`.

## Stage 1 — Ingest → `$OUT/corpus.md`

Read every given path. Concatenate into `corpus.md` with `## SOURCE: <path>`
headers. For code files, include the relevant excerpts (signatures, guards,
state fields, transitions), not whole files. Docs are authoritative for
*intent*; code for *behavior* — on conflict record both and flag `> CONFLICT:`.

## Stage 2 — Extract requirements → `$OUT/requirements.json`

Extract every normative behavior as an RFC 2119 requirement conforming to
`$SKILL_DIR/schema/requirements.schema.json`. Rules:

- One atomic, self-contained statement per requirement (no "and also").
- Deduplicate; keep the strongest level.
- `formalizable: false` for perf/UX/deploy/procedural items (still in the spec,
  no Alloy assertion).
- Every requirement carries a verbatim `source.quote`. Ids `REQ-001…` sequential.

## Stage 3 — Render spec → `$OUT/SPEC.md`

Requirements grouped by category. Per item:
`**REQ-NNN** (LEVEL, category) — statement` + `> source quote`. Unformalizable
items get a `⊘ not formalized:` reason.

## Stage 4 — Model summary → `$OUT/model.md`

Distill: **State** (entities + fields + multiplicities), **Actors**,
**Operations** (name, guard, effect), **Invariants** (mapped REQ ids), **Scope
choices** (what is abstracted away and why). One screen.

## Stage 5 — Generate Alloy → `$OUT/<Name>.als`

Follow `$SKILL_DIR/references/alloy-style.md`. Mapping:

- Entities → `sig` (`var` fields/sigs for mutable state, Alloy 6 temporal).
- Operations → predicates `op_<name>` with guard + effect + frame conditions.
- Each formalizable REQ → one `assert req_NNN_<slug>` + `check req_NNN_<slug> for <scope>`.
- ≥1 `run` proving a sane non-trivial execution (anti-vacuity) + one per
  interesting operation.
- Header comment maps every REQ id → assert name (or `-- NOT FORMALIZED: reason`).
- For a differential model (guard load-bearing / reproduce a bug), model both
  the correct and the broken path — see alloy-style.md.

## Stage 6 — Check & repair → `$OUT/alloycheck.json`

```bash
"$SKILL_DIR/scripts/alloy-exec.sh" "$OUT/<Name>.als"
node "$SKILL_DIR/scripts/summarize-receipt.mjs" "$OUT/<Name>/receipt.json" "$OUT/alloycheck.json"
```

Per-command result (in `alloycheck.json`): `check` UNSAT = **PASS** (holds in
scope); `check` SAT = **FAIL** (counterexample in
`$OUT/<Name>/<assert>-solution-0.md`); `run` SAT = **PASS** (non-vacuous); `run`
UNSAT = **VACUOUS** (NOT a counterexample — the model is over-constrained, so
your PASSes may be vacuous). The summary keeps `checks{passed,failed}` and
`runs{ok,vacuous}` separate and sets `ok`; the script exits **2** on any check
FAIL, **3** when checks all pass but a run is VACUOUS, **0** when clean. Treat a
VACUOUS run as a model-health bug to fix before trusting any PASS — a different
response than a check FAIL. Repair:

- Syntax/type error → fix and rerun (mechanical, no retry limit). `open` is a
  reserved word — name predicates `openX`.
- `run` UNSAT (vacuous) → over-constrained; fix facts before trusting any PASS.
- `check` FAIL → read the counterexample. Model bug → fix model. Docs/design
  gap → KEEP the failing check, annotate `-- FINDING: <why real>`.
- Bounded-Int overflow can masquerade as a violation (e.g. balance wraps past
  the bitwidth); widen `for N but K Int` or scope the assert to the correct
  configuration. Don't mask a real bug this way.
- Max 2 semantic repair attempts per assert, then `-- BROKEN: <reason>` + comment
  out the check. Never silently delete.

## Stage 7 — Round-trip review → `$OUT/review.json`

Spawn a FRESH subagent that sees ONLY the `.als` (not the docs/requirements). It
restates every `assert` in plain English, ignoring comments. Then you (with
requirements.json) judge each `faithful | mismatch | too-weak | too-strong` with
a one-line rationale. Regenerate mismatched asserts once; rerun stage 6 if changed.

## Stage 8 — Report → `$OUT/REPORT.md`

Lead with findings. Sections: coverage table (REQs / formalized / PASS / FAIL /
BROKEN), each FAIL's counterexample in plain language, faithfulness summary,
scope caveats.

A full worked end-to-end (a tiny doc → requirements → `.als` → result) lives in
`$SKILL_DIR/references/worked-example.md` — read it once if the target shape of
any stage is unclear.

## Troubleshooting

- **`java: command not found` / jar won't run** — the Alloy analyzer is a Java app;
  install a JRE 17+ (`brew install openjdk@17`, `apt install default-jre`). The jar
  auto-fetches; the JVM does not.
- **`fetch-alloy.sh` fails** — it tries `curl` then `gh`; ensure one is online/authed.
  The jar lands in `$SKILL_DIR/.alloy/alloy.jar` (delete it to force a re-fetch).
- **"Alloy refuses to write into a non-empty output dir"** — `alloy-exec.sh` clears
  `<Model>/` before each run; if a stale dir survives, `rm -rf <Model>/` and rerun.
- **A `check` FAILs unexpectedly** — usually a *model* under-specification, not a
  target bug. Read the counterexample, then `references/alloy-style.md` (reserved
  words, `x -> none` no-op clear, singleton-field join, omitted-synchronization
  false positive). Verify a concurrency counterexample against the code's real
  ordering before reporting it.
- **`summarize-receipt.mjs` exit codes** — `2` = a check FAILed (a real counterexample
  to act on), `3` = all checks pass but a `run` is VACUOUS (model over-constrained —
  fix before trusting PASSes), `0` = clean. A `warnings` field / stderr hint flags
  Alloy's own warnings (an "irrelevant/redundant" one usually = the `x -> none` bug).
- **Reserved-word lint warning** — `alloy-exec.sh` flags a `sig`/`pred`/`fun`/`fact`
  named after an Alloy keyword (parse-errors); rename it (`check` → `checkClaim`, …).
