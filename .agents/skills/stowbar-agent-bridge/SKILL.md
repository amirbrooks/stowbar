---
name: stowbar-agent-bridge
description: Use when an agent should stash, retrieve, pin, copy, or review temporary or long-lived coding context on this Mac. Trigger when the user wants to park prompts, snippets, notes, or multi-step context outside the current chat, or when an agent should hand context off between Codex, Claude Code, Cursor, terminal tools, or shell scripts. Prefer the local stowbarctl CLI and JSON output instead of reading Stowbar's SQLite database directly.
---

# Stowbar Agent Bridge

Use Stowbar as a local context shelf, not as a database you query directly.

## Preferred entrypoint

- Prefer `stowbarctl` from PATH.
- The stable wrapper path is `$HOME/.local/bin/stowbarctl`.
- If the wrapper is missing, install it from the Stowbar repo with `./script/install_cli.sh`.

## Rules

- Always prefer `--json` for agent workflows.
- Use `put --stdin --json` for multiline content.
- Never read or write `~/Library/Application Support/Stowbar/stowbar.sqlite` directly.
- Never edit Stowbar config files directly when the CLI can perform the operation.
- Only use `copy` when changing the user's clipboard is part of the task.
- Pin items that should survive temporary-shelf cleanup. Prompts (`--kind prompt`) always survive it.

## Core commands

Health check:

```bash
stowbarctl health --json
```

Stash multiline content:

```bash
cat /tmp/context.txt | stowbarctl put --stdin --json
```

Stash a one-liner:

```bash
stowbarctl put --json "draft prompt for later"
```

Save a reusable prompt the user can find in the prompt picker:

```bash
cat /tmp/prompt.txt | stowbarctl put --stdin --kind prompt --title "Client update" --tags client,writing --json
```

List items:

```bash
stowbarctl list --json
```

Read one item:

```bash
stowbarctl get <item-id> --json
```

Keep an item around:

```bash
stowbarctl pin <item-id> --json
```

Copy one item back to the clipboard:

```bash
stowbarctl copy <item-id> --json
```

Delete one item:

```bash
stowbarctl delete <item-id> --json
```

Clear unpinned scratch items (prompts are kept):

```bash
stowbarctl clear --unpinned --json
```

## Recommended patterns

- Before relying on Stowbar, run `stowbarctl health --json` once to confirm the CLI is available.
- Use `stowbarctl health --json` to read the current retention policy before assuming unpinned items will persist.
- When passing rich context between agents, store a concise summary plus the most relevant raw snippet instead of dumping everything.
- For ongoing work, pin the item or ask the user to switch retention to a longer policy in Stowbar Settings.
