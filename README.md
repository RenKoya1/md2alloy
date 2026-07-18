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
| 1 | Ingest | Claude (reads docs, optionally code) | `<out>/corpus.md` |
| 2 | Extract requirements | Claude | `requirements.json` (RFC 2119, typed) |
| 3 | Render spec | Claude | `SPEC.md` |
| 4 | Model summary | Claude | `model.md` (state / actors / operations) |
| 5 | Generate Alloy | Claude | `<Name>.als` (sigs, facts, preds, one `assert`+`check` per formalizable requirement) |
| 6 | Check & repair | `scripts/alloy-exec.sh` + Claude | `alloycheck.json` + counterexample files |
| 7 | Round-trip review | Claude (fresh subagent, sees only the `.als`) | `review.json` |
| 8 | Report | Claude | `REPORT.md` |

`<out>` is `./alloy-specs/<name>/` in whatever project you run the skill from.
A tiny generic model to smoke-test the toolchain lives at `examples/toy.als`.

Result semantics (stage 6):

- `check` → **UNSAT = assertion holds** within scope (PASS); **SAT = counterexample** (FAIL — either the model, the docs, or the implementation design is wrong; the counterexample instance says which).
- `run` → SAT = model is consistent / non-vacuous (PASS); UNSAT = vacuous model (FAIL).

Broken or unfaithful assertions are kept with `-- BROKEN:` / `-- MISMATCH:`
comments, never silently deleted.

## Install (use it on YOUR own repo)

The pipeline is a self-contained Claude Code skill (`skills/md2alloy/`). Two ways
to make it available in your projects — pick either or both. Both need a JRE
(Java 17+) and `curl` or `gh`; the Alloy jar is fetched on first run.

**A — Personal skill (available in every project):**
```bash
git clone https://github.com/RenKoya1/md2alloy && cd md2alloy
./install.sh                  # copies skills/md2alloy → ~/.claude/skills + fetches the Alloy jar
# restart Claude Code
```

**B — Plugin (official `/plugin` install, share with your team):** this repo is
also a self-contained Claude Code plugin marketplace (`.claude-plugin/marketplace.json`
+ `plugin.json`). In Claude Code:
```
/plugin marketplace add RenKoya1/md2alloy
/plugin install md2alloy@md2alloy
```
(CLI equivalents: `claude plugin marketplace add RenKoya1/md2alloy` then
`claude plugin install md2alloy@md2alloy`.) The Alloy jar is fetched into the
plugin dir on first run.

## Run it (from your own project)

- Installed as a **plugin** → invoke `/md2alloy:md2alloy` (plugin skills are
  namespaced `plugin:skill`).
- Installed as a **personal skill** (option A) → invoke `/md2alloy`.

```
/md2alloy:md2alloy <name> <path/to/your/docs...> [path/to/relevant/code...]
```
Claude runs stages 1–8 and writes everything to **`./alloy-specs/<name>/`** in
your project (not into the skill). Re-runs update in place unless you ask for a
fresh pass.

## Manual check of any model

```bash
skills/md2alloy/scripts/fetch-alloy.sh                      # once
skills/md2alloy/scripts/alloy-exec.sh path/to/Model.als     # runs every check/run
node skills/md2alloy/scripts/summarize-receipt.mjs path/to/Model/receipt.json
```

## What this is (and isn't)

Alloy checks the **model derived from your docs**, not your source code.
It finds design-level contradictions, missing constraints, and
counterexample scenarios (races, privilege escalation paths, accounting
violations) within a bounded scope. Faithfulness to the actual implementation
is handled by (a) letting stage 1 ingest code alongside docs and (b) the
stage 7 round-trip review — but a green check is bounded-scope evidence,
not a proof of the code.
