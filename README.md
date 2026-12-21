# GitHub Contribution Widget for macOS

A simple macOS widget that displays your GitHub contribution graph directly on your desktop.

<img src="image.png" alt="Github Contribution Widget"/>

## About This Project

This app was created in a "one-time vibe" coding session. I had never worked with Swift or macOS development before, but I wanted to see my GitHub contributions as a desktop widget - so I just built it. It's nothing fancy, just a straightforward contribution graph on your desktop.

If you have suggestions, improvements, or bug fixes, feel free to open a pull request!

**Don't forget to leave a star! ⭐️**

## Requirements

- macOS 14 (Sonoma) or later
- A Mac with Apple silicon or a T2 chip

## Installation

Run this in Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/SekulDev/GithubContributionWidgetMacOS/main/install.sh | bash
```

It downloads the latest release, puts **GitHub Contributions** in your Applications folder and opens it. You don't need Xcode. To update, run the same command again.

> Please don't download the zip from the Releases page in a browser. The app isn't notarized by Apple, so macOS blocks it when it comes from a browser.

## Widget Setup Guide

### Step 1: Add Your GitHub Account

1. Open the app and click **"Add Account"** in the sidebar
2. Click **"Copy Code and Open GitHub"**, paste the code and authorize the app
3. Repeat for every account you want to track. GitHub connects the account you're signed in to in your browser, so switch accounts there first

### Step 2: Add Widget to Desktop

1. Right-click on your desktop
2. Select **"Edit Widgets"** from the menu
3. Find **"GitHub Contributions"** in the list
4. Drag your preferred widget size to the desktop

### Step 3: Configure Your Widget

1. Right-click on the newly added widget
2. Select **"Edit Widget"**
3. Choose your GitHub account from the list
4. Click **"Done"** to save your settings

**You're all set!** Enjoy tracking your contributions right from your desktop.

Upgrading from a version that used personal access tokens? Add your account in the app, choose it in each widget, and delete the old token on GitHub.

## How Sign-In Works

The app signs you in through a [GitHub App](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-a-user-access-token-for-a-github-app#using-the-device-flow-to-generate-a-user-access-token) using the OAuth device flow, like a CLI. There is no backend and no client secret.

- **Refreshing:** access tokens last 8 hours and are renewed by the widget in the background. You only have to reconnect if you revoke access, or if no widget and no app launch renews the token for 6 months.
- **Storage:** tokens are kept in `~/Library/Application Support/GithubContributionWidget`, encrypted with a key held by your Mac's Secure Enclave. A copy of the file is useless on any other machine. As with most CLIs, other unsandboxed software running under your user account could still use it.
- **Permissions:** the GitHub App requests none.

### Registering the GitHub App

Only needed for forks that want their own GitHub App:

1. Open the [prefilled registration page](https://github.com/settings/apps/new?name=Contribution%20Widget%20macOS&url=https://github.com/SekulDev/GithubContributionWidgetMacOS&public=true&webhook_active=false)
2. Check **"Enable Device Flow"**, leave token expiration on and all permissions at **"No access"**
3. Allow installation on **"Any account"**, otherwise only the owner can sign in
4. Copy the **Client ID** into `githubClientID` in `Shared/Config.swift`

## Development

You need Xcode 26 or later. Open `GithubContributionWidgetMacOS.xcodeproj` and run the `GithubContributionWidgetMacOS` scheme.

Debug builds are a separate app, so they can be installed next to the release:

|                | Release                                      | Debug                                            |
| -------------- | -------------------------------------------- | ------------------------------------------------ |
| App name       | GitHub Contributions                         | GitHub Contributions Dev                         |
| Icon           | Normal                                       | Orange "DEV" banner                              |
| Name in widget gallery | GitHub Activity                      | GitHub Activity (Dev)                            |
| Bundle ID      | `io.github.sekuldev.GithubContributionWidget` | `io.github.sekuldev.GithubContributionWidget.dev` |
| Accounts folder | `GithubContributionWidget`                  | `GithubContributionWidget-Dev`                   |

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
