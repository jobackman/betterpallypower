local _, addon = ...

-- Array positions are PLPWR slots, not Blizzard class or spell IDs.
addon.classes = {
    "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN",
    "HUNTER", "MAGE", "WARLOCK", "SHAMAN",
}
addon.blessings = {
    "WISDOM", "MIGHT", "KINGS", "SALVATION", "LIGHT", "SANCTUARY", "SACRIFICE",
}
addon.auras = {
    "DEVOTION", "RETRIBUTION", "CONCENTRATION", "SHADOW", "FROST", "FIRE", "SANCTITY",
}

-- Candidate ranks in ascending order. Existence in the client spell data
-- doesn't imply a spell is learnable or known on Forever.
addon.seals = {
    "SEAL_RIGHTEOUSNESS", "SEAL_COMMAND", "SEAL_CRUSADER", "SEAL_JUSTICE",
    "SEAL_LIGHT", "SEAL_WISDOM", "SEAL_FURY",
}

local ranks = {
    RIGHTEOUS_FURY = { 25780 },
    SEAL_FURY = { 1311656 },
    SEAL_JUSTICE = { 20164 },
    SEAL_LIGHT = { 20165, 20347, 20348, 20349 },
    SEAL_WISDOM = { 20166, 20356, 20357 },
    SEAL_RIGHTEOUSNESS = { 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293 },
    SEAL_COMMAND = { 20375, 20915, 20918, 20919, 20920 },
    SEAL_CRUSADER = { 21082, 20162, 20305, 20306, 20307, 20308 },
    WISDOM = { 19742, 19850, 19852, 19853, 19854, 25290 },
    MIGHT = { 19740, 19834, 19835, 19836, 19837, 19838, 25291 },
    KINGS = { 20217 },
    SALVATION = { 1038 },
    LIGHT = { 19977, 19978, 19979 },
    OATH_OF_LIGHT = { 1328548 }, -- Holy talent, not PLPWR blessing slot 5.
    SANCTUARY = { 20911, 20912, 20913, 20914 },
    SACRIFICE = { 6940, 20729 },
    GREATER_WISDOM = { 25894, 25918 },
    GREATER_MIGHT = { 25782, 25916 },
    GREATER_KINGS = { 25898 },
    GREATER_SALVATION = { 25895 },
    GREATER_LIGHT = { 25890 },
    GREATER_SANCTUARY = { 25899 },
    DEVOTION = { 465, 10290, 643, 10291, 1032, 10292, 10293 },
    RETRIBUTION = { 7294, 10298, 10299, 10300, 10301 },
    CONCENTRATION = { 19746 },
    SHADOW = { 19876, 19895, 19896 },
    FROST = { 19888, 19897, 19898 },
    FIRE = { 19891, 19899, 19900 },
    SANCTITY = { 20218 },
}

local buffKey = {}
for key, ids in pairs(ranks) do
    local normal = key:gsub("^GREATER_", "")
    for _, id in ipairs(ids) do buffKey[id] = normal end
end

function addon.BuffSpellKey(id)
    return buffKey[id]
end

function addon.BaseSpellID(key)
    return ranks[key] and ranks[key][1]
end

function addon.ScanSpells()
    local known = {}
    for key, ids in pairs(ranks) do
        for rank = #ids, 1, -1 do
            local id = ids[rank]
            if C_SpellBook.IsSpellKnown(id) then
                known[key] = { id = id, rank = rank }
                break
            end
        end
    end
    return known
end

function addon.PrintSpells(known)
    local lines = {}
    for key, spell in pairs(known) do
        local name = C_Spell.GetSpellName(spell.id) or key
        lines[#lines + 1] = ("%s (ID %d, rank %d)"):format(name, spell.id, spell.rank)
    end
    table.sort(lines)
    addon.Print("Live spellbook - known paladin spells: " .. #lines)
    for _, line in ipairs(lines) do print(line) end
end
