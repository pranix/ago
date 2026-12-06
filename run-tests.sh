#!/usr/bin/env bash
# Runs the ago checks: capability audit, crush-test suite, CLI tests,
# crush-pkg check. Expects a crush 0.13.0 toolchain (or set CRUSH_BIN),
# a crush-test checkout (or set CRUSH_TEST_SRC), and a kaal-crush
# checkout (or set KAAL_SRC).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
CRUSH_BIN="${CRUSH_BIN:-$HOME/workspace/crush-bin/crush-0.13.0-x86_64-unknown-linux-gnu}"
CRUSH_RUN="${CRUSH_RUN:-$CRUSH_BIN/crush-run}"
CRUSH_PKG="${CRUSH_PKG:-$CRUSH_BIN/crush-pkg}"
CRUSH_TEST_SRC="${CRUSH_TEST_SRC:-$HOME/workspace/crush-test/src}"
KAAL_SRC="${KAAL_SRC:-$HOME/workspace/kaal-crush/src}"

fail() { echo "FAIL: $*" >&2; exit 1; }

run_ago() {
    "$CRUSH_RUN" run -L "$KAAL_SRC" --time --max-steps 50000000 "$ROOT/src/ago.crush" -- "$@" < /dev/null
}

echo "=== 1. Capability audit on src/ago.crush ==="
CAPS_OUT="$("$CRUSH_RUN" caps -L "$KAAL_SRC" "$ROOT/src/ago.crush")"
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
"$CRUSH_RUN" run -L "$ROOT/src" -L "$KAAL_SRC" -L "$CRUSH_TEST_SRC" --max-steps 50000000 "$ROOT/tests/test_ago.crush" < /dev/null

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

OUT="$(run_ago 90m)"
[ "$OUT" = "1h30m" ] || fail "ago 90m must print '1h30m' (got: $OUT)"
echo "OK: duration 90m -> 1h30m"

OUT="$(run_ago 3661s)"
[ "$OUT" = "1h1m1s" ] || fail "ago 3661s must print '1h1m1s' (got: $OUT)"
echo "OK: duration 3661s -> 1h1m1s"

OUT="$(run_ago 1h30m)"
[ "$OUT" = "1h30m" ] || fail "ago 1h30m must print '1h30m' (got: $OUT)"
echo "OK: duration 1h30m stays 1h30m"

OUT="$(run_ago 1d2h3m4s)"
[ "$OUT" = "1d2h3m4s" ] || fail "ago 1d2h3m4s must print '1d2h3m4s' (got: $OUT)"
echo "OK: duration 1d2h3m4s stays 1d2h3m4s"

OUT="$(run_ago 0s)"
[ "$OUT" = "0s" ] || fail "ago 0s must print '0s' (got: $OUT)"
echo "OK: duration 0s -> 0s"

if run_ago 1x > /tmp/ago-out.txt 2>&1; then
    fail "invalid duration must exit 1"
fi
grep -qF "ago: error:" /tmp/ago-out.txt || fail "invalid duration must print an error"
echo "OK: invalid duration exits 1"

# --since: the printed line is the relative time (against now); the
# exit code is the predicate (0 iff strictly older than <iso>).
OUT="$(run_ago --since 2026-12-01T00:00:00Z 2026-11-15T00:00:00Z)"
echo "$OUT" | grep -qE ' ago$' || fail "--since older must print a relative time (got: $OUT)"
echo "OK: --since older prints '$OUT' and exits 0"

if run_ago --since 2026-12-01T00:00:00Z 2026-12-05T18:00:00Z > /tmp/ago-out.txt 2>&1; then
    fail "--since newer must exit 1"
fi
grep -qE ' ago$' /tmp/ago-out.txt || fail "--since newer must still print the relative time"
echo "OK: --since newer prints the relative time and exits 1"

if run_ago --since 2026-12-05T18:00:00Z 2026-12-05T18:00:00Z > /tmp/ago-out.txt 2>&1; then
    fail "--since equal must exit 1"
fi
echo "OK: --since equal exits 1"

if run_ago --since 2026-12-01T00:00:00Z 90m > /tmp/ago-out.txt 2>&1; then
    fail "--since with a duration must exit 1"
fi
grep -qF "not a duration" /tmp/ago-out.txt || fail "--since with a duration must say so"
echo "OK: --since with a duration exits 1"

if run_ago --since 2026-12-01T00:00:00Z > /tmp/ago-out.txt 2>&1; then
    fail "--since missing the timestamp must exit 1"
fi
echo "OK: --since missing arguments exits 1"

if run_ago --since hello 2026-11-15T00:00:00Z > /tmp/ago-out.txt 2>&1; then
    fail "--since with a bad <iso> must exit 1"
fi
grep -qF "ago: error:" /tmp/ago-out.txt || fail "--since with a bad <iso> must print an error"
echo "OK: --since with a bad <iso> exits 1"

echo ""
echo "=== 4. crush-pkg check ==="
(cd "$ROOT" && "$CRUSH_PKG" check)

echo ""
echo "ALL AGO CHECKS PASSED."
