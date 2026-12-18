local _, addon = ...

local function slot(keys, key)
    if not key then return 0 end
    for i, value in ipairs(keys) do
        if key == value then return i end
    end
end

addon.Slot = slot

local function ranks(keys, count, spells)
    local pairs = {}
    for i = 1, count do
        local spell = spells[keys[i]]
        -- Forever has no improved talent ranks.
        pairs[i] = spell and ("%x0"):format(spell.rank) or "nn"
    end
    return table.concat(pairs)
end

local function wireName(name)
    return (name:gsub(" ", "_"))
end

local function override(paladin, player, blessing)
    return ("%s %d %s %d"):format(wireName(paladin.name), slot(addon.classes, player.class),
        wireName(player.name), slot(addon.blessings, blessing))
end

function addon.EncodeSnapshot(live, free, symbols)
    local player = live.roster.player
    local row = live.assignments[player.id] or { classes = {}, overrides = {} }
    local cells = {}
    for i, class in ipairs(addon.classes) do
        local index = slot(addon.blessings, row.classes[class])
        cells[i] = index == 0 and "n" or index
    end
    local messages = {
        "SELF " .. ranks(addon.blessings, 6, live.spells) .. "@" .. table.concat(cells),
        "ASELF " .. ranks(addon.auras, 7, live.spells) .. "@" .. slot(addon.auras, row.aura),
    }

    -- Bound batches by bytes as well as record count for long UTF-8 names.
    local batch, count = "", 0
    for _, target in ipairs(live.roster.members) do
        local blessing = row.overrides[target.id]
        if blessing then
            local record = override(player, target, blessing)
            if count == 5 or #batch + 1 + #record > 255 then
                messages[#messages + 1] = batch
                batch, count = "", 0
            end
            batch = count == 0 and "NASSIGN " .. record or batch .. "@" .. record
            count = count + 1
        end
    end
    if count > 0 then messages[#messages + 1] = batch end
    messages[#messages + 1] = ("FREEASSIGN %s | SYMCOUNT %d | COOLDOWNS:n:n:n:n"):format(
        free and "YES" or "NO", symbols)
    return messages
end

-- Inputs are resolved roster members and validated symbolic keys. Nil clears a slot.
function addon.EncodeEdit(paladin, key, value)
    if type(key) == "table" then
        return "NASSIGN " .. override(paladin, key, value)
    elseif key == "AURA" then
        return ("AASSIGN %s %d"):format(paladin.name, slot(addon.auras, value))
    elseif key == "ALL" then
        return ("MASSIGN %s %d"):format(paladin.name, slot(addon.blessings, value))
    end
    return ("ASSIGN %s %d %d"):format(paladin.name, slot(addon.classes, key),
        slot(addon.blessings, value))
end
