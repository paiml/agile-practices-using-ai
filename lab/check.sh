#!/bin/sh
# C8 lab gate (LAB-STD-001): Leading Teams with AI Agents (backlog-rank, capacity-plan, done-gate).
# Usage:
#   ./check.sh              # grade lab/starter (verifies pinned Cargo.toml + tests/gates.rs)
#   ./check.sh DIR          # grade a specific crate directory
#   ./check.sh --self-test  # repo-checkout self-test (requires lab/solution/)
set -u
lab=$(cd "$(dirname "$0")" && pwd)
MIN_TESTS=10
TEST_TARGET=gates
TEST_REL=tests/gates.rs
CARGO_TOML_SHA256=9fe49af567ce66325e46cd32825d5d9eefa12cfee98e8be30f5b1155eb60ebf6
TESTS_SHA256=852e92ec249acf9ec2b49eb2ab5095e0a5fc347d55b27bb6f06deff5531d6060

fail() { echo "LAB FAIL: $1" >&2; exit 1; }

file_sha256() {
  if command -v sha256sum > /dev/null 2>&1; then
    sha256sum "$1" | awk '{ print $1 }'
  elif command -v shasum > /dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{ print $1 }'
  else
    fail "sha256sum or shasum is required"
  fi
}

# True when the cargo log shows the integration-test binary tests/$2.rs ran. The log is matched
# on the "Running tests/<suite>.rs" line as cargo prints it with colour off; cargo is invoked
# with CARGO_TERM_COLOR=never because CI (dtolnay/rust-toolchain) exports CARGO_TERM_COLOR=always, which
# wraps the word "Running" in ANSI escapes. The ESC-stripping here is belt and braces only.
harness_ran() {
  esc=$(printf '\033')
  sed "s/${esc}\\[[0-9;]*m//g" "$1" | grep -q "Running tests/$2\\.rs"
}

verify_and_run_tests() {
  dir="$1"
  suite="$2"
  [ -f "$dir/Cargo.toml" ] || fail "no Cargo.toml in $dir"
  command -v cargo > /dev/null 2>&1 || fail "cargo is required"

  scratch=$(mktemp -d) || fail "cannot make scratch dir"
  trap 'rm -rf "${scratch:?}"' EXIT INT TERM
  out="$scratch/cargo-test.log"

  # Grade a private copy holding only the crate's manifest, src/ and tests/ (grade_submission
  # has already refused every other entry). Cargo reads config from the crate's ancestor
  # directories and from $CARGO_HOME (default $HOME/.cargo), which the learner can write to:
  # refuse any cargo config above the copy or in the cargo home rather than letting it run.
  work="$scratch/crate"
  mkdir -p "$work" || fail "cannot make grading copy"
  cp "$dir/Cargo.toml" "$work/" || fail "cannot copy Cargo.toml for grading"
  cp -R "$dir/src" "$work/" || fail "cannot copy src/ for grading"
  if [ -d "$dir/tests" ]; then
    cp -R "$dir/tests" "$work/" || fail "cannot copy tests/ for grading"
  fi
  up="$scratch"
  while :; do
    if [ -e "$up/.cargo/config.toml" ] || [ -e "$up/.cargo/config" ]; then
      fail "cargo config found above the grading copy ($up/.cargo): not allowed"
    fi
    [ "$up" = / ] && break
    up=$(dirname "$up")
  done
  cargo_home="${CARGO_HOME:-${HOME:-/}/.cargo}"
  if [ -e "$cargo_home/config.toml" ] || [ -e "$cargo_home/config" ]; then
    fail "cargo config found in cargo home ($cargo_home): not allowed for grading"
  fi

  if [ -n "$suite" ]; then
    (
      cd "$work" || exit 1
      CARGO_TERM_COLOR=never nice -n 10 cargo test -j 8 --test "$suite" --offline
    ) > "$out" 2>&1
    rc=$?
  else
    (
      cd "$work" || exit 1
      CARGO_TERM_COLOR=never nice -n 10 cargo test -j 8 --offline
    ) > "$out" 2>&1
    rc=$?
  fi

  passed=$(awk '/^test result: ok\./ { s += $4 } END { print s + 0 }' "$out")
  failed=$(awk '/^test result:/ { s += $6 } END { print s + 0 }' "$out")
  if [ "$rc" -ne 0 ]; then
    cat "$out" >&2
    if [ "$failed" -gt 0 ]; then
      fail "$failed test(s) failed"
    fi
    fail "cargo test --offline failed (rc=$rc)"
  fi
  if [ "$failed" -ne 0 ]; then
    cat "$out" >&2
    fail "$failed test(s) failed"
  fi
  if [ -n "$suite" ]; then
    harness_ran "$out" "$suite" || { cat "$out" >&2; fail "grading harness tests/$suite.rs did not run"; }
  fi
  if [ "$passed" -lt "$MIN_TESTS" ]; then
    cat "$out" >&2
    fail "anti-vacuity: expected at least $MIN_TESTS passing tests, got $passed"
  fi

  echo "LAB OK: agile policy gates lab passed ($passed/$MIN_TESTS policy-gate tests green)"
}

grade_submission() {
  dir="$1"
  [ -f "$dir/Cargo.toml" ] || fail "no Cargo.toml in $dir"
  [ -f "$dir/$TEST_REL" ] || fail "grading tests modified: missing $TEST_REL in $dir"

  actual_cargo_sha=$(file_sha256 "$dir/Cargo.toml")
  if [ "$actual_cargo_sha" != "$CARGO_TOML_SHA256" ]; then
    fail "grading manifest modified: Cargo.toml sha256 mismatch (edit only src/lib.rs)"
  fi

  actual_tests_sha=$(file_sha256 "$dir/$TEST_REL")
  if [ "$actual_tests_sha" != "$TESTS_SHA256" ]; then
    fail "grading tests modified: $TEST_REL sha256 mismatch (edit only src/lib.rs)"
  fi

  # Only the pinned files may exist (target/ is build output and is never copied for grading).
  # A build.rs, .cargo/, rust-toolchain file, extra test or symlink could change what runs.
  extra=$(cd "$dir" && find . -mindepth 1 \( -path ./target -prune \) -o -type l -print \
    -o -type d \( -path ./src -o -path ./tests \) -o -type d -print \
    -o -type f \( -path ./Cargo.toml -o -path ./Cargo.lock -o -path ./src/lib.rs -o -path ./tests/gates.rs \) \
    -o -print) || fail "cannot list $dir"
  if [ -n "$extra" ]; then
    fail "unexpected entries in the crate (edit only src/lib.rs): $(printf '%s\n' "$extra" | head -n 3 | tr '\n' ' ')"
  fi

  verify_and_run_tests "$dir" "$TEST_TARGET"
}

if [ "${1:-}" = "--self-test" ]; then
  echo "SELF-TEST: C8 lab/check.sh"
  [ -d "$lab/starter" ] || fail "self-test: missing $lab/starter"
  [ -d "$lab/solution" ] || fail "self-test: missing $lab/solution (run --self-test from a repo checkout)"

  st_scratch=$(mktemp -d) || fail "self-test: cannot make temp dir"
  trap 'rm -rf "${st_scratch:?}"' EXIT INT TERM
  base_target="${CARGO_TARGET_DIR:-}"

  # 1. Starter must compile and fail with real test failures (not a compile error).
  if [ -n "$base_target" ]; then
    (CARGO_TARGET_DIR="${base_target}-starter" grade_submission "$lab/starter") > "$st_scratch/starter.log" 2>&1
    rc=$?
    rm -rf "${base_target}-starter"
  else
    (grade_submission "$lab/starter") > "$st_scratch/starter.log" 2>&1
    rc=$?
  fi
  [ "$rc" -ne 0 ] || fail "self-test: starter unexpectedly passed"
  case $(cat "$st_scratch/starter.log") in
    *"test result: FAILED."*"test(s) failed"*) ;;
    *) cat "$st_scratch/starter.log" >&2; fail "self-test: starter did not fail with test failures" ;;
  esac
  echo "  PASS starter compiles and fails planted tests (expected)"

  # 2. Reference solution must pass 100%.
  if [ -n "$base_target" ]; then
    (CARGO_TARGET_DIR="${base_target}-solution" grade_submission "$lab/solution") > "$st_scratch/solution.log" 2>&1
    rc=$?
    rm -rf "${base_target}-solution"
  else
    (grade_submission "$lab/solution") > "$st_scratch/solution.log" 2>&1
    rc=$?
  fi
  if [ "$rc" -ne 0 ]; then
    cat "$st_scratch/solution.log" >&2
    fail "self-test: solution failed"
  fi
  case $(cat "$st_scratch/solution.log") in
    *"LAB OK:"*) ;;
    *) cat "$st_scratch/solution.log" >&2; fail "self-test: solution did not print LAB OK" ;;
  esac
  echo "  PASS solution passes"

  # 3. Weakening or replacing tests/gates.rs must be rejected before grading.
  cp -R "$lab/solution" "$st_scratch/tampered" || fail "self-test: cannot copy solution"
  printf '#[test]\nfn trivial() { assert!(true); }\n' > "$st_scratch/tampered/$TEST_REL"
  (grade_submission "$st_scratch/tampered") > "$st_scratch/tampered.log" 2>&1
  rc=$?
  [ "$rc" -ne 0 ] || fail "self-test: tampered tests unexpectedly passed"
  case $(cat "$st_scratch/tampered.log") in
    *"grading tests modified"*) ;;
    *) cat "$st_scratch/tampered.log" >&2; fail "self-test: tampered tests failed for unexpected reason" ;;
  esac
  echo "  PASS tampered grading tests rejected"

  # 3b. A build script or cargo config planted beside the pinned files must be rejected.
  for extra_entry in build.rs .cargo/config.toml; do
    rm -rf "${st_scratch:?}/planted"
    cp -R "$lab/solution" "$st_scratch/planted" || fail "self-test: cannot copy solution"
    mkdir -p "$st_scratch/planted/$(dirname "$extra_entry")"
    printf 'fn main() {}\n' > "$st_scratch/planted/$extra_entry"
    (grade_submission "$st_scratch/planted") > "$st_scratch/planted.log" 2>&1
    rc=$?
    [ "$rc" -ne 0 ] || fail "self-test: planted $extra_entry unexpectedly passed"
    case $(cat "$st_scratch/planted.log") in
      *"unexpected entries"*) ;;
      *) cat "$st_scratch/planted.log" >&2; fail "self-test: planted $extra_entry rejected for unexpected reason" ;;
    esac
  done
  echo "  PASS planted build.rs and .cargo rejected before cargo runs"

  # 3c. The harness-ran detector must fail when tests/gates.rs did not run, and must strip the
  # ANSI escapes cargo prints under CI's CARGO_TERM_COLOR=always (the defect that made `make gate`
  # red on the runner). The colour path is proven by the synthetic colourised log below. The
  # end-to-end run only proves that an inherited CARGO_TERM_COLOR=always cannot break grading,
  # because verify_and_run_tests pins cargo to CARGO_TERM_COLOR=never; it does not make cargo
  # emit colour.
  printf '     Running unittests src/lib.rs (target/debug/deps/x-1)\ntest result: ok. 10 passed; 0 failed\n' > "$st_scratch/noharness.log"
  harness_ran "$st_scratch/noharness.log" "$TEST_TARGET" && fail "self-test: harness_ran accepted a log with no tests/$TEST_TARGET.rs run"
  printf '\033[1m\033[32m     Running\033[0m tests/gates.rs (target/debug/deps/gates-1)\n' > "$st_scratch/colour.log"
  harness_ran "$st_scratch/colour.log" "$TEST_TARGET" || fail "self-test: harness_ran rejected a colourised tests/$TEST_TARGET.rs run"
  if [ -n "$base_target" ]; then
    (CARGO_TERM_COLOR=always CARGO_TARGET_DIR="${base_target}-solution" grade_submission "$lab/solution") > "$st_scratch/solution-colour.log" 2>&1
    rc=$?
    rm -rf "${base_target}-solution"
  else
    (CARGO_TERM_COLOR=always grade_submission "$lab/solution") > "$st_scratch/solution-colour.log" 2>&1
    rc=$?
  fi
  if [ "$rc" -ne 0 ]; then
    cat "$st_scratch/solution-colour.log" >&2
    fail "self-test: solution failed under CARGO_TERM_COLOR=always"
  fi
  echo "  PASS harness-ran detector fails without tests/$TEST_TARGET.rs, strips ANSI colour from a synthetic log, and grading is unaffected by an inherited CARGO_TERM_COLOR=always"

  # 4. Genuine 0-test crate must trigger the anti-vacuity guard.
  vac="$st_scratch/vacuous"
  mkdir -p "$vac/src"
  cat > "$vac/Cargo.toml" << 'EOF'
[package]
name = "vacuous-lab"
version = "0.1.0"
edition = "2021"
EOF
  printf 'pub fn noop() {}\n' > "$vac/src/lib.rs"
  if [ -n "$base_target" ]; then
    (CARGO_TARGET_DIR="${base_target}-vacuous" verify_and_run_tests "$vac" "") > "$st_scratch/vacuous.log" 2>&1
    rc=$?
    rm -rf "${base_target}-vacuous"
  else
    (verify_and_run_tests "$vac" "") > "$st_scratch/vacuous.log" 2>&1
    rc=$?
  fi
  [ "$rc" -ne 0 ] || fail "self-test: vacuous 0-test crate unexpectedly passed"
  case $(cat "$st_scratch/vacuous.log") in
    *"anti-vacuity: expected at least $MIN_TESTS passing tests, got 0"*) ;;
    *) cat "$st_scratch/vacuous.log" >&2; fail "self-test: 0-test crate did not hit anti-vacuity guard" ;;
  esac
  echo "  PASS anti-vacuity fails on 0-test crate"

  echo "SELF-TEST OK"
  exit 0
fi

if [ $# -eq 0 ]; then
  target="${LAB_STARTER:-$lab/starter}"
elif [ $# -eq 1 ]; then
  target="$1"
else
  fail "usage: check.sh [DIR|--self-test]"
fi

grade_submission "$target"
