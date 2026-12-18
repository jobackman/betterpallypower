local _, addon = ...

local names = {
    "Lina Dawn", "Lina Frost", "Rowan Vale", "Mira Bell",
    "Alden", "Bryn", "Corin", "Dara", "Eryn", "Finn", "Gale", "Hale",
    "Iris", "Jory", "Kira", "Lark", "Moss", "Nell", "Orin", "Pip",
    "Quill", "Rosa", "Soren", "Tala", "Una", "Vera", "Wren", "Xara",
    "Yara", "Zane", "Ash", "Bram", "Cleo", "Dain", "Elin", "Fern",
    "Glen", "Hope", "Ivor", "Jade",
}
local classes = {
    "WARRIOR", "ROGUE", "PRIEST", "DRUID", "HUNTER", "MAGE", "WARLOCK", "SHAMAN",
}
local healers = { PALADIN = true, PRIEST = true, SHAMAN = true, DRUID = true }

local function demoRoster()
    local members = {}
    for i, name in ipairs(names) do
        local class = i <= 4 and "PALADIN" or classes[(i - 5) % #classes + 1]
        local tank = i == 5 or i == 13
        members[i] = {
            guid = "demo-" .. i,
            name = name,
            class = class,
            role = tank and "TANK" or healers[class] and "HEALER" or "DAMAGER",
            subgroup = math.ceil(i / 5),
            isPlayer = i == 1,
            leader = i == 2,
            assistant = i == 1,
        }
    end
    return addon.BuildRoster("raid", members)
end

function addon.NewDemo(now)
    local roster = demoRoster()
    local assignments = {}
    local defaults = { "WISDOM", "KINGS", "MIGHT" }
    for i, paladin in ipairs(roster.paladins) do
        local row = { aura = addon.auras[i], classes = {}, overrides = {} }
        for _, class in ipairs(addon.classes) do
            if class ~= "WARLOCK" then row.classes[class] = defaults[i] end
        end
        assignments[paladin.id] = row
    end

    local mine = assignments[roster.player.id]
    mine.classes.WARRIOR, mine.classes.ROGUE, mine.classes.HUNTER = "MIGHT", "MIGHT", "MIGHT"
    -- Split Might and Wisdom between two casters. Leave the fourth row
    -- open except for a deliberate Kings conflict on mages.
    local third = assignments[roster.paladins[3].id]
    third.classes.WARRIOR, third.classes.ROGUE, third.classes.HUNTER = "WISDOM", "WISDOM", "WISDOM"
    for _, member in ipairs(roster.members) do
        if member.role == "TANK" then third.overrides[member.id] = "SACRIFICE" end
    end
    local fourth = assignments[roster.paladins[4].id]
    fourth.classes.MAGE = "KINGS"
    fourth.aura = mine.aura

    -- Observations for the local paladin, using the same clock as GetTime().
    local buffs = {}
    for i, member in ipairs(roster.members) do
        local buff = { blessing = mine.classes[member.class] }
        if i == 9 then
            buff.status = "offline"
        elseif i == 18 then
            buff.status = "dead"
        elseif i == 26 then
            buff.status = "outOfRange"
        elseif i == 30 then
            buff.status, buff.lastExpiresAt = "unknown", now + 240
        elseif i % 7 == 0 then
            buff.status = "missing"
        else
            buff.status = "active"
            buff.expiresAt = now + (i % 6 == 0 and 90 or 3600 - i * 30)
        end
        buffs[member.id] = buff
    end
    local auraBuff = { aura = mine.aura, status = "active", expiresAt = 0 }
    return { demo = true, roster = roster, assignments = assignments, buffs = buffs, auraBuff = auraBuff }
end
