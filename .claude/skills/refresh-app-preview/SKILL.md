---
name: refresh-app-preview
description: Rebuild and reopen the current macOS Debug app after changes to app or widget sources, assets, or build settings in this repository.
---

# Refresh the app preview

1. Run `make preview` from the repository root after a coherent batch of app changes. It incrementally builds the app and widget, then opens the newly built GitHub Contributions Dev app. Keep it sequential with other Xcode builds in this checkout.
2. Fix build failures caused by your changes and rerun. If launch requires GUI permission, use the normal approval flow. If launch is unavailable, report whether the build succeeded and what blocked the launch.
3. If you changed the widget, inspect the Dev widget when available. macOS controls when desktop widgets render their next timeline.

Follow `AGENTS.md` for the required formatting and checks. Refresh the preview again if subsequent edits affect the app or widget.
