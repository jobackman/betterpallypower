# PLPWR on WoW Forever

Interoperability notes from the installed PallyPower Forever v1.6.15-classic
port. These are source observations, not live packet captures. Examples in
`spec/protocol.lua` are synthetic. When both addons are loaded,
BPP's transport stays receive-only. The Forever adapter reads PallyPower's
current assignment tables, delegates overrides to SetNormalBlessing and
uses PallyPower's sender for other manual edits. No self-echo is required.

## Transport

Prefix `PLPWR`. Group traffic uses INSTANCE_CHAT when in an instance group
inside an instance, otherwise RAID or PARTY. A REQ asks paladins to report
their state. They normally WHISPER the requester, but broadcast for a leader
or assistant request, or an instance raid. Reports consist of SELF, ASELF,
optional NASSIGN batches and combined metadata. There is no transaction ID.
Don't assume that every member sees every whisper or that a partial view is
complete.

Standalone BetterPallyPower paces automatic packets at four per second, coalesces duplicate
requests per destination and limits discovery to once every five seconds.
A changed roster invalidates queued traffic. Demo mode cancels traffic and
exiting it schedules fresh discovery. Cooldowns are reported as unknown.

## Slots

Indices start at 1, in the order defined in `Spells.lua`:

- Classes: Warrior, Rogue, Priest, Druid, Paladin, Hunter, Mage, Warlock, Shaman.
- Blessings: Wisdom, Might, Kings, Salvation, Light, Sanctuary, Sacrifice.
  Only the first six have rank pairs in SELF. Greater spells do not add slots.
- Auras: Devotion, Retribution, Concentration, Shadow, Frost, Fire, Sanctity.

## Payloads

- `SELF pairs@row`: six consecutive rank/talent hex pairs, or `nn` per
  unknown spell. A row is nine class-ordered blessing digits; `n` or `0`
  clears a slot. The sender owns the row.
- `ASELF pairs@aura`: seven such pairs and one aura digit (0/n clears).
- `ASSIGN paladin class blessing`, `MASSIGN paladin blessing`,
  `PASSIGN paladin@row`: update one class, all classes, or replace a row.
- `AASSIGN paladin aura`: update aura. Numeric edits use 0 to clear.
- `NASSIGN paladin class target blessing`: one to five overrides separated
  by `@`. Only this format replaces spaces in both names with underscores.
  Zero removes the override. Other messages preserve spaces in names.
- `CLEAR` resets assignments and overrides; `CLEAR SKIP` preserves auras.
- `PPLEADER name` is a hint, never a permission grant.
- `FREEASSIGN YES | SYMCOUNT 12 | COOLDOWNS:600:30:n:n`: YES/NO permission,
  reagent count, then duration and remaining time for each of two cooldowns.
  `n` means unavailable. The decoder also accepts standalone FREEASSIGN and
  SYMCOUNT. Only the combined cooldown format is confirmed in the sender.

Validate permissions against the live roster, not the contents of a packet.
Instance groups do not grant the usual leader/assistant edit rights.
