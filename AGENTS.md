# Better PallyPower

This Lua addon targets WoW Forever. It coordinates paladin blessings and auras
with existing PallyPower users and provides a clickable pre-pull buff tracker.
See [README.md](README.md) for player workflows, [DEVELOPMENT.md](DEVELOPMENT.md)
for setup and live checks, and [PROTOCOL.md](PROTOCOL.md) for the PLPWR wire format.

## Code map

- `BetterPallyPower.toc` defines load order. `Core.lua` initializes saved
  settings, routes events and slash commands, and exposes `addon.View()`.
  `Roster.lua` and `Spells.lua` discover live group and spellbook data.
- `Communication/` handles parsing, encoding, observation, transport, edits
  and coexistence. `AutoAssign.lua` proposes edits; `UI/Manager.lua` previews
  and applies them. `AssignmentWarnings.lua` checks the assignment plan,
  not active buffs.
- `Buffs.lua` builds actionable reminders, `Casting.lua` picks targets and
  spells, and `UI/Tracker.lua` owns the secure click buttons. `Demo.lua`
  supplies an isolated simulated raid.

## Behavior to preserve

- Demo changes only the view: live roster events still run, while BPP
  neither sends nor casts nor saves simulated assignments. Standalone solo
  assignments survive a quick solo reload but don't carry into groups.
  Passive mode stays read-only.
- Never run two senders. When a compatible local PallyPower Forever is loaded,
  read its current state and delegate edits to it. An incompatible or unready
  port falls back to observation. Check permissions again when committing
  edits; incoming leadership announcements do not grant rights.
- Keep wire slots separate from spell IDs and selectable spells. Discover
  normal and greater variants independently. Oath of Light does not unlock
  Blessing of Light; legacy slots are still needed for interoperability.
- Treat unreadable buff data as unknown, not missing. Check the active stance
  first for assigned auras. Keep casting click-only, never change protected
  action attributes in combat, and don't let a Greater Blessing overwrite an
  individual exception.

Run `./scripts/unit.sh` (Lua 5.1) for logic changes. Simulator tests in `tests/`
cover UI and client events; verify actual delivery, restricted values and
secure casting in live Forever before claiming they work in game.
