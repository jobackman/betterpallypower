# Better PallyPower

A WoW Forever addon for coordinating paladin blessings. The foundation
tracks your group and spellbook and synchronizes with PallyPower.
The assignment window supports live blessing and aura edits.

| Command | Purpose |
| --- | --- |
| `/bpp` | Toggle the assignment manager |
| `/bpp minimap on`, `off` or `reset` | Show, hide or reset the minimap button |
| `/bpp settings` | Open the manager’s Settings tab |
| `/bpp tracker on`, `off` or `reset` | Toggle or reset the interactive buff tracker |
| `/bpp help` | Show the version and commands |
| `/bpp demo` | Toggle a temporary 40-player raid with four paladins |
| `/bpp roster` | List live or demo members, roles and leadership in chat |
| `/bpp spells` | List known blessings, auras and oaths from your live spellbook |
| `/bpp sync` | Show sync mode, BPP session counts and assignments |
| `/bpp mode passive` | Observe incoming messages only; do not edit or send |
| `/bpp mode auto` | Restore automatic coexistence or standalone mode (default) |
| `/bpp refresh` | Request fresh group state and advertise your own |
| `/bpp assign warrior might` | Assign Might to warriors; use `all` for every class |
| `/bpp aura devotion` | Assign Devotion Aura |
| `/bpp override wisdom First Last` | Override the class blessing for a specific player |
| `/bpp free on` or `off` | Allow or deny non-leaders editing your assignments (default off) |
| `/bpp debug` | Toggle saved diagnostic logging |

While solo in standalone mode, **Local only** lets you edit your own row
and test buff reminders without sending anything. These temporary assignments
are cleared on joining a group or reloading. Passive mode remains read-only.

In standalone mode, on a quick reload (up to two minutes), BPP restores your own
live assignments only if the character and group roster still match. Other
players' assignments are learned again from incoming messages.

Assignments default to your own row. Append `@Full Name` to edit another
paladin, e.g. `/bpp assign mage wisdom @First Last`. Use names from
`/bpp roster`. This requires leadership, assistant status or that paladin's
free assignment permission. Instance groups only honor self and free edits.
Use `none` in place of a spell to clear it. While grouped, edits are real
group changes, not a local preview.

Forever blessings: wisdom, might, kings. Light requires a known Blessing of
Light or Greater Blessing of Light in the caster's spellbook, or a positive
Light rank in their PallyPower report. Oath of Light is a separate Holy talent
and does not unlock that assignment. Sacrifice is available only as an
individual override on another player. Salvation and Sanctuary remain readable
for compatibility but cannot be selected.

Auras: devotion, retribution, concentration, shadow, frost, fire.
Sanctity is recognized in PallyPower messages but isn't selectable on Forever.
Assigning a spell does not cast it.

Left-click the paladin minimap icon to toggle assignments, right-click to
toggle settings, or drag it around the map. Position and visibility are saved.

Left-click a blessing or aura to select it, right-click to clear, or use the
mouse wheel over a cell to cycle. **Live changes take effect immediately.**
Use demo mode for practice. Read-only rows cannot be edited.

The window uses Blizzard's portrait frame. Drag it to move, scroll outside
the spell cells to navigate
groups with more than eight paladins, and hover icons for details. Header
numbers count players of that class; numbers on blessings indicate individual
overrides. The highlighted row is yours. Warning badges identify duplicate
blessings on the same players (after overrides), matching auras in the same
party or raid subgroup, and classes with players who have no blessing
assigned. Hover a badge's cell or header for details. These warnings describe
assignments, not active buffs; an empty cell alone is not a warning.

To override a class blessing, click the class icon in the header. Hover or
click a player to open an attached menu. If multiple paladins are editable,
choose the caster in the middle column. The target stays highlighted while
you choose a blessing. **Clear assignment** removes only that caster's
override for the selected player.

Use `/bpp demo` to preview a simulated raid. Exit Demo restores the current
live roster. Closing the window also leaves demo mode so sync isn't left paused.

### Auto Assign

Use **Refresh** in a group to request spell reports, then **Auto Assign**
to preview the proposed grid. Gold frames mark changes; a red X means clear.
Hover a changed cell to see what it replaces. The tracker continues to use
the current assignments until you click **Apply**. **Cancel** discards the
preview. Try it safely in `/bpp demo`.

- Prefers Might for warriors, rogues and hunters, Wisdom for priests, mages
  and warlocks, and Kings for hybrid classes. Adds distinct useful blessings
  as more casters become available. Surplus defaults may be cleared.
- Assigns distinct auras within each party or known raid subgroup, starting
  with Devotion, Concentration and Retribution, then resistance auras.
- Preserves individual overrides, absent classes and read-only or offline
  rows. Uses your spellbook and other paladins' reported spells. Missing
  blessing or aura reports leave that part of the caster's row unchanged.
- Live edits are sent individually. **Stop**, closing the window, combat or
  a conflicting update stops remaining edits; accepted edits aren't undone.

### Interactive pre-pull tracker

Click the **Settings** cog below **Assignments** on the window’s right edge, type `/bpp settings`,
or right-click the minimap icon. Blizzard’s **Settings → AddOns → Better
PallyPower** page also has an **Open Settings** button.

Toggle **Demo** on either tab to keep the simulated raid active while you
adjust the tracker. Enable the tracker and raid visibility to see changes.
Settings are saved; simulated assignments are not.

Choose solo, party, raid and battleground visibility separately.
Battlegrounds use their own rule instead of party/raid; demo uses raid.
Hover anywhere on the tracker to reveal the shortcuts and center grip.
Drag only the grip to reposition the tracker. Rows stay clickable and
don't shift when the controls appear.

Turn off **Class-colored backgrounds** for a translucent black fade.
The colored stripe stays visible in both styles.

The tracker grows downward by default. Choose **Grow upward** to anchor it
at the bottom instead. Assignments and Settings shortcuts sit at the anchored
end. Toggle either independently. The tracker hides when no reminders are due.
All changes apply immediately and are saved.

Adjust scale (60–150%), background opacity (0–100% of the default gradient),
and the rebuff window (0–300 seconds) in settings. Scroll over a slider to change
it by one percentage point or one second per notch. At 0% opacity, the icons,
text, and colored stripe stay visible. Zero seconds means missing blessings
only. On the **Assignments** tab, **Free Assignment** lets
non-leaders edit your row. It mirrors `/bpp free`; solo changes apply on
joining a group.

Enable with `/bpp tracker on` or the settings page. The former `/bpp bar`
command now controls the same tracker. Each class with missing blessings
or blessings due within the rebuff window (default two minutes) gets one row. Hover for the class roster,
assigned spell icons, individual exceptions (*), timers and next cast target.
The small spell icon on the right shows the next assignment.

- By default, **left-click** prefers a Greater Blessing (even solo), and
  **right-click** casts the normal blessing on one player. Enable **Swap
  blessing clicks (normal left, greater right)** to reverse these buttons.
  Both clicks prioritize missing buffs, then the earliest expiration.
- If the Greater Blessing isn't learned, would overwrite an individual
  exception, or you're out of Symbols of Kings, both clicks use the normal
  blessing if learned. Hover to see how many symbols you're carrying. At
  zero, affected rows show **No symbols**.
- **Left-click a missing aura** to activate it. The tracker checks your
  active aura on the stance bar first, then falls back to self-cast buffs.
  Another paladin's aura doesn't satisfy your assignment.
- The optional **Righteous Fury reminder** is off by default. It appears
  when you know the spell but the buff is missing, even without assignments.
  Left-click to cast on yourself. It never affects PLPWR.

Offline, dead, invisible, and differently phased members don't trigger reminders.
The tracker uses client visibility, not blessing cast range. Unreadable buffs
don't trigger reminders either, so an empty tracker doesn't guarantee coverage.
The tracker hides in combat. Demo disables casting.

Position and enabled state are saved. Try `/bpp demo` followed by `/bpp tracker on` to
preview it, or assign yourself a blessing and aura while solo and apply or
cancel them manually to see the reminders appear and disappear.

See the [development plan](PLAN.md) for milestones and compatibility notes.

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
