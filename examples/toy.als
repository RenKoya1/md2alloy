// Smoke-test model: exercises PASS (check UNSAT), FAIL (check SAT), run SAT.
sig Workspace {}
sig Account { owner: set Workspace }

pred someShared { some a: Account | #a.owner > 1 }

assert singleOwnerNotShared {
  (all a: Account | #a.owner = 1) implies not someShared
}
check singleOwnerNotShared for 4

// intentionally falsifiable — produces a counterexample
assert allOwned { all a: Account | some a.owner }
check allOwned for 4

run someShared for 4
