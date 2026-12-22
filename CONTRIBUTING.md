# Contributing

Thanks for helping improve Stowbar.

## Before opening a change

1. Create a focused branch from `main`.
2. Keep product policy in app or CLI orchestration and reusable storage or
   process mechanics in `StowbarCore`.
3. Add or update tests for changed behavior.
4. Run `./script/gate`, which runs all the required checks below (there is no
   hosted CI), or run them one at a time:

```bash
swift test
swift build -c release
./script/build_and_run.sh --verify
./script/check_public_safety.sh
./script/check_project_identity.sh
./script/check_site.sh
```

Do not commit signing credentials, notarization profiles, Sparkle private keys,
release artifacts, clipboard contents, or local Stowbar databases.

## Interface captures

The debug-only demo renderer uses in-memory sample data and does not require
Screen Recording permission:

```bash
STOWBAR_SCREENSHOT_APPEARANCE=dark ./script/capture_demo_screenshot.sh /tmp/stowbar-dark.png
STOWBAR_SCREENSHOT_APPEARANCE=light ./script/capture_demo_screenshot.sh /tmp/stowbar-light.png
```

Inspect both appearances for visible interface changes. Generated captures stay
outside source control.

## Issues

Use the bug report or feature request form. Remove any clipboard content you
don't want to share before posting logs. Report security issues privately as
described in [SECURITY.md](SECURITY.md).

## Pull requests

Explain the user-facing outcome, implementation boundary, and verification.
Include before-and-after screenshots for visible interface changes. Keep each
pull request small enough to review as one coherent change.
