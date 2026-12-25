# Local automation

Stowbar exposes a CLI-first local automation surface. The app and `stowbarctl`
share the same `StowbarCore` command layer and multi-process-safe SQLite store.
The on-disk schema is an implementation detail, not a public API.

## Commands

```bash
stowbarctl put --stdin --json
stowbarctl put --kind prompt --title "Client update" --tags client,writing --stdin --json
stowbarctl list --json
stowbarctl get <id> --json
stowbarctl edit <id> --stdin --json
stowbarctl copy <id>
stowbarctl pin <id> --json
stowbarctl metadata <id> --kind note --slot 1 --json
stowbarctl metadata <id> --title "New title" --tags a,b --json
stowbarctl clear --unpinned --json
stowbarctl archive list --all --json
stowbarctl archive restore <id> --json
stowbarctl archive delete <id> --json
stowbarctl archive clear --json
stowbarctl config get --json
stowbarctl health --json
```

Use `--stdin` for long or multiline text. JSON responses are intended for
scripts and coding tools; human-readable output remains available for terminal
use. Commands report failures with a non-zero exit status.

`--tags` replaces all of an item's tags. An empty `--title` or `--tags` value
clears it. `clear --unpinned` keeps prompts and anything in a group. `copy` and `get` return a prompt's
`{{name}}` fields as written.

Archived items expire on the same schedule as unsorted ones. `archive delete` and
`archive clear` remove them for good.

In a terminal, control characters in saved text are shown as `\u{1b}` rather than
sent to it. Pipes, files and JSON get the text as saved.

Configuration changes made by the CLI are saved, applied to retention, and
announced to the running app. Retention mutations verify that an item has not
been edited or pinned by another process before removing it.

## Boundaries

- `StowbarCore` owns models, validation, persistence, retention, and commands.
- `StowbarApp` owns the menu-bar interface, windows, clipboard access, and
  refresh behaviour.
- `stowbarctl` is a thin shell and JSON adapter over the core command layer.

External clients should invoke `stowbarctl`; they should not read or write the
SQLite database directly. This preserves migrations, validation, concurrency,
and archive behaviour.

Stowbar does not run a local HTTP server or daemon. It does not distribute an
automation token and does not expose a network port. App Intents, XPC, custom
URL schemes, or a network adapter can be considered later without replacing
the command layer.
