#!/bin/bash
set -euo pipefail

APP_NAME="GitHub Contributions"
ZIP="GitHubContributions.zip"
MIN_MACOS=14
INSTALL_DIR="${INSTALL_DIR:-/Applications}"
RELEASE_URL="${RELEASE_URL:-https://github.com/SekulDev/GithubContributionWidgetMacOS/releases/latest/download}"
TARGET="$INSTALL_DIR/$APP_NAME.app"

TMP=""
STAGING_DIR=""
INSTALLED=0

cleanup() {
    if [ -n "$TMP" ]; then rm -rf "$TMP" || true; fi
    if [ -z "$STAGING_DIR" ]; then return; fi

    local backup="$STAGING_DIR/previous/$APP_NAME.app"
    if [ "$INSTALLED" -eq 0 ] && { [ -d "$backup" ] || [ -L "$backup" ]; }; then
        if [ -e "$TARGET" ] || [ -L "$TARGET" ] || ! mv "$backup" "$INSTALL_DIR/"; then
            echo "Could not restore the previous version. Backup kept at $backup." >&2
            return
        fi
    fi
    rm -rf "$STAGING_DIR"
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
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
    TMP="$(mktemp -d)"

    echo "Downloading $APP_NAME..."
    curl -fsSL "$RELEASE_URL/$ZIP" -o "$TMP/$ZIP" || fail "download failed."
    curl -fsSL "$RELEASE_URL/$ZIP.sha256" -o "$TMP/$ZIP.sha256" || fail "checksum download failed."

    (cd "$TMP" && shasum -a 256 -c "$ZIP.sha256" >/dev/null 2>&1) ||
        fail "the download is corrupted (checksum mismatch). Please try again."

    ditto -x -k "$TMP/$ZIP" "$TMP/app"
    codesign --verify --deep --strict "$TMP/app/$APP_NAME.app" || fail "the app's signature is broken."

    echo "Installing to $INSTALL_DIR..."
    STAGING_DIR="$(mktemp -d "$INSTALL_DIR/.github-contributions.XXXXXX")"
    local staged="$STAGING_DIR/$APP_NAME.app"
    ditto "$TMP/app/$APP_NAME.app" "$staged"

    if [ -d "$TARGET" ]; then
        mkdir "$STAGING_DIR/previous"
        mv "$TARGET" "$STAGING_DIR/previous/" ||
            fail "macOS blocked the update. Allow your terminal in System Settings > Privacy & Security > App Management, then try again."
    fi
    mv "$staged" "$INSTALL_DIR/" || fail "could not install the new version."
    INSTALLED=1
    pkill -f "$TARGET/Contents/" 2>/dev/null || true

    echo "Installed $APP_NAME $(defaults read "$TARGET/Contents/Info" CFBundleShortVersionString)."
    open "$TARGET" || echo "Could not open it automatically. Open it from $INSTALL_DIR."
}

main "$@"
