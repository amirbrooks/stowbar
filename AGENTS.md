# Stowbar agent guidance

Stowbar is a SwiftPM macOS 14+ menu-bar app with a shared core, CLI, screenshot
helper, and dependency-free static website.

## Structure

- `Sources/StowbarApp`: SwiftUI/AppKit app orchestration and presentation
- `Sources/StowbarCore`: models, persistence, and reusable command mechanics
- `Sources/stowbarctl`: thin machine-facing CLI adapter
- `Sources/stowbarcapture`: prints a window's position, for screenshots
- `Tests`: Swift Testing suites
- `site`: static landing page
- `script`: build, package, verification, and gated release tooling

Keep application lifecycle and user-facing policy in `StowbarApp`. Keep storage
and reusable stash operations in `StowbarCore`. Do not make external clients
read the SQLite database directly.

## Required checks

Run `./script/gate` before every merge and release. It runs all of the checks
below and prints one PASS/FAIL table. There is no hosted CI,
so a change without a passing gate is unverified. Do not wait for hosted checks.

```bash
swift test
swift build -c release
./script/build_and_run.sh --verify
./script/check_public_safety.sh
./script/check_project_identity.sh
./script/check_site.sh
```

Never commit credentials or generated release artifacts. Public release and
repository visibility changes require explicit owner approval.

The canonical public identity and rename/move checklist live in
`docs/project-identity-and-moves.md`. Release publishing requires an annotated,
pushed tag on the exact `origin/main` commit and version-matched release notes;
existing release assets are never overwritten. Releases are published locally
with `script/publish_release.sh` (see `docs/releasing.md`); release credentials
live only in the maintainer's keychain, and local packaging signs ad hoc unless
`STOWBAR_SIGN_IDENTITY` is set. Never run the publisher, tag, sign or notarise
without explicit owner approval.

For deterministic native UI evidence, run `script/capture_demo_screenshot.sh`
with `STOWBAR_SCREENSHOT_APPEARANCE=dark` and `light`, and
`STOWBAR_SCREENSHOT_SURFACE=shelf`, `menu` or `picker`. The debug renderer uses
in-memory sample data and writes the SwiftUI content directly, so it does not
need Screen Recording permission or expose the user's clipboard shelf.

## Checkout path changes

Sparkle's SwiftPM binary-artifact cache records absolute checkout paths. After
moving or renaming this checkout, move the generated `.build` and `dist`
directories to Trash before rebuilding. A stale cache otherwise reports a
missing `Sparkle.xcframework` at the previous path.

## Release architecture

`script/package_app.sh` builds locked SwiftPM release products separately for
`arm64` and `x86_64`, then combines both the app and CLI with `lipo`. Keep
`--disable-automatic-resolution` on these cross-builds, preserve the nested CLI
before signing the main executable, and require both slices before notarizing.
