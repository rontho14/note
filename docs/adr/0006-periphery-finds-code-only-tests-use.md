---
type: decision
title: Periphery finds code only tests use
description: make check-full runs Periphery over the app's own index, with tests left out, and fails on any declaration nothing outside tests uses. Test support moves to a testing library, and anything else keeps a dated, approved exception.
tags: [tooling, checks, dead-code]
generated:
  by: claude-opus-5-5
  at: 2026-12-07
status: stable
decision_status: accepted
sources:
  - CLAUDE.md
  - docs/adr/0005-app-structure-and-enforced-boundaries.md
---

# 0006. Periphery finds code only tests use

## Context and Problem

CLAUDE.md asked for a recorded reason for anything only tests use, and only review enforced it. Review flagged it eight times while view mode was built: public numbers no other module read, a `CaseIterable` conformance nothing iterated, a `DetectedItem.Kind` only one test read, a line break range `ShapeRules` filled in and only tests read, a page source nothing read, and `@discardableResult` added so tests could ignore a result. Each one compiled, passed every test and looked right from the file it was in. A rule review keeps catching is one a check should catch.

## Considered Options

- **A grep script.** It counts the places a name is spelled. It can't tell a read from a write, so `breakRange`, which `ShapeRules` set, looked used, and common names such as `kind` or `range` always match somewhere. Tried on 2026-12-07 and set aside.
- **The compiler.** Swift warns about unused locals, not about unused members, types or public API.
- **Periphery.** It reads the compiler's index, builds a graph of what refers to what, and reports declarations nothing reaches. Leaving the test targets out of the index turns "used only by tests" into "unused", including a property that is assigned but never read.

## Decision

`scripts/scan-unused.sh` builds the Note scheme with indexing on into `build/Periphery`, then runs Periphery over that index with the test targets left out. It fails on every declaration nothing outside tests uses, and names the rule CLAUDE.md states for it.

- It builds into a folder inside the tree it checks, because Periphery's own build uses one cache for every checkout, and a scan of one checkout then read another's code.
- Test support lives in `NoteCoreTesting` and `NoteStoreTesting`, libraries only test targets import, and the scan doesn't report them. `NoteDatabase.openInMemory()` moved into `NoteStoreTesting` for this reason.
- `DatabaseInspection` serves `NoteInvariants`, which `scripts/run-ui-tests.sh` runs and the Note scheme doesn't build, so the scan doesn't report it either.
- Any other exception is a `periphery:ignore` comment that carries a reason, an expiry date and the person who approved it, in the form the script's message gives. The scan fails on one without them or past its date.
- Periphery's check that something `public` is used outside its module is on, and fails with the rule that a declaration is public only when code outside its module uses it. A type public only so its tests can reach it is internal, and those tests use `@testable import`. The scan doesn't report `AccessibilityID`: the UI tests read it from outside `NoteUI`, which is what those identifiers are for, and the scan leaves the tests out.
- A check that needs a build is a `scripts/scan-<name>.sh`. `make check-full` runs every such file through the `SCANS` glob in the Makefile, and the pre-commit hook doesn't, so a commit doesn't wait on a build.

## Consequences

- Periphery is a tool the Mac needs, like `xcodegen`, and the scan stops with the command that installs it when it is missing. The app doesn't link it.
- A declaration only tests use fails `make check-full`, which CI runs on every push, with the file and line.
- `make check-full` builds the app once more for the scan. Since [ADR 0007](0007-fast-local-gate-and-full-suite-in-ci.md), `test-checks.sh` no longer builds scratch copies to test the scan.
- Periphery can miss what it can't see in the index, such as a member reached only through Objective-C or reflection. The app uses neither.
