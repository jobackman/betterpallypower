local _, addon = ...
local expiringWithin = 120

local function readable(value)
    if not issecretvalue(value) then return value end
end

function addon.UnitUnavailable(member)
    local unit = member.unit
    if not unit then return "unknown" end
    if readable(UnitIsConnected(unit)) == false then return "offline" end
    if not readable(UnitExists(unit)) then return "unknown" end
    if readable(UnitIsDeadOrGhost(unit)) then return "dead" end
    if not member.isPlayer then
        local inRange, checked = UnitInRange(unit)
        if readable(checked) and readable(inRange) == false then return "outOfRange" end
    end
end

-- Read each unit once, even when tracking both its blessing and our own aura.
-- A readable positive match is useful even if other auras are restricted.
local function scan(member, blessing, aura, restricted)
    local found, complete, uncertainAura = {}, false, false
    local getAura = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not getAura then return found, false, true end
    local unreadable = restricted
    for index = 1, 255 do
        local ok, data = pcall(getAura, member.unit, index, "HELPFUL")
        if not ok then break end
        local id
        if issecretvalue(data) then
            unreadable = true
        elseif data == nil then
            complete = not unreadable
            break
        else
            id = readable(data.spellId)
            if id == nil then unreadable = true end
        end
        local key = id and addon.BuffSpellKey(id)
        if key and (key == blessing or key == aura) then
            local match = key == blessing
            if key == aura then
                local source = readable(data.sourceUnit)
                local own = source and readable(UnitIsUnit(source, "player"))
                match = own == true
                uncertainAura = uncertainAura or own == nil
            end
            if match then
                local expiresAt = readable(data.expirationTime)
                local previous = found[key]
                if not previous or (expiresAt and (not previous.expiresAt or expiresAt > previous.expiresAt)) then
                    found[key] = { expiresAt = expiresAt }
                end
            end
        end
    end
    return found, complete, uncertainAura
end

local function observation(status, expiresAt, lastExpiresAt, now)
    if status == "active" and expiresAt and expiresAt > 0 and expiresAt - now <= expiringWithin then
        status = "expiring"
    end
    return { status = status, expiresAt = expiresAt, lastExpiresAt = lastExpiresAt }
end

local function liveObservation(found, absence, previous, now)
    if found then
        return observation("active", found.expiresAt, not found.expiresAt and previous or nil, now)
    end
    return observation(absence, nil, absence == "unknown" and previous or nil, now)
end

local function demoObservation(buff, key, keyField, now)
    if buff and buff[keyField] == key then
        return observation(buff.status, buff.expiresAt, buff.lastExpiresAt, now)
    end
    -- A newly edited demo assignment has not been applied to the player.
    return observation("missing", nil, nil, now)
end

local function addTarget(group, member, spell, result, override)
    local status = result.status
    local targets = group.targets
    targets[#targets + 1] = { name = member.name, spell = spell, buff = result, override = override }
    group.counts[status] = (group.counts[status] or 0) + 1
    if spell then group.assigned = group.assigned + 1 end
    if status == "active" or status == "expiring" then
        group.active = group.active + 1
        local expiry = result.expiresAt
        if expiry and expiry > 0 and (not group.nextExpiry or expiry < group.nextExpiry) then
            group.nextExpiry = expiry
        end
    end
end

-- Return a fresh display snapshot and retain only readable timers for current
-- targets and assignments. Demo observations never touch the live cache.
function addon.TrackBuffs(view, now, cache)
    local player = view.roster.player
    local isPaladin = player and player.class == "PALADIN"
    local row = isPaladin and view.assignments[player.id]
    local result = { classes = {}, isPaladin = isPaladin, aura = row and row.aura }
    if not isPaladin then return result, view.demo and cache or {} end

    local restricted
    if not view.demo then
        if C_Secrets and C_Secrets.ShouldAurasBeSecret then
            restricted = readable(C_Secrets.ShouldAurasBeSecret()) ~= false
        else
            restricted = InCombatLockdown()
        end
    end
    local byClass, nextCache = {}, {}
    for _, member in ipairs(view.roster.members) do
        local class = member.class
        if addon.Slot(addon.classes, class) then
            local group = byClass[class]
            if not group then
                group = { class = class, spell = row and row.classes[class], targets = {}, counts = {}, assigned = 0, active = 0 }
                byClass[class] = group
            end
            local override = row and row.overrides[member.id] or nil
            local spell, aura = override or group.spell, member.id == player.id and result.aura
            local blessingResult, auraResult
            if view.demo then
                if spell then blessingResult = demoObservation(view.buffs[member.id], spell, "blessing", now) end
                if aura then auraResult = demoObservation(view.auraBuff, aura, "aura", now) end
            elseif spell or aura then
                local unavailable = addon.UnitUnavailable(member)
                local found, complete, uncertainAura = {}, false, false
                if not unavailable then found, complete, uncertainAura = scan(member, spell, aura, restricted) end
                local absence = unavailable or (complete and "missing" or "unknown")
                local previous = cache[member.id] or {}
                local function track(key, status)
                    local buff = liveObservation(found[key], status, previous[key], now)
                    local expiry = buff.expiresAt or buff.lastExpiresAt
                    if expiry and expiry > 0 then
                        nextCache[member.id] = nextCache[member.id] or {}
                        nextCache[member.id][key] = expiry
                    end
                    return buff
                end
                if spell then blessingResult = track(spell, absence) end
                if aura then auraResult = track(aura, uncertainAura and "unknown" or absence) end
            end
            if auraResult then result.auraBuff = auraResult end
            addTarget(group, member, spell, blessingResult or { status = "unassigned" }, override ~= nil)
        end
    end
    for _, class in ipairs(addon.classes) do
        if byClass[class] then result.classes[#result.classes + 1] = byClass[class] end
    end
    return result, view.demo and cache or nextCache
end

-- Keep the overlay focused on action. An unavailable or unreadable target
-- isn't a rebuff task, and a class may need different spells due to overrides.
function addon.BuffReminders(snapshot)
    local tasks = {}
    local function add(task, target)
        local buff = target.buff
        if buff.status == "missing" then
            table.insert(task.missing, target)
        elseif buff.status == "expiring" and buff.expiresAt then
            table.insert(task.expiring, target)
            task.nextExpiry = math.min(task.nextExpiry or buff.expiresAt, buff.expiresAt)
        end
    end
    local function task(spell, class)
        local item = { spell = spell, class = class, missing = {}, expiring = {}, order = #tasks + 1 }
        tasks[#tasks + 1] = item
        return item
    end
    if snapshot.auraBuff and snapshot.auraBuff.status == "missing" then
        add(task(snapshot.aura), { name = "You", buff = snapshot.auraBuff })
    end
    for _, group in ipairs(snapshot.classes) do
        local bySpell = {}
        for _, target in ipairs(group.targets) do
            local status = target.buff.status
            if target.spell and (status == "missing" or (status == "expiring" and target.buff.expiresAt)) then
                local item = bySpell[target.spell] or task(target.spell, group.class)
                bySpell[target.spell] = item
                add(item, target)
            end
        end
    end
    table.sort(tasks, function(a, b)
        if not a.class or not b.class then return not a.class and b.class ~= nil end
        if (#a.missing > 0) ~= (#b.missing > 0) then return #a.missing > 0 end
        if a.nextExpiry and b.nextExpiry and a.nextExpiry ~= b.nextExpiry then return a.nextExpiry < b.nextExpiry end
        if (a.nextExpiry ~= nil) ~= (b.nextExpiry ~= nil) then return a.nextExpiry ~= nil end
        return a.order < b.order
    end)
    return tasks
end
