#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/lib.sh"

root="$(cd "${1:-$(dirname "$0")/..}" && pwd)"
cd "$root"

if ! git rev-parse --verify --quiet HEAD >/dev/null; then
    echo "check-comments: $root has no HEAD commit, so it can't be checked" >&2
    exit 2
fi

check='
    function comment_in(line) {
        if (FNR == 1 && line ~ /^#!/) return ""
        if (line ~ /swift-tools-version:|check-[a-z-]+: allowed until|periphery:ignore/) return ""
        if (line ~ /^[[:space:]]*(\/\/|\/\*|\*)/ && name ~ /\.swift$/) return line
        if (line ~ /^[[:space:]]*#/ && name !~ /\.swift$/) return line
        return ""
    }

    function trimmed(text) {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", text)
        return text
    }

    FILENAME == head_copy {
        if (comment_in($0) != "") at_head[trimmed($0)]++
        next
    }

    comment_in($0) != "" {
        if (at_head[trimmed($0)] > 0) {
            at_head[trimmed($0)]--
            next
        }
        printf "code has no comments: %s:%d %s. Say it with a name, a type or a test instead\n", FILENAME, FNR, trimmed($0) > "/dev/stderr"
        failed = 1
    }

    END { exit failed }
'

empty="$(mktemp)"
head_copy="$(mktemp)"
trap 'rm -f "$empty" "$head_copy"' EXIT

failed=0
while IFS= read -r -d '' file; do
    if [[ ! "$file" =~ \.(swift|sh|yml|yaml)$ && "$file" != Makefile ]] || [[ "$file" == .claude/* || ! -f "$file" ]]; then
        continue
    fi
    if [[ -n "$(git ls-tree --name-only HEAD -- "$file")" ]]; then
        git show "HEAD:$file" >"$head_copy"
    else
        : >"$head_copy"
    fi
    awk -v head_copy="$head_copy" -v name="$file" "$check" "$head_copy" "$file" || failed=1
done < <(git ls-files -z -co --exclude-standard)

exit "$failed"
