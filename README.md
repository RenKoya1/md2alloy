# md2alloy

Turn markdown documentation into a normative RFC 2119 specification and a
machine-checked **Alloy 6** formal model — driven entirely by **Claude Code**
(no LLM API calls; Claude Code sessions ARE the LLM stages).

Inspired by [NyxFoundation/docs2formalspec](https://github.com/NyxFoundation/docs2formalspec),
which targets Lean 4 via an API pipeline. md2alloy swaps:

- **Lean 4 theorem proving** → **Alloy bounded model finding** (counterexamples
  are concrete instances; no proof authoring needed)
- **Python + Ollama API pipeline** → **Claude Code skill** (each LLM stage is a
  skill-guided step in a session; deterministic stages are shell/node scripts)

## Pipeline

| # | Stage | Actor | Artifact |
|---|-------|-------|----------|
| 1 | Ingest | Claude (reads docs, optionally code) | `outputs/<name>/corpus.md` |
| 2 | Extract requirements | Claude | `requirements.json` (RFC 2119, typed) |
| 3 | Render spec | Claude | `SPEC.md` |
| 4 | Model summary | Claude | `model.md` (state / actors / operations) |
| 5 | Generate Alloy | Claude | `<Name>.als` (sigs, facts, preds, one `assert`+`check` per formalizable requirement) |
| 6 | Check & repair | `bin/alloy-exec.sh` + Claude | `alloycheck.json` + counterexample files |
| 7 | Round-trip review | Claude (fresh subagent, sees only the `.als`) | `review.json` |
| 8 | Report | Claude | `REPORT.md` |

Result semantics (stage 6):

- `check` → **UNSAT = assertion holds** within scope (PASS); **SAT = counterexample** (FAIL — either the model, the docs, or the implementation design is wrong; the counterexample instance says which).
- `run` → SAT = model is consistent / non-vacuous (PASS); UNSAT = vacuous model (FAIL).

Broken or unfaithful assertions are kept with `-- BROKEN:` / `-- MISMATCH:`
comments, never silently deleted.

## Setup

```bash
./bin/fetch-alloy.sh          # downloads org.alloytools.alloy.dist.jar (v6.2.0) into .alloy/
java -version                 # any modern JRE (tested: OpenJDK 23)
```

## Usage (inside Claude Code)

Open this repo (or a repo with this skill installed) in Claude Code:

```
/md2alloy <name> <doc paths or globs...>
```

Claude runs stages 1–8, writing everything under `outputs/<name>/`.
Re-runs are incremental: existing artifacts are updated, not regenerated from
scratch, unless you ask.

Manual check of any model:

```bash
./bin/alloy-exec.sh outputs/<name>/<Name>.als
node bin/summarize-receipt.mjs outputs/<name>/<Name>/receipt.json
```

## What this is (and isn't)

Alloy checks the **model derived from your docs**, not your source code.
It finds design-level contradictions, missing constraints, and
counterexample scenarios (races, privilege escalation paths, accounting
violations) within a bounded scope. Faithfulness to the actual implementation
is handled by (a) letting stage 1 ingest code alongside docs and (b) the
stage 7 round-trip review — but a green check is bounded-scope evidence,
not a proof of the code.
