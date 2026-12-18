local _, addon = ...
local UI = addon.UI

-- Demo interactions never enter the live edit or transport code. A menu
-- opened before a roster or demo change must not act on a different group.
local function commit(roster, id, key, value, targetID)
    if addon.View().roster ~= roster then
        return addon.Print("Roster changed. Select the assignment again.")
    end
    if addon.demo then
        local row = addon.demo.assignments[id]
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

local function choices(key, id, targetID)
    if key == "AURA" then return addon.auras end
    -- Sacrifice is an individual blessing and cannot target its caster.
    if targetID and targetID ~= id then return addon.blessings end
    return addon.classBlessings
end

function UI.ChooseSpell(owner, roster, id, key, current, targetID)
    local title = LOCALIZED_CLASS_NAMES_MALE[key] or "Aura"
    if targetID then title = roster.byID[targetID].name end
    local entries = {}
    local function option(value)
        local texture, name = UI.Spell(value)
        entries[#entries + 1] = {
            icon = texture, text = value and name or "Clear assignment", checked = current == value,
            action = function() commit(roster, id, key, value, targetID) end,
        }
    end
    for _, value in ipairs(choices(key, id, targetID)) do option(value) end
    option(nil)
    UI.Menu(owner, roster.byID[id].name .. " - " .. title, entries)
end

local function chooseCaster(header, roster, target)
    local view = addon.View()
    if view.roster ~= roster then return addon.Print("Roster changed. Select the player again.") end
    local entries = {}
    local function add(paladin)
        local row = view.assignments[paladin.id]
        local current = row and row.overrides[target.id]
        local icon = current and UI.Spell(current) or nil
        entries[#entries + 1] = {
            text = paladin.name, icon = icon,
            action = function()
                UI.ChooseSpell(header, roster, paladin.id, "OVERRIDE", current, target.id)
            end,
        }
    end
    for _, paladin in ipairs(roster.paladins) do
        if view.demo or not addon.EditBlock(paladin) then add(paladin) end
    end
    if #entries == 0 then return addon.Print("No editable paladins.") end
    if #entries == 1 then return entries[1].action() end
    UI.Menu(header, "Choose paladin for " .. target.name, entries)
end

function UI.ChooseTarget(header)
    local view = addon.View()
    local roster = view.roster
    local entries = {}
    local function add(target)
        local overridden = false
        for _, paladin in ipairs(roster.paladins) do
            local row = view.assignments[paladin.id]
            if row and row.overrides[target.id] then overridden = true end
        end
        entries[#entries + 1] = {
            text = target.name, checked = overridden,
            action = function() chooseCaster(header, roster, target) end,
        }
    end
    for _, target in ipairs(roster.members) do
        if target.class == header.class then add(target) end
    end
    if #entries == 0 then return end
    table.sort(entries, function(a, b) return a.text < b.text end)
    UI.Menu(header, header.tip .. " overrides", entries)
end

local function click(cell, mouse)
    if cell.locked then return end
    UI.CloseMenu()
    if mouse == "RightButton" then
        commit(cell.roster, cell.caster, cell.key, nil)
    else
        UI.ChooseSpell(cell, cell.roster, cell.caster, cell.key, cell.value)
    end
end

local function cycle(cell, delta)
    if cell.locked or delta == 0 then return end
    UI.CloseMenu()
    local list = choices(cell.key, cell.caster)
    local index = addon.Slot(list, cell.value) or 0
    local step = delta > 0 and -1 or 1
    if index == 0 and step == -1 then index = 1 end
    local nextValue = list[(index - 1 + step) % #list + 1]
    commit(cell.roster, cell.caster, cell.key, nextValue)
end

function UI.AssignmentCell(row, x, key)
    local cell = UI.Icon(row, x, -8, 32)
    cell.key = key
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cell:SetScript("OnClick", click)
    cell:EnableMouseWheel(true)
    cell:SetScript("OnMouseWheel", cycle)
    cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    return cell
end
