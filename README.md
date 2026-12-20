# Better PallyPower

Better PallyPower is a **WoW Forever** addon for coordinating paladin blessings and auras. Plan who buffs each class, make exceptions for individual players, and use the clickable tracker to see what you need to cast before a pull. It works alongside PallyPower Forever, and other paladins can keep using PallyPower even if you only install Better PallyPower.

## Get started

1. Download the addon ZIP from [GitHub Releases](https://github.com/jobackman/better-pallypower/releases) and extract it into your WoW Forever `Interface/AddOns` folder. You should have `Interface/AddOns/BetterPallyPower/BetterPallyPower.toc`.
2. Enable **Better PallyPower** in the game's AddOns list. Type `/bpp` or left-click the minimap button to open **Assignments**.
3. Click **Demo** in the footer or type `/bpp demo` to practice with a simulated 40-player raid. Demo changes don't affect your group and casting is disabled. Choose **Exit Demo** or close the manager to return to your live roster.

## Coordinate blessings and auras

- **Edit the grid.** Click a blessing or aura cell to choose a spell, right-click to clear it, or scroll over it to cycle choices. Your own row is highlighted. Live edits take effect immediately but don't cast anything.
- **Make an exception.** Click a class icon in the header, select a player, and choose a blessing for that player instead of the class default. If more than one paladin's row is editable, choose the caster first. Hover **Overrides** in the header to see the current exceptions by caster.
- **Spot overlaps and gaps.** Hover badges for overlapping blessings (including intentional backups), matching auras within a party or raid subgroup, and players without blessing assignments. Badges describe the plan, not active buffs.
- **Preview and edit a plan.** In a group, click **Refresh** to request spell reports, then **Auto Assign** to prioritize the best available blessings for each class and spread auras within each subgroup. The draft tries to give each paladin one blessing type. Spare paladins can back up a blessing already assigned to the same classes; overlapping assignments do not replace distinct blessings. Click or scroll a blessing or aura cell to adjust the draft, or right-click to clear it. Gold outlines mark changes and a red X marks a clear. **Apply** commits the draft; **Cancel** discards it. Individual overrides and read-only rows stay untouched.

You can edit your own row or another paladin's row when group permissions allow it. Turn on **Free Assignment** next to **Auto Assign** to let non-leaders edit yours. If PallyPower Forever is also enabled on your client, it remains in charge of sync and permissions.

When Better PallyPower runs on its own, your solo assignments survive a quick `/reload` (within two minutes). They don't carry into a party or raid.

## See what needs rebuffing

Open **Settings** with `/bpp settings` or by right-clicking the minimap button, then turn on **Enable buff tracker**. The tracker shows one row per class when your assigned blessings are missing or about to expire. Hover a row to see who needs a buff, how much time is left, and who the next click will target.

- **Left-click** a class row for a Greater Blessing; **right-click** to buff one player with a normal blessing. You can swap the buttons in Settings. If the greater spell is unavailable, you're out of Symbols of Kings, or it would overwrite an individual exception, the tracker uses the normal blessing if known.
- **Left-click** a missing aura to activate it. You can also enable an optional **Righteous Fury** reminder for yourself.
- If a tracker cast fails, the player moves to the back of that class's queue. Hover to see the last failure beside their buff status. The next click tries the next player; nobody is skipped permanently.
- Choose when to pause reminders: **Hide in rest areas**, **Hide on flight paths**, or **Hide when dead or a ghost**. Reminders resume automatically once none of the selected conditions apply. These options don’t affect demo previews.
- Set the rebuff window (up to 60 minutes) and choose where the tracker appears: solo, party, raid, or battleground. Drag or scroll the settings sliders, or type an exact value and press Enter. Hover over the tracker to drag the center grip or click the cog to open Assignments. It hides in combat and when nothing needs attention. Players or buffs the client can't see won't trigger reminders.

## Quick commands

| Command | What it does |
| --- | --- |
| `/bpp` | Open or close Assignments |
| `/bpp settings` | Open tracker settings |
| `/bpp demo` | Enter or exit the demo raid |
| `/bpp tracker on` or `/bpp tracker off` | Enable or disable the buff tracker |
| `/bpp help` | Show the version and available commands |

For source setup, testing, and releases, see the [development guide](DEVELOPMENT.md).
