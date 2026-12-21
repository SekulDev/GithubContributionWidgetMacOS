#!/bin/bash
set -euo pipefail

APP_NAME="GitHub Contributions"
ZIP="GitHubContributions.zip"
MIN_MACOS=14
INSTALL_DIR="${INSTALL_DIR:-/Applications}"
RELEASE_URL="${RELEASE_URL:-https://github.com/SekulDev/GithubContributionWidgetMacOS/releases/latest/download}"

TMP=""
STAGED=""

cleanup() {
    if [ -n "$TMP" ]; then rm -rf "$TMP"; fi
    if [ -n "$STAGED" ]; then rm -rf "$STAGED"; fi
}

fail() {
    echo "Error: $1" >&2
    exit 1
}

main() {
    [ "$(uname -s)" = "Darwin" ] || fail "this app only runs on macOS."
    [ "$(sw_vers -productVersion | cut -d. -f1)" -ge "$MIN_MACOS" ] ||
        fail "macOS $MIN_MACOS or later is required."

    mkdir -p "$INSTALL_DIR" 2>/dev/null || true
    [ -w "$INSTALL_DIR" ] ||
        fail "no permission to write to $INSTALL_DIR. Use an administrator account, or set INSTALL_DIR=\"\$HOME/Applications\"."

    trap cleanup EXIT
    TMP="$(mktemp -d)"

    echo "Downloading $APP_NAME..."
    curl -fsSL "$RELEASE_URL/$ZIP" -o "$TMP/$ZIP" || fail "download failed."
    curl -fsSL "$RELEASE_URL/$ZIP.sha256" -o "$TMP/$ZIP.sha256" || fail "checksum download failed."

    (cd "$TMP" && shasum -a 256 -c "$ZIP.sha256" >/dev/null 2>&1) ||
        fail "the download is corrupted (checksum mismatch). Please try again."

    ditto -x -k "$TMP/$ZIP" "$TMP/app"
    codesign --verify --deep --strict "$TMP/app/$APP_NAME.app" || fail "the app's signature is broken."

    echo "Installing to $INSTALL_DIR..."
    local target="$INSTALL_DIR/$APP_NAME.app"
    STAGED="$INSTALL_DIR/.$APP_NAME.$$"
    ditto "$TMP/app/$APP_NAME.app" "$STAGED"

    if [ -d "$target" ]; then
        mv "$target" "$TMP/previous.app" ||
            fail "macOS blocked the update. Allow your terminal in System Settings > Privacy & Security > App Management, then try again."
    fi
    mv "$STAGED" "$target"
    pkill -f "$target/Contents/" 2>/dev/null || true

    echo "Installed $APP_NAME $(defaults read "$target/Contents/Info" CFBundleShortVersionString)."
    open "$target" || echo "Could not open it automatically. Open it from $INSTALL_DIR."
}

main "$@"
