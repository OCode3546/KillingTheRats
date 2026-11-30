#!/bin/sh
# Runs every fuzzer at the same time for SECONDS (default 3600) and reports.
#   core/fuzz/run_parallel.sh core/build-fuzz 3600
set -u
BUILD=${1:-core/build-fuzz}
SECS=${2:-3600}
HERE=$(cd "$(dirname "$0")" && pwd)
FUZZERS="fuzz_json fuzz_request fuzz_state fuzz_cache fuzz_vault_header fuzz_lines"
for f in $FUZZERS; do
  mkdir -p "$BUILD/corpus/$f"
  cp -n "$HERE/corpus/$f"/* "$BUILD/corpus/$f"/ 2>/dev/null || true
  "$BUILD/fuzz/$f" -max_total_time="$SECS" -print_final_stats=1 -artifact_prefix="$BUILD/$f-" \
    "$BUILD/corpus/$f" >"$BUILD/$f.log" 2>&1 &
done
wait
status=0
for f in $FUZZERS; do
  if grep -q -E "ERROR: (AddressSanitizer|libFuzzer)|runtime error|deadly signal" "$BUILD/$f.log"; then
    echo "FAIL $f (see $BUILD/$f.log)"; status=1
  else
    echo "ok   $f $(grep -E 'stat::number_of_executed_units' "$BUILD/$f.log" | awk '{print $2}') runs"
  fi
done
exit $status
