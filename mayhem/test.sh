#!/usr/bin/env bash
#
# mayhem/test.sh — run upstream's Catch2 suite (test/, built by mayhem/build.sh with normal flags into
# build-mayhem-test/): the share-link parser tests (ss, vmess, vless), which assert parsed
# address/port/uuid/alias values, and the QJsonIO tests. `generation` has no test cases and
# `realping` needs the network, so neither is run. Each binary counts as one test; it passes only
# when Catch prints its "All tests passed (N assertions ...)" line and exits 0.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${SRC:=/mayhem}"
cd "$SRC"

emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

TESTDIR="$SRC/build-mayhem-test/test"
passed=0; failed=0
for t in parse_ss_url parse_vmess_url parse_vless_url qjsonio; do
  if [ ! -x "$TESTDIR/$t" ]; then
    echo "FAIL $t: $TESTDIR/$t missing (mayhem/build.sh should have built it)"; failed=$((failed+1)); continue
  fi
  out="$(cd "$TESTDIR" && "./$t" 2>&1)"; rc=$?
  if [ $rc -eq 0 ] && grep -Eq '^All tests passed \([1-9][0-9]* assertions? in [1-9][0-9]* test cases?\)' <<<"$out"; then
    echo "PASS $t: $(grep -E '^All tests passed' <<<"$out")"; passed=$((passed+1))
  else
    echo "FAIL $t (rc=$rc)"; tail -30 <<<"$out"; failed=$((failed+1))
  fi
done
emit_ctrf "catch2" "$passed" "$failed" 0
