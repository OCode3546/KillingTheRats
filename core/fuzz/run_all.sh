#!/bin/sh
# Runs every fuzzer for SECONDS each (default 60) with its seed corpus.
#   core/fuzz/run_all.sh core/build-fuzz 3600
set -eu
BUILD=${1:-core/build-fuzz}
SECONDS_EACH=${2:-60}
HERE=$(cd "$(dirname "$0")" && pwd)
status=0
for f in fuzz_json fuzz_request fuzz_state fuzz_cache fuzz_vault_header fuzz_lines; do
  corpus="$BUILD/corpus/$f"
  mkdir -p "$corpus"
  [ -d "$HERE/corpus/$f" ] && cp -n "$HERE/corpus/$f"/* "$corpus"/ 2>/dev/null || true
  echo "== $f ($SECONDS_EACH s)"
  if ! "$BUILD/fuzz/$f" -max_total_time="$SECONDS_EACH" -print_final_stats=1 -artifact_prefix="$BUILD/$f-" "$corpus" \
      2>"$BUILD/$f.log"; then
    echo "!! $f found a problem; see $BUILD/$f.log"
    status=1
  fi
  grep -E "stat::number_of_executed_units|Done [0-9]+ runs" "$BUILD/$f.log" | tail -1 || true
done
exit $status
