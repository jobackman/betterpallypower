# Better PallyPower

A WoW Forever addon for coordinating paladin blessings. The initial scaffold
provides a load check (`/bpp`); blessing management isn't implemented yet.

See the [development plan](PLAN.md) for milestones and compatibility notes.

## Development

Link the repository root into the Forever client's `Interface/AddOns` directory
as **BetterPallyPower**. The folder name must match `BetterPallyPower.toc`.

```sh
# From the repository root, adjust the AddOns path for your installation.
ln -s "$PWD" "/path/to/Interface/AddOns/BetterPallyPower"
```

Restart the client, enable Better PallyPower, and run `/bpp`. A source checkout
reports `dev`. Use `/reload` after Lua edits.

## Releases

After pushing the commits to GitHub, push a version tag:

```sh
git tag -a v0.1.0 -m "Initial release"
git push origin v0.1.0
```

Tags matching `vMAJOR.MINOR.PATCH` trigger GitHub Actions. BigWigs Packager
builds the Forever ZIP, substitutes the version in the TOC, and publishes a
GitHub Release using the built-in GitHub token. No additional secrets are
needed. Extract the ZIP into `Interface/AddOns` to install a release.
