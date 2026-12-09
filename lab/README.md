# Lab: Deterministic Agile Policy Gates (`backlog-rank`, `capacity-plan`, `done-gate`)

**Estimated time:** 5 minutes

## Goal

Fix three policy-audit gate functions in `starter/src/lib.rs` (a self-contained stdlib-only Rust lab exercising the same `backlog-rank`, `capacity-plan`, and `done-gate` policies as the repository crates) so AI-proposed scores, sprint plans, and completion claims are governed by deterministic rules.

## Starter Failure

Run the verification script before editing:

```sh
./check.sh
```

It fails on three planted policy defects:
1. `backlog_rank::compare` sorts by raw `value` instead of value-per-effort (`value / effort`), tie-broken by `risk` descending then `id` ascending.
2. `capacity_plan::plan` silently drops items that do not fit into any sprint instead of recording them in `Plan::overflow`.
3. `done_gate::evaluate` reports `Verdict::Done` on an empty check list instead of refusing with `Verdict::Empty`.

## Steps

1. Inspect the failing policy tests in `starter/tests/gates.rs` (do not edit `starter/Cargo.toml` or `starter/tests/gates.rs`; `./check.sh` verifies their SHA-256 digests before grading).
2. In `starter/src/lib.rs`:
   - Update `backlog_rank::compare` to order by `value / effort` descending using exact integer cross-multiplication (no floating-point rounding), tie-broken by higher `risk`, then ascending `id`.
   - Update `capacity_plan::plan` so any item that fits no sprint is recorded in `Plan::overflow` (work conservation).
   - Update `done_gate::evaluate` so an empty `checks` slice returns `Verdict::Empty` (anti-vacuity).
3. Run `cd starter && cargo test --offline` to confirm all 10 policy-gate tests pass.

## Verification

Run the lab check from the lab directory (or `sh lab/check.sh` from the repo root):

```sh
./check.sh
```

Success prints `LAB OK` with 10 passing policy-gate tests and exits `0`. (Maintainers running from a full repository checkout where `lab/solution/` exists can also run `sh lab/check.sh --self-test`; the learner container intentionally omits `solution/`.)
