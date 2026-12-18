local _, addon = ...

-- Only this adapter knows the Forever port's live tables. Never cache their
-- references: PallyPower replaces them when loading presets or resetting.
function addon.Partner()
    if addon.demo or addon.settings.passive or not C_AddOns.IsAddOnLoaded("PallyPower") then return end
    local pp, player = PallyPower, addon.live.roster.player
    if type(pp) ~= "table" or not pp.isForever or not player or pp.player ~= player.name then return end
    if type(pp.opt) ~= "table" or type(pp.CanControl) ~= "function"
        or type(pp.SendMessage) ~= "function" or type(pp.UpdateLayout) ~= "function"
        or type(pp.SetNormalBlessing) ~= "function" or type(pp.SetFreeAssign) ~= "function"
        or type(pp.SendSelf) ~= "function" then return end
    if type(PallyPower_Assignments) ~= "table" or type(PallyPower_AuraAssignments) ~= "table"
        or type(PallyPower_NormalAssignments) ~= "table" then return end
    return pp
end

-- Read on demand: edits in PP don't reliably produce a local CHAT_MSG_ADDON.
-- Keep this separate from the independent packet observer and its peer cache.
function addon.PartnerView()
    local live = addon.live
    local rows = {}
    for _, paladin in ipairs(live.roster.paladins) do
        local name = paladin.name
        local classes = PallyPower_Assignments[name]
        local aura = PallyPower_AuraAssignments[name]
        local normal = PallyPower_NormalAssignments[name]
        if classes or aura or normal then
            local row = { classes = {}, overrides = {}, aura = addon.auras[tonumber(aura)] }
            rows[paladin.id] = row
            for index, class in ipairs(addon.classes) do
                if type(classes) == "table" then
                    row.classes[class] = addon.blessings[tonumber(classes[index])]
                end
                local targets = type(normal) == "table" and normal[index]
                if type(targets) == "table" then
                    for target, slot in pairs(targets) do
                        local member = live.roster.byName[target]
                        if member and member.class == class then
                            row.overrides[member.id] = addon.blessings[tonumber(slot)]
                        end
                    end
                end
            end
        end
    end
    return { assignments = rows, roster = live.roster, spells = live.spells, buffs = live.buffs }
end

-- The original addon owns both persistence and sending. Never also enqueue
-- the edit with BPP: PP already throttles its messages and delays overrides.
function addon.PartnerEdit(pp, paladin, key, value)
    if InCombatLockdown() then return false, "Cannot change PallyPower assignments in combat." end
    local name = paladin.name
    if not pp:CanControl(name) then return false, "PallyPower denied that edit." end
    local message = addon.EncodeEdit(paladin, key, value)
    if #message > 255 then return false, "Message too long." end
    local grouped = addon.live.roster.kind ~= "solo"
    if type(key) == "table" then
        pp:SetNormalBlessing(name, addon.Slot(addon.classes, key.class), key.name,
            addon.Slot(addon.blessings, value))
    else
        if key == "AURA" then
            PallyPower_AuraAssignments[name] = addon.Slot(addon.auras, value)
        else
            local classes = PallyPower_Assignments[name] or {}
            local slot = addon.Slot(addon.blessings, value)
            for i, class in ipairs(addon.classes) do
                if key == "ALL" or key == class then
                    classes[i] = slot
                elseif classes[i] == nil then
                    classes[i] = 0
                end
            end
            PallyPower_Assignments[name] = classes
        end
        if grouped then pp:SendMessage(message) end
    end
    pp:UpdateLayout()
    return true, "Updated " .. name .. " in PallyPower." .. (grouped and "" or " Local only.")
end

function addon.PartnerFree(pp, free)
    if InCombatLockdown() then return false, "Cannot change PallyPower settings in combat." end
    pp.opt.freeassign = free
    pp:SetFreeAssign(free)
    if addon.live.roster.kind ~= "solo" then
        pp:SendMessage(free and "FREEASSIGN YES" or "FREEASSIGN NO")
    end
    return true, free and "PallyPower free assignment on." or "PallyPower free assignment off."
end
