local _, addon = ...

-- Decode into symbolic keys without touching the roster or granting authority.
local function row(digits)
    if #digits ~= #addon.classes then return end
    local classes = {}
    for i, class in ipairs(addon.classes) do
        classes[class] = addon.blessings[tonumber(digits:sub(i, i))]
    end
    return classes
end

local function skills(pairsText, keys, count)
    if #pairsText ~= count * 2 then return end
    local known = {}
    for i = 1, count do
        local pair = pairsText:sub(i * 2 - 1, i * 2)
        if pair ~= "nn" then
            local rank, talent = pair:match("^([%da-f])([%da-f])$")
            if not rank then return end
            known[keys[i]] = { rank = tonumber(rank, 16), talent = tonumber(talent, 16) }
        end
    end
    return known
end

local function overrides(body)
    local edits = {}
    for item in (body .. "@"):gmatch("([^@]*)@") do
        local name, class, target, slot = item:match("^(%S+) ([1-9]) (%S+) ([0-7])$")
        if not name or #edits == 5 then return end
        edits[#edits + 1] = {
            name = name:gsub("_", " "),
            target = target:gsub("_", " "),
            class = addon.classes[tonumber(class)],
            blessing = addon.blessings[tonumber(slot)],
        }
    end
    return edits
end

local function cooldowns(text)
    local values = {}
    for field in text:gmatch(":([^:]*)") do
        local value = tonumber(field)
        if field ~= "n" and (not value or value < 0 or value == math.huge) then return end
        values[#values + 1] = value or false
    end
    if #values == 4 then return values end
end

function addon.Decode(message)
    if type(message) ~= "string" or #message > 255 or message:find("%c") then return end
    if message == "REQ" then return { op = message } end
    if message == "CLEAR" or message == "CLEAR SKIP" then
        return { op = "CLEAR", keepAura = message == "CLEAR SKIP" }
    end

    local op, body = message:match("^(%u+) (.+)$")
    if not op then return end
    local packet = { op = op }
    if op == "SELF" or op == "ASELF" then
        local numbers, digits = body:match("^([%da-fn]+)@([0-7n]+)$")
        if not numbers then return end
        if op == "SELF" then
            packet.skills = skills(numbers, addon.blessings, 6)
            packet.classes = row(digits)
            if not packet.classes then return end
        else
            if #digits ~= 1 then return end
            packet.skills = skills(numbers, addon.auras, 7)
            packet.aura = addon.auras[tonumber(digits)]
        end
        if not packet.skills then return end
    elseif op == "NASSIGN" then
        packet.edits = overrides(body)
        if not packet.edits then return end
    elseif op == "ASSIGN" then
        local name, class, slot = body:match("^([^@]+) ([1-9]) ([0-7])$")
        if not name then return end
        packet.name, packet.class = name, addon.classes[tonumber(class)]
        packet.blessing = addon.blessings[tonumber(slot)]
    elseif op == "PASSIGN" then
        local name, digits = body:match("^([^@]+)@([0-7n]+)$")
        if not name then return end
        packet.name, packet.classes = name, row(digits)
        if not packet.classes then return end
    elseif op == "MASSIGN" or op == "AASSIGN" then
        local name, slot = body:match("^([^@]+) ([0-7])$")
        if not name then return end
        packet.name = name
        if op == "AASSIGN" then
            packet.aura = addon.auras[tonumber(slot)]
        else
            packet.blessing = addon.blessings[tonumber(slot)]
        end
    elseif op == "FREEASSIGN" then
        local flag, count, timers = body:match("^(%u+) | SYMCOUNT (%d+) | COOLDOWNS(:.+)$")
        if flag then
            packet.symbols, packet.cooldowns = tonumber(count), cooldowns(timers)
            if not packet.cooldowns then return end
        else
            flag = body
        end
        if flag ~= "YES" and flag ~= "NO" then return end
        packet.free = flag == "YES"
    elseif op == "SYMCOUNT" and body:match("^%d+$") then
        packet.symbols = tonumber(body)
    elseif op == "PPLEADER" then
        packet.name = body
    else
        return
    end
    return packet
end
