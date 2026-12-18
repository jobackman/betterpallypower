local addon, test = ...
local decode = addon.Decode

test("SELF and ASELF decode rank pairs and empty slots", function()
    local snapshot = decode("SELF 506010nnnnnn@21n030001")
    assert(snapshot.skills.MIGHT.rank == 6 and not snapshot.skills.SALVATION)
    assert(snapshot.classes.WARRIOR == "MIGHT" and not snapshot.classes.PRIEST)
    assert(snapshot.classes.SHAMAN == "WISDOM")
    local aura = decode("ASELF 705010303030nn@3")
    assert(aura.skills.DEVOTION.rank == 7 and aura.aura == "CONCENTRATION")
    assert(not decode("ASELF nnnnnnnnnnnnnn@0").aura)
end)

test("assignment packets preserve surnames and distinguish clears", function()
    assert(decode("ASSIGN Lina Dawn 1 2").name == "Lina Dawn")
    assert(decode("PASSIGN Lina Dawn@nnnnnnnn3").classes.SHAMAN == "KINGS")
    assert(not decode("MASSIGN Lina Dawn 0").blessing)
    assert(decode("AASSIGN Lina Dawn 2").aura == "RETRIBUTION")
    assert(decode("AASSIGN Lina Dawn 7").aura == "SANCTITY")
    local edits = decode("NASSIGN Lina_Dawn 1 Ash_Stone 6@Lina_Dawn 5 Max 0").edits
    assert(edits[1].name == "Lina Dawn" and edits[1].target == "Ash Stone")
    assert(edits[1].blessing == "SANCTUARY" and not edits[2].blessing)
    assert(decode("CLEAR SKIP").keepAura and not decode("CLEAR").keepAura)
end)

test("metadata and request fixtures", function()
    assert(decode("REQ").op == "REQ")
    assert(decode("PPLEADER Lina Dawn").name == "Lina Dawn")
    local p = decode("FREEASSIGN YES | SYMCOUNT 23 | COOLDOWNS:600:3.5:n:n")
    assert(p.free and p.symbols == 23 and p.cooldowns[2] == 3.5)
    assert(not decode("FREEASSIGN NO").free)
    assert(decode("SYMCOUNT 0").symbols == 0)
end)

test("malformed packets fail closed, including partial batches", function()
    for _, message in ipairs({
        "", "REQ extra", "CLEAR ALL", "ASSIGN Lina 0 2", "AASSIGN Lina 8",
        "PASSIGN Lina@111", "SELF 1n1010101010@111111111", "ASELF 10@1",
        "NASSIGN Lina 1 Ash 2@bad", "NASSIGN Lina 1 Ash 2@",
        "NASSIGN " .. ("Lina 1 Ash 2@"):rep(5) .. "Lina 1 Ash 2",
        "FREEASSIGN YES | SYMCOUNT 1 | COOLDOWNS:n:n", "PPLEADER " .. ("x"):rep(256),
    }) do
        assert(not decode(message), message)
    end
end)
