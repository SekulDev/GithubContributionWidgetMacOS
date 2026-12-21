# Agent instructions

Rules for every coding agent working in this repository. `CLAUDE.md` only imports this file, so edit the rules here.

## Before you finish

After changing code, the project file or build configuration:

1. Run `make format`.
2. Run `make check` and fix everything it reports. It checks formatting, lints, builds the app and runs the tests, the same as CI does on every pull request.

Don't report the work as done while `make check` fails. If you can't run it, say so. Fix the cause of a lint error instead of disabling the rule.

## Local app preview

After each coherent batch of changes to app or widget sources, assets, or build settings, follow the [refresh-app-preview skill](.claude/skills/refresh-app-preview/SKILL.md) to rebuild and reopen the Debug app. Run it again if you change the app after the last refresh.

## Code style

- Do not add comments in code. Write one only if it is really, really needed or the user asks for it.
- Do not put the header comment with the file name, author or date at the top of Swift files.
- Keep constants such as the GitHub App client ID in `Shared/Config.swift`.

## Tests

- Tests live in `Tests` and use Swift Testing (`import Testing`), not XCTest.
- The test bundle compiles the sources it tests and doesn't launch the app, so don't import the app module.
- Tests must not use the network or the real accounts folder. Use `FakeServer` and `withTemporaryStore` from `Tests/Support`.
- Nest every suite that uses `AccountStore` in `SecureEnclaveTests`, otherwise parallel tests hang.
