#!/usr/bin/env bash
set -euo pipefail

project="$1"
derived_data="$2"
devices="$3"
only="${4:-}"
workers="${5:-1}"
part="${6:-1/1}"

prefix="Note "

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

if [[ ! "$workers" =~ ^[1-9][0-9]*$ ]]; then
    echo "run-ui-tests: the worker count is $workers. Give a whole number of simulators per device, 1 or more." >&2
    exit 2
fi
if [[ ! "$part" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] || ((BASH_REMATCH[1] > BASH_REMATCH[2])); then
    echo "run-ui-tests: the part is $part. Give <part>/<parts>, such as 2/3." >&2
    exit 2
fi
part_number="${BASH_REMATCH[1]}"
part_count="${BASH_REMATCH[2]}"
if [[ -n "$only" ]]; then
    workers=1
fi

runtimes="$(xcrun simctl list runtimes -j)"
device_types="$(xcrun simctl list devicetypes -j)"

newest_runtime() {
    local wanted="$1" type_id="$2"
    jq -r --arg wanted "$wanted" --arg type_id "$type_id" '
        [.runtimes[]
            | select(.platform == "iOS" and .isAvailable)
            | select(any(.supportedDeviceTypes[]; .identifier == $type_id))
            | select($wanted == "latest" or (.version | startswith($wanted + ".")))]
        | sort_by(.version | split(".") | map(tonumber))
        | last
        | if . == null then empty else "\(.identifier) \(.version)" end
    ' <<<"$runtimes"
}

simulator_named() {
    local name="$1"
    xcrun simctl list devices -j | jq -r --arg name "$name" '
        [.devices[][] | select(.name == $name and .isAvailable) | .udid] | first // empty
    '
}

simulator_state() {
    local udid="$1"
    xcrun simctl list devices -j | jq -r --arg udid "$udid" '.devices[][] | select(.udid == $udid) | .state'
}

udids=()
names=()
device_of=()
IFS=',' read -r -a requested <<<"$devices"
for device in "${!requested[@]}"; do
    wanted="${requested[$device]}"
    if [[ "$wanted" != *@* ]]; then
        echo "run-ui-tests: $wanted has no @<iOS>. Write each device as <device type>@<iOS>, such as iPhone 15@latest or iPhone 15@26." >&2
        exit 2
    fi
    type_name="${wanted%@*}"
    ios="${wanted##*@}"

    type_id="$(jq -r --arg name "$type_name" '[.devicetypes[] | select(.name == $name) | .identifier] | first // empty' <<<"$device_types")"
    if [[ -z "$type_id" ]]; then
        echo "run-ui-tests: Xcode has no device type named $type_name" >&2
        exit 1
    fi

    runtime="$(newest_runtime "$ios" "$type_id")"
    if [[ -z "$runtime" ]]; then
        echo "run-ui-tests: no iOS $ios simulator runtime for $type_name. Install it in Xcode > Settings > Components." >&2
        exit 1
    fi
    runtime_id="${runtime%% *}"
    runtime_version="${runtime##* }"

    for ((worker = 1; worker <= workers; worker++)); do
        name="$type_name $runtime_version"
        if ((worker > 1)); then
            name="$name #$worker"
        fi
        udid="$(simulator_named "$prefix$name")"
        if [[ -z "$udid" ]]; then
            udid="$(xcrun simctl create "$prefix$name" "$type_id" "$runtime_id")"
            echo "run-ui-tests: created simulator $prefix$name"
        fi
        udids+=("$udid")
        names+=("$name")
        device_of+=("$device")
    done
done

scheme=(-project "$project" -scheme Note -derivedDataPath "$derived_data" -quiet)
build_started=$SECONDS
xcodebuild build-for-testing "${scheme[@]}" -destination "id=${udids[0]}"
swift build --package-path ios/Packages/NoteStore --product NoteInvariants --quiet
invariants="$(swift build --package-path ios/Packages/NoteStore --show-bin-path)/NoteInvariants"
echo "run-ui-tests: the builds took $((SECONDS - build_started))s"

boot_started=$SECONDS
booted_here=()
for udid in "${udids[@]}"; do
    if [[ "$(simulator_state "$udid")" != Booted ]]; then
        booted_here+=("$udid")
        xcrun simctl boot "$udid"
    fi
done
shut_down_what_was_off() {
    local udid
    for udid in ${booted_here[@]+"${booted_here[@]}"}; do
        xcrun simctl shutdown "$udid"
    done
}
trap shut_down_what_was_off EXIT
for udid in ${booted_here[@]+"${booted_here[@]}"}; do
    xcrun simctl bootstatus "$udid" >/dev/null
done
echo "run-ui-tests: booting ${#booted_here[@]} simulators took $((SECONDS - boot_started))s"

results="build/ui-tests"
rm -rf "$results"
mkdir -p "$results"
bundle="$results/tests.xcresult"
parts="$results/parts"
state="$results/state"
mkdir -p "$parts" "$state"

all_runs=()
all_suites=()
if [[ -n "$only" ]]; then
    all_runs+=("$only")
else
    while read -r suite; do
        all_runs+=("NoteE2ETests/$suite")
        all_suites+=("NoteE2ETests/$suite")
    done < <(
        for file in ios/NoteE2ETests/*.swift; do
            sed -n -E 's/^.*class ([A-Za-z0-9_]+): XCTestCase.*$/\1/p' "$file" | while read -r suite; do
                echo "$(grep -c "func test" "$file") $suite"
            done
        done | sort -rn | cut -d' ' -f2
    )
    all_runs+=(rest)
fi

runs=()
for run in "${!all_runs[@]}"; do
    if ((run % part_count == part_number - 1)); then
        runs+=("${all_runs[$run]}")
    fi
done
if ((${#runs[@]} == 0)); then
    echo "run-ui-tests: part $part holds no tests, because there are only ${#all_runs[@]} runs to share" >&2
    exit 2
fi

flags_of() {
    local suite
    flags=()
    if [[ "$1" == rest ]]; then
        for suite in "${all_suites[@]}"; do
            flags+=("-skip-testing:$suite")
        done
    else
        flags+=("-only-testing:$1")
    fi
}

run_on() {
    local run="$1" device="$2" slot="$3" started status=0 flags
    flags_of "${runs[$run]}"
    started="$(date +%s)"
    xcodebuild test-without-building "${scheme[@]}" -destination "id=${udids[$slot]}" \
        -resultBundlePath "$parts/$device-$run.xcresult" "${flags[@]}" >"$state/$device-$run.log" 2>&1 || status=$?
    echo "$status $(($(date +%s) - started)) $slot" >"$state/$device-$run.done"
    touch "$state/free-$slot"
}

for device in "${!requested[@]}"; do
    slots=()
    for slot in "${!udids[@]}"; do
        if [[ "${device_of[$slot]}" == "$device" ]]; then
            slots+=("$slot")
            touch "$state/free-$slot"
        fi
    done
    for run in "${!runs[@]}"; do
        started=""
        while [[ -z "$started" ]]; do
            for slot in "${slots[@]}"; do
                if [[ -e "$state/free-$slot" ]]; then
                    rm "$state/free-$slot"
                    run_on "$run" "$device" "$slot" &
                    started=yes
                    break
                fi
            done
            if [[ -z "$started" ]]; then
                sleep 1
            fi
        done
    done
    wait
done

failed=0
ran=()
for device in "${!requested[@]}"; do
    for run in "${!runs[@]}"; do
        read -r status seconds slot <"$state/$device-$run.done"
        ran[slot]=yes
        what="${runs[$run]}"
        if [[ "$what" == rest ]]; then
            what="the rest of the Note scheme"
        fi
        echo "run-ui-tests: $what took ${seconds}s on ${names[$slot]}"
        if [[ "$status" != 0 ]]; then
            cat "$state/$device-$run.log"
            failed=1
        fi
    done
done

part_bundles=("$parts"/*.xcresult)
if ((${#part_bundles[@]} == 1)); then
    mv "${part_bundles[0]}" "$bundle"
else
    xcrun xcresulttool merge "${part_bundles[@]}" --output-path "$bundle" >/dev/null
fi
rm -rf "$parts" "$state"
if ((failed)); then
    echo "run-ui-tests: tests failed. Their results are in $bundle" >&2
    xcrun xcresulttool get test-results summary --path "$bundle" | jq -r '
        .testFailures[] | "run-ui-tests: \(.testIdentifierString) failed: \(.failureText)"
    ' >&2
    for slot in "${!ran[@]}"; do
        xcrun simctl spawn "${udids[$slot]}" log show --last 30m --style compact \
            --predicate 'eventMessage CONTAINS "example.com" OR (process == "Note" AND (eventMessage CONTAINS[c] "openurl" OR eventMessage CONTAINS[c] "gesture" OR eventMessage CONTAINS[c] "hang"))' \
            | cut -c 1-400 | sed -n '1,250p' >&2
    done
    exit 1
fi

xcrun xcresulttool get test-results summary --path "$bundle" | jq -r '
    .devicesAndConfigurations[]
    | "run-ui-tests: \(.passedTests) passed on \(.device.deviceName) (iOS \(.device.osVersion))"
'

exported="$results/attachments"
xcrun xcresulttool export attachments --path "$bundle" --output-path "$exported" >/dev/null
jq -r --arg prefix "$prefix" '
    .[] | (.testIdentifier | rtrimstr("()") | gsub("/"; ".")) as $test
    | .attachments[]
    | select(.exportedFileName | endswith(".png"))
    | [.exportedFileName, (.deviceName | ltrimstr($prefix) | sub(" #[0-9]+$"; "")), $test, .suggestedHumanReadableName]
    | @tsv
' "$exported/manifest.json" | while IFS=$'\t' read -r file device test suggested; do
    if [[ ! "$suggested" =~ ^(.+)_[0-9]+_[0-9A-F-]{36}\.(.+)$ ]]; then
        echo "run-ui-tests: can't read the screenshot name from $suggested. Xcode used to suggest <name>_<index>_<UUID>.png, or <name>_<index>_<UUID>.<state> for <name>.<state>." >&2
        exit 1
    fi
    name="${BASH_REMATCH[1]}"
    if [[ "${BASH_REMATCH[2]}" != png ]]; then
        name="$name.${BASH_REMATCH[2]}"
    fi
    target="$results/$device/$test-$name.png"
    if [[ -e "$target" ]]; then
        echo "run-ui-tests: $test attached two screenshots named $name on $device. Add .<state> to one name." >&2
        exit 1
    fi
    mkdir -p "$results/$device"
    mv "$exported/$file" "$target"
done
rm -rf "$exported"
echo "run-ui-tests: screenshots in $results"

bundle_id="$(plutil -extract CFBundleIdentifier raw "$derived_data/Build/Products/DebugE2E-iphonesimulator/Note.app/Info.plist")"
for slot in "${!ran[@]}"; do
    container="$(xcrun simctl get_app_container "${udids[$slot]}" "$bundle_id" data)"
    status=0
    "$invariants" "$container" || status=$?
    if [[ "$status" != 0 ]]; then
        echo "run-ui-tests: the database on ${names[$slot]} breaks an invariant" >&2
        exit 1
    fi
done
echo "run-ui-tests: no database breaks an invariant"
