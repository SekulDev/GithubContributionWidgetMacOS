SOURCES := Shared GithubContributionWidget GithubContributionWidgetMacOS Tests
TEST_RESULTS := build/Tests.xcresult
DERIVED_DATA := build/DerivedData
DEBUG_APP := $(abspath $(DERIVED_DATA))/Build/Products/Debug/GitHub Contributions Dev.app

.PHONY: check format format-check lint test preview

check: format-check lint test

format:
	swift format --in-place --recursive --parallel $(SOURCES)

format-check:
	swift format lint --strict --recursive --parallel $(SOURCES)

lint:
	swiftlint lint --strict --quiet $(SOURCES)

preview:
	xcodebuild build \
		-quiet \
		-scheme GithubContributionWidgetMacOS \
		-configuration Debug \
		-destination "platform=macOS" \
		-derivedDataPath "$(DERIVED_DATA)" \
		CODE_SIGN_IDENTITY="-"
	xcrun swift scripts/quit-preview.swift "$(DEBUG_APP)"
	open -n "$(DEBUG_APP)"

test:
	rm -rf $(TEST_RESULTS)
	xcodebuild test \
		-quiet \
		-scheme GithubContributionWidgetMacOS \
		-destination "platform=macOS" \
		-derivedDataPath "$(DERIVED_DATA)" \
		-resultBundlePath $(TEST_RESULTS) \
		CODE_SIGN_IDENTITY="-" \
	|| { xcrun xcresulttool get test-results summary --path $(TEST_RESULTS); exit 1; }
