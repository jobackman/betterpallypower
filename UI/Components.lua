local _, addon = ...
local UI = {}
addon.UI = UI

-- Use the client spellbook when available. Not every spell is present in
-- Forever's data (or the simulator), but remote and demo rows still need art.
local fallback = {
    WISDOM = 135970, MIGHT = 135906, KINGS = 135995, SALVATION = 135967,
    LIGHT = 135943, SANCTUARY = 136051, SACRIFICE = 135966,
    DEVOTION = 135893, RETRIBUTION = 135873, CONCENTRATION = 135933,
    SHADOW = 136192, FROST = 135865, FIRE = 135824, SANCTITY = 135934,
}

local personalNames = {
    RIGHTEOUS_FURY = "Righteous Fury", SEAL_FURY = "Seal of Fury",
    SEAL_COMMAND = "Seal of Command", SEAL_CRUSADER = "Seal of the Crusader",
    SEAL_RIGHTEOUSNESS = "Seal of Righteousness", SEAL_LIGHT = "Seal of Light",
    SEAL_WISDOM = "Seal of Wisdom", SEAL_JUSTICE = "Seal of Justice",
}

function UI.Spell(key)
    local id = addon.BaseSpellID(key)
    if not id then return nil, "Unassigned" end
    local name = C_Spell.GetSpellName(id) or personalNames[key]
    if not name then
        local short = key:sub(1, 1) .. key:sub(2):lower()
        if addon.Slot(addon.blessings, key) then
            name = "Blessing of " .. short
        else
            local resistance = key == "FROST" or key == "FIRE" or key == "SHADOW"
            name = short .. (resistance and " Resistance Aura" or " Aura")
        end
    end
    return C_Spell.GetSpellTexture(id) or fallback[key] or 134400, name
end

function UI.Label(parent, font, point, x, y, text)
    local label = parent:CreateFontString(nil, "OVERLAY", font)
    label:SetPoint(point, x, y)
    label:SetText(text or "")
    return label
end

function UI.Fill(parent, r, g, b, alpha)
    local texture = parent:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, alpha)
    return texture
end

local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tip)
    if self.detail then GameTooltip:AddLine(self.detail, 1, 1, 1, true) end
    GameTooltip:Show()
end

function UI.Hover(frame)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", tooltip)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI.Icon(parent, x, y, size)
    local cell = CreateFrame("Button", nil, parent)
    cell:SetPoint("TOP", parent, "TOPLEFT", x, y)
    cell:SetSize(size, size)
    cell.edge = UI.Fill(cell, 0.39, 0.32, 0.19, 1)
    local icon = cell:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.055, 0.945, 0.055, 0.945)
    cell.icon = icon
    UI.Hover(cell)
    return cell
end

function UI.WarningBadge(cell)
    local badge = cell:CreateTexture(nil, "OVERLAY", nil, 1)
    badge:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
    badge:SetSize(14, 14)
    badge:SetPoint("TOPRIGHT", 5, 5)
    badge:Hide()
    return badge
end

function UI.Button(parent, width, text, action)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 23)
    button:SetText(text)
    button:SetScript("OnClick", action)
    return button
end

function UI.Window(name, title, width, height)
    local frame = CreateFrame("Frame", name, UIParent, "ButtonFrameTemplate")
    frame:Hide()
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetTitle(title)
    -- Back the title strip even when a tiled border texture is unavailable.
    local strip = frame:CreateTexture(nil, "BACKGROUND")
    strip:SetPoint("TOPLEFT", 6, 0)
    strip:SetPoint("TOPRIGHT", -6, 0)
    strip:SetHeight(22)
    strip:SetColorTexture(0.15, 0.09, 0.05, 1)
    frame:SetPortraitToAsset(626003)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame.Inset:ClearAllPoints()
    frame.Inset:SetPoint("TOPLEFT", 5, -63)
    frame.Inset:SetPoint("BOTTOMRIGHT", -5, 37)
    table.insert(UISpecialFrames, name)
    return frame
end
