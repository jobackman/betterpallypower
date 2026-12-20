local _, addon = ...

-- One paced queue for discovery and snapshot replies. The queue belongs to
-- one roster only; stale callbacks must not send into a different group.
local session
local sent, failed = 0, 0
local nextRequest, nextSend = 0, 0

function addon.Channel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and IsInInstance() then return "INSTANCE_CHAT" end
    return addon.live.roster.kind == "raid" and "RAID" or "PARTY"
end

local function groupKey()
    local roster = addon.live.roster
    local ids = {}
    for _, member in ipairs(roster.members) do ids[#ids + 1] = member.id end
    table.sort(ids)
    return addon.Channel() .. ":" .. table.concat(ids, ":")
end

-- Preserve the local solo plan and don't announce an empty row on a group
-- reload. Cache only our own live row, not peer permissions or demo data.
function addon.SaveForReload()
    local db, live = addon.settings, addon.live
    db.resume = nil
    local player = live.roster.player
    if db.passive or not player or C_AddOns.IsAddOnLoaded("PallyPower") then return end
    local row = live.assignments[player.id]
    if row then
        local key = live.roster.kind == "solo" and "solo" or groupKey()
        db.resume = { time = GetServerTime(), player = player.id, group = key, row = row }
    end
end

local function restore(key)
    local saved = addon.settings.resume
    if type(saved) ~= "table" or type(saved.time) ~= "number" then return end
    local age = GetServerTime() - saved.time
    local player = addon.live.roster.player
    if age < 0 or age > 120 or saved.player ~= player.id or saved.group ~= key then return end
    local row = saved.row
    if type(row) ~= "table" or type(row.classes) ~= "table" or type(row.overrides) ~= "table" then return end
    if not addon.live.assignments[player.id] then addon.live.assignments[player.id] = row end
    addon.settings.resume = nil
end

-- Only restore solo plans at login, never when leaving a group.
function addon.RestoreSoloForReload()
    local saved = addon.settings.resume
    if type(saved) ~= "table" or saved.group ~= "solo" then return end
    if addon.LocalOnly() then restore("solo") end
    addon.settings.resume = nil
end

local function transmit(message, target)
    local block = addon.SendBlock()
    if block then return false, block end
    if not session or session.key ~= groupKey() then return false, "group changed" end
    if #message > 255 then return false, "message too long" end
    local channel = target and "WHISPER" or addon.Channel()
    local result = C_ChatInfo.SendAddonMessage("PLPWR", message, channel, target)
    nextSend = GetTime() + 0.25
    if result ~= Enum.SendAddonMessageResult.Success then
        failed = failed + 1
        return false, "send failed (code " .. tostring(result) .. ")"
    end
    sent = sent + 1
    if addon.settings.debug then
        addon.Print(channel .. " sent " .. message:match("^%u+"))
    end
    return true
end

function addon.SendStats()
    return sent, failed
end

local function snapshot()
    return addon.EncodeSnapshot(addon.live, addon.settings.free, addon.SymbolCount() or 0)
end

-- Rebuild a partial snapshot if an edit changes its remaining payloads.
function addon.InvalidateReport()
    local job = session and session.jobs[1]
    if job and job.report then job.messages = nil end
end

local function pump(queue)
    if session ~= queue or addon.SendBlock() then return end
    local job = queue.jobs[1]
    if not job then
        queue.running = false
        return
    end
    local wait = nextSend - GetTime()
    if wait <= 0 then
        if not job.messages then job.messages = snapshot() end
        local ok, reason = transmit(job.messages[1], job.target)
        if not ok and addon.settings.debug then addon.Print(reason) end
        table.remove(job.messages, 1)
        if not ok or #job.messages == 0 then table.remove(queue.jobs, 1) end
        wait = 0.25
    end
    C_Timer.After(wait, function() pump(queue) end)
end

local function enqueue(job)
    local queue = session
    queue.jobs[#queue.jobs + 1] = job
    if not queue.running then
        queue.running = true
        C_Timer.After(0, function() pump(queue) end)
    end
end

function addon.QueueReport(requester)
    if addon.SendBlock() or not session then return end
    local roster = addon.live.roster
    local leader = addon.Channel() ~= "INSTANCE_CHAT" and (roster.player.leader or roster.player.assistant)
    if leader and (session.leaderAfter or 0) <= GetTime() then
        session.leaderAfter = GetTime() + 3
        enqueue({ messages = { "PPLEADER " .. roster.player.name } })
    end
    if roster.player.class ~= "PALADIN" then return end
    local target
    if requester then
        local instance = addon.Channel() == "INSTANCE_CHAT"
        local broadcast = instance and roster.kind == "raid"
            or not instance and (requester.leader or requester.assistant)
        if not broadcast then target = requester.name end
    end
    -- Coalesce repeated requests for the same destination, including whispers.
    local key = target or "*"
    if (session.reports[key] or 0) > GetTime() then return end
    for _, job in ipairs(session.jobs) do
        if job.report and job.target == target then return end
    end
    session.reports[key] = GetTime() + 3
    enqueue({ report = true, target = target })
end

function addon.RefreshRemaining()
    return math.max(0, math.ceil(nextRequest - GetTime()))
end

function addon.Refresh(manual)
    local pp = manual and addon.Partner()
    if pp then
        if addon.live.roster.kind == "solo" then return false, "Solo: use /bpp sync to view local assignments." end
        if GetTime() < nextRequest then return false, "refresh already requested" end
        nextRequest = GetTime() + 5
        pp:SendSelf()
        pp:SendMessage("REQ")
        return true
    end
    local block = addon.SendBlock()
    if block then return false, block end
    if not session then return false, "waiting for roster" end
    if GetTime() < nextRequest then return false, "refresh already requested" end
    nextRequest = GetTime() + 5
    addon.QueueReport()
    enqueue({ messages = { "REQ" } })
    return true
end

function addon.UpdateTransport()
    if addon.SendBlock() then
        session = nil
        return
    end
    local key = groupKey()
    if session and session.key == key then return end
    restore(key)
    local queue = { key = key, jobs = {}, reports = {} }
    session = queue
    -- Wait for joins and login events to settle. Don't reset the global
    -- request cooldown on every roster change.
    C_Timer.After(math.max(1, nextRequest - GetTime()), function()
        if session == queue then
            addon.settings.resume = nil
            addon.Refresh()
        end
    end)
end

function addon.EditBusy()
    return GetTime() < nextSend or (session and session.jobs[1] and session.jobs[1].messages)
end

-- Interactive edits need an immediate result. Do not retry stale edits or
-- apply them locally if the client refused to send.
function addon.TransmitEdit(message)
    if addon.EditBusy() then
        return false, "busy syncing, try again shortly"
    end
    return transmit(message)
end
