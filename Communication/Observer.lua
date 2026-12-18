local _, addon = ...
local prefix = "PLPWR"
local observed = { accepted = 0, ignored = 0 }
local peers = {}

-- Check immediately before sending too: PallyPower may load after login.
function addon.SendBlock()
    if addon.demo then return "demo mode" end
    if addon.settings.passive then return "passive mode" end
    if C_AddOns.IsAddOnLoaded("PallyPower") then return "PallyPower loaded" end
    if not observed.listening then return "prefix not registered" end
    local roster = addon.live.roster
    if not roster or roster.kind == "solo" then return "not grouped" end
    if not roster.player then return "waiting for roster" end
end

-- Solo edits never use the transport, even if prefix registration failed.
function addon.LocalOnly()
    local roster = addon.live.roster
    return roster and roster.kind == "solo" and roster.player and not addon.demo
        and not addon.settings.passive and not C_AddOns.IsAddOnLoaded("PallyPower")
end

function addon.StartObserver(frame)
    if not C_ChatInfo.IsAddonMessagePrefixRegistered(prefix) then
        C_ChatInfo.RegisterAddonMessagePrefix(prefix)
    end
    observed.listening = C_ChatInfo.IsAddonMessagePrefixRegistered(prefix)
    if observed.listening then frame:RegisterEvent("CHAT_MSG_ADDON") end
end

-- Don't carry permissions, overrides or assignments past a group departure.
function addon.PruneObserver(previousKind)
    local live = addon.live
    local members = live.roster.byID
    -- Preserve solo edits through roster rescans (including combat exit),
    -- but never publish them in the first report after joining a group.
    if (previousKind == "solo") ~= (live.roster.kind == "solo") then
        live.assignments, peers = {}, {}
        return
    end
    for id in pairs(peers) do
        if not members[id] then peers[id] = nil end
    end
    for id, row in pairs(live.assignments) do
        if not members[id] then
            live.assignments[id] = nil
        else
            for target in pairs(row.overrides) do
                if not members[target] then row.overrides[target] = nil end
            end
        end
    end
end

local function member(name)
    local byName = addon.live.roster.byName
    if byName[name] then return byName[name] end
    -- Chat senders can include the local realm even when GetUnitName omits it.
    -- Never strip a foreign realm or match on a first name.
    local base, realm = name:match("^(.+)%-(.+)$")
    if realm and realm == GetNormalizedRealmName() then return byName[base] end
end

local function rowFor(paladin)
    local rows = addon.live.assignments
    local id = paladin.id
    if not rows[id] then rows[id] = { classes = {}, overrides = {} } end
    return rows[id]
end

function addon.ReportedBlessings(id)
    local peer = peers[id]
    return peer and peer.blessings
end

function addon.ReportedAuras(id)
    local peer = peers[id]
    return peer and peer.auras
end

local function isFree(paladin)
    if paladin.isPlayer then
        local pp = addon.Partner()
        if pp then return pp.opt.freeassign end
        return addon.settings.free
    end
    local peer = peers[paladin.id]
    return peer and peer.free
end

function addon.CanEdit(sender, paladin, instance)
    if not paladin or paladin.class ~= "PALADIN" then return false end
    return sender == paladin or (not instance and (sender.leader or sender.assistant))
        or isFree(paladin)
end

function addon.ApplyPacket(sender, packet, instance)
    local op = packet.op
    local leader = not instance and (sender.leader or sender.assistant)

    if op == "REQ" then
        addon.QueueReport(sender)
        return true
    end
    if op == "PPLEADER" then return leader and member(packet.name) == sender end
    if op == "CLEAR" then
        local changed = false
        for id, row in pairs(addon.live.assignments) do
            if leader or isFree(addon.live.roster.byID[id]) then
                row.classes, row.overrides = {}, {}
                if not packet.keepAura then row.aura = nil end
                changed = true
            end
        end
        return leader or changed
    end
    if op == "NASSIGN" then
        -- Resolve and authorize the complete batch before changing any rows.
        for _, edit in ipairs(packet.edits) do
            edit.paladin, edit.player = member(edit.name), member(edit.target)
            if not addon.CanEdit(sender, edit.paladin, instance) or not edit.player or edit.player.class ~= edit.class then
                return false
            end
        end
        for _, edit in ipairs(packet.edits) do
            rowFor(edit.paladin).overrides[edit.player.id] = edit.blessing
        end
        return true
    end

    local paladin = sender
    if packet.name then paladin = member(packet.name) end
    if not addon.CanEdit(sender, paladin, instance) then return false end
    local row = rowFor(paladin)
    if op == "SELF" or op == "ASELF" or op == "FREEASSIGN" or op == "SYMCOUNT" then
        local peer = peers[sender.id] or {}
        peers[sender.id] = peer
        if op == "SELF" then
            peer.blessings, row.classes = packet.skills, packet.classes
        elseif op == "ASELF" then
            peer.auras, row.aura = packet.skills, packet.aura
        elseif op == "FREEASSIGN" then
            peer.free = packet.free
        end
        if packet.symbols then peer.symbols = packet.symbols end
        if packet.cooldowns then peer.cooldowns = packet.cooldowns end
    elseif op == "PASSIGN" then
        row.classes = packet.classes
    elseif op == "ASSIGN" then
        row.classes[packet.class] = packet.blessing
    elseif op == "AASSIGN" then
        row.aura = packet.aura
    elseif op == "MASSIGN" then
        for _, class in ipairs(addon.classes) do row.classes[class] = packet.blessing end
    else
        return false
    end
    return true
end

function addon.Observe(tag, message, channel, source)
    if addon.demo or issecretvalue(tag) or tag ~= prefix then return end
    if issecretvalue(channel) or issecretvalue(source) or issecretvalue(message) then return end
    local kind = addon.live.roster.kind
    local groupChannel = addon.Channel()
    local instance = groupChannel == "INSTANCE_CHAT"
    if kind == "solo" or (channel ~= "WHISPER" and channel ~= groupChannel) then return end
    local sender = type(source) == "string" and member(source)
    if not sender or sender.isPlayer then return end

    local packet = addon.Decode(message)
    local accepted = packet and addon.ApplyPacket(sender, packet, instance)
    if accepted then
        local player = addon.live.roster.player
        if packet.op == "CLEAR" or (packet.name and member(packet.name) == player) then
            addon.InvalidateReport()
        elseif packet.edits then
            for _, edit in ipairs(packet.edits) do
                if edit.paladin == player then addon.InvalidateReport() end
            end
        end
    end
    local result = accepted and "accepted" or "ignored"
    observed[result] = observed[result] + 1
    if addon.settings.debug then
        addon.Print(("%s %s from %s: %s"):format(channel,
            packet and packet.op or "unknown/malformed", sender.name, result))
    end
    return accepted
end

function addon.PrintSync()
    if not observed.listening then return addon.Print("PLPWR registration failed.") end
    if addon.demo then return addon.Print("PLPWR paused during demo.") end
    local pp, block = addon.Partner(), addon.SendBlock()
    local mode = pp and "coexistence (PallyPower sends)" or addon.LocalOnly() and "local only"
        or block and ("receive only: " .. block) or "active"
    local sent, failed = addon.SendStats()
    addon.Print(("PLPWR %s. BPP session: %d accepted, %d ignored, %d sent, %d failed."):format(
        mode, observed.accepted, observed.ignored, sent, failed))
    if pp or not block then
        local free = addon.settings.free
        if pp then free = pp.opt.freeassign end
        addon.Print(free and "Free assignment on." or "Free assignment off.")
    end
    local view = addon.View()
    for _, paladin in ipairs(view.roster.paladins) do
        local row = view.assignments[paladin.id]
        if row then
            local assigned, overrides = {}, 0
            for _, class in ipairs(addon.classes) do
                local blessing = row.classes[class]
                if blessing then assigned[#assigned + 1] = class .. "=" .. blessing end
            end
            for _ in pairs(row.overrides) do overrides = overrides + 1 end
            print(("%s: aura %s, overrides: %d. %s"):format(paladin.name,
                row.aura or "-", overrides, table.concat(assigned, ", ")))
            if overrides > 0 then
                for _, target in ipairs(view.roster.members) do
                    local blessing = row.overrides[target.id]
                    if blessing then print("  " .. target.name .. " = " .. blessing) end
                end
            end
        end
    end
end
