local _, addon = ...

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
local function scan(member, blessing, aura, restricted, personal)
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
        if key and (key == blessing or key == aura or (personal and personal[key])) then
            local match = key == blessing or (personal and personal[key])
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
    if status == "active" and expiresAt and expiresAt > 0 and expiresAt - now <= (addon.settings.rebuffSeconds or 120) then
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
    targets[#targets + 1] = { member = member, name = member.name, spell = spell, buff = result, override = override }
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

    local restricted, personal
    if not view.demo then
        local seal = addon.settings.trackerSeal
        local spells = view.spells or {}
        if seal and addon.Slot(addon.seals, seal) and spells[seal] then personal = { [seal] = true } end
        if addon.settings.trackerFury and spells.RIGHTEOUS_FURY then
            personal = personal or {}
            personal.RIGHTEOUS_FURY = true
        end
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
            local selfBuffs = member.id == player.id and personal
            local blessingResult, auraResult
            if view.demo then
                if spell then blessingResult = demoObservation(view.buffs[member.id], spell, "blessing", now) end
                if aura then auraResult = demoObservation(view.auraBuff, aura, "aura", now) end
            elseif spell or aura or selfBuffs then
                local unavailable = addon.UnitUnavailable(member)
                local found, complete, uncertainAura = {}, false, false
                if not unavailable then
                    found, complete, uncertainAura = scan(member, spell, aura, restricted, selfBuffs)
                end
                -- Short seals would always be due under the blessing threshold.
                if selfBuffs and complete then
                    for key in pairs(selfBuffs) do
                        if not found[key] then
                            result.personal = result.personal or {}
                            table.insert(result.personal, key)
                        end
                    end
                    if result.personal then table.sort(result.personal) end
                end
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

-- One row per actionable class. Retain the full group for the tooltip
-- and for checking whether a Greater Blessing would conflict.
function addon.BuffReminders(snapshot)
    local tasks = {}
    if snapshot.auraBuff and snapshot.auraBuff.status == "missing" then
        tasks[1] = { spell = snapshot.aura, order = 1 }
    end
    for _, key in ipairs(snapshot.personal or {}) do
        tasks[#tasks + 1] = { spell = key, personal = true, order = #tasks + 1 }
    end
    for _, group in ipairs(snapshot.classes) do
        local missing, expiring = {}, {}
        for _, target in ipairs(group.targets) do
            local buff = target.buff
            if target.spell and buff.status == "missing" then
                missing[#missing + 1] = target
            elseif target.spell and buff.status == "expiring" and buff.expiresAt then
                expiring[#expiring + 1] = target
            end
        end
        table.sort(expiring, function(a, b)
            if a.buff.expiresAt == b.buff.expiresAt then return a.name < b.name end
            return a.buff.expiresAt < b.buff.expiresAt
        end)
        local nextTarget = missing[1] or expiring[1]
        if nextTarget then
            tasks[#tasks + 1] = {
                class = group.class, targets = group.targets, spell = nextTarget.spell,
                missing = missing, expiring = expiring, order = #tasks + 1,
                nextExpiry = expiring[1] and expiring[1].buff.expiresAt,
            }
        end
    end
    table.sort(tasks, function(a, b)
        if not a.class and not b.class then return a.order < b.order end
        if not a.class or not b.class then return not a.class and b.class ~= nil end
        if (#a.missing > 0) ~= (#b.missing > 0) then return #a.missing > 0 end
        if #a.missing == 0 and a.nextExpiry ~= b.nextExpiry then return a.nextExpiry < b.nextExpiry end
        return a.order < b.order
    end)
    return tasks
end
