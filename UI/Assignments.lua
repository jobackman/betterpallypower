local _, addon = ...
local UI = addon.UI

-- Demo interactions never enter the live edit or transport code. A menu
-- opened before a roster or demo change must not act on a different group.
local function commit(roster, id, key, value, targetID, plan)
    if plan then
        local ok, reason = addon.EditAutoDraft(plan, id, key, value)
        if not ok then addon.Print(reason) end
        return UI.Refresh()
    end
    local view = addon.View()
    if view.roster ~= roster then
        return addon.Print("Roster changed. Select the assignment again.")
    end
    local row = view.assignments[id]
    if value == nil then
        local current
        if row then
            if key == "AURA" then current = row.aura
            elseif key == "OVERRIDE" then current = row.overrides[targetID]
            else current = row.classes[key] end
        end
        if not current then return end
    end
    if view.demo then
        if key == "AURA" then
            row.aura = value
        elseif key == "OVERRIDE" then
            row.overrides[targetID] = value
        else
            row.classes[key] = value
        end
    else
        local ok, reason = addon.Edit(id, key, value, targetID)
        if not ok then addon.Print(reason) end
    end
    UI.Refresh()
end

local function spellOptions(roster, id, key, current, targetID, plan)
    local title = LOCALIZED_CLASS_NAMES_MALE[key] or "Aura"
    local entries = {}
    local function option(value)
        local texture, name = UI.Spell(value)
        entries[#entries + 1] = {
            icon = texture, text = value and name or "Clear assignment", checked = current == value,
            disabled = value == nil and current == nil,
            action = function() commit(roster, id, key, value, targetID, plan) end,
        }
    end
    for _, value in ipairs(addon.AssignmentChoices(key, id, targetID)) do option(value) end
    option(nil)
    local caster = roster.byID[id].name
    return targetID and ("Cast by " .. caster) or (caster .. " - " .. title), entries
end

function UI.ChooseTarget(header)
    local view = addon.View()
    local roster = view.roster
    local casters = {}
    for _, paladin in ipairs(roster.paladins) do
        if view.demo or not addon.EditBlock(paladin) then
            casters[#casters + 1] = paladin
        end
    end
    if #casters == 0 then return addon.Print("No editable paladins.") end

    local function casterEntry(paladin, target)
        local row = view.assignments[paladin.id]
        local current = row and row.overrides[target.id]
        return {
            text = paladin.name, icon = current and UI.Spell(current) or nil,
            submenu = function()
                return spellOptions(roster, paladin.id, "OVERRIDE", current, target.id)
            end,
        }
    end

    local function targetEntry(target)
        local overridden = false
        for _, paladin in ipairs(roster.paladins) do
            local row = view.assignments[paladin.id]
            if row and row.overrides[target.id] then overridden = true end
        end
        return {
            text = target.name, checked = overridden,
            submenu = function()
                if #casters == 1 then return casterEntry(casters[1], target).submenu() end
                local entries = {}
                for _, paladin in ipairs(casters) do
                    entries[#entries + 1] = casterEntry(paladin, target)
                end
                return "Casting paladin", entries
            end,
        }
    end

    local entries = {}
    for _, target in ipairs(roster.members) do
        if target.class == header.class then entries[#entries + 1] = targetEntry(target) end
    end
    if #entries == 0 then return end
    table.sort(entries, function(a, b) return a.text < b.text end)
    UI.Menu(header, header.tip .. " overrides", entries, #casters == 1 and 1 or 2)
end

local function click(cell, mouse)
    if cell.locked then return end
    UI.CloseMenu()
    if mouse == "RightButton" then
        commit(cell.roster, cell.caster, cell.key, nil, nil, cell.plan)
    else
        UI.Menu(cell, spellOptions(cell.roster, cell.caster, cell.key, cell.value, nil, cell.plan))
    end
end

local function cycle(cell, delta)
    if cell.locked or delta == 0 then return end
    UI.CloseMenu()
    local list = addon.AssignmentChoices(cell.key, cell.caster)
    local index = addon.Slot(list, cell.value) or 0
    local step = delta > 0 and -1 or 1
    if index == 0 and step == -1 then index = 1 end
    local nextValue = list[(index - 1 + step) % #list + 1]
    commit(cell.roster, cell.caster, cell.key, nextValue, nil, cell.plan)
end

function UI.AssignmentCell(row, x, key)
    local cell = UI.Icon(row, x, -8, 32)
    cell.key = key
    cell.warning = UI.WarningBadge(cell)
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cell:SetScript("OnClick", click)
    cell:EnableMouseWheel(true)
    cell:SetScript("OnMouseWheel", cycle)
    cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    return cell
end
