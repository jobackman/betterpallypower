# Better PallyPower development plan

**Goal:** Replace PallyPower on WoW Forever without asking the rest of the
group to switch. A raid leader using either addon should be able to assign
blessings and auras, and each paladin should see what needs attention.

**Current state:** `/bpp` opens the interactive Phase 3 assignment matrix.
Test live changes in a small group before using it in a raid.
Local Forever simulation, GitHub Actions and BigWigs packaging are configured.
Phase 1 implemented. Live spell discovery and demo roster display verified in
Forever. Phase 2: passive reception verified with another PallyPower user in a
party. Standalone group requests and incoming whispers observed live;
confirmation of outgoing edits on the other client is pending.

Keep this document current as work lands. Check off verified tasks, update the
current state, and record decisions that change the scope or assumptions below.
Version numbers are planning targets, not instructions to publish a release.

## Design decisions

- Build a standalone addon using native Lua and modern Blizzard APIs. Implement
  the protocol independently; don't copy PallyPower code, artwork or UI.
- Prioritize interoperability, then assignment UI, then tracking and casting.
  The UI reads shared state, not wire messages. Protocol parsing and assignment
  rules should be testable outside WoW.
- Keep the assignment manager separate from the compact gameplay tracker.
  Use Blizzard-style controls, class colors, spell icons and readable labels.
  Highlight actions needed rather than coloring every button.
- Start with event-driven updates and minimal dependencies. Keep Forever API
  quirks behind small adapters rather than adding support for other clients.

## Roadmap

### Phase 0 — Local development tools

- [x] Load this checkout in an isolated Forever simulator paladin session.
- [x] Verify interactive startup, headless screenshots and addon smoke tests.
- [x] Document the [local commands](README.md#local-ui-simulator-linux) and
      exclude scripts, tests and screenshots from releases.

Use plain Lua tests for logic, local simulator tests for events and UI, and the
real client for multiplayer, restricted values and secure casting. Keep the
simulator out of CI unless a suitable Forever image becomes available.

### Phase 1 — Foundation and demo data

- [x] Load on Forever (interface 16001) and verify `/bpp` in game.
- [x] Add lifecycle handling, saved settings with defaults, and diagnostics.
- [x] Define class, blessing and aura identifiers. Discover known spells from
      the client and keep spell IDs separate from protocol indices.
- [x] Track party and raid membership, roles and leadership. Use GUIDs where
      available, full names for synchronization and unambiguous display names.
- [x] Add a Lua test runner and CI checks independent of release tags.
- [x] Add `/bpp demo` to toggle a deterministic simulated 40-player raid.
      Include multiple paladins, surnames, individual overrides, conflicting
      assignments, missing and expiring buffs, and unavailable players.

**Live verification:** `/bpp spells` reported 13 known spells. `/bpp roster` in
demo mode showed 40 players and four paladins. A live three-player party showed
two paladins, surnames, roles and the party leader. Still check live roster
changes while the demo is active.

Demo mode must never broadcast,
respond to requests, cast spells or persist simulated assignments. Exiting
restores the current live view, including roster changes made during the demo.

### Phase 2 — PallyPower interoperability (0.1.0)

- [x] Document [wire formats](PROTOCOL.md), index mappings, empty values, name escaping,
      batching and request/reply routing. Add representative test fixtures.
- [x] Register `PLPWR` and start with a strictly passive listener. Decode
      snapshots and incremental updates into assignment state.
- [x] Validate sender, roster membership, distribution, payload and permissions.
      Cover self-edits, leader/assistant rights, free assignment and instance
      group differences. Treat leadership announcements as hints, not authority.
- [x] Encode snapshots, bounded override batches and individual edits.
- [x] Implement outgoing requests and replies. Throttle traffic, ignore
      self-echoes, avoid reply loops and resync after roster changes or reloads.
- [x] Send permission-checked assignment edits and advertise free assignment.
- [x] Restore only the local paladin's row on a quick same-roster reload.
- [x] Prevent competing broadcasts if original PallyPower is also loaded.
- [x] Coexistence: read PallyPower Forever's local assignments on demand and
      delegate manual edits and refreshes to it, including local solo edits.
- [x] Support a saved passive-only override and automatic mode selection.

**Live party verification:** `/bpp debug` showed FREEASSIGN, CLEAR, PASSIGN and
ASSIGN accepted from the party leader. `/bpp sync` reported 27 accepted, 0
ignored and displayed both paladins' class assignments and auras. Neither row
had an individual override, so NASSIGN still needs a live check. A later
standalone session showed PARTY REQ, incoming WHISPER SELF, ASELF and
FREEASSIGN, and a local PARTY MASSIGN send.

**Coexistence verification:** The local simulator with the installed Forever
port accepted BPP edits for a class row, aura and override. Check the original
window in game, including solo edits, and read PP changes back via `/bpp sync`.

**Pending:** Test separate players running different addons in both directions. Check
join, reload, reassignment, individual overrides, clear and unauthorized edits.
Repeat with two Better PallyPower clients.

### Phase 3 — Assignment manager (0.2.0)

Use Blizzard's portrait window, standard buttons, fonts, class and spell
artwork and tooltips. Keep the extra styling to spacing, restrained highlights
and clear labels so the manager fits alongside the native UI.

- [x] Make `/bpp` open the manager. Add reusable UI components and a demo
      indicator. Show group size, paladin count and sync status.
- [x] Display a matrix with paladins as rows, an aura column, nine class
      columns, personal highlight and individual override tooltips.
- [x] Add a draggable minimap toggle with saved position, visibility and
      right-click access to the settings page.
- [x] Add an aura selector and mark read-only assignments.
- [x] Click to select, right-click to clear, and scroll to cycle assignments.
      Apply authorized edits without a Save step. Keep demo edits isolated.
- [x] Use attached override menus with Blizzard submenu arrows. Highlight the
      target and caster, skipping the caster column when only one is editable.
- [x] Filter unavailable Forever blessings and Sanctity Aura without changing
      PLPWR slots. Oath of Light (1328548) is a separate single-target talent,
      not evidence of Blessing of Light. Consider separate Oath tracking later.
- [x] Flag duplicate effective blessings, overlapping subgroup auras and
      uncovered class members. Leave intentionally empty cells neutral.
- [x] Allow standalone solo edits without group traffic. Discard temporary
      assignments when joining a group; keep passive mode read-only.
- [x] Add refresh and permission-aware clears. Skip clearing already empty
      assignments and recheck permissions before sending edits.

**Live layout:** The three-player party showed both paladin rows, the player's
highlight, leadership and correct class counts. Refresh now disables and counts
down using the transport's five-second cooldown.

**Verify:** Review a full demo raid while solo. In a mixed group, confirm that
edits appear on both clients and incoming changes update the open window.

### Phase 4 — Buff tracking (0.3.0)

- [x] Scan relevant auras and track coverage and expiration per player,
      including overrides and the local paladin's assigned aura.
- [x] Check the active stance before relying on self-cast aura effects.
- [ ] Confirm Retribution Aura detection with overlapping auras in a live raid.
- [x] Cache last readable expiration times. Distinguish unknown from missing
      and refresh when data becomes readable; last-seen timers aren't coverage.
- [x] Show one interactive row per actionable class plus a missing aura.
      Include class roster, assignments, exceptions and timers on hover.
- [x] Hide reminders when there's nothing actionable or combat starts. Keep
      offline, dead, invisible, differently phased and unreadable targets out of reminders.

**Verify:** Test transitions into and out of combat in a dungeon or raid.
Restricted values must not produce Lua errors or false missing-buff warnings.

### Phase 5 — Secure casting (0.4.0)

- [x] Merge the secure buff bar into the tracker. Left-click prefers Greater
      Blessings, right-click uses normal blessings. Protect class exceptions
      with single-target casts. Prefer missing buffs, then earliest expiry.
- [x] Disable casting in demo; use secure combat visibility.
- [x] Check action selection, secure attributes and demo disarming locally.
- [x] Show carried Symbols of Kings on hover. Fall back to a normal blessing
      at zero and restore Greater Blessings on restock.
- [ ] Verify reagent depletion, targeting and combat lockdown in Forever.

Casting stays click-only. Buff Next and keybindings are deferred.

**Verify:** Test combat lockdown, roster changes and assignment changes. Never
change protected attributes in combat or present a stale action as a new one.

### Phase 6 — Quality of life (0.5.0) and release readiness (1.0.0)

- [x] Plan class priorities and subgroup auras using distinct known spells,
      preserving locked rows, overrides and absent classes.
- [x] Preview the proposed matrix with gold change markers and explicit
      clears. Pace confirmed edits through the active adapter, stopping on
      combat, changed inputs, cancellation or failure.
- [ ] Verify Auto Assign with a mixed live raid and incomplete reports.
- [ ] Add reusable presets.
- [x] Share one window between Assignments and Settings side tabs, preserving demo
      and preview state. Provide a Blizzard AddOns launcher and minimap shortcut.
- [x] Add settings for solo, party, raid and battleground
      visibility, growth direction and position reset.
- [x] Add independent assignment and settings shortcuts at the anchored
      edge of the tracker, hidden when no reminders are due.
- [x] Align unframed shortcuts with the class and spell columns, and accent
      reminder rows with class colors and warm missing counts.
- [x] Space rows apart and reveal shortcuts and a dedicated center drag
      handle on tracker hover. Retire lock mode without shifting cast targets.
- [x] Clip the class stripe and full-row hover glow to the rounded background.
- [x] Offer class-colored or translucent black row backgrounds, retaining
      the wider class stripe in both styles.
- [x] Add tracker scale, background opacity, rebuff threshold, normal blessing
      preference and a Free Assignment checkbox on the Assignments tab.
- [ ] Extend settings with diagnostics.
- [x] Optional Righteous Fury reminder with secure self-casting.
- [ ] Verify Righteous Fury detection on Forever and evaluate localization.
- [ ] Profile a full raid, test mixed-addon groups and verify a clean install
      from a packaged ZIP before declaring 1.0.0 ready.

## Implementation references

### Module boundaries

| Area | Responsibility |
| --- | --- |
| Core and database | Lifecycle, commands, preferences and defaults |
| Data and roster | Spell discovery, class mappings, membership and identity |
| Assignments | State, overrides, permissions and automatic assignment rules |
| Communication | Wire codec, transport, throttling and synchronization |
| Tracking and casting | Observed coverage, expiration estimates and secure actions |
| UI | Theme, manager, tracker, player lists and settings |
| Demo and tests | Isolated sample state, protocol fixtures and regression cases |

### PallyPower Forever protocol

Observed in the installed PallyPower Forever port (`v1.6.15-classic`).
See its `PallyPower_Camelot.toc`, `PallyPowerValues.lua`, `PallyPower.lua`
and `FOREVER_PORT.md` when revisiting compatibility. The prefix is `PLPWR`;
distributions are `PARTY`, `RAID`, `INSTANCE_CHAT` and `WHISPER`.

| Message | Purpose |
| --- | --- |
| REQ | Request synchronization |
| SELF / ASELF | Report known blessings or auras and assignments |
| ASSIGN / PASSIGN / MASSIGN | Set a class, a complete row or all classes to one blessing |
| NASSIGN | Set or clear individual player overrides, possibly batched |
| AASSIGN | Assign an aura |
| CLEAR | Clear assignments, optionally preserving auras |
| PPLEADER / FREEASSIGN | Announce leadership or assignment permissions |
| SYMCOUNT / COOLDOWNS | Report reagents and cooldowns; may accompany FREEASSIGN |

### Forever assumptions to recheck

The installed port describes nine class slots (Shaman in slot 9 for both
factions), no pet blessings, surnames, 60-minute blessings, no improved talent
ranks and, in an earlier beta, no Greater Blessings. The live Forever spellbook
now reports Greater Blessing of Kings (25898), Might (25782) and Wisdom (25894)
as known. Discover each variant independently and verify actual casting and
coverage in game rather than inferring them from spellbook availability.
