# Stowbar

Stowbar is a free, local-first clipboard shelf for macOS. Keep prompts,
snippets, notes, and temporary working text close, then copy them back when you
need them.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/shelf-dark.png">
  <img src="docs/images/shelf-light.png" width="720" alt="The Stowbar window, with saved text on cards in named groups">
</picture>

There is no account, licence key, subscription, analytics service, or cloud
sync. Stowbar stores shelf content in SQLite on your Mac. The only network
request it makes on its own is the Sparkle update check against GitHub Releases,
and only in signed release builds. You can turn that check off in Settings.

Stowbar requires macOS 14 or later. Packaged releases support Apple silicon and
Intel Macs.

## Install and start

[Download Stowbar](https://github.com/amirbrooks/stowbar/releases/latest/download/Stowbar.dmg),
open it, and drag Stowbar to Applications. Launch Stowbar once, then use its
menu-bar icon or press Control–Option–Command–V to open the shelf. All versions
are on [GitHub Releases](https://github.com/amirbrooks/stowbar/releases).

Copy some text and choose **Stash Clipboard**, or press
Control–Option–Command–C. Pin anything you want to keep. Every shortcut can be
changed or disabled in Settings.

Click any card to copy it. To paste several at once, pick the circles beside
them and choose **Copy Together**. They are copied in the order you picked them.

Type in the box at the bottom to save a note or prompt, and choose its group from
the menu under the text. Cards show headings, bold, lists and code the way they
will look, and copy exactly as saved.

Text copied from a web page or chat app keeps its headings, lists, links, bold
and code as Markdown. To skip that, choose **Stash as Plain Text** in the ⋯ menu.
Text that a password manager marks as private is not stashed.

## Pick a prompt

Choose **Prompts** under the box at the bottom of the shelf, then type a prompt or
stash one you have copied. For an item you already have, use **Move to Group** in
its ⋯ menu. Then press Control–Option–Command–P from
any app. Type to search, choose with the arrow keys, and press Return to copy.
The app you were using stays in front, so you can paste straight away.

- Write `{{client}}` where something changes each time. The shelf highlights it,
  and it is copied as written so you can type over it where you paste.
- Edit an item to give it a title. Search `#tag` to match tags set with
  `stowbarctl`.
- Prompts you use often and recently rise to the top.
- Press Command–E to search everything on the shelf, or Command–1 to 9 to pick a
  quick-copy slot.

## What Stowbar does

- keeps reusable text in a compact menu-bar shelf
- copies an item without replacing it or changing its order
- pins important items and assigns quick-copy slots 1–9
- files items in groups you name, which are never cleaned up automatically
- opens individual items as floating notes
- applies a configurable local retention policy
- includes `stowbarctl` for shell automation
- checks signed packaged releases through Sparkle

## Storage and recovery

The database and settings live in your user Application Support directory:

```text
~/Library/Application Support/Stowbar/
```

Prompts, pinned items and anything in a group stay until you delete them. While
Stowbar is running, unsorted items are permanently deleted once they expire. When
the shelf exceeds its capacity, older unsorted items move to a local archive, where
they still expire. List, restore or delete them with:

```bash
stowbarctl archive list --all
stowbarctl archive restore <id>
stowbarctl archive delete <id>
stowbarctl archive clear
```

The shelf is not encrypted, so don't keep passwords in it. Deleted text is removed
from Stowbar's files, but Time Machine and other backups may still hold a copy.
What you copy goes on the Mac's clipboard, which macOS can share with your other
devices through Universal Clipboard.

To remove Stowbar, quit the app and move it from Applications to the Trash. If
you also want to remove your shelf and settings, move the Stowbar Application
Support directory above to the Trash. That data cannot be recovered after the
Trash is emptied.

## Command-line access

The app bundle includes `stowbarctl`. If you downloaded the app, add this line to
your `~/.zshrc` and open a new terminal window:

```bash
alias stowbarctl="/Applications/Stowbar.app/Contents/MacOS/stowbarctl"
```

Scripts and coding agents don't read aliases, so give them the full path. From a
clone of this repository you can install a wrapper on your `PATH` instead:

```bash
./script/install_cli.sh
```

Then confirm the shared store is available:

```bash
stowbarctl health --json
```

See [Local automation](docs/local-automation-architecture.md) for commands,
JSON behaviour, and the storage boundary.

## Build from source

You need macOS 14 or later and Xcode 26 (Swift 6.2 or later). No Apple
Developer account is needed.

```bash
git clone https://github.com/amirbrooks/stowbar.git
cd stowbar
swift test
./script/build_and_run.sh
```

`build_and_run.sh` builds a debug app, signs it ad hoc, stages it in `dist/`,
and launches it. Builds from source don't check for updates.

Run every required check in one go with `./script/gate`. It prints one
PASS/FAIL table. To run the checks one at a time without launching the app:

```bash
swift test
swift build -c release
./script/build_and_run.sh --verify
./script/check_public_safety.sh
./script/check_project_identity.sh
./script/check_site.sh
```

To build your own universal DMG without signing credentials:

```bash
STOWBAR_NOTARIZE=false ./script/package_app.sh
```

The DMG lands in `dist/release/`. It is signed ad hoc, so macOS asks you to
confirm the first launch.

## Distribution

Official releases are built and published from the maintainer's Mac with
`script/publish_release.sh`, after `./script/gate` passes. Developer ID
signing, notarisation and Sparkle update keys live only in the maintainer's
keychain, never in the repository. The publisher refuses to create a repository, change visibility, overwrite a
release, or publish a commit that isn't `main`. See
[Release process](docs/releasing.md).

Release builds bundle [Sparkle](https://sparkle-project.org). Its licence ships
inside the app at `Contents/Resources/Sparkle-LICENSE.txt`.

## Support Stowbar

Stowbar is free and stays free, with every feature open to everyone. If it
saves you time and you'd like to help keep it going, you can
[sponsor it on GitHub](https://github.com/sponsors/amirbrooks). Sponsoring
doesn't change what the app does.

## Contributing and security

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a change. Please report
suspected vulnerabilities privately as described in [SECURITY.md](SECURITY.md).

Stowbar is available under the [MIT License](LICENSE).
