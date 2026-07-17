---
name: md2alloy
description: Turn markdown docs (+ optionally code) into an RFC 2119 spec and a machine-checked Alloy 6 model, then verify it headlessly and report counterexamples. Use when user says /md2alloy, "formalize X in Alloy", "verify spec of X", "形式検証", "仕様をAlloyで".
---

# md2alloy pipeline

Args: `/md2alloy <name> <doc-or-code paths...>`. All artifacts go to
`outputs/<name>/` in this repo. Run the stages IN ORDER; each stage's artifact
is the next stage's only input (plus the corpus). If artifacts already exist,
update incrementally.

Prereq: `.alloy/alloy.jar` exists (else run `bin/fetch-alloy.sh`).

## Stage 1 — Ingest → `corpus.md`

Read every given path. Concatenate into `corpus.md` with `## SOURCE: <path>`
headers. For code files, include the relevant excerpts (signatures, guards,
state fields, transitions), not whole files. Docs are authoritative for
*intent*; code is authoritative for *behavior* — when they disagree, record
both and flag the conflict inline with `> CONFLICT:`.

## Stage 2 — Extract requirements → `requirements.json`

Extract every normative behavior as an RFC 2119 requirement conforming to
`schema/requirements.schema.json`. Rules:

- One atomic, self-contained statement per requirement (no "and also").
- Deduplicate across sources; keep the strongest level.
- `formalizable: false` for perf/UX/deploy/procedural items — they still go in
  the spec, but get no Alloy assertion.
- Every requirement carries a verbatim `source.quote`.

Validate mentally against the schema (ids `REQ-001`…, sequential).

## Stage 3 — Render spec → `SPEC.md`

Render requirements grouped by category. Format per item:
`**REQ-NNN** (LEVEL, category) — statement` + `> source quote`. Unformalizable
items get a `⊘ not formalized:` reason line.

## Stage 4 — Model summary → `model.md`

Distill: **State** (entities + fields + multiplicities), **Actors**,
**Operations** (name, guard, effect), **Invariants** (mapped REQ ids),
**Scope choices** (what is abstracted away and why). This is the design doc
for the Alloy model — small enough to hold in one screen.

## Stage 5 — Generate Alloy → `<Name>.als`

Follow `references/alloy-style.md`. Requirements → model mapping:

- Entities → `sig` (use `var` fields/sigs for mutable state, Alloy 6 temporal).
- Operations → predicates `op_<name>` with guard + effect + frame conditions.
- Each formalizable REQ → one `assert req_NNN_<slug>` + `check req_NNN_<slug> for <scope>`.
- Add at least one `run` showing a sane non-trivial execution (anti-vacuity),
  and one `run` per interesting operation.
- Header comment maps every REQ id → assert name (or `-- NOT FORMALIZED: reason`).

## Stage 6 — Check & repair → `alloycheck.json`

```bash
bin/alloy-exec.sh outputs/<name>/<Name>.als
node bin/summarize-receipt.mjs outputs/<name>/<Name>/receipt.json outputs/<name>/alloycheck.json
```

- Syntax/type error → fix and rerun (no retry limit; these are mechanical).
- `run` UNSAT (vacuous) → the model over-constrains; fix facts before trusting
  any PASS.
- `check` FAIL → read the counterexample `.md`. Decide: (a) model bug → fix
  model; (b) docs/design gap → KEEP the failing check, annotate
  `-- FINDING: <why the counterexample is real>` — findings are the point.
- Max 2 repair attempts per assertion for semantic (non-syntax) issues; then
  mark `-- BROKEN: <reason>` and comment out the check. Never silently delete.

## Stage 7 — Round-trip review → `review.json`

Spawn a FRESH subagent that sees ONLY the `.als` file (not the docs, not
requirements.json). It must restate every `assert` in plain English. Then you
(with requirements.json) judge each: `faithful` | `mismatch` | `too-weak` |
`too-strong`, with one-line rationale. Output:
`[{ "req": "REQ-001", "assert": "...", "restatement": "...", "verdict": "...", "rationale": "..." }]`.
Regenerate mismatched asserts once; re-run stage 6 if any changed.

## Stage 8 — Report → `REPORT.md`

Sections: coverage table (total REQs / formalized / PASS / FAIL / BROKEN),
findings (each FAIL with its counterexample narrative in plain language),
faithfulness summary from review.json, scope caveats. Lead with findings.
