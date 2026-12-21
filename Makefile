SOURCES := Shared GithubContributionWidget GithubContributionWidgetMacOS Tests
TEST_RESULTS := build/Tests.xcresult

.PHONY: check format format-check lint test

check: format-check lint test

format:
	swift format --in-place --recursive --parallel $(SOURCES)

format-check:
	swift format lint --strict --recursive --parallel $(SOURCES)

lint:
	swiftlint lint --strict --quiet $(SOURCES)

test:
	rm -rf $(TEST_RESULTS)
	xcodebuild test \
		-quiet \
		-scheme GithubContributionWidgetMacOS \
		-destination "platform=macOS" \
		-derivedDataPath build/DerivedData \
		-resultBundlePath $(TEST_RESULTS) \
		CODE_SIGN_IDENTITY="-" \
	|| { xcrun xcresulttool get test-results summary --path $(TEST_RESULTS); exit 1; }
