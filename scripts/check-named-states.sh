#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/lib.sh"

root="$(cd "${1:-$(dirname "$0")/..}" && pwd)"
cd "$root"

# NoteUI holds the app's modes: screens, sheets, pills and what the store has answered, so every line there is checked.
# NoteCore and NoteStore already keep optionals for stored columns, such as a note's title, which are data rather than
# modes, so there only a line that differs from HEAD's is checked.
ui_sources=ios/Packages/NoteUI/Sources
domain_sources=(ios/Packages/NoteCore/Sources/NoteCore ios/Packages/NoteStore/Sources/NoteStore)
require_paths check-named-states "$ui_sources" "${domain_sources[@]}"
if ! git rev-parse --verify --quiet HEAD >/dev/null; then
    echo "check-named-states: $root has no HEAD commit, so NoteCore and NoteStore can't be checked" >&2
    exit 2
fi

# Reads HEAD's copy of a file first, when there is one, and then the file itself. A line of the file is checked only
# when HEAD's copy has fewer lines with the same code.
check='
    function violate(message) {
        printf "no optional, nil or Bool stands for a mode: %s:%d %s\n", FILENAME, FNR, message > "/dev/stderr"
        failed = 1
    }

    function mode_of(code) {
        sub(/\/\/.*/, "", code)
        if (code ~ /(var|let)[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*:[^=]*[?]([[:space:]]|=|[{]|$)/) {
            return "declares an optional"
        } else if (code ~ /func[[:space:]][^{]*->[^{]*[?][[:space:]]*([{]|where|$)/) {
            return "returns an optional"
        } else if (code ~ /[!=]=[[:space:]]*nil([^A-Za-z0-9_]|$)/) {
            return "compares with nil"
        } else if (code !~ /@(Accessibility)?FocusState/ \
            && (code ~ /(var|let)[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*:[[:space:]]*Bool[[:space:]]*(=|$)/ \
                || code ~ /[A-Za-z_][A-Za-z0-9_]*[[:space:]]*:[[:space:]]*Bool[[:space:]]*[,)]/)) {
            return "holds a Bool"
        }
        return ""
    }

    function trimmed(code) {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", code)
        return code
    }

    FNR == 1 { previous = "" }

    FILENAME == head_copy {
        if (mode_of($0) != "") at_head[trimmed($0)]++
        next
    }

    {
        line = previous "\n" $0
        previous = $0
        found = mode_of($0)
        if (found == "") next
        if (at_head[trimmed($0)] > 0) {
            at_head[trimmed($0)]--
            next
        }

        if (match(line, /check-named-states: allowed until [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] by [^:]+: [^ ]/)) {
            until = substr(line, RSTART + length("check-named-states: allowed until "), 10)
            if (until >= today) next
            violate("has an exception that expired on " until)
            next
        }
        violate(found ". Name each state as an enum case, such as StoreRead, Showing, SearchTerm or CloseWords, or " \
            "put a comment \"check-named-states: allowed until YYYY-MM-DD by NAME: reason\" that a person " \
            "approved on the line or the one above it")
    }

    END { exit failed }
'

today="$(date +%F)"
empty="$(mktemp)"
head_copy="$(mktemp)"
trap 'rm -f "$empty" "$head_copy"' EXIT

failed=0
while IFS= read -r -d '' file; do
    awk -v today="$today" -v head_copy="$empty" "$check" "$empty" "$file" || failed=1
done < <(find "$ui_sources" -name '*.swift' -print0)

while IFS= read -r -d '' file; do
    if [[ -n "$(git ls-tree --name-only HEAD -- "$file")" ]]; then
        git show "HEAD:$file" >"$head_copy"
    else
        : >"$head_copy"
    fi
    awk -v today="$today" -v head_copy="$head_copy" "$check" "$head_copy" "$file" || failed=1
done < <(find "${domain_sources[@]}" -name '*.swift' -print0)

exit "$failed"
