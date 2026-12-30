# note
minimal and clean note taking app for iOS

## Building the iOS app

Requirements: Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

On a new Mac, finish Xcode's setup once:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -license accept
sudo xcodebuild -runFirstLaunch
```

Then install the pre-commit hook, once per clone:

```bash
make setup
```

Build for the iOS Simulator:

```bash
make
```

Before calling a change done, run the local gate: lint, the checks, the package tests on the Mac, and `NoteUITests` on the check device, `IOS_CHECK_DEVICE` in the [Makefile](Makefile).

```bash
make check
```

CI runs the full suite on every push to `main` and on pull requests, split into parallel jobs: the above, the self-test of the checks, the unused-code scan and every UI test. To run it locally:

```bash
make check-full
```

`make ios-test` runs only the UI tests, built in the `DebugE2E` configuration so that the launch arguments in `ios/Note/E2EHooks.swift` can put the app in a known state. It shares the suites across `UI_TEST_WORKERS` simulators of the device, set in the [Makefile](Makefile), and writes their screenshots to `build/ui-tests/<device> <iOS version>/`. Afterwards `NoteInvariants` reads the app's database on each simulator that ran tests, and the run fails if the database breaks one of its rules. `ONLY=NoteE2ETests/LaunchTests/testLaunchOpensABlankNoteThatKeepsWhatIsTyped` runs a single one, on one simulator. `UI_TEST_PART=2/3` runs the second of three parts of the suites, which is how CI shares them across runners.

`make fuzz` runs the randomized tests, the `FuzzTests` suites, with a new seed and many more iterations than `make check` gives them. It prints the seed first, so a crash can be repeated, and a failure names the one iteration to run again. GitHub Actions runs it every week, and by hand from the Actions tab with a seed and a count of your own.

```bash
make fuzz FUZZ_SEED=42 FUZZ_ITERATIONS=1
```

To see the app on several iPhones, and on iOS 26, the oldest version it supports:

```bash
make ios-test-devices
```

It runs the UI tests on every device in `IOS_TEST_DEVICES` in the [Makefile](Makefile), each written `<device>@<iOS>`. The simulators it needs are created on the first run. The iOS runtimes are not: install iOS 26 once in Xcode > Settings > Components.

`make fmt` fixes formatting that `make check` rejects.

The Xcode project is generated from [ios/project.yml](ios/project.yml) and is not checked in. Change the spec, never the `.xcodeproj`. `make ios-project` regenerates it if you want to open it in Xcode; `make clean` removes it and the build output.

## Fonts

The bundled fonts and their license files are in `NoteUI`'s `Fonts` folder. [DESIGN.md](docs/DESIGN.md#fonts-and-licenses) names each face, its license and its copyright line.
