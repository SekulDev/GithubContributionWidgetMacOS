# GitHub Contribution Widget for macOS

A simple macOS widget that displays your GitHub contribution graph directly on your desktop.

<img src="image.png" alt="Github Contribution Widget"/>

## About This Project

This app was created in a "one-time vibe" coding session. I had never worked with Swift or macOS development before, but I wanted to see my GitHub contributions as a desktop widget - so I just built it. It's nothing fancy, just a straightforward contribution graph on your desktop.

If you have suggestions, improvements, or bug fixes, feel free to open a pull request!

**Don't forget to leave a star! ⭐️**

## Requirements

- macOS 14 (Sonoma) or later

## Installation

Run this in Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/SekulDev/GithubContributionWidgetMacOS/main/install.sh | bash
```

It downloads the latest release, puts **GitHub Contributions** in your Applications folder and opens it. You don't need Xcode. To update, run the same command again.

> Please don't download the zip from the Releases page in a browser. The app isn't notarized by Apple, so macOS blocks it when it comes from a browser.

## Widget Setup Guide

### Step 1: Generate Personal Access Token

1. Visit [GitHub Personal Access Tokens](https://github.com/settings/tokens)
2. Click **"Generate new token"**
3. Select **"Classic"** token type
4. Choose **"No expiration"** for duration
5. Check **"user:read"** permission
6. Click **"Generate token"** and copy it securely

### Step 2: Add Widget to Desktop

1. Right-click on your desktop
2. Select **"Edit Widgets"** from the menu
3. Find **"GitHub Contributions"** in the list
4. Drag your preferred widget size to the desktop

### Step 3: Configure Your Widget

1. Right-click on the newly added widget
2. Enter your GitHub username
3. Paste the personal access token you generated
4. Click **"Done"** to save your settings

**You're all set!** Enjoy tracking your contributions right from your desktop.

## Development

You need Xcode 26 or later. Open `GithubContributionWidgetMacOS.xcodeproj` and run the `GithubContributionWidgetMacOS` scheme.

Debug builds are a separate app, so they can be installed next to the release:

|                | Release                                      | Debug                                            |
| -------------- | -------------------------------------------- | ------------------------------------------------ |
| App name       | GitHub Contributions                         | GitHub Contributions Dev                         |
| Icon           | Normal                                       | Orange "DEV" banner                              |
| Name in widget gallery | GitHub Activity                      | GitHub Activity (Dev)                            |
| Bundle ID      | `io.github.sekuldev.GithubContributionWidget` | `io.github.sekuldev.GithubContributionWidget.dev` |

### Releasing

Push a version tag from `main`. GitHub Actions builds the app and publishes the release. Pushes to `main` without a tag only check that it builds:

```bash
git checkout main && git pull
git tag v1.0.0
git push origin v1.0.0
```

To build the same package locally, run `scripts/build-release.sh 1.0.0`.

## Contributing

Contributions are welcome! Feel free to:

- Report bugs
- Suggest new features
- Submit pull requests
- Improve documentation

## License

MIT License - feel free to use this however you want.

## Acknowledgments

Built with Swift and SwiftUI for macOS. This was a fun learning experience diving into Apple's ecosystem for the first time!

---

**Note:** This is a passion project created out of personal need. The code might not be perfect, but it works!
