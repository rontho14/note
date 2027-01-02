# Note

A minimal note-taking app for iPhone. Everything stays on the phone.

## Source of truth

The documents in `docs/` are the source of truth.

- [docs/VISION.md](docs/VISION.md) says what the app does.
- [docs/DESIGN.md](docs/DESIGN.md) says how it looks.
- [docs/SECURITY.md](docs/SECURITY.md) says what the app protects, from whom, and the rules that follow.
- [docs/PERFORMANCE.md](docs/PERFORMANCE.md) says how fast it has to be, at what size, and how it fails safely.
- [docs/adr](docs/adr/index.md) holds the decisions and the reasons for them.

## Status

- The app has no users and holds no real notes.
- The author will not use it until the first version is complete. The first version is all five steps of the build order in VISION.md.
- So there are no notes to protect during development. Don't reorder work or add stopgaps for that.
- The data rules still apply in full. Text is stored byte for byte and every migration is tested, because the app will hold real notes once it is finished.

## Rules

Done means `make check` passes, plus `make ios-test ONLY=NoteE2ETests/<Suite>` for the UI test suites a change to a screen touches. CI runs `make check-full` on every push to `main`, as [ADR 0007](docs/adr/0007-fast-local-gate-and-full-suite-in-ci.md) says. Run `make setup` once to install the pre-commit hook.

A rule that gets broken twice gets a check. When a correction repeats a rule below that only review enforces, add the check in the same change and move the rule's row to it. A check that hasn't caught anything in two months, or that costs more than it catches, is deleted.

| Rule | Enforced by |
|---|---|
| Only `NoteStore` imports GRDB. `NoteUI` never imports `NoteStore`. `NoteCore` imports only Foundation. Only `NoteTelemetry` imports `os` or `OSLog`. | `scripts/check-imports.sh` |
| No `print`, `debugPrint`, `dump` or `NSLog`. | `scripts/check-logging.sh` |
| No code that can make a network request. | `scripts/check-network.sh` |
| Code has no comments. Say it with a name, a type or a test. The only comments kept are ones a tool reads: `swift-tools-version`, a check's `allowed until` exception and `periphery:ignore`. | `scripts/check-comments.sh` |
| The strict compiler settings stay on in every `Package.swift` and the app target. | `scripts/check-settings.sh` |
| Code is formatted. No force unwraps, `try!` or implicitly unwrapped optionals outside tests. | swift-format lint, configured in `.swift-format` |
| Errors are never swallowed: no `2>/dev/null` or `\|\| true` in scripts, no `try?` in app or package sources. | `scripts/check-errors.sh` |
| Only the Makefile runs xcodegen: scripts generate the Xcode project with `make ios-project`. Info.plist keys live in the target's `info:` properties in `ios/project.yml`. `LaunchBackground` in the asset catalog is the same color as `Palette.paper`. | `scripts/check-owners.sh` |
| An iOS-only package's test targets are in the Note scheme. | `scripts/check-test-targets.sh` |
| Every check fails on a planted violation and names its rule. | `scripts/test-checks.sh` |
| A check is a `scripts/check-<name>.sh`. `make check-fast` runs every such file, so a new check needs no wiring. A check that needs a build of the app is a `scripts/scan-<name>.sh`, which `make check-full` runs and the pre-commit hook doesn't. | The `CHECKS` and `SCANS` globs in the Makefile |
| Text is stored byte for byte. | `NoteStorageTests` |
| An empty note is never stored. | `NoteStore` refuses one, tested by `NoteStorageTests`, and `NoteInvariants` reads every simulator's database after the UI tests |
| The search index holds one entry for each stored note, written in the note's own transaction. | `v4`'s triggers, tested by `SearchIndexTests` and `MigrationTests`, and `NoteInvariants` reads every simulator's database after the UI tests |
| Each note is in `Unsorted` or in one drawer that exists. | `v6`'s foreign key, tested by `DrawerTests`, and `NoteInvariants` reads every simulator's database after the UI tests |
| Every interactive element and each screen's outermost view has an accessibility identifier. Each identifier is a constant in `AccessibilityID` named by the convention in ADR 0005. | `scripts/check-accessibility-ids.sh` for the names, and review for which elements have one |
| A model owns its state. A view reads it and calls the model's named actions, and never hands the model's own state back to it. | Review only: a judgment call |
| Before adding a helper, constant, schedule or state type, look for one that already does the job and extend it. | Review only: a judgment call |
| Never edit `ios/Note.xcodeproj`. | It is generated from `ios/project.yml` and gitignored. |
| Never add a dependency without an ADR. | Review only |
| Queries order and filter by NoteRecord rules. `NoteRecord.Columns` names each column a query orders, filters or changes by, once. | Review only |
| Never edit a migration that has shipped. | `scripts/check-migrations.sh`, and `MigrationTests` upgrades a database from an earlier version |
| A change to behavior a doc describes updates that doc in the same commit. A doc names only code that exists. A doc names where a value lives, such as a Makefile variable, a script or a type, and never copies the value: no counts, device names or lists. | `scripts/check-doc-names.sh` for every `Type.member` in VISION.md, DESIGN.md, SECURITY.md, PERFORMANCE.md and the ADRs and every name SECURITY.md, PERFORMANCE.md or an ADR gives alone in backticks, and review for the rest: a judgment call |
| New `scripts/test-checks.sh` cases go through `expect_fail`, `expect_pass` and the existing fixture helpers. | Review only |
| Each state a value can be in is a named case. No optional, nil or Bool stands for a mode. No placeholder value, such as an empty value, a zero or a default, stands for none. | Review only: a judgment call. SwiftUI bindings that are optional by API, such as a selection, are fine. |
| A name says its main side effect. | Review only: a judgment call |
| Every declaration in app and package sources is used outside tests. A declaration is public only when code outside its module uses it. Test support lives in a `NoteCoreTesting` or `NoteStoreTesting` library, and anything else only tests use keeps a recorded reason. | `scripts/scan-unused.sh`, which builds the app and runs Periphery |
| Settled decisions in the ADRs are not reopened in review without new information. | Review only |
| Build today what can be built today. Linear issues are guidance, not a schedule: never put off work because an issue plans it for later. Put off only what would need temporary code. | Review only |
| Commit straight to `main`. | Review only |
