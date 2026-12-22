# Changelog

## 0.3.0

- Add a prompt picker on Control–Option–Command–P. Search, choose with the arrow
  keys and press Return to copy. The app you were using stays in front.
- New look for the menu bar and the shelf window: calm cards on a solid
  panel, with bold, lists, links and code shown the way they will look.
- New app icon and menu-bar icon, and simpler colours: white, black and one
  yellow that marks what you copied and the `{{name}}` blanks.
- File items in groups you name. Anything you file stays until you delete it.
  Items you already have start in a group based on their type or first tag.
- Pick several cards and copy them together as one text.
- Type a note or prompt straight into the shelf.
- Undo a delete.
- Highlight `{{name}}` blanks in prompts, so you can type over them after pasting.
- Give any item a title, and tags with `stowbarctl`. `put` now
  reads `--kind`, `--title` and `--tags` as options, so use `--stdin` for text
  that contains them.
- Keep prompts until you delete them. They no longer expire, count towards the
  shelf limit, or get removed by Delete Unsorted Items or
  `stowbarctl clear --unpinned`.
- Groups replace the old filters, Set Type and `/prompts` searches in the shelf.
- Click a card to copy it, with everything else in one menu. Open at Login is in
  Settings.
- Keep headings, lists, links, bold and code from web pages and chat apps as
  Markdown, and tables that come with other text. Code and spreadsheet cells
  copied on their own stay plain. Choose Stash as Plain Text to skip this.
- Leave out anything a password manager marks as private.
- Delete expired items when Stowbar opens and every hour after, not only after a
  change. Archived items now expire too.
- Remove deleted and edited text from Stowbar's files straight away.
- Delete archived items with `stowbarctl archive delete` and `archive clear`.
- Fix a freeze when stashing some web pages, and a "database is locked" error when
  the app and `stowbarctl` opened a new shelf together.
- Show control characters in saved text instead of sending them to the terminal.
- Fix Settings showing the default limits instead of yours until the first change.
- Update Sparkle to 2.11.0 and accept only update feeds signed for Stowbar.
- Stop smart quotes, dashes and autocorrect from changing text as you edit.
- Keep the first line's indent when you stash multiline text.
- Find `#tag` in the shelf search, and count copies from floating notes.
- Say so when an edit can't be saved because the item was deleted elsewhere.
- Open the shelf from its shortcut before the menu has been opened once.
- Make the macOS app and CLI free and open source under the MIT License.
- Remove activation, paid entitlements, private update tokens, and commerce services.
- Use a public, signed Sparkle feed for packaged releases.
- Add a dependency-free product page and public contribution documentation.
- Keep clipboard content local and expose automation through `stowbarctl`.
- Publish releases from the maintainer's Mac with `script/publish_release.sh`,
  which reads signing, notarisation and update keys only from the local
  keychain. Run `./script/gate` before every merge and release.
- Read the code-signing identity from `STOWBAR_SIGN_IDENTITY`. Local packaging
  signs ad hoc by default.
- Ship Sparkle's licence inside the app bundle.
- Add a Support Stowbar link in Settings and on the site. Sponsors get the same
  app as everyone else.
- Add issue and pull request templates.
- Publish each release with a `Stowbar.dmg` whose link never changes.
- Explain how to use `stowbarctl` from the downloaded app.
- Notify the app before `stowbarctl config set` applies retention, so a busy
  database can't leave the app on the old policy.
