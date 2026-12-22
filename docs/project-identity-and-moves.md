# Project identity and moves

These values define the current public identity:

- product: `Stowbar`
- Swift package: `Stowbar`
- bundle identifier: `com.amirbrooks.stowbar`
- repository: `https://github.com/amirbrooks/stowbar`
- website: `https://stowbar.app/`
- update feed: `https://github.com/amirbrooks/stowbar/releases/latest/download/appcast.xml`

The clean repository has no runtime dependency on a particular server,
deployment platform, or checkout directory.

## Moving the local checkout

Generated wrappers and build products can contain an absolute checkout path.
After moving the directory:

1. move `.build` and `dist` to the Trash
2. run `./script/install_cli.sh` again
3. run the complete checks in `CONTRIBUTING.md`
4. confirm `git remote -v` still points to the canonical repository

User shelf data stays in Application Support and is unaffected by moving the
source checkout.

## Renaming the product or repository

A rename is a release migration, not a text-only edit. Before publishing it:

1. update package, target, executable, bundle, notification, website, and
   repository identities together
2. update publisher defaults, static links, safety allowlists, updater tests,
   and release documentation
3. decide how existing Application Support data and installed CLI wrappers move
4. account for the update feed already embedded in installed builds
5. create a signed update from the old feed that can move users safely
6. verify any website, DNS, or deployment target read-only before changing it
7. run `./script/check_project_identity.sh` and all release checks

Never infer a deployment target from a hostname or an old note. Record the
verified source repository, branch or immutable image, and health check before
authorizing an external cutover.
