local addon, test, frame, units, timers = ...
local now, loaded, sent, failure = 100, false, {}, nil
function GetTime() return now end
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
    GetNumSubgroupMembers = original
    units.party1.leader = false
    frame:fire("GROUP_ROSTER_UPDATE")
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
