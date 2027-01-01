---
type: decision
title: A fast local gate, and the full suite in CI
description: make check runs lint, the checks, the package tests and NoteUITests in a few minutes on the Mac. GitHub Actions runs make check-full, which adds the self-test of the checks, the unused-code scan and every UI test, on every push to main.
tags: [tooling, checks, ci]
generated:
  by: claude-opus-5-5
  at: 2026-12-14
status: stable
decision_status: accepted
sources:
  - CLAUDE.md
  - Makefile
  - docs/adr/0005-app-structure-and-enforced-boundaries.md
  - docs/adr/0006-periphery-finds-code-only-tests-use.md
---

# 0007. A fast local gate, and the full suite in CI

## Context and Problem

`make check` was the definition of done and ran before every commit an agent made. It took more than 17 minutes and wrote about 20 GB of build data each run. Most of both came from `scripts/test-checks.sh`, which ran `xcodebuild` in about 40 copies of the repo to test `check-settings.sh`, and built the app twice more to test the unused-code scan. Xcode kept a build folder for every copy, and on 2026-12-14 they had filled the 2 TB disk. There was no CI, so every check depended on one laptop and one long command.

An outside review on 2026-12-14 found the app's own tests sound and the checks around them out of proportion to a one-person app with no users yet, with about a third of the commits spent on tooling.

## Considered Options

- **Keep one gate, make it cheaper.** The UI tests alone take most of 17 minutes, so the gate stays slow.
- **Move everything to CI.** Agents then learn about a broken package test only after a push.
- **A fast local gate and the full suite in CI.** Chosen.

## Decision

- `make check` is the local gate and the definition of done: lint, the `scripts/check-*.sh` checks, the package tests on the Mac, and `NoteUITests` on one simulator. A change to a screen also runs the UI test suites that cover it, with `make ios-test ONLY=NoteE2ETests/<Suite>`.
- `make check-full` adds `scripts/test-checks.sh`, the scans and every UI test. `.github/workflows/check.yml` runs the same targets on every push to `main` and on pull requests, on GitHub's `xcode-27` runner with the Xcode the Mac uses. The repository is public, so the runner is free.
- CI splits `make check-full` into jobs that run at once: `make check-off-simulator`, and `make ios-test` in parts, each on its own runner with the workflow's own `UI_TEST_WORKERS`. More simulators than that starve a hosted runner, and UI tests then fail on waits that a passing app meets. `UI_TEST_PART` picks a job's part, and `scripts/run-ui-tests.sh` deals the suites out, so a new suite needs no change to the workflow. More jobs would be slower, because GitHub often has few `xcode-27` runners free and cancels a job that waits too long for one.
- The UI test run builds everything before it boots a simulator, because a simulator's first boot takes most of the machine for minutes.
- A failed UI test run prints each failure's message, and CI keeps its result bundle and screenshots as an artifact.
- The `FuzzTests` suites in `NoteCore` and `NoteStore` check properties on random text, through `Fuzz` in `NoteCoreTesting`. They run with the package tests from a fixed seed, so a failure there comes from the change and not from chance. `make fuzz` runs only them, from a new seed and for longer, and `.github/workflows/fuzz.yml` does so weekly or by hand. It never gates a push. Iteration `n` uses the seed plus `n`, so a failure repeats alone. A failure it finds becomes a test of its own with the exact input.
- The pre-commit hook runs `make check-fast`, and `scripts/test-checks.sh` too when the commit touches `scripts/`, the Makefile or the hook.
- `check-settings.sh` reads the settings from each `Package.swift` and from `ios/project.yml` instead of asking `xcodebuild`, so no check builds or resolves packages.
- These checks are deleted: `check-rules.sh`, which matched CLAUDE.md's wording to error messages; `check-query-rules.sh`, whose orderings the store tests already prove; `check-named-states.sh`, whose rule stays as a review judgment; and `check-derived-data.sh`, which guarded a problem only the self-test had.
- A check that hasn't caught anything in two months, or that costs more than it catches, is deleted.

## Consequences

- A commit waits seconds and a task a few minutes, and neither leaves build data behind beyond `build/`.
- Commits go straight to `main`, so CI checks a change after it is pushed. A failure there is fixed in the next commit.
- CI installs `xcodegen` and Periphery from Homebrew, whose versions can run ahead of the Mac's.
- `make ios-test-devices` still runs on request on the Mac. The CI runner has no iOS 26 runtime.
