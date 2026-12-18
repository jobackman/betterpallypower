-- Run from the repository root with Lua 5.1. No simulator or client needed.
local noop = function() end
local addon = { UI = { InitSettings = noop, InitMinimap = noop, InitTracker = noop, Refresh = noop, Open = noop, RefreshTracker = noop } }
local count = 0

local function test(name, run)
    run()
    count = count + 1
    print("ok - " .. name)
end

local function loadModule(path)
    assert(loadfile(path))("BetterPallyPower", addon)
end

-- Minimal client surface for the lifecycle and slash command entry points.
local frame = {}
function frame:RegisterEvent(event) self[event] = true end
function frame:UnregisterEvent(event) self[event] = nil end
function frame:SetScript(_, handler) self.dispatch = handler end
function frame:fire(event, ...)
    if self[event] then self:dispatch(event, ...) end
end

function CreateFrame() return frame end
C_AddOns = { IsAddOnLoaded = function() return false end, GetAddOnMetadata = function() return "@project-version@" end }
SlashCmdList = {}
loadModule("Spells.lua")
loadModule("Roster.lua")
loadModule("Demo.lua")
loadModule("AssignmentWarnings.lua")
loadModule("Buffs.lua")
loadModule("Casting.lua")
loadModule("Communication/Protocol.lua")
loadModule("Communication/Encode.lua")
loadModule("Communication/Observer.lua")
loadModule("Communication/Transport.lua")
loadModule("Communication/Coexist.lua")
loadModule("Communication/Edits.lua")
loadModule("AutoAssign.lua")
loadModule("Core.lua")

local timers = {}
C_Timer = { After = function(delay, callback)
    timers[#timers + 1] = { at = GetTime() + delay, run = callback }
end }
function GetTime() return 100 end
function IsInGroup() return false end
local registered
C_ChatInfo = {
    RegisterAddonMessagePrefix = function(tag) registered = tag end,
    IsAddonMessagePrefixRegistered = function(tag) return registered == tag end,
}

local units = { player = { name = "Lina Dawn", class = "PALADIN", guid = "P1" } }
local raid, size = false, 0
local secret = {}
function issecretvalue(value) return value == secret end
function IsInRaid() return raid end
function GetNumGroupMembers() return size end
function GetRaidRosterInfo(i) return nil, nil, i == 3 and secret or 2 end
function GetNumSubgroupMembers() return size end
function GetUnitName(unit) return units[unit].name end
function UnitClass(unit) return nil, units[unit].class end
function UnitGUID(unit) return units[unit].guid end
function UnitIsUnit(a, b) return units[a] == units[b] end
function UnitGroupRolesAssigned(unit) return units[unit].role end
function UnitIsGroupLeader(unit) return units[unit].leader end
function UnitIsGroupAssistant(unit) return units[unit].assistant end

test("settings load only for our addon and preserve existing data", function()
    BetterPallyPowerDB = { existing = 42 }
    frame:fire("ADDON_LOADED", "Blizzard_Settings")
    assert(not addon.settings)
    frame:fire("ADDON_LOADED", "BetterPallyPower")
    assert(addon.settings.debug == false)
    assert(addon.settings.existing == 42)
    assert(addon.version == "dev")
    SlashCmdList.BETTERPALLYPOWER(" DEBUG ")
    assert(BetterPallyPowerDB.debug == true)
    SlashCmdList.BETTERPALLYPOWER("debug")
end)

local learned = { [19740] = true, [19835] = true, [465] = true }
C_SpellBook = { IsSpellKnown = function(id) return learned[id] end }

test("spell discovery keeps highest known rank and separate greater spells", function()
    frame:fire("PLAYER_LOGIN")
    local spells = addon.live.spells
    assert(spells.MIGHT.id == 19835 and spells.MIGHT.rank == 3)
    assert(spells.DEVOTION.id == 465 and not spells.GREATER_MIGHT)
    assert(addon.blessings[2] == "MIGHT" and addon.auras[1] == "DEVOTION")
    assert(addon.classes[9] == "SHAMAN")
    learned[25782], learned[19835] = true, nil
    frame:fire("SPELLS_CHANGED")
    assert(addon.live.spells.MIGHT.id == 19740)
    assert(addon.live.spells.GREATER_MIGHT.id == 25782)
end)

test("Forever choices distinguish Oath of Light from an actual blessing", function()
    learned[1328548] = true
    frame:fire("SPELLS_CHANGED")
    assert(addon.live.spells.OATH_OF_LIGHT.id == 1328548)
    local function available() return table.concat(addon.AssignmentChoices("ALL", "P1"), ",") end
    assert(available() == "WISDOM,MIGHT,KINGS")
    learned[19977] = true
    frame:fire("SPELLS_CHANGED")
    assert(available() == "WISDOM,MIGHT,KINGS,LIGHT")
    learned[19977], learned[1328548] = nil, nil
    frame:fire("SPELLS_CHANGED")
    assert(available() == "WISDOM,MIGHT,KINGS")
    assert(addon.blessings[4] == "SALVATION" and addon.blessings[6] == "SANCTUARY")
end)

test("solo, party and raid scans preserve names and don't duplicate the player", function()
    assert(addon.live.roster.kind == "solo")
    assert(addon.live.roster.player.display == "Lina")
    size = 1
    units.party1 = { name = "Lina Snow-Realm", class = "PRIEST", role = "HEALER", leader = true }
    frame:fire("GROUP_ROSTER_UPDATE")
    local party = addon.live.roster
    assert(party.kind == "party" and #party.members == 2)
    assert(party.byID.P1.display == "Lina Dawn")
    assert(party.byName["Lina Snow-Realm"].leader)
    assert(party.members[2].id == "Lina Snow-Realm")
    raid, size = true, 3
    units.raid1, units.raid2 = units.party1, units.player
    units.raid3 = { name = "Max Stone", guid = secret, class = "PALADIN", assistant = true }
    frame:fire("GROUP_ROSTER_UPDATE")
    local group = addon.live.roster
    assert(group.kind == "raid" and #group.members == 3 and #group.paladins == 2)
    assert(group.player.unit == "raid2" and group.members[1].role == "HEALER")
    assert(group.byID["Max Stone"].assistant and not group.byID["Max Stone"].subgroup)
    assert(group.player.subgroup == 2)
    units.raid3.name = secret
    frame:fire("UNIT_NAME_UPDATE", "raid3")
    assert(#addon.live.roster.members == 2)
    raid, size = false, 0
    frame:fire("GROUP_ROSTER_UPDATE")
    assert(not addon.live.roster.byName["Lina Snow-Realm"])
end)

test("demo covers nine classes, assignments, exceptions and buff states", function()
    local demo = addon.NewDemo(GetTime())
    local roster = demo.roster
    assert(#roster.members == 40 and #roster.paladins == 4)
    local seen, states = {}, {}
    for _, member in ipairs(roster.members) do
        assert(roster.byID[member.id] == member and not member.unit)
        seen[member.class] = true
        local buff = demo.buffs[member.id]
        states[buff.status] = true
        if buff.expiresAt and buff.expiresAt - GetTime() < 120 then states.expiring = true end
    end
    for _, class in ipairs(addon.classes) do assert(seen[class]) end
    assert(states.active and states.missing and states.expiring)
    assert(states.dead and states.offline and states.outOfRange)
    local rows = demo.assignments
    assert(rows[roster.paladins[3].id].overrides[roster.members[5].id] == "SACRIFICE")
    assert(rows[roster.paladins[2].id].classes.MAGE == rows[roster.paladins[4].id].classes.MAGE)
end)

test("demo is disposable and hides, but never replaces, live updates", function()
    local command = SlashCmdList.BETTERPALLYPOWER
    command("demo")
    local demo = addon.View()
    assert(demo.demo and not BetterPallyPowerDB.demo)
    demo.assignments[demo.roster.player.id].aura = "FIRE"
    size = 1
    frame:fire("GROUP_ROSTER_UPDATE")
    assert(addon.View() == demo and #demo.roster.members == 40)
    command("demo")
    assert(addon.View() == addon.live and addon.View().roster.kind == "party")
    assert(not next(addon.live.assignments))
    command("demo")
    assert(addon.View().assignments[demo.roster.player.id].aura == "DEVOTION")
    command("demo")
end)

assert(loadfile("spec/assignments.lua"))(addon, test)
assert(loadfile("spec/autoassign.lua"))(addon, test)
assert(loadfile("spec/buffs.lua"))(addon, test, secret)
assert(loadfile("spec/casting.lua"))(addon, test)
assert(loadfile("spec/protocol.lua"))(addon, test)
assert(loadfile("spec/encode.lua"))(addon, test)

assert(loadfile("spec/observer.lua"))(addon, test, frame, units, secret)

assert(loadfile("spec/transport.lua"))(addon, test, frame, units, timers)

assert(loadfile("spec/coexist.lua"))(addon, test, frame)

print(count .. " tests passed")
