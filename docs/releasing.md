# Release process

Stowbar releases are signed with Developer ID, notarised by Apple, and signed
for Sparkle. The repository contains no private signing material. Official
releases are published from the maintainer's Mac with `script/publish_release.sh`.
There is no hosted release workflow and no hosted CI.

## Release credentials

The credentials stay on the maintainer's Mac. Nothing in the repository reads
them from anywhere else.

| Credential | Where it lives |
| --- | --- |
| Developer ID Application certificate and private key | Login keychain. Select it with `STOWBAR_SIGN_IDENTITY`, which matches the certificate by name |
| Notarisation credentials | A `notarytool` keychain profile named `stowbar-notary` (override with `STOWBAR_NOTARY_PROFILE`). Alternatively an App Store Connect API key through `STOWBAR_ASC_KEY_PATH`, `STOWBAR_ASC_KEY_ID` and `STOWBAR_ASC_ISSUER_ID` |
| Sparkle EdDSA private key | Login keychain, account `ed25519` (override with `STOWBAR_SPARKLE_KEYCHAIN_ACCOUNT`). Alternatively a key file through `STOWBAR_SPARKLE_PRIVATE_KEY_FILE` |

Print the Sparkle public key with:

```bash
./script/bootstrap_sparkle.sh
```

The public key it prints must match `SPARKLE_PUBLIC_ED_KEY` in
`script/lib/app_bundle.sh`. If it doesn't, stop: installed copies would reject
the update.

## Before the first release

These read-only checks confirm the Mac is ready. None of them prints a secret:

```bash
security find-identity -v -p codesigning
xcrun notarytool history --keychain-profile stowbar-notary
./script/bootstrap_sparkle.sh
```

The first must list a Developer ID Application certificate. The second must list
past submissions or an empty history, not an error. The third must print the
public key named above.

If the second reports no keychain item, create the profile once. It first
asks for an App Store Connect API key path. Leave that blank to use an Apple ID,
team ID and app-specific password instead. They are kept in the keychain:

```bash
xcrun notarytool store-credentials stowbar-notary
```

Copies of 0.2.2 and earlier read a retired private update feed, so they have to
be quit and replaced by hand with the new DMG. Updates work by themselves from 0.3.0 on.

## Publishing a release

1. Update `VERSION`, `BUILD_NUMBER`, `CHANGELOG.md`, and `RELEASE_NOTES.md`.
   The notes must start with `# Stowbar <version>`.
2. Merge to `main`. In a clean checkout of that exact commit, run
   `./script/gate` and confirm its last line starts with `gate: PASS`. It runs `swift test`,
   the release build, the app bundle check and the public safety, project
   identity and site checks. There is no hosted CI, so this is the only check.
3. With the owner's explicit approval, make the repository public. The publisher
   refuses to run while it is private, and commit history and author emails become
   public with it. Straight afterwards, in the repository settings:
   - turn on private vulnerability reporting, which `SECURITY.md` points to
   - turn on secret scanning and push protection
   - protect `main` from force pushes and deletion
4. Tag the exact `main` commit and push the tag. The tag name must be
   `v` followed by the first line of `VERSION`, so leave `STOWBAR_RELEASE_TAG`
   unset:

   ```bash
   git tag -a v0.3.0 -m "Stowbar 0.3.0"
   git push origin v0.3.0
   ```

5. Run the publisher from the same clean checkout (see below). It runs the gate
   again from a clean build, builds the universal app, notarises the app and DMG, writes the Sparkle appcast, and
   creates the GitHub Release.
6. Signed out of GitHub, download `Stowbar.dmg`, install it and check for updates.
   For the first release, also sign a build of the same code with a lower
   `STOWBAR_BUILD_NUMBER` and the public feed, and update that copy through Sparkle
   before announcing it. Copies of 0.2.2 and earlier can't be used for this.

The release contains the versioned DMG, the same DMG again as `Stowbar.dmg`, the
versioned Sparkle ZIP, and `appcast.xml`. Installed copies read the appcast from
the latest release. The README links to
`releases/latest/download/Stowbar.dmg`, so keep that name.

## Publishing from a Mac

```bash
STOWBAR_SIGN_IDENTITY="Developer ID Application" \
STOWBAR_PUBLIC_RELEASE_CONFIRMED="PUBLISH PUBLIC STOWBAR" \
  ./script/publish_release.sh
```

`STOWBAR_SIGN_IDENTITY` matches the certificate by name. Without it,
`package_app.sh` signs ad hoc and refuses to notarise.

## Publishing the website

Put `site/` online only after the release exists, because its Download button needs
`Stowbar.dmg`. The host has to apply `_headers` and `_redirects` and serve
`404.html` for missing pages. Then check the Download button, the demo and a missing
page on the live address.

## What the publisher refuses

`script/publish_release.sh` refuses to:

- run without the exact confirmation phrase
- publish from a dirty checkout
- publish a commit that differs from the freshly fetched `main`
- publish without an annotated `v<version>` tag on that commit, both here and
  on `origin`
- publish when `./script/gate` fails
- publish an app whose version, update feed or update key is not the expected one
- publish while the repository is private
- create a repository or change its visibility
- replace an existing GitHub Release or its assets

Keep a secure offline copy of the Sparkle private key. Installed copies trust only
that key, so losing it means every user has to update by hand.
