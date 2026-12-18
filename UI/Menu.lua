local _, addon = ...
local UI = addon.UI
local menu
local width, height, limit = 246, 26, 11

local function item(parent, index)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width - 18, height)
    button:SetPoint("TOPLEFT", 9, -32 - (index - 1) * height)
    button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(21, 21)
    button.icon:SetPoint("LEFT", 3, 0)
    button.label = UI.Label(button, "GameFontHighlight", "LEFT", 0, 0)
    button.label:SetJustifyH("LEFT")
    button.label:SetWordWrap(false)
    button.check = button:CreateTexture(nil, "OVERLAY")
    button.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    button.check:SetSize(22, 22)
    button.check:SetPoint("RIGHT")
    button:SetScript("OnClick", function(self)
        local entry, owner = self.entry, parent.owner
        parent:Hide()
        if owner:IsVisible() then entry.action() end
    end)
    return button
end

local function draw(frame)
    local count = math.min(limit, #frame.entries)
    frame:SetHeight(42 + count * height)
    for i = 1, count do
        local entry = frame.entries[frame.offset + i]
        local button = frame.buttons[i] or item(frame, i)
        frame.buttons[i] = button
        button.entry = entry
        button.icon:SetTexture(entry.icon)
        button.label:SetPoint("LEFT", entry.icon and 30 or 6, 0)
        button.label:SetWidth(entry.icon and width - 74 or width - 50)
        button.label:SetText(entry.text)
        button.check:SetShown(entry.checked == true)
        button:Show()
    end
    for i = count + 1, #frame.buttons do frame.buttons[i]:Hide() end
end

local function create()
    local frame = CreateFrame("Frame", "BetterPallyPowerMenu", UIParent, "TooltipBackdropTemplate")
    frame:Hide()
    frame:SetWidth(width)
    local fill = frame:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT", 5, -5)
    fill:SetPoint("BOTTOMRIGHT", -5, 5)
    fill:SetColorTexture(0.055, 0.05, 0.085, 0.98)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame.title = UI.Label(frame, "GameFontNormal", "TOPLEFT", 15, -12)
    frame.title:SetWidth(width - 30)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetWordWrap(false)
    frame.buttons = {}
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(self, delta)
        self.offset = math.max(0, math.min(#self.entries - limit, self.offset - delta))
        draw(self)
    end)
    frame:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    frame:SetScript("OnEvent", function(self)
        if not self:IsMouseOver() then self:Hide() end
    end)
    frame:HookScript("OnHide", function(self)
        self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        self.entries, self.owner = nil, nil
        for _, button in ipairs(self.buttons) do button.entry = nil end
    end)
    table.insert(UISpecialFrames, "BetterPallyPowerMenu")
    return frame
end

function UI.Menu(owner, title, entries)
    UI.CloseMenu()
    GameTooltip:Hide()
    menu = menu or create()
    menu.owner, menu.entries, menu.offset = owner, entries, 0
    menu.title:SetText(title)
    draw(menu)
    menu:ClearAllPoints()
    if owner:GetRight() * owner:GetEffectiveScale() + width * UIParent:GetEffectiveScale() >
        UIParent:GetWidth() * UIParent:GetEffectiveScale() then
        menu:SetPoint("TOPRIGHT", owner, "TOPLEFT", -3, 4)
    else
        menu:SetPoint("TOPLEFT", owner, "TOPRIGHT", 3, 4)
    end
    menu:Show()
end

function UI.CloseMenu()
    if menu then menu:Hide() end
end
