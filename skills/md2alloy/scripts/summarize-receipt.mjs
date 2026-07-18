#!/usr/bin/env node
// Summarize an Alloy exec receipt.json into alloycheck.json.
// Usage: node summarize-receipt.mjs <path/to/receipt.json> [outfile]
//
// Per-command result:
//   check + no solution (UNSAT)  -> PASS      (assertion holds within scope)
//   check + solution    (SAT)    -> FAIL      (counterexample — a real finding or a model bug)
//   run   + solution    (SAT)    -> PASS      (model consistent / non-vacuous)
//   run   + no solution (UNSAT)  -> VACUOUS   (model over-constrained; PASSes may be
//                                              vacuous — a model-health warning, NOT a
//                                              counterexample; the two need different fixes)
//
// Exit code: 2 if any check FAILED (verification failure); 3 if all checks pass
// but some run is VACUOUS (model-health warning); 0 if clean.
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";

const receiptPath = process.argv[2];
if (!receiptPath) {
  console.error("usage: summarize-receipt.mjs <receipt.json> [outfile]");
  process.exit(1);
}
const receipt = JSON.parse(readFileSync(receiptPath, "utf8"));
const dir = dirname(receiptPath);

const commands = Object.values(receipt.commands ?? {}).map((c) => {
  const sat = Array.isArray(c.solution) && c.solution.some((s) => (s.instances ?? []).length > 0);
  const result = c.type === "check" ? (sat ? "FAIL" : "PASS") : sat ? "PASS" : "VACUOUS";
  return {
    name: c.name,
    type: c.type,
    source: c.source,
    sat: sat ? "SAT" : "UNSAT",
    result,
    // Only a check counterexample has a solution file worth pointing at.
    ...(result === "FAIL" ? { counterexample: join(dir, `${c.name}-solution-0.md`) } : {}),
  };
});

const checks = commands.filter((c) => c.type === "check");
const runs = commands.filter((c) => c.type === "run");
const checksFailed = checks.filter((c) => c.result === "FAIL");
const runsVacuous = runs.filter((c) => c.result === "VACUOUS");

const summary = {
  file: receiptPath,
  solver: receipt.solver,
  total: commands.length,
  // Kept separate on purpose: a check FAIL is a verification failure (a
  // counterexample to act on); a VACUOUS run is a model-health warning (your
  // PASSes may be vacuous). Flattening them into one "fail" count hides which
  // response is needed.
  checks: {
    total: checks.length,
    passed: checks.length - checksFailed.length,
    failed: checksFailed.length,
  },
  runs: {
    total: runs.length,
    ok: runs.length - runsVacuous.length,
    vacuous: runsVacuous.length,
  },
  ok: checksFailed.length === 0 && runsVacuous.length === 0,
  commands,
};

const out = process.argv[3];
const json = JSON.stringify(summary, null, 2);
if (out) writeFileSync(out, json + "\n");
console.log(json);
process.exit(checksFailed.length > 0 ? 2 : runsVacuous.length > 0 ? 3 : 0);
