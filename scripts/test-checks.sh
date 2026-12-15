#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"

mkdir "$scratch/repo"
(cd "$repo" && git ls-files -co --exclude-standard -z) | rsync -a --from0 --files-from=- "$repo/" "$scratch/repo/"
failures="$scratch/failures"
touch "$failures"

fail() {
    echo "test-checks: $1" >>"$failures"
}

expect_fail() {
    local rule="$1" change="$2"
    shift 2
    {
        local output
        if output="$("$@" 2>&1)"; then
            fail "$change passed, expected \"$rule\""
        elif [[ "$output" != *"$rule"* ]]; then
            fail "$change failed without naming \"$rule\": $output"
        fi
    } &
}

expect_pass() {
    local change="$1"
    shift
    {
        local output
        if ! output="$("$@" 2>&1)"; then
            fail "$change failed: $output"
        fi
    } &
}

run_check() {
    if [[ "$2" != "$scratch"/* ]]; then
        echo "test-checks: refusing to run $1 outside a scratch copy: '$2'"
        return 2
    fi
    "$repo/scripts/$1" "$2"
}

plant() {
    mkdir -p "$(dirname "$1/$2")"
    printf '%s\n' "$3" >"$1/$2"
}

fresh_case() {
    local case_root
    if ! case_root="$(mktemp -d "$scratch/case.XXXXXX")"; then
        fail "no case folder could be made in $scratch"
        return 1
    fi
    cp -R "$scratch/repo/." "$case_root"
    echo "$case_root"
}

planted() {
    local case_root
    case_root="$(fresh_case)"
    plant "$case_root" "$1" "$2"
    echo "$case_root"
}

without() {
    local case_root
    case_root="$(fresh_case)"
    grep -vF -- "$2" "$repo/$1" >"$case_root/$1"
    echo "$case_root"
}

replace_in() {
    local content replacement="$4"
    content="$(<"$1/$2")"
    if [[ "$content" != *"$3"* ]]; then
        fail "$2 no longer holds \"$3\", so the case that replaces it plants nothing"
    fi
    printf '%s\n' "${content//"$3"/$replacement}" >"$1/$2"
}

replaced() {
    local case_root
    case_root="$(fresh_case)"
    replace_in "$case_root" "$1" "$2" "$3"
    echo "$case_root"
}

commit_in() {
    if [[ "$1" != "$scratch"/* || ! -d "$1/.git" ]]; then
        echo "test-checks: refusing to commit outside a scratch repository: '$1'" >&2
        return 2
    fi
    git -C "$1" -c user.name=test-checks -c user.email=test-checks@example.invalid commit -q "${@:2}"
}

git -C "$scratch/repo" init -q -b main
git -C "$scratch/repo" add -A
commit_in "$scratch/repo" --no-verify -m baseline

hooked_case_with() {
    local case_root
    case_root="$(fresh_case)"
    make -C "$case_root" setup >/dev/null
    plant "$case_root" "$1" "$2"
    git -C "$case_root" add -A
    echo "$case_root"
}

formatted_then_linted() {
    make -C "$1" fmt && make -C "$1" lint
}

expect_import_fail() {
    expect_fail "$1" "'$3' in $2" run_check check-imports.sh "$(planted "$2" "$3")"
}

expect_import_pass() {
    expect_pass "'$2' in $1" run_check check-imports.sh "$(planted "$1" "$2")"
}

expect_settings_fail() {
    expect_fail "$1" "$2" run_check check-settings.sh "$3"
}

core=ios/Packages/NoteCore/Sources/NoteCore/Planted.swift
ui=ios/Packages/NoteUI/Sources/NoteUI/Planted.swift
store=ios/Packages/NoteStore/Sources/NoteStore/Planted.swift
telemetry=ios/Packages/NoteTelemetry/Sources/NoteTelemetry/Planted.swift
app=ios/Note/Planted.swift
ui_test=ios/NoteE2ETests/Planted.swift
core_test=ios/Packages/NoteCore/Tests/NoteCoreTests/Planted.swift

grdb="only NoteStore imports GRDB"
store_in_ui="NoteUI never imports NoteStore"
core_only_foundation="NoteCore imports only Foundation"
os_in_telemetry="only NoteTelemetry imports os or OSLog"

expect_import_fail "$grdb" "$core" "import GRDB"
expect_import_fail "$grdb" "$ui" "import GRDB"
expect_import_fail "$grdb" "$app" "import GRDB"
expect_import_fail "$grdb" "$ui_test" "import GRDB"
expect_import_fail "$grdb" "$core_test" "import GRDB"
expect_import_fail "$store_in_ui" "$ui" "import NoteStore"
expect_import_fail "$core_only_foundation" "$core" "import SwiftUI"
expect_import_fail "$core_only_foundation" "$core" "import FoundationExtras"

for form in \
    "@testable import NoteStore" \
    "@preconcurrency import NoteStore" \
    "@_exported import NoteStore" \
    "public import NoteStore" \
    "package import NoteStore" \
    "internal import NoteStore" \
    "fileprivate import NoteStore" \
    "private import NoteStore" \
    "@preconcurrency public import NoteStore" \
    "import struct NoteStore.NoteDatabase" \
    "    import NoteStore"; do
    expect_import_fail "$store_in_ui" "$ui" "$form"
done

for file in "$ui" "$store" "$app" "$ui_test" "$core_test"; do
    for form in "import os" "import OSLog" "import os.log"; do
        expect_import_fail "$os_in_telemetry" "$file" "$form"
    done
done

expect_import_pass "$store" "import GRDB"
expect_import_pass "$telemetry" "import os"
expect_import_pass ios/Packages/NoteTelemetry/Tests/NoteTelemetryTests/Planted.swift "import os"
expect_import_pass ios/Packages/NoteStore/Tests/NoteStoreTests/Planted.swift "import GRDB"
expect_import_pass "$core" "import Foundation"
expect_import_pass "$app" "import NoteStore"
expect_import_pass "$ui" "import NoteStoreKit"
expect_import_pass ios/Packages/NoteUI/Tests/NoteUITests/Planted.swift "import NoteStore"
expect_import_pass "$ui" "// import NoteStore"

for manifest in "$repo"/ios/Packages/*/Package.swift; do
    manifest="${manifest#"$repo/"}"
    for setting in \
        '.enableUpcomingFeature("ExistentialAny")|enableUpcomingFeature:ExistentialAny' \
        '.enableUpcomingFeature("MemberImportVisibility")|enableUpcomingFeature:MemberImportVisibility' \
        '.enableUpcomingFeature("InternalImportsByDefault")|enableUpcomingFeature:InternalImportsByDefault' \
        '.enableUpcomingFeature("NonisolatedNonsendingByDefault")|enableUpcomingFeature:NonisolatedNonsendingByDefault' \
        '.enableUpcomingFeature("InferIsolatedConformances")|enableUpcomingFeature:InferIsolatedConformances' \
        '.strictMemorySafety()|strictMemorySafety' \
        '.treatAllWarnings(as: .error)|treatAllWarnings:error'; do
        written="${setting%%|*}"
        reported="${setting#*|}"
        expect_settings_fail "target lacks $reported" "$manifest without $written" "$(without "$manifest" "$written")"
    done
done

expect_settings_fail "NoteUI target lacks defaultIsolation:MainActor" "NoteUI without default MainActor isolation" \
    "$(replaced ios/Packages/NoteUI/Package.swift ' + [.defaultIsolation(MainActor.self)]' '')"

expect_settings_fail "NoteCore target lacks strictMemorySafety" "NoteCore's target without the strict settings" \
    "$(replaced ios/Packages/NoteCore/Package.swift ', swiftSettings: strictSettings' '')"

expect_settings_fail "NoteCoreTests target lacks strictMemorySafety" \
    "NoteCore with a test target that has no strict settings" \
    "$(replaced ios/Packages/NoteCore/Package.swift 'resources: [.copy("SampleNotes")], swiftSettings: strictSettings' \
        'resources: [.copy("SampleNotes")]')"

for setting in \
    SWIFT_VERSION \
    SWIFT_TREAT_WARNINGS_AS_ERRORS \
    SWIFT_UPCOMING_FEATURE_EXISTENTIAL_ANY \
    SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY \
    SWIFT_UPCOMING_FEATURE_INTERNAL_IMPORTS_BY_DEFAULT \
    SWIFT_APPROACHABLE_CONCURRENCY \
    SWIFT_STRICT_MEMORY_SAFETY \
    SWIFT_DEFAULT_ACTOR_ISOLATION; do
    expect_settings_fail "Note app target has $setting" "project.yml without $setting" \
        "$(without ios/project.yml "$setting:")"
done

expect_settings_fail "Note app target has SWIFT_STRICT_MEMORY_SAFETY = NO" \
    "the app target overriding strict memory safety" \
    "$(replaced ios/project.yml '        PRODUCT_BUNDLE_IDENTIFIER' \
        "        SWIFT_STRICT_MEMORY_SAFETY: NO
        PRODUCT_BUNDLE_IDENTIFIER")"

expect_settings_fail "Invalid manifest" "a NoteUI manifest that doesn't parse" \
    "$(replaced ios/Packages/NoteUI/Package.swift 'let package' 'let package = ')"

swallowed="errors are never swallowed"
hidden_grep_errors='matches="$(grep -rn import ios 2>/dev/''null |''| true)"'
hidden_removal_error='try? FileManager.default.removeItem(at: unfinishedCopy)'

expect_fail "$swallowed" "a script that hides grep's errors" \
    run_check check-errors.sh "$(planted scripts/planted.sh "$hidden_grep_errors")"
expect_fail "$swallowed" "a try? in production code" \
    run_check check-errors.sh "$(planted "$core" "import Foundation
$hidden_removal_error")"
expect_pass "a try? in a test file" run_check check-errors.sh "$(planted "$core_test" "$hidden_removal_error")"
expect_pass "an exception that has not expired" \
    run_check check-errors.sh "$(planted scripts/planted.sh \
        'x=1 |''| true # check-errors: allowed until 2099-01-01 by test-checks: planted')"
expect_fail "expired on 2020-01-01" "an exception that has expired" \
    run_check check-errors.sh "$(planted scripts/planted.sh \
        'x=1 |''| true # check-errors: allowed until 2020-01-01 by test-checks: planted')"

expect_fail "only the Makefile runs xcodegen" "a script that runs xcodegen itself" \
    run_check check-owners.sh "$(replaced scripts/check-settings.sh 'make -s -C "$root" ios-project' \
        '(cd ios && xcodegen gen''erate --quiet)')"
expect_fail "LaunchBackground in the asset catalog is the same color as Palette.paper" "a launch screen whose paper differs" \
    run_check check-owners.sh "$(replaced ios/Note/Assets.xcassets/LaunchBackground.colorset/Contents.json '"0xEC"' '"0xED"')"
expect_fail "Info.plist keys live in the target's info: properties in ios/project.yml" "project.yml generating Info.plist keys" \
    run_check check-owners.sh "$(replaced ios/project.yml '        TARGETED_DEVICE_FAMILY: "1"' \
        '        TARGETED_DEVICE_FAMILY: "1"
        GENERATE_INFOPLIST_FILE: YES
        INFOPLIST_KEY_UILaunchScreen_Generation: YES')"

no_print="no print, debugPrint, dump or NSLog"

for file in "$app" "$store" "$core_test"; do
    for call in 'print("planted")' 'debugPrint("planted")' 'dump(1)' 'NSLog("planted")'; do
        expect_fail "$no_print" "'$call' in $file" run_check check-logging.sh "$(planted "$file" "$call")"
    done
done
expect_pass "a commented-out print" run_check check-logging.sh "$(planted "$app" '// print("planted")')"
expect_pass "a call to printer(" run_check check-logging.sh "$(planted "$app" 'printer("planted")')"

mode="no optional, nil or Bool stands for a mode"

for declaration in \
    "private(set) var renaming: Renaming?" \
    "private var trashed: [TrashedNoteSummary]? = nil" \
    "func leave(now: Date) async throws -> NoteID? {" \
    "let isShown: Bool" \
    "init(isFocused: Bool) {}" \
    "let up = model.undoable != nil"; do
    expect_fail "$mode" "'$declaration' in $ui" run_check check-named-states.sh "$(planted "$ui" "$declaration")"
done
expect_pass "a FocusState Bool" run_check check-named-states.sh "$(planted "$ui" "@FocusState private var isEditing: Bool")"
expect_pass "a predicate" run_check check-named-states.sh "$(planted "$ui" "func isExpired(now: Date) -> Bool { true }")"
note=ios/Packages/NoteCore/Sources/NoteCore/Note.swift
expect_fail "$mode" "a Bool parameter added to NoteCore" \
    run_check check-named-states.sh "$(planted "$core" "static func shown(_ line: Substring, cut: Bool) -> Substring { line }")"
expect_fail "$mode" "an optional added to NoteStore" \
    run_check check-named-states.sh "$(planted "$store" "let closeWords: [String]?")"
expect_fail "$mode" "a second copy of an optional NoteCore had" \
    run_check check-named-states.sh "$(replaced "$note" "public var title: String?" "public var title: String?
    public var title: String?")"
expect_pass "the optionals NoteCore had, with a line added above them" \
    run_check check-named-states.sh "$(replaced "$note" "public var title: String?" "/// Planted.
    public var title: String?")"
expect_pass "an exception on the line above that has not expired" \
    run_check check-named-states.sh "$(planted "$ui" "// check-named-states: allowed until 2099-01-01 by test-checks: planted
var selection: TextSelection?")"
expect_fail "expired on 2020-01-01" "a named-states exception that has expired" \
    run_check check-named-states.sh "$(planted "$ui" "// check-named-states: allowed until 2020-01-01 by test-checks: planted
var selection: TextSelection?")"

no_comments="code has no comments"
summary=ios/Packages/NoteCore/Sources/NoteCore/NoteSummary.swift

expect_fail "$no_comments" "a doc comment added to NoteCore" \
    run_check check-comments.sh "$(replaced "$summary" "public enum Kind" "/// A draft, never saved and so never titled.
    public enum Kind")"
expect_fail "$no_comments" "a comment in a new Swift file" run_check check-comments.sh "$(planted "$ui" "// Explains the next line.")"
expect_fail "$no_comments" "a comment in a new script" run_check check-comments.sh "$(planted scripts/planted.sh $'#!/usr/bin/env bash\n# Explains the next line.')"
expect_pass "a script's interpreter line" run_check check-comments.sh "$(planted scripts/planted.sh "#!/usr/bin/env bash")"
expect_pass "an exception a check reads" run_check check-comments.sh "$(planted "$ui" "// check-named-states: allowed until 2099-01-01 by test-checks: planted")"
expect_pass "a periphery:ignore exception" run_check check-comments.sh "$(planted "$ui" "// periphery:ignore - scan-unused: allowed until 2099-01-01 by test-checks: planted")"
expect_pass "a URL in a string" run_check check-comments.sh "$(planted "$ui" "let site = \"https://example.com\"")"

exists="a doc names only code that exists"
adr=docs/adr/0005-app-structure-and-enforced-boundaries.md

expect_fail "$exists" "an ADR naming a member that was renamed" \
    run_check check-doc-names.sh "$(replaced "$adr" '`WriteModel.leaving`' '`WriteModel.holdsLeaving`')"
expect_fail "$exists" "an ADR naming a type that was deleted" \
    run_check check-doc-names.sh "$(replaced "$adr" '`WriteModel.leaving`' '`SaveSheet.titleToOffer`')"
expect_fail "$exists" "an ADR naming a deleted type alone" \
    run_check check-doc-names.sh "$(replaced "$adr" '`TimedOperation`' '`Op`')"
expect_pass "an ADR naming a type alone that exists" \
    run_check check-doc-names.sh "$(replaced "$adr" '`TimedOperation`' '`LaunchMeasurement`')"
expect_pass "an ADR naming a file" \
    run_check check-doc-names.sh "$(replaced "$adr" '`WriteModel.leaving`' '`WriteModel.swift`')"

query_rules="queries order and filter by NoteRecord rules"
record=ios/Packages/NoteStore/Sources/NoteStore/NoteRecord.swift
summary_record=ios/Packages/NoteStore/Sources/NoteStore/NoteSummaryRecord.swift

expect_fail "$query_rules" "an order that names its column as a string" \
    run_check check-query-rules.sh "$(replaced "$record" '"\(Columns.modifiedAt) DESC, id"' '"modifiedAt DESC, id"')"
expect_fail "$query_rules" "a query that orders by raw SQL" \
    run_check check-query-rules.sh "$(replaced "$summary_record" \
        'ORDER BY \(NoteRecord.mostRecentlyTrashedFirstOrder)' 'ORDER BY trashedAt DESC, id')"
expect_fail "$query_rules" "a column named by its string outside NoteRecord" \
    run_check check-query-rules.sh "$(planted "$store" 'let trashed = NoteRecord.filter(Column("trashedAt") != nil)')"
expect_pass "a migration that names its columns" \
    run_check check-query-rules.sh "$(replaced ios/Packages/NoteStore/Sources/NoteStore/Migrations.swift '    return migrator' \
        '    migrator.registerMigration("planted") { db in try db.create(indexOn: "note", columns: ["trashedAt"]) }
    return migrator')"

named_id="each identifier is a constant in AccessibilityID named by the convention in ADR 0005"
ids=ios/Packages/NoteUI/Sources/NoteUI/AccessibilityID.swift

expect_fail "$named_id" "an identifier of three parts" \
    run_check check-accessibility-ids.sh "$(replaced "$ids" '"notes.undo"' '"notes.undo.button"')"
expect_fail "$named_id" "an identifier with a capital" \
    run_check check-accessibility-ids.sh "$(replaced "$ids" '"drawers.count"' '"drawers.unsortedCount"')"
expect_fail "$named_id" "a sheet named with a dot" \
    run_check check-accessibility-ids.sh "$(replaced "$ids" 'SheetID("rename")' 'SheetID("notes.rename")')"
expect_fail "$named_id" "an identifier given as a string" \
    run_check check-accessibility-ids.sh "$(planted "$ui" 'let planted = Text("").accessibilityIdentifier("notes.planted")')"
expect_pass "a prefix for a repeated element" \
    run_check check-accessibility-ids.sh "$(replaced "$ids" '"notes.row."' '"notes.card."')"

derived_data="every xcodebuild call names its -derivedDataPath"
expect_fail "$derived_data" "check-settings.sh running xcodebuild with no -derivedDataPath" \
    run_check check-derived-data.sh \
    "$(replaced scripts/check-settings.sh ' -derivedDataPath "$root/build/check-settings"' '')"

for script in "$repo"/scripts/check-*.sh; do
    script="$(basename "$script")"
    expect_fail "can't be checked" "$script on a tree without the checked files" \
        run_check "$script" "$(mktemp -d "$scratch/empty.XXXXXX")"
    expect_pass "$script on the clean tree" run_check "$script" "$(fresh_case)"
done

shipped="never edit a migration that has shipped"
migrations=ios/Packages/NoteStore/Sources/NoteStore/Migrations.swift
v1_without_not_null="$(replaced "$migrations" 'table.column("text", .text).notNull()' 'table.column("text", .text)')"

expect_fail "$shipped" "an edit to v1, which main has" run_check check-migrations.sh "$v1_without_not_null"
expect_fail "v1 differs from" "an edit to v1 that doesn't name v1" run_check check-migrations.sh "$v1_without_not_null"
expect_pass "a migration main doesn't have yet" \
    run_check check-migrations.sh "$(replaced "$migrations" '    return migrator' \
        '    migrator.registerMigration("planted") { _ in }
    return migrator')"

one_line_on_main="$(replaced "$migrations" '    return migrator' '    migrator.registerMigration("one-line") { _ in }
    return migrator')"
commit_in "$one_line_on_main" --no-verify -am "ship a one-line migration"
replace_in "$one_line_on_main" "$migrations" '    return migrator' '    migrator.registerMigration("later") { _ in }
    return migrator'
expect_pass "a migration added after a one-line migration main has" run_check check-migrations.sh "$one_line_on_main"

expect_fail "an iOS-only package's test targets are in the Note scheme" "NoteUITests left out of the Note scheme" \
    run_check check-test-targets.sh "$(without ios/project.yml "- package: NoteUI/NoteUITests")"

stated="every rule a check names is stated in CLAUDE.md"

expect_fail "$stated" "a check whose rule name drifted from CLAUDE.md" \
    run_check check-rules.sh "$(replaced scripts/check-imports.sh 'imports os or OSLog", imported)' 'imports os", imported)')"
expect_fail "$stated" "a check whose rule has no CLAUDE.md row" \
    run_check check-rules.sh "$(planted scripts/check-planted.sh 'printf "planted rule: %s:%d\n" file 1')"

expect_fail "planted rule" "a new check script that fails" \
    make -C "$(planted scripts/check-planted.sh 'echo "planted rule: always fails" >&2; exit 1')" check-fast

expect_fail "planted scan" "a new scan script that fails" \
    make -C "$(planted scripts/scan-planted.sh 'echo "planted scan: always fails" >&2; exit 1')" scans

badly_formatted='struct  Spaced{let value=1}'
force_unwrapped='let forced = Int("1")!'

expect_fail "[Spacing]" "a badly formatted file" make -C "$(planted "$core" "$badly_formatted")" lint
expect_pass "make fmt then make lint on a badly formatted file" \
    formatted_then_linted "$(planted "$core" "$badly_formatted")"
expect_fail "[NeverForceUnwrap]" "a force unwrap in production code" \
    make -C "$(planted "$core" "$force_unwrapped")" lint
expect_pass "a force unwrap in a test file" \
    make -C "$(planted "$core_test" "import Testing
$force_unwrapped")" lint

unused="every declaration in app and package sources is used outside tests"
never_called='func plantedButNeverCalled() {}'
expect_fail "$unused" "a function nothing outside tests calls" \
    run_check scan-unused.sh "$(planted "$core" "$never_called")"
expect_pass "an unused function with an exception that has not expired" \
    run_check scan-unused.sh "$(planted "$core" "// periphery:ignore - scan-unused: allowed until 2099-01-01 by test-checks: planted
$never_called")"
expect_fail "expired on 2020-01-01" "an unused-code exception that has expired" \
    run_check scan-unused.sh "$(planted "$core" "// periphery:ignore - scan-unused: allowed until 2020-01-01 by test-checks: planted
$never_called")"
expect_fail "$unused" "a periphery:ignore with no reason" \
    run_check scan-unused.sh "$(planted "$core" "// periphery:ignore
$never_called")"

expect_fail "[Spacing]" "committing a badly formatted file" \
    commit_in "$(hooked_case_with "$core" "$badly_formatted")" -m planted
expect_fail "$store_in_ui" "committing a broken import rule" \
    commit_in "$(hooked_case_with "$ui" "import NoteStore")" -m planted
expect_pass "committing a clean file" commit_in "$(hooked_case_with "$core" "let planted = 1")" -m planted

wait

if [[ -s "$failures" ]]; then
    cat "$failures" >&2
    echo "test-checks: $(grep -c '^test-checks: ' "$failures") failed" >&2
    exit 1
fi
echo "test-checks: every check catches what it guards"
