# Better PallyPower development guide

For installation and in-game usage, see the [player README](README.md).
See [AGENTS.md](AGENTS.md) for the code map and behavior to preserve.

## Diagnostic commands

| Command | Purpose |
| --- | --- |
| `/bpp roster` | List live or demo members, roles and leadership in chat |
| `/bpp spells` | List known blessings, auras and oaths from your live spellbook |
| `/bpp sync` | Show sync mode, BPP session counts and assignments |
| `/bpp mode passive` | Observe incoming messages only; do not edit or send |
| `/bpp mode auto` | Restore automatic coexistence or standalone mode (default) |
| `/bpp refresh` | Request fresh group state and advertise your own |
| `/bpp assign warrior might` | Assign Might to warriors; use `all` for every class |
| `/bpp aura devotion` | Assign Devotion Aura |
| `/bpp override wisdom First Last` | Override the class blessing for a specific player |
| `/bpp free on` or `/bpp free off` | Allow or deny non-leaders editing your assignments (default off) |
| `/bpp debug` | Toggle saved diagnostic logging |

Assignments default to your own row. Append `@Full Name` to edit another
paladin, e.g. `/bpp assign mage wisdom @First Last`. Use names from
`/bpp roster`. This requires leadership, assistant status or that paladin's
free assignment permission. Instance groups only honor self and free edits.
Use `none` in place of a spell to clear it. While grouped, edits are real
group changes, not a local preview.

In standalone mode, on a quick reload (up to two minutes), BPP restores your own
live assignments only if the character and group roster still match, or if
you're still solo. Solo assignments are restored at login, not when you
leave a group, and are never sent. Other players' assignments are learned again
from incoming messages.

## Testing with PallyPower

Leave the original addon enabled, turn demo mode off, and group with another
PallyPower user. Check `/bpp roster` and enable `/bpp debug`. Ask the other
player to change one of their own assignments, then run `/bpp sync`. Toggle
debug off again when done.

**Both addons enabled:** `/bpp sync` should report **coexistence**. PallyPower
Forever owns the assignments, saved state, permissions and all sending.
BPP reads its current tables whenever you inspect assignments. BPP's own
sent counter stays at zero. An incompatible or unready port falls back to
receive-only rather than running two senders.

For a solo check, open PallyPower's assignment window out of combat. Try
`/bpp assign warrior might` and `/bpp aura devotion`, then change a cell in
PallyPower and run `/bpp sync`. This changes PallyPower's real local settings;
restore your previous selections afterwards. In a group, manual edits use
PallyPower's normal sender (individual overrides are delayed by its timer).
`/bpp free` changes the PallyPower profile, not BPP's standalone preference.
`/bpp refresh` asks PallyPower to report and request state.

**Passive:** `/bpp mode passive` persists across reloads. BPP shows only
observed packets rather than reading or writing PallyPower's tables. This
doesn't stop PallyPower itself. Use `/bpp mode auto` to return.

**Standalone:** To test BPP's own sender, disable the original addon on your client only and reload.
The other paladin should keep theirs enabled. Check `/bpp sync` for active
mode. Discovery runs on login and roster changes. `/bpp refresh` triggers
it manually (five-second cooldown). Send counts reflect local API acceptance,
not confirmation from another player. Try `/bpp assign all kings`, then
`/bpp aura concentration` and an individual override. Check the original
PallyPower window on the other client after each command, then have the other
player edit your row. Use a test party rather than an active raid.

BetterPallyPower ignores
your own messages, nonmembers and unrelated channels. Counts reflect eligible
packets processed since login, not the number of people running PallyPower.
Whispers between other players are invisible. Missing rows don't imply missing
assignments. Demo pauses BPP, not PallyPower; standalone BPP refreshes on exit.

See [protocol notes](PROTOCOL.md) for wire formats.

## Development

Link the repository root into the Forever client's `Interface/AddOns` directory
as **BetterPallyPower**. The folder name must match `BetterPallyPower.toc`.

```sh
# From the repository root, adjust the AddOns path for your installation.
ln -s "$PWD" "/path/to/Interface/AddOns/BetterPallyPower"
```

Restart the client, enable Better PallyPower, and run `/bpp`. In a source
checkout `/bpp help` reports `dev`. Use `/reload` after Lua edits.

Run `./scripts/unit.sh` with Lua 5.1 for fast checks without the game.
These also run on branch pushes and pull requests.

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
BPP_LUA='SlashCmdList.BETTERPALLYPOWER("demo")' ./scripts/screenshot.sh
```

Each run uses a temporary addon directory linked to this checkout and a fresh
WTF directory. Only BetterPallyPower and simulator/Blizzard dependencies load
by default. To include a local Forever port and run the coexistence checks:

```sh
BPP_PALLYPOWER_DIR="/path/to/Interface/AddOns/PallyPower" ./scripts/test.sh
```

The same variable works for interactive sessions and screenshots. With the
installed Forever port, the simulator logs a LibSharedMedia registration error
for `UI-Tooltip-Background` during startup. The assignment tests can still run;
verify the original UI and real delivery in game.

Add simulator tests under `tests/`; they aren't loaded in game or packaged.

The scripts allow UI build mismatches because Forever updates more frequently
than the simulator's pinned UI. The smoke tests check interface 16001. Verify
rendering differences, live addon traffic and secure casting in game. Simulator
tests are local, not a prerequisite for the release workflow.

## Remaining live verification

The simulator is not proof of multiplayer delivery or secure casting. Live
party tests observed incoming class assignments, clears and free-assignment
updates, plus standalone discovery and a locally accepted send. The old
checklist did not record confirmation of outbound edits on the other client.

- [ ] Verify bidirectional edits with one Better PallyPower client and one
  PallyPower Forever client, then with two Better PallyPower clients. Cover
  joining, reloading, roster changes during demo, open-window updates,
  reassignment, individual overrides, clears and unauthorized edits.
- [ ] With both addons enabled on one client, confirm solo and grouped edits
  in both UIs and verify that Better PallyPower does not send its own packets.
- [ ] In a live raid, check Retribution Aura with overlapping auras and verify
  the Righteous Fury reminder. Test combat transitions and unreadable values
  without Lua errors or false reminders.
- [ ] Verify click targeting and Greater Blessing fallback when Symbols of
  Kings run out, recovery on restock, and combat lockdown across roster and
  assignment changes.
- [ ] Try Auto Assign in a mixed-addon raid with incomplete spell reports.
  Profile a full raid and verify a clean install from a packaged ZIP before
  declaring release readiness.

Deferred ideas, not release requirements: reusable presets, diagnostics in
Settings, localization, separate Oath tracking, and Buff Next/keybindings.

## Releases

After pushing the commits to GitHub, push a version tag:

```sh
git tag -a v0.1.0 -m "Initial release"
git push origin v0.1.0
```

Tags matching `vMAJOR.MINOR.PATCH` trigger GitHub Actions. BigWigs Packager
builds the Forever ZIP, substitutes the version in the TOC, and publishes a
GitHub Release using the built-in GitHub token. No additional secrets are
needed.
