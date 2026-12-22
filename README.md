# GitHub Contribution Widget for macOS

A simple macOS widget that displays your GitHub or GitLab contribution graph directly on your desktop.

<img src="image.png" alt="Github Contribution Widget"/>

## Features

- Contribution graph right on your desktop
- GitHub, gitlab.com and self-hosted GitLab accounts
- Several accounts, with a different one in each widget or a few combined into one graph
- Six themes with light and dark appearances, including seasonal ones for Halloween and Winter
- Automatic refresh about every 30 minutes
- Click the widget to open your profile (single-account widgets)
- Sign-in through the browser, with no personal access tokens to create
- Tokens encrypted with your Mac's Secure Enclave, and no backend in between

## About This Project

This app is vibe coded. I had never worked with Swift or macOS development before, but I wanted to see my GitHub contributions as a desktop widget - so I just built it.

Let's be honest: it's slop that just works. It does its job on my desktop, but it's nothing solid, so don't expect polished code or a serious product.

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

### Step 1: Add Your Account

1. Open the app and click **"Add Account"** in the sidebar
2. Choose **GitHub** or **GitLab**. For a self-hosted GitLab, enter its address and [application ID](#connecting-a-self-hosted-gitlab)
3. Click **"Copy Code and Open…"**, paste the code and authorize the app
4. Repeat for every account you want to track. The account you're signed in to in your browser is the one that gets connected, so switch accounts there first

### Step 2: Add Widget to Desktop

1. Right-click on your desktop
2. Select **"Edit Widgets"** from the menu
3. Find **"GitHub Contributions"** in the list
4. Drag your preferred widget size to the desktop

### Step 3: Configure Your Widget

1. Right-click on the newly added widget
2. Select **"Edit Widget"**
3. Choose a theme: **Auto**, **GitHub**, **GitLab**, **Halloween**, **Winter** or **Monochrome**. Auto, the default, is the GitHub theme, except for Halloween on October 31 and Winter on December 24–26
4. Choose **System**, **Light**, or **Dark** under **Appearance**. System is the default and follows your Mac's appearance
5. Choose your account from the list
6. Click **"Done"** to save your settings

**You're all set!** Enjoy tracking your contributions right from your desktop.

Upgrading from a version that used personal access tokens? Add your account in the app, choose it in each widget, and delete the old token on GitHub.

### Combining Accounts

To see several accounts in one graph, for example your private GitHub and your company's GitLab, turn on **"Combine Accounts"** in the widget settings and choose them under **"Accounts to Combine"**. Each day then shows the sum of their contributions. The switch is off by default and applies only to that widget. Turning it off brings back the single account you had before.

If one of the accounts can't be loaded, the widget tells you which one instead of showing an incomplete sum.

## How Sign-In Works

The app signs you in through a [GitHub App](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-a-user-access-token-for-a-github-app#using-the-device-flow-to-generate-a-user-access-token) or a [GitLab application](https://docs.gitlab.com/api/oauth2/#device-authorization-grant-flow) using the OAuth device flow, like a CLI. There is no backend and no client secret.

- **Refreshing:** access tokens last 8 hours on GitHub and 2 hours on GitLab, and are renewed by the widget in the background. You only have to reconnect if you revoke access, or, on GitHub, if no widget and no app launch renews the token for 6 months.
- **Storage:** tokens are kept in `~/Library/Application Support/GithubContributionWidget`, encrypted with a key held by your Mac's Secure Enclave. A copy of the file is useless on any other machine. As with most CLIs, other unsandboxed software running under your user account could still use it.
- **Permissions:** the GitHub App requests none. On GitLab the app asks for `read_user`, the narrowest scope that can read your activity.

GitLab has no stable API for its contribution calendar, so the widget counts your activity events (pushes, comments, issues, merge requests and designs) from the last 20 weeks, up to 10,000 events. Days follow your Mac's time zone.

### Connecting a Self-Hosted GitLab

Needs GitLab 17.2 or later, served over HTTPS. Every instance needs its own application. You can create one for yourself, or an administrator can create one for everybody:

1. Open `https://<your-gitlab>/-/user_settings/applications` (or **Admin > Applications**) and add a new application
2. Enter any name, and `http://localhost` as the redirect URI. It isn't used, but GitLab requires one
3. Turn **"Confidential"** off, and turn **"Device authorization grant"** on if your version shows it
4. Select the **`read_user`** scope and save
5. Paste the **Application ID** into the app. You don't need the secret

### Registering the GitHub App

Only needed for forks that want their own GitHub App:

1. Open the [prefilled registration page](https://github.com/settings/apps/new?name=Contribution%20Widget%20macOS&url=https://github.com/SekulDev/GithubContributionWidgetMacOS&public=true&webhook_active=false)
2. Check **"Enable Device Flow"**, leave token expiration on and all permissions at **"No access"**
3. Allow installation on **"Any account"**, otherwise only the owner can sign in
4. Copy the **Client ID** into `githubClientID` in `Shared/Config.swift`

### Registering the gitlab.com Application

Create an application on gitlab.com with the [same settings](#connecting-a-self-hosted-gitlab) and copy its **Application ID** into `gitlabClientID` in `Shared/Config.swift`. While it's empty, the app asks for an application ID for gitlab.com too.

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

### Checks

Install the linter once with `brew install swiftlint`. The formatter, `swift format`, comes with Xcode.

| Command             | What it does                                             |
| ------------------- | -------------------------------------------------------- |
| `make format`       | Formats the code                                         |
| `make format-check` | Checks the formatting without changing files             |
| `make lint`         | Runs SwiftLint                                           |
| `make test`         | Builds the app and runs the tests                        |
| `make check`        | Runs all three checks, like CI does on every pull request |

Rules for coding agents are in `AGENTS.md`.

### Adding a Theme

1. Add a `ColorTheme` with a light and a dark palette in `GithubContributionWidget/ColorTheme.swift`. If the colors depend on more than the appearance, for example on the date, write a new type that conforms to `Theme` instead, like `AutoTheme`
2. Add a case with its name and theme to `ThemeOption`, which is the list in the widget settings
3. For a seasonal theme, add its dates to `AutoTheme`

Don't change the names of existing options, because widgets save them.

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
