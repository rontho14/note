#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/lib.sh"

root="$(cd "${1:-$(dirname "$0")/..}" && pwd)"
cd "$root"

set_swift_source_folders scan-unused
command -v periphery >/dev/null || { echo "scan-unused: periphery not found: brew install periphery" >&2; exit 2; }

today="$(date +%F)"

# An exception is a periphery:ignore comment that carries a reason, an expiry date and the person who approved it.
failed=0
exceptions="$(grep -rn --include='*.swift' 'periphery:ignore' "${swift_source_folders[@]}")" || [[ $? == 1 ]]
while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    place="${line%%:*}:$(cut -d: -f2 <<<"$line")"
    if [[ "$line" =~ periphery:ignore\ -\ scan-unused:\ allowed\ until\ ([0-9]{4}-[0-9]{2}-[0-9]{2})\ by\ [^:]+:\ [^\ ] ]]; then
        if [[ "${BASH_REMATCH[1]}" < "$today" ]]; then
            printf "every declaration in app and package sources is used outside tests: %s:%d has an exception that expired on %s\n" "${place%%:*}" "${place##*:}" \
                "${BASH_REMATCH[1]}" >&2
            failed=1
        fi
    else
        printf "every declaration in app and package sources is used outside tests: %s:%d has a periphery:ignore without \"- scan-unused: allowed until YYYY-MM-DD by NAME: reason\"\n" \
            "${place%%:*}" "${place##*:}" >&2
        failed=1
    fi
done <<<"$exceptions"
if [[ "$failed" == 1 ]]; then
    exit 1
fi

make -s -C "$root" ios-project
derived="$root/build/Periphery"
xcodebuild build \
    -project ios/Note.xcodeproj -scheme Note \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$derived" \
    -quiet \
    COMPILER_INDEX_STORE_ENABLE=YES INDEX_ENABLE_DATA_STORE=YES
index="$derived/Index.noindex/DataStore"
require_paths scan-unused "$index"

results="$(periphery scan \
    --project ios/Note.xcodeproj --schemes Note --skip-schemes-validation \
    --index-store-path "$index" \
    --exclude-tests \
    --report-exclude 'ios/Packages/NoteCore/Sources/NoteCoreTesting/**' \
    --report-exclude 'ios/Packages/NoteStore/Sources/NoteStoreTesting/**' \
    --report-exclude 'ios/Packages/NoteStore/Sources/NoteStore/DatabaseInspection.swift' \
    --report-exclude 'ios/Packages/NoteUI/Sources/NoteUI/AccessibilityID.swift' \
    --relative-results --quiet --disable-update-check)"
results="$(grep -E '^[^ ]+:[0-9]+:[0-9]+: warning: ' <<<"$results")" || [[ $? == 1 ]]
if [[ -n "$results" ]]; then
    while IFS= read -r result; do
        file="$(cut -d: -f1 <<<"$result")"
        number="$(cut -d: -f2 <<<"$result")"
        if [[ "$result" == *"Redundant public accessibility"* ]]; then
            printf "a declaration is public only when code outside its module uses it: %s:%d %s. Drop public, or keep it with \"// periphery:ignore - scan-unused: allowed until YYYY-MM-DD by NAME: reason\" that a person approved\n" \
                "$file" "$number" "${result#*warning: }" >&2
        else
            printf "every declaration in app and package sources is used outside tests: %s:%d %s. Delete it, or keep it with \"// periphery:ignore - scan-unused: allowed until YYYY-MM-DD by NAME: reason\" that a person approved\n" \
                "$file" "$number" "${result#*warning: }" >&2
        fi
    done <<<"$results"
    exit 1
fi
