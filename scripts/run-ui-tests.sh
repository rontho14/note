#!/usr/bin/env bash
set -euo pipefail

project="$1"
derived_data="$2"
devices="$3"
only="${4:-}"
workers="${5:-1}"

prefix="Note "

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

if [[ ! "$workers" =~ ^[1-9][0-9]*$ ]]; then
    echo "run-ui-tests: the worker count is $workers. Give a whole number of simulators per device, 1 or more." >&2
    exit 2
fi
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

# Each device gets `workers` simulators of its type and iOS: the first named `Note <device> <iOS>`, the others
# `Note <device> <iOS> #<n>`. udids[i] is simulator i, names[i] its name without the prefix, and device_of[i] the index
# of its device in requested.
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

# Boots every simulator first, so each test run finds it ready, and shuts down at the end the ones that were off.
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

results="build/ui-tests"
rm -rf "$results"
mkdir -p "$results"
bundle="$results/tests.xcresult"
parts="$results/parts"
state="$results/state"
mkdir -p "$parts" "$state"

scheme=(-project "$project" -scheme Note -derivedDataPath "$derived_data" -quiet)
xcodebuild build-for-testing "${scheme[@]}" -destination "id=${udids[0]}"

# The test runs, as xcodebuild's filter for each: one per UI test suite, the suites with more tests first, and last the
# rest of the scheme, which skips those suites. A suite this list misses still runs in that last one.
runs=()
if [[ -n "$only" ]]; then
    runs+=("-only-testing:$only")
else
    rest=()
    while read -r suite; do
        runs+=("-only-testing:NoteE2ETests/$suite")
        rest+=("-skip-testing:NoteE2ETests/$suite")
    done < <(
        for file in ios/NoteE2ETests/*.swift; do
            sed -n -E 's/^.*class ([A-Za-z0-9_]+): XCTestCase.*$/\1/p' "$file" | while read -r suite; do
                echo "$(grep -c "func test" "$file") $suite"
            done
        done | sort -rn | cut -d' ' -f2
    )
    runs+=("${rest[*]}")
fi

# Runs test run `run` of device `device` on simulator `slot`, writing its result bundle and log, and marks the
# simulator free when it ends.
run_on() {
    local run="$1" device="$2" slot="$3" started status=0
    started="$(date +%s)"
    # The last run's filter is several flags, split on spaces.
    # shellcheck disable=SC2086
    xcodebuild test-without-building "${scheme[@]}" -destination "id=${udids[$slot]}" \
        -resultBundlePath "$parts/$device-$run.xcresult" ${runs[$run]} >"$state/$device-$run.log" 2>&1 || status=$?
    echo "$status $(($(date +%s) - started)) $slot" >"$state/$device-$run.done"
    touch "$state/free-$slot"
}

# Hands each device's test runs to whichever of its simulators is free, and waits for them all to end.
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
        if [[ "$what" != -only-testing:* ]]; then
            what="the rest of the Note scheme"
        fi
        echo "run-ui-tests: ${what#-only-testing:} took ${seconds}s on ${names[$slot]}"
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
    exit 1
fi

xcrun xcresulttool get test-results summary --path "$bundle" | jq -r '
    .devicesAndConfigurations[]
    | "run-ui-tests: \(.passedTests) passed on \(.device.deviceName) (iOS \(.device.osVersion))"
'

exported="$results/attachments"
xcrun xcresulttool export attachments --path "$bundle" --output-path "$exported" >/dev/null
# A screenshot goes in its device's folder, whichever of the device's simulators took it.
jq -r --arg prefix "$prefix" '
    .[] | (.testIdentifier | rtrimstr("()") | gsub("/"; ".")) as $test
    | .attachments[]
    | select(.exportedFileName | endswith(".png"))
    | [.exportedFileName, (.deviceName | ltrimstr($prefix) | sub(" #[0-9]+$"; "")), $test, .suggestedHumanReadableName]
    | @tsv
' "$exported/manifest.json" | while IFS=$'\t' read -r file device test suggested; do
    # Xcode treats the part of a name after its last dot as an extension: write.reopened becomes write_0_<UUID>.reopened.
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
swift build --package-path ios/Packages/NoteStore --product NoteInvariants --quiet
invariants="$(swift build --package-path ios/Packages/NoteStore --show-bin-path)/NoteInvariants"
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
