local addon, test, frame, units, timers = ...
local now, loaded, sent, failure = 100, false, {}, nil
function GetTime() return now end
function GetServerTime() return math.floor(now) end
C_AddOns.IsAddOnLoaded = function(name) return name == "PallyPower" and loaded end
C_Item = { GetItemCount = function(id) assert(id == 21177) return 17 end }
Enum = { SendAddonMessageResult = { Success = 0 } }
function C_ChatInfo.SendAddonMessage(prefix, message, channel, target)
    assert(not loaded and not addon.demo and prefix == "PLPWR")
    assert(addon.Decode(message), message)
    sent[#sent + 1] = { time = now, message = message, channel = channel, target = target }
    return failure or 0
end

local function advance(seconds)
    local limit = now + seconds
    while #timers > 0 do
        table.sort(timers, function(a, b) return a.at < b.at end)
        if timers[1].at > limit then break end
        local timer = table.remove(timers, 1)
        now = timer.at
        timer.run()
    end
    now = limit
end

local function request()
    frame:fire("CHAT_MSG_ADDON", "PLPWR", "REQ", addon.Channel(), units.party1.name)
end

test("login and roster churn coalesce to one paced discovery burst", function()
    frame:fire("GROUP_ROSTER_UPDATE")
    frame:fire("PLAYER_ENTERING_WORLD")
    advance(0.9)
    assert(#sent == 0)
    advance(5)
    assert(#sent == 4 and sent[4].message == "REQ")
    assert(addon.RefreshRemaining() == 1)
    advance(0.1)
    assert(addon.RefreshRemaining() == 0)
    assert(sent[1].message:match("^SELF ") and sent[2].message:match("^ASELF "))
    assert(sent[3].message:find("SYMCOUNT 17"))
    for i, record in ipairs(sent) do
        assert(record.channel == "PARTY" and not record.target)
        if i > 1 then assert(record.time - sent[i - 1].time >= 0.25) end
    end
end)

test("REQ whispers to a member once, broadcasts for leaders and never loops", function()
    sent = {}
    for i = 1, 20 do request() end
    advance(4)
    assert(#sent == 3 and sent[1].channel == "WHISPER" and sent[1].target == units.party1.name)
    sent = {}
    units.party1.leader = true
    frame:fire("GROUP_ROSTER_UPDATE")
    request()
    advance(4)
    assert(#sent == 3 and sent[1].channel == "PARTY")
    sent = {}
    frame:fire("CHAT_MSG_ADDON", "PLPWR", "REQ", "PARTY", units.player.name)
    frame:fire("CHAT_MSG_ADDON", "PLPWR", "ASELF 705010303030nn@1", "PARTY", units.party1.name)
    advance(4)
    assert(#sent == 0)
end)

test("demo cancels a queued report and exit triggers a fresh sync", function()
    request()
    SlashCmdList.BETTERPALLYPOWER("demo")
    advance(5)
    assert(#sent == 0 and not addon.Refresh())
    SlashCmdList.BETTERPALLYPOWER("demo")
    advance(6)
    assert(#sent == 4 and sent[4].message == "REQ")
end)

test("PallyPower loading mid-send stops remaining packets and preserves reception", function()
    sent = {}
    assert(addon.Refresh())
    advance(0.1)
    assert(#sent == 1)
    loaded = true
    advance(5)
    request()
    assert(not addon.Refresh())
    assert(not addon.TransmitEdit("CLEAR"))
    frame:fire("CHAT_MSG_ADDON", "PLPWR", "AASSIGN Max Stone 2", "PARTY", units.party1.name)
    assert(addon.live.assignments.P2.aura == "RETRIBUTION")
    advance(5)
    assert(#sent == 1)
    loaded = false
end)

test("leaving a group discards queued whispers and blocks solo traffic", function()
    sent = {}
    local original = GetNumSubgroupMembers
    function GetNumSubgroupMembers() return 0 end
    frame:fire("GROUP_ROSTER_UPDATE")
    advance(6)
    assert(#sent == 0 and not addon.Refresh())
    assert(addon.LocalOnly() and not addon.EditBlock(addon.live.roster.player))
    assert(addon.EditCommand("free", "on") and addon.settings.free)
    assert(addon.EditCommand("free", "off") and not addon.settings.free and #sent == 0)
    assert(addon.Edit("P1", "PALADIN", "KINGS"))
    assert(addon.Edit("P1", "AURA", "DEVOTION"))
    assert(addon.Edit("P1", "OVERRIDE", "WISDOM", "P1"))
    frame:fire("PLAYER_REGEN_ENABLED")
    local row = addon.View().assignments.P1
    assert(row.classes.PALADIN == "KINGS" and row.aura == "DEVOTION" and row.overrides.P1 == "WISDOM")
    assert(addon.Edit("P1", "OVERRIDE", nil, "P1") and not row.overrides.P1)
    addon.settings.passive = true
    assert(not addon.LocalOnly() and not addon.Edit("P1", "PALADIN", "MIGHT"))
    addon.settings.passive = false
    assert(#sent == 0 and row.classes.PALADIN == "KINGS")
    GetNumSubgroupMembers = original
    units.party1.leader = false
    frame:fire("GROUP_ROSTER_UPDATE")
    assert(not addon.LocalOnly() and not addon.live.assignments.P1)
    advance(6)
    sent = {}
    request()
    units.party1.name, units.party1.guid = "New Player", "P3"
    frame:fire("GROUP_ROSTER_UPDATE")
    advance(6)
    assert(#sent == 4 and not sent[1].target)
end)

test("instance raids broadcast REQ replies to INSTANCE_CHAT", function()
    local inGroup, inRaid, members = IsInGroup, IsInRaid, GetNumGroupMembers
    function IsInGroup() return true end
    function IsInInstance() return true end
    function IsInRaid() return true end
    function GetNumGroupMembers() return 2 end
    units.raid1, units.raid2 = units.player, units.party1
    frame:fire("GROUP_ROSTER_UPDATE")
    advance(6)
    sent = {}
    request()
    advance(4)
    assert(#sent == 3 and sent[1].channel == "INSTANCE_CHAT")
    IsInGroup, IsInRaid, GetNumGroupMembers = inGroup, inRaid, members
    frame:fire("GROUP_ROSTER_UPDATE")
    advance(6)
end)

local command = SlashCmdList.BETTERPALLYPOWER
test("local edits, overrides and clears are usable through slash commands", function()
    sent = {}
    command("assign warrior might")
    assert(sent[1].message == "ASSIGN Lina Dawn 1 2")
    local row = addon.live.assignments.P1
    assert(row.classes.WARRIOR == "MIGHT")
    command("assign warrior kings")
    assert(#sent == 1 and row.classes.WARRIOR == "MIGHT")
    advance(1)
    command("aura concentration")
    assert(row.aura == "CONCENTRATION")
    advance(1)
    command("override wisdom New Player")
    assert(sent[3].message == "NASSIGN Lina_Dawn 5 New_Player 1")
    assert(row.overrides.P3 == "WISDOM")
    advance(1)
    command("override none New Player")
    assert(not row.overrides.P3)
    advance(1)
    command("assign all kings")
    assert(row.classes.SHAMAN == "KINGS")
    advance(1)
    command("assign warrior none")
    assert(not row.classes.WARRIOR)
    advance(1)
end)

test("invalid edits, send refusals and passive mode leave local assignments alone", function()
    sent = {}
    command("assign warrior typo")
    command("assign warrior salvation")
    command("assign all sanctuary")
    command("assign all light")
    command("override sanctuary New Player")
    command("override sacrifice Lina Dawn")
    command("aura sanctity")
    command("aura devotion @Unknown")
    command("assign aura devotion")
    command("override kings Unknown")
    command("assign warrior wisdom @New Player")
    loaded = true
    command("aura devotion")
    command("free on")
    loaded = false
    assert(#sent == 0 and not addon.settings.free)
    failure = 3
    command("aura devotion")
    assert(#sent == 1 and addon.live.assignments.P1.aura == "CONCENTRATION")
    failure = nil
    advance(1)
end)

test("free assignment controls both directions and future reports", function()
    sent = {}
    local function incoming(message)
        frame:fire("CHAT_MSG_ADDON", "PLPWR", message, "PARTY", units.party1.name)
    end
    incoming("FREEASSIGN YES")
    command("assign warrior might @New Player")
    assert(sent[1].message == "ASSIGN New Player 1 2")
    assert(addon.live.assignments.P3.classes.WARRIOR == "MIGHT")
    advance(1)
    command("free on")
    assert(sent[2].message == "FREEASSIGN YES" and addon.settings.free)
    incoming("ASSIGN Lina Dawn 1 1")
    assert(addon.live.assignments.P1.classes.WARRIOR == "WISDOM")
    advance(1)
    request()
    advance(4)
    assert(sent[5].message:find("^FREEASSIGN YES |"))
    command("free off")
    incoming("ASSIGN Lina Dawn 1 3")
    assert(addon.live.assignments.P1.classes.WARRIOR == "WISDOM")
    advance(1)
end)

test("only our live row resumes on a quick reload with the same group", function()
    frame:fire("PLAYER_LOGOUT")
    local saved = assert(addon.settings.resume)
    assert(saved.row == addon.live.assignments.P1)
    local function relog(cache)
        addon.settings.resume = cache
        addon.live.assignments = {}
        addon.demo = true
        addon.UpdateTransport()
        addon.demo = nil
        frame:fire("PLAYER_ENTERING_WORLD")
        advance(6)
    end
    sent = {}
    relog(saved)
    assert(addon.live.assignments.P1.aura == "CONCENTRATION")
    assert(not addon.live.assignments.P3)
    assert(addon.Decode(sent[1].message).classes.WARRIOR == "WISDOM")
    units.party1.guid = "P4"
    relog(saved)
    assert(not addon.live.assignments.P1)
    units.party1.guid = "P3"
    advance(121)
    relog(saved)
    assert(not addon.live.assignments.P1)
end)

test("solo reload restores only the same character's live plan without sending", function()
    local grouped = GetNumSubgroupMembers
    local function solo() return 0 end
    GetNumSubgroupMembers = solo
    frame:fire("GROUP_ROSTER_UPDATE")
    sent = {}
    assert(addon.Edit("P1", "PALADIN", "KINGS"))
    assert(addon.Edit("P1", "AURA", "DEVOTION"))
    assert(addon.Edit("P1", "OVERRIDE", "WISDOM", "P1"))
    command("demo")
    frame:fire("PLAYER_LOGOUT")
    local saved = assert(addon.settings.resume)
    assert(saved.row == addon.live.assignments.P1)
    addon.demo = nil -- UI state starts fresh on reload.

    local function reload()
        addon.settings.resume, addon.live.assignments = saved, {}
        frame:fire("PLAYER_LOGIN")
        assert(not addon.settings.resume)
    end
    reload()
    local row = assert(addon.live.assignments.P1)
    assert(row.classes.PALADIN == "KINGS" and row.aura == "DEVOTION" and row.overrides.P1 == "WISDOM")
    advance(6)
    assert(#sent == 0)

    GetNumSubgroupMembers = grouped
    frame:fire("GROUP_ROSTER_UPDATE")
    advance(6)
    assert(not addon.live.assignments.P1 and not addon.Decode(sent[1].message).classes.PALADIN)
    GetNumSubgroupMembers = solo
    frame:fire("GROUP_ROSTER_UPDATE")
    assert(not addon.live.assignments.P1)
    sent = {}

    units.player.guid = "OtherPaladin"
    reload()
    assert(not next(addon.live.assignments))
    units.player.guid = "P1"

    addon.settings.passive = true
    reload()
    assert(not next(addon.live.assignments))
    addon.settings.passive, loaded = false, true
    reload()
    assert(not next(addon.live.assignments))
    loaded = false

    GetNumSubgroupMembers = grouped
    reload()
    assert(not next(addon.live.assignments))
    GetNumSubgroupMembers = solo
    frame:fire("GROUP_ROSTER_UPDATE")
    advance(121)
    reload()
    assert(not next(addon.live.assignments) and #sent == 0)

    GetNumSubgroupMembers = grouped
    frame:fire("GROUP_ROSTER_UPDATE")
    advance(6)
end)

test("auto edits use reports, respect throttling and stop on stale previews or combat", function()
    local oldCombat, oldOnline = InCombatLockdown, UnitIsConnected
    local savedRows = addon.live.assignments
    addon.live.assignments = {}
    local combat = false
    function InCombatLockdown() return combat end
    function UnitIsConnected() return true end
    local function incoming(message)
        frame:fire("CHAT_MSG_ADDON", "PLPWR", message, "PARTY", units.party1.name)
    end
    sent = {}
    incoming("FREEASSIGN YES")
    local incomplete = assert(addon.AutoPreview())
    assert(incomplete.missing == 1 and not incomplete.changes.P3)
    incoming("SELF nnnn10nnnnnn@nnnnnnnnn")
    incoming("ASELF nnnn10nnnnnnnn@0")
    assert(addon.ApplyAutoStep(incomplete) == nil and #sent == 0)
    local plan = assert(addon.AutoPreview())
    assert(plan.assignments.P3.classes.PALADIN == "KINGS" and plan.assignments.P3.aura == "CONCENTRATION")
    local count = #plan.edits
    local edits = {}
    for i, edit in ipairs(plan.edits) do edits[i] = edit end
    for _, edit in ipairs(edits) do
        assert(addon.EditAutoDraft(plan, edit.id, edit.key, edit.old))
    end
    assert(#plan.edits == 0 and not next(plan.changes))
    for _, edit in ipairs(edits) do
        assert(addon.EditAutoDraft(plan, edit.id, edit.key, edit.value))
    end
    assert(#plan.edits == count and #sent == 0 and not addon.live.assignments.P3.aura)
    combat = true
    assert(addon.ApplyAutoStep(plan) == nil and #sent == 0)
    combat = false
    assert(addon.ApplyAutoStep(plan) == false and #sent == 1)
    assert(addon.ApplyAutoStep(plan) == false and #sent == 1)
    incoming("FREEASSIGN NO")
    advance(.3)
    assert(not addon.EditAutoDraft(plan, "P3", "AURA", nil))
    assert(addon.ApplyAutoStep(plan) == nil and #sent == 1)
    incoming("FREEASSIGN YES")
    plan = assert(addon.AutoPreview())
    incoming("ASELF nnnn10nnnnnnnn@3")
    assert(addon.ApplyAutoStep(plan) == nil and #sent == 1)
    plan = assert(addon.AutoPreview())
    for i = 1, #plan.edits do
        assert(addon.ApplyAutoStep(plan) == (i == #plan.edits))
        advance(.3)
    end
    assert(addon.live.assignments.P3.classes.PALADIN == "KINGS")
    assert(not addon.AutoPreview())
    addon.live.assignments = savedRows
    InCombatLockdown, UnitIsConnected = oldCombat, oldOnline
end)
