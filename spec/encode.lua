local addon, test = ...

test("snapshot encodes ranks, empty cells, overrides and free assignment", function()
    local live = addon.NewDemo(0)
    local row = live.assignments[live.roster.player.id]
    live.spells = { MIGHT = { rank = 6 }, DEVOTION = { rank = 7 } }
    row.classes.WARLOCK, row.classes.SHAMAN = "WISDOM", nil
    row.overrides[live.roster.members[2].id] = "LIGHT"
    local messages = addon.EncodeSnapshot(live, false, 23)
    assert(messages[1] == "SELF nn60nnnnnnnn@22111211n")
    assert(messages[2] == "ASELF 70nnnnnnnnnnnn@1")
    assert(messages[3] == "NASSIGN Lina_Dawn 5 Lina_Frost 5")
    assert(messages[4] == "FREEASSIGN NO | SYMCOUNT 23 | COOLDOWNS:n:n:n:n")
    for _, msg in ipairs(messages) do assert(addon.Decode(msg)) end
end)

test("override batching respects both caps and round trips all targets", function()
    local live = addon.NewDemo(0)
    live.spells = {}
    local row = live.assignments[live.roster.player.id]
    live.roster.player.name = ("Å"):rep(15) .. " Dawn"
    for _, target in ipairs(live.roster.members) do row.overrides[target.id] = "MIGHT" end
    local count = 0
    for _, msg in ipairs(addon.EncodeSnapshot(live, true, 0)) do
        local packet = assert(addon.Decode(msg))
        if packet.edits then count = count + #packet.edits end
    end
    assert(count == 40)
end)

test("symbolic edits use the original protocol slot numbers", function()
    local roster = addon.NewDemo(0).roster
    local p, encode = roster.player, addon.EncodeEdit
    assert(encode(p, "AURA", "CONCENTRATION") == "AASSIGN Lina Dawn 3")
    assert(encode(p, "ALL", "KINGS") == "MASSIGN Lina Dawn 3")
    assert(encode(p, "WARRIOR", nil) == "ASSIGN Lina Dawn 1 0")
    assert(encode(p, roster.members[2], nil) == "NASSIGN Lina_Dawn 5 Lina_Frost 0")
end)
