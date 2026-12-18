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
loadModule("Core.lua")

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

print(count .. " tests passed")
