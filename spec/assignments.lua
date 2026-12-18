local addon, test = ...

local function setup(kind)
    return addon.BuildRoster(kind, {
        { name = "First", class = "PALADIN", subgroup = 1 },
        { name = "Second", class = "PALADIN", subgroup = 1 },
        { name = "Third", class = "PALADIN", subgroup = 2 },
        { name = "Unknown", class = "PALADIN" },
        { name = "Alden", class = "WARRIOR" },
        { name = "Bryn", class = "WARRIOR" },
        { name = "Cleo", class = "DRUID" },
        { name = "Dain", class = "DRUID" },
    }), {
        First = { aura = "DEVOTION", classes = { WARRIOR = "MIGHT" }, overrides = { Alden = "WISDOM", Cleo = "KINGS" } },
        Second = { aura = "DEVOTION", classes = { WARRIOR = "MIGHT" }, overrides = {} },
        Third = { aura = "DEVOTION", classes = {}, overrides = { Cleo = "KINGS" } },
        Unknown = { aura = "DEVOTION", classes = {}, overrides = {} },
    }
end

test("assignment warnings compare effective blessings and identify partial gaps", function()
    local roster, rows = setup("raid")
    local warnings = addon.AssignmentWarnings(roster, rows)
    local warriors = warnings.blessings.First.WARRIOR.MIGHT
    assert(#warriors == 1 and warriors[1] == "Bryn")
    assert(warnings.blessings.Second.WARRIOR.MIGHT[1] == "Bryn")
    assert(warnings.blessings.Third.DRUID.KINGS[1] == "Cleo")
    assert(#warnings.missing.DRUID == 1 and warnings.missing.DRUID[1] == "Dain")
    assert(not warnings.missing.WARRIOR and not warnings.missing.HUNTER)

    rows.First.overrides.Alden = nil
    rows.Second.classes.WARRIOR = nil
    warnings = addon.AssignmentWarnings(roster, rows)
    assert(not warnings.blessings.First.WARRIOR and not warnings.missing.WARRIOR)
end)

test("aura warnings require matching assignments in the same known subgroup", function()
    local roster, rows = setup("raid")
    local warnings = addon.AssignmentWarnings(roster, rows)
    assert(#warnings.auras.First == 1 and warnings.auras.First[1] == "Second")
    assert(not warnings.auras.Third and not warnings.auras.Unknown)
    roster.kind = "party"
    rows.Second.aura = "FIRE"
    warnings = addon.AssignmentWarnings(roster, rows)
    assert(#warnings.auras.First == 2 and not warnings.auras.Second)
end)
