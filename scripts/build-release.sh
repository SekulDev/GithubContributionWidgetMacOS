#!/bin/bash
set -euo pipefail

VERSION="${1:-}"
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Usage: $0 <version>, for example: $0 1.2.0" >&2
    exit 1
fi

cd "$(dirname "$0")/.."

OUT="build/release"
ARCHIVE="$OUT/app.xcarchive"
ZIP="GitHubContributions.zip"

rm -rf "$OUT"
mkdir -p "$OUT"

xcodebuild archive \
    -scheme GithubContributionWidgetMacOS \
    -configuration Release \
    -destination "generic/platform=macOS" \
    -derivedDataPath build/DerivedData \
    -archivePath "$ARCHIVE" \
    CODE_SIGN_IDENTITY="-" \
    MARKETING_VERSION="$VERSION" \
    CURRENT_PROJECT_VERSION="$VERSION"

APP="$ARCHIVE/Products/Applications/GitHub Contributions.app"
WIDGET="$APP/Contents/PlugIns/GithubContributionWidgetExtension.appex"

echo "Checking the built app..."
codesign --verify --deep --strict "$APP"

for bundle in "$APP" "$WIDGET"; do
    entitlements="$(codesign -d --entitlements - --xml "$bundle" 2>/dev/null)"
    if [[ "$entitlements" != *com.apple.security.app-sandbox* ]]; then
        echo "Missing sandbox entitlement: $bundle" >&2
        exit 1
    fi
    if [[ "$entitlements" == *get-task-allow* ]]; then
        echo "Release build allows debugging (get-task-allow): $bundle" >&2
        exit 1
    fi
done

lipo "$APP/Contents/MacOS/GitHub Contributions" -verify_arch arm64 x86_64

ditto -c -k --keepParent "$APP" "$OUT/$ZIP"
(cd "$OUT" && shasum -a 256 "$ZIP" > "$ZIP.sha256")

echo "Created $OUT/$ZIP (version $VERSION)"
