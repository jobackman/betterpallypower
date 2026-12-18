local addon, test = ...

local function fixture()
    local roster = addon.BuildRoster("party", {
        { name = "Lina", class = "PALADIN", isPlayer = true, unit = "player" },
        { name = "Alden", class = "WARRIOR", unit = "party1" },
        { name = "Bryn", class = "WARRIOR", unit = "party2" },
    })
    local row = { classes = { WARRIOR = "MIGHT", PALADIN = "KINGS", MAGE = "KINGS" },
        overrides = {}, aura = "DEVOTION" }
    local spells = { MIGHT = { id = 19838 }, GREATER_MIGHT = { id = 25782 },
        KINGS = { id = 20217 }, GREATER_KINGS = { id = 25898 }, DEVOTION = { id = 465 } }
    return { roster = roster, spells = spells, assignments = { Lina = row } }, row
end

test("cast plan selects known class and player spells without spending a reagent on a singleton", function()
    local view = fixture()
    local actions = addon.CastPlan(view, function(member) return member.name == "Alden" end)
    assert(#actions == 3 and actions[1].id == 465 and actions[1].target.isPlayer)
    assert(actions[2].class == "WARRIOR" and actions[2].id == 25782 and actions[2].target.unit == "party2")
    assert(actions[3].id == 20217 and not actions[3].class)
    assert(not addon.CastPlan(view, function() return true end)[2].target)
end)

test("mixed assignments and unknown Greater spells use explicit normal actions", function()
    local view, row = fixture()
    local function plan() return addon.CastPlan(view, function() end) end
    row.overrides.Alden = "KINGS"
    local actions = plan()
    assert(#actions == 4 and actions[2].target.name == "Alden" and actions[2].id == 20217)
    assert(actions[3].target.name == "Bryn" and actions[3].id == 19838)
    row.overrides.Alden, view.spells.GREATER_MIGHT = nil, nil
    assert(plan()[2].id == 19838 and plan()[3].id == 19838)
    view.spells.MIGHT = nil
    assert(not plan()[2].id)
    row.classes.WARRIOR, row.overrides.Bryn = nil, "KINGS"
    assert(plan()[2].target.name == "Bryn" and plan()[2].id == 20217)
end)

test("demo preview never supplies castable spell IDs", function()
    local demo = addon.NewDemo(0)
    demo.spells = { DEVOTION = { id = 465 } }
    local actions = addon.CastPlan(demo, function() error("must not query live units") end)
    assert(#actions == 9)
    for _, action in ipairs(actions) do assert(not action.id) end
end)
