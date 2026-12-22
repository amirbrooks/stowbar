# Open-source readiness

A record of what was checked before Stowbar was made public. Last updated on
22 December 2026, for version 0.3.0.

## History

Stowbar was developed in a private repository. This one starts from a single
commit holding the reviewed 0.3.0 source. The earlier commits and pull requests
mentioned unrelated private projects, so they were left out. They held no secrets.

## How it was checked

- `gitleaks` over the full earlier history and over this repository.
- `script/check_public_safety.sh`, which looks for credentials, signing identities
  and paid-service code in the files and in every commit.
- A security review of storage, the clipboard, HTML conversion, `stowbarctl`,
  updates and the release scripts, followed by a recheck of the fixes.

No secrets, private keys, tokens, private paths or licence-key code were found.
The Sparkle key in `script/lib/app_bundle.sh` is the public verification key and
is meant to be published.

Signed releases show the maintainer's Developer ID name and Apple team ID, as every
signed Mac app does. The repository doesn't contain them, and
`check_public_safety.sh` fails if they are added.

## Privacy claims

The README and site say there is no analytics, account or cloud sync. The code
agrees:

- No source file creates a network request. The only network use is Sparkle's
  update check against GitHub Releases, which is active only in signed builds
  with a feed URL and can be turned off in Settings. System profiling is not
  enabled.
- The app reads the clipboard only when someone stashes text through the
  shelf button or a shortcut. `stowbarctl` writes to it and never reads it.
  Nothing polls the pasteboard.
- `script/build_and_run.sh --telemetry` only streams the app's local unified
  log to the terminal.

## Licences and assets

- Stowbar is MIT licensed (`LICENSE`). Per-file headers are not required.
- The only dependency is Sparkle 2.11.0 (MIT, plus the BSD, MIT and zlib
  licences it bundles). Its licence ships inside the app. SQLite is the copy that
  ships with macOS.
- `Resources/AppIcon.icns` is drawn by `script/generate_app_icon.swift`. The
  site icon and social card were made for the project.
- The website uses five CC0 photos, listed with their sources in
  `docs/site-photos.md`, and the Instrument Sans font under the SIL Open Font
  License (`site/fonts/OFL.txt`). Neither is part of the app.
