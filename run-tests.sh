#!/usr/bin/env bash
# Runs the ago checks: capability audit, crush-test suite, CLI tests,
# crush-pkg check. Expects a crush 0.13.0 toolchain (or set CRUSH_BIN)
# and a crush-test checkout (or set CRUSH_TEST_SRC).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
CRUSH_BIN="${CRUSH_BIN:-$HOME/workspace/crush-bin/crush-0.13.0-x86_64-unknown-linux-gnu}"
CRUSH_RUN="${CRUSH_RUN:-$CRUSH_BIN/crush-run}"
CRUSH_PKG="${CRUSH_PKG:-$CRUSH_BIN/crush-pkg}"
CRUSH_TEST_SRC="${CRUSH_TEST_SRC:-$HOME/workspace/crush-test/src}"

fail() { echo "FAIL: $*" >&2; exit 1; }

run_ago() {
    "$CRUSH_RUN" run --time --max-steps 50000000 "$ROOT/src/ago.crush" -- "$@" < /dev/null
}

echo "=== 1. Capability audit on src/ago.crush ==="
CAPS_OUT="$("$CRUSH_RUN" caps "$ROOT/src/ago.crush")"
echo "$CAPS_OUT"
echo "$CAPS_OUT" | grep -qF -- "--time: time.now" \
    || fail "caps must list exactly --time: time.now"
echo "$CAPS_OUT" | grep -qF -- "--fs:" \
    && fail "caps must not list --fs"
echo "$CAPS_OUT" | grep -qF -- "--polyglot" \
    && fail "caps must not list --polyglot"
echo "OK: ago needs only --time: time.now"

echo ""
echo "=== 2. Running tests/test_ago.crush (powered by crush-test) ==="
"$CRUSH_RUN" run -L "$ROOT/src" -L "$CRUSH_TEST_SRC" --max-steps 50000000 "$ROOT/tests/test_ago.crush" < /dev/null

echo ""
echo "=== 3. CLI tests ==="
NOW="$(date +%s)"
OUT="$(run_ago "$NOW")"
[ "$OUT" = "just now" ] || fail "just-now epoch must print 'just now' (got: $OUT)"
echo "OK: just-now epoch"

ISO="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
OUT="$(run_ago "$ISO")"
[ "$OUT" = "just now" ] || fail "just-now ISO must print 'just now' (got: $OUT)"
echo "OK: just-now ISO"

OUT="$(run_ago 4102444800)"
echo "$OUT" | grep -qE '^in [0-9]+y$' || fail "far-future epoch must print 'in Ny' (got: $OUT)"
echo "OK: far-future epoch ($OUT)"

OUT="$(run_ago --help)"
echo "$OUT" | grep -qF "usage: ago" || fail "--help must print usage"
echo "OK: --help exits 0"

if run_ago hello > /tmp/ago-out.txt 2>&1; then
    fail "invalid input must exit 1"
fi
grep -qF "ago: error:" /tmp/ago-out.txt || fail "invalid input must print an error"
echo "OK: invalid input exits 1"

if run_ago 1796493600 extra > /tmp/ago-out.txt 2>&1; then
    fail "too many arguments must exit 1"
fi
echo "OK: too many arguments exits 1"

echo ""
echo "=== 4. crush-pkg check ==="
(cd "$ROOT" && "$CRUSH_PKG" check)

echo ""
echo "ALL AGO CHECKS PASSED."
