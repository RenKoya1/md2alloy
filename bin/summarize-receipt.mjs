#!/usr/bin/env node
// Summarize an Alloy exec receipt.json into alloycheck.json.
// Usage: node summarize-receipt.mjs <path/to/receipt.json> [outfile]
//
// Semantics:
//   check + no solution (UNSAT)  -> PASS   (assertion holds within scope)
//   check + solution    (SAT)    -> FAIL   (counterexample found)
//   run   + solution    (SAT)    -> PASS   (model consistent / non-vacuous)
//   run   + no solution (UNSAT)  -> FAIL   (vacuous)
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
  const pass = c.type === "check" ? !sat : sat;
  return {
    name: c.name,
    type: c.type,
    source: c.source,
    sat: sat ? "SAT" : "UNSAT",
    result: pass ? "PASS" : "FAIL",
    ...(c.type === "check" && sat
      ? { counterexample: join(dir, `${c.name}-solution-0.md`) }
      : {}),
  };
});

const summary = {
  file: receiptPath,
  solver: receipt.solver,
  total: commands.length,
  pass: commands.filter((c) => c.result === "PASS").length,
  fail: commands.filter((c) => c.result === "FAIL").length,
  commands,
};

const out = process.argv[3];
const json = JSON.stringify(summary, null, 2);
if (out) writeFileSync(out, json + "\n");
console.log(json);
process.exit(summary.fail > 0 ? 2 : 0);
