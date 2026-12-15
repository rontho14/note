#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/lib.sh"

root="$(cd "${1:-$(dirname "$0")/..}" && pwd)"
cd "$root"

require_paths check-comments ios scripts Makefile

failed=0
while IFS= read -r -d '' file; do
    if [[ ! "$file" =~ \.(swift|sh|yml|yaml)$ && "$file" != Makefile ]] || [[ "$file" == .claude/* || ! -f "$file" ]]; then
        continue
    fi
    awk -v name="$file" '
        FNR == 1 && /^#!/ { next }
        /^[[:space:]]*(\/\/|#)[[:space:]]*(swift-tools-version:|periphery:ignore|check-[a-z-]+: allowed until)/ { next }
        (name ~ /\.swift$/ && /^[[:space:]]*(\/\/|\/\*|\*)/) || (name !~ /\.swift$/ && /^[[:space:]]*#/) {
            line = $0
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", line)
            printf "code has no comments: %s:%d %s. Say it with a name, a type or a test instead\n", name, FNR, line > "/dev/stderr"
            failed = 1
        }
        END { exit failed }
    ' "$file" || failed=1
done < <(git ls-files -z -co --exclude-standard)

exit "$failed"
