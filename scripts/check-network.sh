#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/lib.sh"

root="$(cd "${1:-$(dirname "$0")/..}" && pwd)"
cd "$root"

set_swift_source_folders check-network

find "${swift_source_folders[@]}" -name '*.swift' -exec awk '
    BEGIN {
        modules = "Network|NetworkExtension|CFNetwork|FoundationNetworking|WebKit|SafariServices|LinkPresentation|CloudKit|MapKit|CoreLocation|MultipeerConnectivity"
        imports = "(^|[[:space:]])import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func)[[:space:]]+)?(" modules ")([^A-Za-z0-9_]|$)"
        types = "URLSession[A-Za-z]*|NSURLConnection|NSURLSession[A-Za-z]*|AsyncImage|CFStreamCreatePairWithSocket[A-Za-z]*|CFSocket[A-Za-z]*|getStreamsToHost|NSUbiquitous[A-Za-z]*|resourceBytes"
        names = "(^|[^A-Za-z0-9_])(" types ")([^A-Za-z0-9_]|$)"
        reads = "(^|[^A-Za-z0-9_])(NS)?(Data|String|Dictionary|Array|XMLParser)\\(contentsOf:"
    }

    {
        code = $0
        sub(/\/\/.*/, "", code)
        if (!match(code, imports) && !match(code, names) && !match(code, reads)) next

        used = substr(code, RSTART, RLENGTH)
        gsub(/^[^A-Za-z]+|[^A-Za-z:]+$/, "", used)
        printf "no code that can make a network request: %s:%d uses %s\n", FILENAME, FNR, used > "/dev/stderr"
        failed = 1
    }

    END { exit failed }
' {} +
