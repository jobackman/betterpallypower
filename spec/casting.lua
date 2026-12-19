local addon, test = ...
local normal, greater = { id = 19838 }, { id = 25782 }
local view = { spells = { MIGHT = normal, GREATER_MIGHT = greater, DEVOTION = { id = 465 } },
    roster = { player = { name = "Lina" } } }
local first = { member = { name = "Alden" }, spell = "MIGHT" }
local second = { member = { name = "Bryn" }, spell = "MIGHT" }
local task = { class = "WARRIOR", targets = { first, second }, missing = { second }, expiring = { first } }

test("both tracker clicks prefer missing over expiring and use known spell variants", function()
    local member, left, right = addon.TrackerActions(task, view)
    assert(member == second.member and left == greater and right == normal)
    local fallback = { spells = { MIGHT = normal } }
    member, left, right = addon.TrackerActions(task, fallback)
    assert(left == normal and right == normal)
end)

test("swapping clicks keeps Greater Blessings available on the right when safe", function()
    addon.settings.preferNormal = true
    local member, left, right, depleted = addon.TrackerActions(task, view, 5)
    assert(member == second.member and left == normal and right == greater and not depleted)
    member, left, right, depleted = addon.TrackerActions(task, view, 0)
    assert(left == normal and right == normal and depleted)
    local mixed = { class = "WARRIOR", targets = { first, { override = true, spell = "KINGS" } },
        missing = { first }, expiring = {} }
    member, left, right, depleted = addon.TrackerActions(mixed, view, 5)
    assert(left == normal and right == normal and not depleted)
    addon.settings.preferNormal = nil
end)

test("empty bags fall back to normal without treating unknown counts as zero", function()
    local _, left, right, depleted = addon.TrackerActions(task, view, 0)
    assert(depleted and left == normal and right == normal)
    local onlyGreater = { spells = { GREATER_MIGHT = greater } }
    assert(not select(2, addon.TrackerActions(task, onlyGreater, 0)))
    assert(select(2, addon.TrackerActions(task, view, nil)) == greater)
end)

test("even covered exceptions prevent class casts; earliest expiry is next", function()
    local mixed = { class = "WARRIOR", targets = { first, { override = true, spell = "KINGS" } },
        missing = {}, expiring = { first } }
    local member, left, right = addon.TrackerActions(mixed, view)
    assert(member == first.member and left == normal and right == normal)
end)

test("aura is left click only and demo cannot arm actions", function()
    local member, left, right = addon.TrackerActions({ spell = "DEVOTION" }, view)
    assert(member == view.roster.player and left.id == 465 and not right)
    assert(not addon.TrackerActions(task, { demo = true }))
end)
