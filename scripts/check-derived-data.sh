#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/lib.sh"

root="$(cd "${1:-$(dirname "$0")/..}" && pwd)"
cd "$root"

require_paths check-derived-data Makefile scripts

files=(Makefile)
for file in scripts/*.sh; do
    if [[ "$file" != scripts/test-checks.sh ]]; then
        files+=("$file")
    fi
done

awk '
    function report() {
        if (runs && !named) {
            printf "every xcodebuild call names its -derivedDataPath: %s:%d runs xcodebuild with none, so Xcode keeps a folder under ~/Library/Developer/Xcode/DerivedData for every copy of the project and nothing deletes it\n", file, runs > "/dev/stderr"
            failed = 1
        }
    }
    FNR == 1 { report(); file = FILENAME; runs = 0; named = 0 }
    /(^|[^A-Za-z-])xcodebuild([^A-Za-z-]|$)/ && !runs { runs = FNR }
    /-derivedDataPath/ { named = 1 }
    END { report(); exit failed }
' "${files[@]}"
