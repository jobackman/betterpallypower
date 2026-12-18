local addon, test = ...

local function fixture()
    local roster = addon.BuildRoster("raid", {
        { name = "A", class = "PALADIN", isPlayer = true, subgroup = 1 },
        { name = "B", class = "PALADIN", subgroup = 1 },
        { name = "C", class = "PALADIN", subgroup = 2 },
        { name = "Tank", class = "WARRIOR" }, { name = "Dps", class = "WARRIOR" },
        { name = "Mage", class = "MAGE" },
    })
    local caps = {}
    for _, p in ipairs(roster.paladins) do
        caps[p.id] = { blessings = { KINGS = true, MIGHT = true, WISDOM = true },
            auras = { DEVOTION = true, CONCENTRATION = true } }
    end
    return { roster = roster, assignments = {} }, caps
end

test("one caster prioritizes physical, caster and hybrid classes without changing the source", function()
    local view, caps = fixture()
    caps.B, caps.C = nil, nil
    local plan = addon.PlanAssignments(view, caps)
    local row = plan.assignments.A
    assert(row.classes.WARRIOR == "MIGHT" and row.classes.MAGE == "WISDOM")
    assert(row.classes.PALADIN == "KINGS" and not row.classes.ROGUE)
    assert(#plan.edits == 4 and not next(view.assignments))
end)

test("scarce spells are covered by moving a flexible paladin; auras reset per subgroup", function()
    local view, caps = fixture()
    caps.B.blessings, caps.C.blessings = { MIGHT = true }, nil
    local plan = addon.PlanAssignments(view, caps)
    local rows = plan.assignments
    assert(rows.A.classes.WARRIOR == "KINGS" and rows.B.classes.WARRIOR == "MIGHT")
    assert(rows.A.aura == "DEVOTION" and rows.B.aura == "CONCENTRATION" and rows.C.aura == "DEVOTION")
    view.assignments = rows
    assert(#addon.PlanAssignments(view, caps).edits == 0)
end)

test("offline rows are untouched but do not count as coverage", function()
    local view, caps = fixture()
    view.assignments.B = { classes = { WARRIOR = "MIGHT" }, aura = "DEVOTION" }
    caps.B, caps.C = false, nil
    local plan = addon.PlanAssignments(view, caps)
    assert(not plan.changes.B and plan.assignments.A.classes.WARRIOR == "MIGHT")
    assert(plan.assignments.A.aura == "DEVOTION")
end)

test("auto assignment respects overrides, locked spells, absent classes and unknown groups", function()
    local view, caps = fixture()
    view.assignments.B = { classes = { MAGE = "KINGS" }, overrides = { Tank = "MIGHT" }, aura = "DEVOTION" }
    view.assignments.A = { classes = { ROGUE = "KINGS" }, overrides = { Mage = "SACRIFICE" } }
    caps.B = nil
    view.roster.byID.C.subgroup = nil
    local plan = addon.PlanAssignments(view, caps)
    local rows = plan.assignments
    assert(not plan.changes.B and rows.A.overrides.Mage == "SACRIFICE" and rows.B.overrides.Tank == "MIGHT")
    assert(rows.A.classes.ROGUE == "KINGS" and rows.A.classes.WARRIOR == "KINGS")
    assert(not rows.C.classes.WARRIOR and rows.C.classes.MAGE == "WISDOM")
    assert(rows.A.aura == "CONCENTRATION" and not rows.C.aura)
end)
