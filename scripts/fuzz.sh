#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/lib.sh"

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

export FUZZ_SEED="${FUZZ_SEED:-$(od -An -N8 -t u8 /dev/urandom | tr -d ' ')}"
export FUZZ_ITERATIONS="${FUZZ_ITERATIONS:-100000}"
echo "fuzz: make fuzz FUZZ_SEED=$FUZZ_SEED FUZZ_ITERATIONS=$FUZZ_ITERATIONS repeats this run"

failed=0
set_tested_packages
for package in ${macos_packages[@]+"${macos_packages[@]}"}; do
    swift test --package-path "$package" --filter FuzzTests || failed=1
done
exit "$failed"
