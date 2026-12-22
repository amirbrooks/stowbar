# Stowbar 0.3.0

Stowbar is a shelf for the text you keep copying. It sits in your Mac's menu bar,
and from this version it's free and open source under the MIT License.

**[Download Stowbar.dmg](https://github.com/amirbrooks/stowbar/releases/download/v0.3.0/Stowbar.dmg)**,
open it, and drag Stowbar to Applications. It needs macOS 14 or later and runs on
Apple silicon and Intel.

What it does:

- Copy some text and press Control–Option–Command–C to stash it. Press
  Control–Option–Command–V to open the shelf from any app.
- Click a card to copy it, or pick several and copy them together.
- File prompts, notes and research in groups you name. Anything in a group stays
  until you delete it.
- Press Control–Option–Command–P to find a prompt by typing, without leaving the
  app you're in.
- Keep the headings, lists, bold and code from pages you copy.
- Open an item as a floating note that stays in front of your other windows.
- Choose whether unsorted items clear after 24 hours, after 7 days, or when you
  delete them. When the shelf is full, the oldest unsorted items move to an archive.
- Use the same shelf from scripts and coding agents with `stowbarctl`.

Your shelf stays on your Mac. There's no account and no analytics, and Stowbar
reads the clipboard only when you stash something. The one thing it checks online
is whether there's a new version, and you can turn that off in Settings.

If you already have Stowbar, quit it from its menu first. Then drag the new version
to Applications and choose Replace. The old version can't update itself to this
one. Your shelf, pins and settings stay, and you no longer need a licence key.

Archived items now expire as well. If you've set unsorted items to clear after 24
hours or 7 days, older archived ones are deleted when 0.3.0 first opens. To keep
them, run this in Terminal before you replace the old version:

```bash
/Applications/Stowbar.app/Contents/MacOS/stowbarctl config set --retention until-deleted
```

That turns off expiry for everything until you change it back in Settings. Restore
and pin anything you want to keep before you do.
