# Lab: Deterministic Agile Policy Gates (`backlog-rank`, `capacity-plan`, `done-gate`)

**Estimated time:** 5 minutes

## Goal

Fix three policy-audit gate functions in `starter/src/lib.rs` (wrapping the repo's `backlog-rank`, `capacity-plan`, and `done-gate` crates) so AI-proposed scores, sprint plans, and completion claims are governed by deterministic contracts.

## Starter Failure

Run the verification script before editing:

```sh
./check.sh
```

It fails on three planted policy defects:
1. `backlog_rank::compare` sorts by raw `value` instead of value-per-effort (`value / effort`), tie-broken by `risk` then `id`.
2. `capacity_plan::plan` silently drops items that do not fit into any sprint instead of recording them in `Plan::overflow`.
3. `done_gate::evaluate` reports `Verdict::Done` on an empty check list instead of refusing with `Verdict::Empty`.

## Steps

1. Inspect the failing policy tests in `starter/tests/gates.rs`.
2. In `starter/src/lib.rs`:
   - Update `backlog_rank::compare` to compare `u64::from(b.value) * u64::from(a.effort)` against `u64::from(a.value) * u64::from(b.effort)`, then `b.risk.cmp(&a.risk)`, then `a.id.cmp(&b.id)`.
   - Update `capacity_plan::plan` so any item that fits no sprint is pushed to `out.overflow` (work conservation).
   - Update `done_gate::evaluate` so an empty `checks` slice returns `Verdict::Empty` (anti-vacuity).
3. Run `cd starter && cargo test --offline` to confirm all 9 policy tests pass.

## Verification

Run the lab check from the lab directory (or `sh lab/check.sh` from the repo root):

```sh
./check.sh
```

Success prints `LAB OK` with 9 passing policy-gate tests and exits `0`.
