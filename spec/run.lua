-- Run from the repository root with Lua 5.1. No simulator or client needed.
local addon = {}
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
C_AddOns = { GetAddOnMetadata = function() return "@project-version@" end }
SlashCmdList = {}
loadModule("Spells.lua")
loadModule("Roster.lua")
loadModule("Core.lua")

local units = { player = { name = "Lina Dawn", class = "PALADIN", guid = "P1" } }
local raid, size = false, 0
local secret = {}
function issecretvalue(value) return value == secret end
function IsInRaid() return raid end
function GetNumGroupMembers() return size end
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
    assert(group.byID["Max Stone"].assistant)
    units.raid3.name = secret
    frame:fire("UNIT_NAME_UPDATE", "raid3")
    assert(#addon.live.roster.members == 2)
    raid, size = false, 0
    frame:fire("GROUP_ROSTER_UPDATE")
    assert(not addon.live.roster.byName["Lina Snow-Realm"])
end)

print(count .. " tests passed")
