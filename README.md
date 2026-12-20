# Better PallyPower

**Better PallyPower is an independent, modernized take on PallyPower for WoW Forever, not an official fork.** It’s fully compatible with PallyPower Forever for coordinating blessings and auras: your raid can mix both addons without asking anyone to switch. If you run both on the same client, PallyPower Forever handles sync and permissions.

## Get started

[Download the latest release](https://github.com/jobackman/better-pallypower/releases/latest), then type **`/bpp`** in game to open Better PallyPower.

Click **Demo** to try a simulated **40-player raid** without affecting your group.

## Rebuff before the pull

![Demo buff tracker showing missing and expiring blessings, with the Warrior row tooltip open](screenshots/buff-tracker.png)

Enable the **buff tracker** in Settings to see who needs a blessing and which buffs are about to expire. Click a row to cast; Greater Blessings won’t overwrite individual exceptions.

## Assign blessings and auras

![Demo raid assignment grid showing blessings and auras for four paladins](screenshots/assignments.png)

- Click a cell to choose a spell, right-click to clear it, or scroll to cycle choices. Click a class icon to set an individual blessing override.
- Hover warning badges to see overlaps or gaps in the plan.
- In a group, click **Refresh** to request spell reports, then **Auto Assign** to draft a plan. Review or edit the gold-marked changes before clicking **Apply**. Individual overrides stay intact.

![Auto Assign draft with proposed changes outlined in gold and clears marked with a red X](screenshots/auto-assign.png)

See the [development guide](DEVELOPMENT.md) for source setup and testing.
