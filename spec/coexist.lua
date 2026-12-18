local addon, test, frame = ...
local player, other = "Lina Dawn", "New Player"
local messages, combat, updates = {}, false, 0
local command = SlashCmdList.BETTERPALLYPOWER
function InCombatLockdown() return combat end
C_AddOns.IsAddOnLoaded = function(name) return name == "PallyPower" end
C_ChatInfo.SendAddonMessage = function() error("BPP must not broadcast with PP loaded") end
PallyPower_Assignments = { [player] = { [1] = 2 } }
PallyPower_AuraAssignments = { [player] = 1 }
PallyPower_NormalAssignments = { [player] = { [5] = { [other] = 1 } } }
PallyPower = {
    player = player, isForever = true, opt = { freeassign = true },
    CanControl = function(_, name) return name == player end,
    UpdateLayout = function() updates = updates + 1 end,
    SendMessage = function(_, msg) messages[#messages + 1] = msg end,
    SendSelf = function() messages[#messages + 1] = "snapshot" end,
    SetFreeAssign = function(self, flag) assert(self.opt.freeassign == flag) end,
    SetNormalBlessing = function(_, name, index, target, slot)
        local row = PallyPower_NormalAssignments[name][index]
        row[target] = slot ~= 0 and slot or nil
    end,
}

local function own()
    return addon.View().assignments[addon.live.roster.player.id]
end

test("coexistence reads PP changes, including replaced tables, with no BPP traffic", function()
    frame:fire("GROUP_ROSTER_UPDATE")
    frame:fire("CHAT_MSG_ADDON", "PLPWR", "REQ", "PARTY", other)
    assert(not addon.Refresh() and #messages == 0)
    assert(own().classes.WARRIOR == "MIGHT" and own().aura == "DEVOTION")
    assert(own().overrides[addon.live.roster.byName[other].id] == "WISDOM")
    PallyPower_Assignments = { [player] = { [1] = 3 } }
    assert(own().classes.WARRIOR == "KINGS")
    assert(not addon.live.assignments.P1)
    command("refresh")
    command("refresh")
    assert(#messages == 2 and messages[1] == "snapshot" and messages[2] == "REQ")
end)

test("manual edits use only PP's sender and its native override timer", function()
    messages = {}
    command("assign all kings")
    command("assign warrior might")
    command("aura concentration")
    command("override none " .. other)
    assert(#messages == 3 and updates == 4)
    assert(messages[1] == "MASSIGN Lina Dawn 3" and messages[2] == "ASSIGN Lina Dawn 1 2")
    assert(messages[3] == "AASSIGN Lina Dawn 3")
    assert(own().classes.WARRIOR == "MIGHT" and own().classes.SHAMAN == "KINGS")
    assert(not next(own().overrides) and own().aura == "CONCENTRATION")
    command("free off")
    assert(messages[4] == "FREEASSIGN NO" and not PallyPower.opt.freeassign)
    command("aura none")
    assert(not own().aura and PallyPower_AuraAssignments[player] == 0)
end)

test("PP permissions, combat, demo and incompatible installations fail closed", function()
    messages = {}
    command("assign all kings @" .. other)
    combat = true
    command("aura devotion")
    command("free on")
    combat = false
    command("demo")
    command("aura devotion")
    command("refresh")
    command("demo")
    PallyPower.isForever = false
    command("aura devotion")
    command("refresh")
    PallyPower.isForever = true
    assert(#messages == 0 and not own().aura and not PallyPower.opt.freeassign)
    assert(not PallyPower_Assignments[other])
end)

test("passive is a persistent opt-out from both manual and automatic integration", function()
    command("mode passive")
    assert(BetterPallyPowerDB.passive and not addon.Partner())
    command("aura devotion")
    command("refresh")
    command("free on")
    assert(not PallyPower.opt.freeassign and PallyPower_AuraAssignments[player] == 0)
    assert(#messages == 0)
    command("mode auto")
    assert(not BetterPallyPowerDB.passive and addon.Partner() == PallyPower)
end)

test("solo testing updates PP locally with no group sends", function()
    local previous = GetNumSubgroupMembers
    function GetNumSubgroupMembers() return 0 end
    frame:fire("GROUP_ROSTER_UPDATE")
    command("assign warrior wisdom")
    command("aura devotion")
    command("refresh")
    assert(own().classes.WARRIOR == "WISDOM" and own().aura == "DEVOTION")
    assert(#messages == 0)
    GetNumSubgroupMembers = previous
    frame:fire("GROUP_ROSTER_UPDATE")
end)
