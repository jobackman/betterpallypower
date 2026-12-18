local _, addon = ...

local function valid(keys, value)
    for _, key in ipairs(keys) do
        if key == value then return true end
    end
end

-- Keep this list separate from the numbered PLPWR slots. The caster,
-- not the recipient or the player managing the raid, must know Light.
function addon.AssignmentChoices(key, id, targetID)
    if key == "AURA" then
        -- Sanctity is still PLPWR slot 7, but isn't available on Forever.
        return { "DEVOTION", "RETRIBUTION", "CONCENTRATION", "SHADOW", "FROST", "FIRE" }
    end
    local choices = { "WISDOM", "MIGHT", "KINGS" }
    local live = addon.live
    if not addon.demo then
        local spells
        if live.roster.player and live.roster.player.id == id then
            spells = live.spells
        else
            spells = addon.ReportedBlessings(id)
        end
        local light = spells and (spells.LIGHT or spells.GREATER_LIGHT)
        if light and light.rank > 0 then choices[#choices + 1] = "LIGHT" end
    end
    if key == "OVERRIDE" and targetID and targetID ~= id then
        choices[#choices + 1] = "SACRIFICE"
    end
    return choices
end

-- Shared permission check for the matrix and slash commands. The actual
-- edit always checks again because a menu can outlive a permission change.
function addon.EditBlock(paladin)
    if not paladin or paladin.class ~= "PALADIN" then return "Not a paladin." end
    local pp = addon.Partner()
    if pp then
        if InCombatLockdown() then return "Cannot change PallyPower assignments in combat." end
        if pp:CanControl(paladin.name) then return end
    else
        if addon.LocalOnly() and paladin == addon.live.roster.player then return end
        local block = addon.SendBlock()
        if block then return block end
        if addon.CanEdit(addon.live.roster.player, paladin, addon.Channel() == "INSTANCE_CHAT") then return end
    end
    return "No permission to edit that paladin."
end

function addon.Edit(paladinID, key, value, targetID)
    local roster = addon.live.roster
    local player, paladin = roster.player, roster.byID[paladinID]
    local block = addon.EditBlock(paladin)
    if block then return false, block end
    local pp = addon.Partner()
    local instance = addon.Channel() == "INSTANCE_CHAT"

    if value ~= nil and not valid(addon.AssignmentChoices(key, paladinID, targetID), value) then
        return false, "Spell unavailable for this assignment."
    end
    if key == "OVERRIDE" then
        local target = roster.byID[targetID]
        if not target or not valid(addon.classes, target.class) then
            return false, "Unknown override target."
        end
        key = target
    elseif key ~= "AURA" and key ~= "ALL" and not valid(addon.classes, key) then
        return false, "Unknown class."
    end

    if pp then return addon.PartnerEdit(pp, paladin, key, value) end

    local message = addon.EncodeEdit(paladin, key, value)
    local packet = addon.Decode(message)
    if not packet then return false, "Cannot encode that assignment." end
    if addon.LocalOnly() then
        if not addon.ApplyPacket(player, packet, false) then return false, "Cannot apply local assignment." end
        return true, "Updated local assignment for " .. paladin.name .. "."
    end
    local ok, reason = addon.TransmitEdit(message)
    if not ok then return false, reason end
    -- Own echoes are ignored. Commit only after the client accepts the send.
    addon.ApplyPacket(player, packet, instance)
    return true, "Sent " .. packet.op .. " for " .. paladin.name .. "."
end

local function freeAssignment(arg)
    if arg ~= "on" and arg ~= "off" then return false, "Usage: /bpp free on|off" end
    local pp, block = addon.Partner(), addon.SendBlock()
    if not pp and block and not addon.LocalOnly() then return false, block end
    if addon.live.roster.player.class ~= "PALADIN" then return false, "Not a paladin." end
    local free = arg == "on"
    if pp then return addon.PartnerFree(pp, free) end
    if not addon.LocalOnly() then
        local ok, reason = addon.TransmitEdit(free and "FREEASSIGN YES" or "FREEASSIGN NO")
        if not ok then return false, reason end
    end
    addon.settings.free = free
    addon.InvalidateReport()
    return true, "Free assignment " .. arg .. "."
end

local function findMember(name)
    local found
    for _, member in ipairs(addon.live.roster.members) do
        if member.name:lower() == name:lower() then
            if found then return nil end
            found = member
        end
    end
    return found
end

function addon.EditCommand(command, args)
    if command == "free" then return freeAssignment(args:lower()) end
    local body, owner = args:match("^(.-)%s+@(.+)$")
    local paladin = addon.live.roster.player
    if owner then
        paladin = findMember(owner)
        args = body
    end
    if not paladin then return false, "Use a full paladin name from /bpp roster." end
    local key, spell, target
    if command == "assign" then
        key, spell = args:match("^(%S+)%s+(%S+)$")
    elseif command == "aura" then
        key, spell = "AURA", args:match("^(%S+)$")
    elseif command == "override" then
        local name
        spell, name = args:match("^(%S+)%s+(.+)$")
        target = name and findMember(name)
        if not target then return false, "Usage: /bpp override <blessing|none> <full player name>" end
        key = "OVERRIDE"
    end
    if not spell then return false, "Examples: /bpp assign warrior might, /bpp aura devotion" end
    key, spell = key:upper(), spell:upper()
    if command == "assign" and key ~= "ALL" and not valid(addon.classes, key) then
        return false, "Use a class or all."
    end
    if spell == "NONE" then spell = nil end
    return addon.Edit(paladin.id, key, spell, target and target.id)
end
