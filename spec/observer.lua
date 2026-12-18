local addon, test, frame, units, secret = ...
local instance = false
function IsInGroup() return instance end
function IsInInstance() return instance end
function GetNormalizedRealmName() return "Home" end

local function receive(message, source, channel, prefix)
    frame:fire("CHAT_MSG_ADDON", prefix or "PLPWR", message, channel or "PARTY", source or "Max Stone-Home")
end

local function setup()
    units.party1 = { name = "Max Stone", guid = "P2", class = "PALADIN" }
    frame:fire("GROUP_ROSTER_UPDATE")
end

test("passive listener filters channels, prefix, secrets, self and foreign realms", function()
    setup()
    assert(not addon.SendBlock())
    local loaded = C_AddOns.IsAddOnLoaded
    C_AddOns.IsAddOnLoaded = function(name) return name == "PallyPower" end
    assert(addon.SendBlock() == "PallyPower loaded")
    C_AddOns.IsAddOnLoaded = loaded
    assert(C_ChatInfo.IsAddonMessagePrefixRegistered("PLPWR"))
    local message = "MASSIGN Max Stone 2"
    receive(message, "Max Stone-Foreign")
    receive(message, "Lina Dawn")
    receive(message, "Stranger", "WHISPER")
    receive(message, nil, "GUILD")
    receive(message, nil, "RAID")
    receive(message, nil, "PARTY", "OTHER")
    receive(secret)
    receive(message, secret)
    receive("REQ")
    receive("ASSIGN Max Stone 1 9")
    assert(not next(addon.live.assignments))
end)

test("observed snapshots merge, then incremental changes and overrides apply", function()
    receive("ASELF 705010303030nn@1", nil, "WHISPER")
    receive("SELF 506010nnnnnn@21n030001")
    local row = addon.live.assignments.P2
    assert(row.aura == "DEVOTION" and row.classes.WARRIOR == "MIGHT")
    receive("PASSIGN Max Stone@111111111")
    assert(row.classes.WARRIOR == "WISDOM")
    receive("MASSIGN Max Stone 3")
    receive("ASSIGN Max Stone 9 0")
    assert(row.classes.WARRIOR == "KINGS" and not row.classes.SHAMAN)
    receive("AASSIGN Max Stone 2")
    assert(row.aura == "RETRIBUTION")
    receive("NASSIGN Max_Stone 5 Lina_Dawn 2@Max_Stone 1 Max_Stone 3")
    assert(not next(row.overrides))
    receive("NASSIGN Max_Stone 5 Lina_Dawn 2")
    assert(row.overrides.P1 == "MIGHT")
    receive("NASSIGN Max_Stone 5 Lina_Dawn 0")
    assert(not row.overrides.P1)
    SlashCmdList.BETTERPALLYPOWER("sync")
end)

test("remote Light availability follows the caster SELF report", function()
    local function options(id) return table.concat(addon.AssignmentChoices("WARRIOR", id), ",") end
    receive("SELF 506010nn20nn@nnnnnnnnn")
    assert(options("P2") == "WISDOM,MIGHT,KINGS,LIGHT")
    assert(options("P1") == "WISDOM,MIGHT,KINGS")
    receive("SELF 506010nnnnnn@nnnnnnnnn")
    assert(options("P2") == "WISDOM,MIGHT,KINGS")
end)

test("leadership comes from roster only; instance groups suppress it", function()
    receive("PPLEADER Max Stone")
    receive("ASSIGN Lina Dawn 1 3")
    assert(not addon.live.assignments.P1)
    units.party1.assistant = true
    frame:fire("GROUP_ROSTER_UPDATE")
    receive("ASSIGN Lina Dawn 1 3")
    local row = addon.live.assignments.P1
    assert(row.classes.WARRIOR == "KINGS")
    instance = true
    receive("ASSIGN Lina Dawn 1 1", nil, "INSTANCE_CHAT")
    receive("CLEAR", nil, "WHISPER")
    assert(row.classes.WARRIOR == "KINGS")
    receive("AASSIGN Max Stone 1", nil, "INSTANCE_CHAT")
    assert(addon.live.assignments.P2.aura == "DEVOTION")
    instance = false
    receive("CLEAR SKIP")
    assert(not next(row.classes) and addon.live.assignments.P2.aura == "DEVOTION")
    receive("CLEAR")
    assert(not addon.live.assignments.P2.aura)
end)

test("free assignment belongs to the target, expires on departure and pauses in demo", function()
    local paladin = units.party1
    paladin.assistant = false
    frame:fire("GROUP_ROSTER_UPDATE")
    receive("FREEASSIGN YES | SYMCOUNT 3 | COOLDOWNS:n:n:n:n")
    receive("ASSIGN Lina Dawn 1 1")
    assert(not addon.live.assignments.P1.classes.WARRIOR)
    -- Add a third player to exercise a non-leader edit.
    local previous = GetNumSubgroupMembers
    function GetNumSubgroupMembers() return 2 end
    units.party2 = { name = "Alden", class = "WARRIOR" }
    frame:fire("GROUP_ROSTER_UPDATE")
    receive("ASSIGN Max Stone 1 2", "Alden")
    assert(addon.live.assignments.P2.classes.WARRIOR == "MIGHT")
    SlashCmdList.BETTERPALLYPOWER("demo")
    receive("ASSIGN Max Stone 1 1", "Alden")
    assert(addon.live.assignments.P2.classes.WARRIOR == "MIGHT")
    SlashCmdList.BETTERPALLYPOWER("demo")
    units.party1 = { name = "Other", class = "MAGE" }
    frame:fire("GROUP_ROSTER_UPDATE")
    assert(not addon.live.assignments.P2)
    units.party1 = paladin
    frame:fire("GROUP_ROSTER_UPDATE")
    receive("ASSIGN Max Stone 1 1", "Alden")
    assert(not addon.live.assignments.P2)
    GetNumSubgroupMembers = previous
    frame:fire("GROUP_ROSTER_UPDATE")
end)
