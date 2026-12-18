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

Run `./scripts/unit.sh` with Lua 5.1 for fast checks without the game.
These also run on branch pushes and pull requests. `/bpp debug` toggles
saved diagnostic logging in game.

### Local UI simulator (Linux)

Use the **Forever** Linux x86-64 archive from
[wow-ui-sim v0.1.42](https://github.com/Osso/wow-ui-sim/releases/tag/v0.1.42).
Extract its contents (including spell data) into
`${XDG_DATA_HOME:-$HOME/.local/share}/wow-ui-sim/forever-v0.1.42/`
or set `WOW_SIM_BIN` to the absolute path of the extracted `wow-sim`.

On first run, set `WOW_INSTALL_PATH` to the WoW root containing `Data` and
`_forever_`. The simulator remembers the installation and caches Blizzard UI
files. The game itself doesn't need to be running.

```sh
WOW_INSTALL_PATH="/path/to/World of Warcraft" ./scripts/test.sh
./scripts/simulate.sh                              # interactive paladin session
./scripts/screenshot.sh --width 1280 --height 720  # screenshots/preview.png
```

Set `BPP_LUA` to run Lua after startup, for example:

```sh
BPP_LUA='SlashCmdList.BETTERPALLYPOWER("")' ./scripts/screenshot.sh
```

Each run uses a temporary addon directory linked to this checkout and a fresh
WTF directory. Only BetterPallyPower and simulator/Blizzard dependencies load.
Add simulator tests under `tests/`; they aren't loaded in game or packaged.

The scripts allow UI build mismatches because Forever updates more frequently
than the simulator's pinned UI. The smoke tests check interface 16001. Verify
rendering differences, live addon traffic and secure casting in game. Simulator
tests are local, not a prerequisite for the release workflow.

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
