# Worked example — a tiny doc through all stages

A complete, generic run so the target shape of each artifact is concrete. Domain:
a bank "Account Withdrawal Policy". Read this once if any stage's output is unclear.

## Input (stage 1) — the doc the user points at

> `docs/withdrawal-policy.md`:
> - An account balance MUST never go negative (no overdraft).
> - A frozen account MUST NOT be debited.
> - Withdrawals are logged. *(non-normative operational note)*

## `requirements.json` (stage 2) — conforms to `schema/requirements.schema.json`

```json
{
  "name": "withdrawal-policy",
  "sources": ["docs/withdrawal-policy.md"],
  "requirements": [
    { "id": "REQ-001", "level": "MUST", "statement": "An account balance must never go negative.",
      "source": { "file": "withdrawal-policy.md", "quote": "balance MUST never go negative (no overdraft)" },
      "category": "invariant", "formalizable": true },
    { "id": "REQ-002", "level": "MUST NOT", "statement": "A frozen account must not be debited.",
      "source": { "file": "withdrawal-policy.md", "quote": "A frozen account MUST NOT be debited" },
      "category": "transition", "formalizable": true },
    { "id": "REQ-003", "level": "MUST", "statement": "Withdrawals are logged.",
      "source": { "file": "withdrawal-policy.md", "quote": "Withdrawals are logged" },
      "category": "state", "formalizable": false,
      "notes": "Logging/observability — not an Alloy-checkable state property." }
  ]
}
```

## `SPEC.md` (stage 3) — one line per requirement

```
- **REQ-001** (MUST, invariant) — an account balance never goes negative.
  > "balance MUST never go negative (no overdraft)"
- **REQ-002** (MUST NOT, transition) — a frozen account is never debited.
  > "A frozen account MUST NOT be debited"
- **REQ-003** ⊘ not formalized: logging is operational, not a state property.
```

## `model.md` (stage 4) — the distilled shape

State: `Account { bank: one Bank (static), var balance: one Int }`, `var sig Frozen in Account`.
Op: `op_withdraw[a]` — guard `a not in Frozen and balance > 0`; effect `balance -= 1`; frame the rest.
Invariant REQ-001 → `req_001_no_overdraft`; REQ-002 is encoded as the `a not in Frozen` guard.

## `WithdrawalPolicy.als` (stage 5) — see `alloy-style.md` for the idioms

```alloy
// WithdrawalPolicy.als  (no `module` line — a hyphenated name would parse-error)
sig Bank {}
sig Account { bank: one Bank, var balance: one Int }
var sig Frozen in Account {}

pred op_withdraw[a: Account] {
  a not in Frozen                                // REQ-002 guard
  gt[a.balance, 0]                               // REQ-001 guard
  a.balance' = minus[a.balance, 1]               // effect
  all o: Account - a | o.balance' = o.balance    // frame
  Frozen' = Frozen
}
pred stutter { balance' = balance and Frozen' = Frozen }
fact init   { all a: Account | gte[a.balance, 0] }
fact traces { always { stutter or some a: Account | op_withdraw[a] } }

assert req_001_no_overdraft { always all a: Account | gte[a.balance, 0] }
check req_001_no_overdraft for 4 but 5 Int, 10 steps

run sane { eventually some a: Account | op_withdraw[a] } for 4 but 5 Int, 10 steps
```

## Result (stage 6) — `alloycheck.json`

```
check req_001_no_overdraft  → UNSAT → PASS   (the guards hold the invariant in scope)
run   sane                  → SAT   → PASS   (non-vacuous: a withdrawal can fire)
```

`checks: { passed: 1, failed: 0 }`, `runs: { ok: 1, vacuous: 0 }`, exit `0`.

## Round-trip review (stage 7) + Report (stage 8)

A fresh subagent, seeing only the `.als`, restates `req_001_no_overdraft` as "in every state
every account's balance is ≥ 0" → `faithful`. `REPORT.md` leads with: REQ-001 PASS (guarded
withdraw keeps balance ≥ 0 within scope 4/5-Int/10-steps), REQ-002 realized as the `not Frozen`
guard, REQ-003 not formalized (logging). Scope caveat: bounded — a PASS is evidence, not a proof.

## Try a FAIL

Delete the `gt[a.balance, 0]` guard and rerun: `check` flips to **SAT** and
`req_001_no_overdraft-solution-0.md` shows a trace where `balance` reaches −1 — the concrete
counterexample proving the guard is load-bearing.
