#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/lib.sh"

root="$(cd "${1:-$(dirname "$0")/..}" && pwd)"
cd "$root"

package_settings=(
    '.enableUpcomingFeature("ExistentialAny")=enableUpcomingFeature:ExistentialAny'
    '.enableUpcomingFeature("MemberImportVisibility")=enableUpcomingFeature:MemberImportVisibility'
    '.enableUpcomingFeature("InternalImportsByDefault")=enableUpcomingFeature:InternalImportsByDefault'
    '.enableUpcomingFeature("NonisolatedNonsendingByDefault")=enableUpcomingFeature:NonisolatedNonsendingByDefault'
    '.enableUpcomingFeature("InferIsolatedConformances")=enableUpcomingFeature:InferIsolatedConformances'
    '.strictMemorySafety()=strictMemorySafety'
    '.treatAllWarnings(as: .error)=treatAllWarnings:error'
)

app_settings=(
    SWIFT_VERSION=6.0
    SWIFT_TREAT_WARNINGS_AS_ERRORS=YES
    SWIFT_UPCOMING_FEATURE_EXISTENTIAL_ANY=YES
    SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY=YES
    SWIFT_UPCOMING_FEATURE_INTERNAL_IMPORTS_BY_DEFAULT=YES
    SWIFT_APPROACHABLE_CONCURRENCY=YES
    SWIFT_STRICT_MEMORY_SAFETY=YES
    SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor
)

manifests=(ios/Packages/*/Package.swift)

require_paths check-settings ios/project.yml "${manifests[@]}"

failed=0

report() {
    if [[ -n "$1" ]]; then
        sed 's/^/check-settings: /' <<<"$1" >&2
        failed=1
    fi
}

for manifest in "${manifests[@]}"; do
    required=("${package_settings[@]}")
    if [[ "$(basename "$(dirname "$manifest")")" == NoteUI ]]; then
        required+=('.defaultIsolation(MainActor.self)=defaultIsolation:MainActor')
    fi
    lacking="$(required="$(printf '%s\n' "${required[@]}")" awk '
        /^let strictSettings/ { listing = 1 }
        listing { strict = strict $0 "\n"; if ($0 ~ /^\]/) listing = 0; next }
        /^[[:space:]]*targets: \[/ { targets = 1 }
        targets { body = body $0 "\n" }
        END {
            count = split(ENVIRON["required"], settings, "\n")
            rest = body
            while (match(rest, /\.(target|testTarget|executableTarget)\(/)) {
                start = RSTART + RLENGTH
                depth = 1
                for (at = start; at <= length(rest) && depth > 0; at++) {
                    character = substr(rest, at, 1)
                    if (character == "(") depth++
                    else if (character == ")") depth--
                }
                block = substr(rest, start, at - start)
                rest = substr(rest, at)
                match(block, /name: "[^"]+"/)
                name = substr(block, RSTART + 7, RLENGTH - 8)
                given = ""
                if (match(block, /swiftSettings: [^\n]*/)) {
                    given = substr(block, RSTART, RLENGTH)
                    if (given ~ /strictSettings/) given = given "\n" strict
                }
                for (i = 1; i <= count; i++) {
                    if (settings[i] == "") continue
                    split(settings[i], pair, "=")
                    if (index(given, pair[1]) == 0) printf "%s target lacks %s\n", name, pair[2]
                }
            }
        }
    ' "$manifest")"
    report "$lacking"
done

for pair in "${app_settings[@]}"; do
    key="${pair%%=*}"
    expected="${pair#*=}"
    values="$(sed -n "s/^[[:space:]]*$key:[[:space:]]*\"\{0,1\}\([^\"]*\)\"\{0,1\}[[:space:]]*\$/\1/p" ios/project.yml)"
    if [[ -z "$values" ]]; then
        report "Note app target has $key = unset, needs $expected"
    fi
    while IFS= read -r actual; do
        if [[ -n "$actual" && "$actual" != "$expected" ]]; then
            report "Note app target has $key = $actual, needs $expected"
        fi
    done <<<"$values"
done

exit "$failed"
