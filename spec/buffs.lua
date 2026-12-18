local addon, test, secret = ...

local function fixture(run)
    local buffs, states, restricted = {}, {}, false
    local saved = {}
    local function stub(name, value)
        saved[#saved + 1] = { name, _G[name] }
        _G[name] = value
    end
    stub("C_Secrets", { ShouldAurasBeSecret = function() return restricted end })
    stub("C_UnitAuras", { GetAuraDataByIndex = function(unit, index, filter)
        assert(filter == "HELPFUL")
        if states[unit] == "error" then error("restricted") end
        return (buffs[unit] or {})[index]
    end })
    stub("UnitExists", function(unit) return unit ~= "gone" end)
    stub("UnitIsConnected", function(unit) return states[unit] ~= "offline" end)
    stub("UnitIsDeadOrGhost", function(unit) return states[unit] == "dead" end)
    stub("UnitInRange", function(unit)
        if states[unit] == "secretRange" then return secret, secret end
        return false, states[unit] == "outOfRange"
    end)
    stub("UnitIsUnit", function(a, b) return a == b end)
    local roster = addon.BuildRoster("party", {
        { name = "Lina", class = "PALADIN", isPlayer = true, unit = "player" },
        { name = "Alden", class = "WARRIOR", unit = "party1" },
        { name = "Bryn", class = "WARRIOR", unit = "party2" },
        { name = "Cleo", class = "DRUID", unit = "party3" },
    })
    local row = { classes = { WARRIOR = "MIGHT", PALADIN = "KINGS" }, overrides = { Bryn = "WISDOM" }, aura = "DEVOTION" }
    local view = { roster = roster, assignments = { Lina = row } }
    local ok, err = pcall(run, view, buffs, states, row, function(value) restricted = value end, stub)
    for _, entry in ipairs(saved) do _G[entry[1]] = entry[2] end
    assert(ok, err)
end

test("tracker accepts greater and ranked blessings, uses overrides and checks the aura caster", function()
    fixture(function(view, buffs)
        buffs.player = {
            { spellId = 25898, expirationTime = 500 },
            { spellId = 465, expirationTime = 0, sourceUnit = "party1" },
        }
        buffs.party1 = { { spellId = 25916, expirationTime = 400 } }
        buffs.party2 = { { spellId = 19854, expirationTime = 190 } }
        local snapshot = addon.TrackBuffs(view, 100, {})
        local warriors, druids, paladins = unpack(snapshot.classes)
        assert(#snapshot.classes == 3 and warriors.class == "WARRIOR")
        assert(warriors.active == 2 and warriors.assigned == 2 and warriors.nextExpiry == 190)
        assert(warriors.targets[2].override and warriors.targets[2].spell == "WISDOM")
        assert(warriors.targets[2].buff.status == "expiring")
        addon.settings.rebuffSeconds = 60
        assert(addon.TrackBuffs(view, 100, {}).classes[1].targets[2].buff.status == "active")
        addon.settings.rebuffSeconds = nil
        assert(druids.counts.unassigned == 1 and paladins.counts.active == 1)
        assert(snapshot.auraBuff.status == "missing")
        buffs.player[3] = { spellId = 10293, expirationTime = 0, sourceUnit = "player" }
        assert(addon.TrackBuffs(view, 100, {}).auraBuff.status == "active")
        buffs.player[3].sourceUnit = secret
        assert(addon.TrackBuffs(view, 100, {}).auraBuff.status == "unknown")
    end)
end)

test("Retribution follows the active stance even when another paladin supplies the raid buff", function()
    fixture(function(view, buffs, states, row, restrict, stub)
        row.aura = "RETRIBUTION"
        buffs.player = { { spellId = 10301, sourceUnit = "party1" }, { spellId = 25898 } }
        local active, id = true, 10299
        stub("GetNumShapeshiftForms", function() return 2 end)
        stub("GetShapeshiftFormInfo", function(i)
            if i == 1 then return nil, false, true, 465 end
            return nil, active, true, id
        end)
        stub("C_Spell", { GetSpellName = function() return "Retribution Aura" end })
        local function status()
            local snapshot = addon.TrackBuffs(view, 100, {})
            assert(snapshot.classes[3].counts.active == 1)
            return snapshot.auraBuff.status
        end
        assert(status() == "active")
        id = 999999
        assert(status() == "active")
        id = 465
        assert(status() == "missing")
        restrict(true)
        assert(status() == "unknown")
        restrict(false)
        active = secret
        assert(status() == "missing")
        buffs.player[1] = { spellId = 999999, name = "Retribution Aura", sourceUnit = "party1" }
        assert(status() == "missing")
        buffs.player[1].sourceUnit = "player"
        assert(status() == "active")
        buffs.player[1].sourceUnit = nil
        buffs.player[1].isFromPlayerOrPlayerPet = true
        assert(status() == "active")
        buffs.player[1].isFromPlayerOrPlayerPet = secret
        assert(status() == "unknown")
    end)
end)

test("restricted aura queries keep last-seen timers but never count unknown buffs as active or missing", function()
    fixture(function(view, buffs, states, row, restrict)
        buffs.party1 = { { spellId = 25782, expirationTime = 130 } }
        local _, cache = addon.TrackBuffs(view, 100, {})
        assert(cache.Alden.MIGHT == 130)
        restrict(true)
        buffs.party1 = {}
        local snapshot
        snapshot, cache = addon.TrackBuffs(view, 150, cache)
        local warriors = snapshot.classes[1]
        assert(warriors.active == 0 and not warriors.nextExpiry and warriors.counts.unknown == 2)
        assert(warriors.targets[1].buff.lastExpiresAt == 130 and cache.Alden.MIGHT == 130)
        assert(not warriors.targets[2].buff.lastExpiresAt)

        restrict(false)
        buffs.party1 = { secret, { spellId = secret }, { spellId = 25782, expirationTime = secret } }
        snapshot = addon.TrackBuffs(view, 150, cache)
        local observed = snapshot.classes[1].targets[1].buff
        assert(observed.status == "active" and not observed.expiresAt and observed.lastExpiresAt == 130)
        states.party1 = "error"
        assert(addon.TrackBuffs(view, 150, cache).classes[1].counts.unknown == 1)
        states.party1, buffs.party1 = nil, {}
        snapshot, cache = addon.TrackBuffs(view, 150, cache)
        assert(snapshot.classes[1].counts.missing == 2 and not cache.Alden)

        row.overrides.Alden = "KINGS"
        states.party1 = "error"
        local changed = addon.TrackBuffs(view, 150, { Alden = { MIGHT = 130 } })
        assert(not changed.classes[1].targets[1].buff.lastExpiresAt)
    end)
end)

test("Righteous Fury requires a known spell and confirmed absence, even without assignments", function()
    fixture(function(view, buffs, states, row, restrict)
        view.assignments = {}
        addon.settings.trackerFury = true
        local function tasks() return addon.BuffReminders(addon.TrackBuffs(view, 100, {})) end
        assert(#tasks() == 0)
        view.spells = { RIGHTEOUS_FURY = { id = 25780 } }
        buffs.player = {}
        assert(#tasks() == 1 and tasks()[1].spell == "RIGHTEOUS_FURY")
        restrict(true)
        assert(#tasks() == 0)
        restrict(false)
        buffs.player[1] = { spellId = secret }
        assert(#tasks() == 0)
        buffs.player[1] = { spellId = 25780 }
        assert(#tasks() == 0)
        addon.settings.trackerFury = nil
    end)
end)

test("tracker distinguishes offline, dead and confirmed out-of-range units", function()
    fixture(function(view, _, states, row)
        states.party1, states.party2, states.party3 = "offline", "dead", "outOfRange"
        row.classes.DRUID = "KINGS"
        local snapshot = addon.TrackBuffs(view, 100, {})
        assert(snapshot.classes[1].counts.offline == 1 and snapshot.classes[1].counts.dead == 1)
        assert(snapshot.classes[2].counts.outOfRange == 1)
        states.party3 = "secretRange"
        assert(addon.TrackBuffs(view, 100, {}).classes[2].counts.missing == 1)
    end)
end)

test("reminders prioritize missing assignments, group overrides, and omit non-actionable targets", function()
    local function target(name, spell, status, expiry)
        return { name = name, spell = spell, buff = { status = status, expiresAt = expiry } }
    end
    local snapshot = {
        aura = "DEVOTION", auraBuff = { status = "missing" },
        classes = {
            { class = "WARRIOR", targets = {
                target("A", "MIGHT", "unknown"), target("B", "MIGHT", "missing"),
                target("C", "MIGHT", "expiring", 110), target("D", "KINGS", "expiring", 130),
                target("E", "KINGS", "dead"), target("F", "KINGS", "offline"),
            } },
            { class = "ROGUE", targets = {
                target("G", "KINGS", "outOfRange"), target("H", "MIGHT", "active"),
                target("I", "KINGS", "expiring", 120), target("J", "KINGS", "expiring", 119),
                target("K", nil, "unassigned"),
            } },
        },
    }
    local reminders = addon.BuffReminders(snapshot)
    assert(#reminders == 3 and reminders[1].spell == "DEVOTION")
    assert(#reminders[2].missing == 1 and reminders[2].missing[1].name == "B")
    assert(#reminders[2].expiring == 2 and reminders[2].expiring[1].name == "C")
    assert(reminders[3].class == "ROGUE" and reminders[3].nextExpiry == 119)
    assert(#reminders[2].targets == 6 and reminders[3].expiring[1].name == "J")
    assert(#addon.BuffReminders({ classes = {} }) == 0)
end)

test("demo observations never read live aura APIs or replace the live cache", function()
    fixture(function(_, _, _, _, restrict)
        restrict(true)
        local demo = addon.NewDemo(100)
        local cache = { example = {} }
        local snapshot, unchanged = addon.TrackBuffs(demo, 100, cache)
        assert(unchanged == cache and snapshot.auraBuff.status == "active")
        assert(#snapshot.classes == 9)
        assert(snapshot.classes[1].active > 0)
        demo.assignments[demo.roster.player.id].overrides[demo.roster.members[5].id] = "KINGS"
        snapshot = addon.TrackBuffs(demo, 100, cache)
        local alden = snapshot.classes[1].targets[1]
        assert(alden.override and alden.spell == "KINGS" and alden.buff.status == "missing")
    end)
end)
