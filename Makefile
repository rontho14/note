IOS_DIR := ios
IOS_CHECK_DEVICE ?= iPhone 14 Pro Max@latest
IOS_TEST_DEVICES ?= $(IOS_CHECK_DEVICE),iPhone 15@latest,iPhone 17 Pro@latest,iPhone 17e@latest,iPhone 14 Pro Max@26
DEVICES ?= $(IOS_CHECK_DEVICE)
UI_TEST_WORKERS ?= 4
UI_TEST_PART ?= 1/1
DERIVED_DATA := build/DerivedData
CHECKS := $(patsubst scripts/%.sh,%,$(wildcard scripts/check-*.sh))
SCANS := $(patsubst scripts/%.sh,%,$(wildcard scripts/scan-*.sh))
SWIFT_SOURCES = $(shell find $(IOS_DIR)/Note $(IOS_DIR)/NoteE2ETests $(IOS_DIR)/Packages -name '*.swift' -not -path '*/.build/*')

.DEFAULT_GOAL := ios-build
.PHONY: setup require-xcodegen fmt lint ios-project ios-build ios-test ios-test-devices unit-tests $(CHECKS) check-fast $(SCANS) scans test-checks test-packages fuzz check check-off-simulator check-full clean

setup: require-xcodegen
	git config core.hooksPath .githooks

require-xcodegen:
	@command -v xcodegen >/dev/null || { echo "xcodegen not found: brew install xcodegen"; exit 1; }

fmt:
	xcrun swift-format format --in-place $(SWIFT_SOURCES)

lint:
	xcrun swift-format lint --strict $(SWIFT_SOURCES)

ios-project: require-xcodegen
	cd $(IOS_DIR) && xcodegen generate --quiet

ios-build: ios-project
	xcodebuild build \
		-project $(IOS_DIR)/Note.xcodeproj \
		-scheme Note \
		-destination 'generic/platform=iOS Simulator' \
		-derivedDataPath $(DERIVED_DATA) \
		-quiet

ios-test: ios-project
	scripts/run-ui-tests.sh $(IOS_DIR)/Note.xcodeproj $(DERIVED_DATA) '$(DEVICES)' '$(ONLY)' '$(UI_TEST_WORKERS)' '$(UI_TEST_PART)'

ios-test-devices: DEVICES = $(IOS_TEST_DEVICES)
ios-test-devices: ios-test

unit-tests:
	$(MAKE) ios-test ONLY=NoteUITests UI_TEST_WORKERS=1

$(CHECKS): check-%: scripts/check-%.sh
	bash $<

check-fast: lint $(CHECKS)

test-checks:
	scripts/test-checks.sh

test-packages:
	scripts/test-packages.sh

fuzz:
	scripts/fuzz.sh

$(SCANS): scan-%: scripts/scan-%.sh
	bash $<

scans: $(SCANS)

check: check-fast test-packages unit-tests

check-off-simulator: check-fast test-checks test-packages scans

check-full: check-off-simulator ios-test

clean:
	rm -rf build $(IOS_DIR)/Note.xcodeproj
