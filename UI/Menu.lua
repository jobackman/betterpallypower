local _, addon = ...
local UI = addon.UI
local menu
local leafWidth, branchWidth, height, limit = 246, 184, 26, 11
local openChild

local function closeChild(frame)
    if frame.active then
        frame.active:UnlockHighlight()
        frame.active = nil
    end
    if frame.child then frame.child:Hide() end
end

local function item(parent, index)
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(height)
    button:SetPoint("TOPLEFT", 9, -32 - (index - 1) * height)
    button:SetPoint("TOPRIGHT", -9, -32 - (index - 1) * height)
    button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(21, 21)
    button.icon:SetPoint("LEFT", 3, 0)
    button.label = UI.Label(button, "GameFontHighlight", "LEFT", 0, 0)
    button.label:SetJustifyH("LEFT")
    button.label:SetWordWrap(false)
    button.arrow = button:CreateTexture(nil, "ARTWORK")
    button.arrow:SetPoint("RIGHT")
    button.arrow:SetSize(16, 16)
    button.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    button.check = button:CreateTexture(nil, "OVERLAY")
    button.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    button.check:SetSize(22, 22)
    button:SetScript("OnEnter", function(self)
        if self.entry.submenu then openChild(parent, self) end
    end)
    button:SetScript("OnClick", function(self)
        if self.entry.disabled then return end
        if self.entry.submenu then return openChild(parent, self) end
        local entry, owner = self.entry, menu.owner
        UI.CloseMenu()
        if owner:IsVisible() then entry.action() end
    end)
    return button
end

local function draw(frame)
    closeChild(frame)
    local count = math.min(limit, #frame.entries)
    frame:SetHeight(42 + count * height)
    for i = 1, count do
        local entry = frame.entries[frame.offset + i]
        local button = frame.buttons[i] or item(frame, i)
        frame.buttons[i] = button
        button.entry = entry
        button.icon:SetTexture(entry.icon)
        local left = entry.icon and 30 or 6
        local right = entry.submenu and 18 or 0
        button.label:SetPoint("LEFT", left, 0)
        button.label:SetWidth(frame:GetWidth() - 42 - left - right)
        button.label:SetText(entry.text)
        local color = entry.disabled and 0.5 or 1
        button.label:SetTextColor(color, color, color)
        button:SetEnabled(not entry.disabled)
        button.arrow:SetShown(entry.submenu ~= nil)
        button.check:SetPoint("RIGHT", -right, 0)
        button.check:SetShown(entry.checked == true)
        button:Show()
    end
    for i = count + 1, #frame.buttons do frame.buttons[i]:Hide() end
end

local function create(parent)
    local name = not parent and "BetterPallyPowerMenu" or nil
    local frame = CreateFrame("Frame", name, parent or UIParent, "TooltipBackdropTemplate")
    frame:Hide()
    local fill = frame:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT", 5, -5)
    fill:SetPoint("BOTTOMRIGHT", -5, 5)
    fill:SetColorTexture(0.055, 0.05, 0.085, 0.98)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame.title = UI.Label(frame, "GameFontNormal", "TOPLEFT", 15, -12)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetWordWrap(false)
    frame.buttons = {}
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(self, delta)
        local offset = math.max(0, math.min(#self.entries - limit, self.offset - delta))
        if self.offset ~= offset then
            self.offset = offset
            draw(self)
        end
    end)
    frame:HookScript("OnHide", function(self)
        closeChild(self)
        self.entries, self.owner = nil, nil
        for _, button in ipairs(self.buttons) do button.entry = nil end
    end)
    if not parent then
        -- A click in any attached column is inside the same menu.
        frame:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
        frame:SetScript("OnEvent", function(self)
            local column = self
            while column and column:IsShown() do
                if column:IsMouseOver() then return end
                column = column.child
            end
            self:Hide()
        end)
        frame:HookScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
        table.insert(UISpecialFrames, name)
    end
    return frame
end

local function populate(frame, title, entries, branches)
    local width = branches > 0 and branchWidth or leafWidth
    frame:SetWidth(width)
    frame.branches, frame.entries, frame.offset = branches, entries, 0
    frame.title:SetWidth(width - 30)
    frame.title:SetText(title)
    frame:ClearAllPoints()
    draw(frame)
end

openChild = function(parent, button)
    if parent.active == button then return end
    closeChild(parent)
    local title, entries = button.entry.submenu()
    if not entries then return UI.CloseMenu() end
    parent.active = button
    button:LockHighlight()
    parent.child = parent.child or create(parent)
    local child = parent.child
    populate(child, title, entries, parent.branches - 1)
    -- Align the first choice with the active row and leave no mouse gap.
    child:SetPoint("TOPLEFT", button, "TOPRIGHT", 8, 32)
    child:Show()
end

function UI.Menu(owner, title, entries, branches)
    UI.CloseMenu()
    GameTooltip:Hide()
    menu = menu or create()
    menu.owner = owner
    branches = branches or 0
    populate(menu, title, entries, branches)
    local scale = owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if branches > 0 then
        -- Reserve room for the entire path before the first hover, even
        -- when the assignment manager is dragged to the right screen edge.
        local total = leafWidth + branches * branchWidth
        local x = math.max(0, math.min(owner:GetLeft() * scale, UIParent:GetWidth() - total))
        menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, owner:GetBottom() * scale - 2)
    elseif owner:GetRight() * scale + leafWidth > UIParent:GetWidth() then
        menu:SetPoint("TOPRIGHT", owner, "TOPLEFT", -3, 4)
    else
        menu:SetPoint("TOPLEFT", owner, "TOPRIGHT", 3, 4)
    end
    menu:Show()
end

function UI.CloseMenu()
    if menu then menu:Hide() end
end
