local _, addon = ...
local UI = addon.UI
local bar, driver
local columns, pitch, height = 10, 58, 49

local function position()
    local db = addon.settings
    bar:ClearAllPoints()
    if type(db.barX) == "number" and type(db.barY) == "number" then
        bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
            db.barX * UIParent:GetWidth(), db.barY * UIParent:GetHeight())
    else
        bar:SetPoint("TOPLEFT", UIParent, "BOTTOM", 55, 190)
    end
end

local function makeButton(index)
    local button = CreateFrame("Button", "BetterPallyPowerCast" .. index, bar, "SecureActionButtonTemplate")
    button:SetSize(32, 32)
    button:SetPoint("TOPLEFT", 34 + (index - 1) % columns * pitch, -3 - math.floor((index - 1) / columns) * height)
    button:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    UI.Fill(button, 0.63, 0.51, 0.29, 1)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 1, -1)
    button.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    button.icon:SetTexCoord(0.055, 0.945, 0.055, 0.945)
    button.label = UI.Label(button, "GameFontHighlightSmall", "BOTTOM", 0, -13)
    button.label:SetWidth(pitch - 2)
    button.label:SetWordWrap(false)
    button.label:SetShadowOffset(1, -1)
    UI.Hover(button)
    return button
end

local function clear(button)
    button:SetAttribute("type1", nil)
    button:SetAttribute("spell1", nil)
    button:SetAttribute("unit", nil)
end

local function configure(button, action, demo)
    local member, class = action.target, action.class
    local isAura = addon.Slot(addon.auras, action.spell) ~= nil
    local unit = member and (member.isPlayer and "player" or member.unit)
    local reason
    if demo then
        reason = "Demo preview — casting disabled."
    elseif not action.id then
        reason = "Spell not learned."
    elseif not unit or addon.UnitUnavailable(member) then
        reason = "No available target."
    elseif not member.isPlayer then
        -- A group unit token is only safe while it still names this member.
        local guid = UnitGUID(unit)
        if issecretvalue(guid) or not member.guid or guid ~= member.guid then
            reason = "Waiting for a readable target."
        end
    end

    local spellID = action.id or addon.BaseSpellID(action.spell)
    local base = action.spell:gsub("^GREATER_", "")
    local texture, name = UI.Spell(base)
    local label = class and LOCALIZED_CLASS_NAMES_MALE[class] or isAura and "Aura" or member.display
    local target = member and member.name or "None"
    button.tip = C_Spell.GetSpellName(spellID) or name
    button.detail = (class and ("Class: " .. label .. "\n") or "") .. "Target: " .. target ..
        "\n" .. (reason or "|cffffd100Left-click to cast.|r")
    button.icon:SetTexture(C_Spell.GetSpellTexture(spellID) or texture)
    button.icon:SetDesaturated(not demo and reason ~= nil)
    button.label:SetText(label)
    local id = not reason and action.id or nil
    if not id then unit = nil end
    if button:GetAttribute("spell1") ~= id or button:GetAttribute("unit") ~= unit then
        clear(button)
        if id then
            button:SetAttribute("unit", unit)
            button:SetAttribute("spell1", id)
            button:SetAttribute("type1", "spell")
        end
    end
    if GameTooltip:IsOwned(button) then button:GetScript("OnEnter")(button) end
    button:Show()
end

local function refresh()
    if not addon.settings.barEnabled or InCombatLockdown() then return end
    local view = addon.View()
    local actions = addon.CastPlan(view, addon.UnitUnavailable)
    local count = #actions
    bar:SetSize(22 + math.max(1, math.min(columns, count)) * pitch,
        math.max(1, math.ceil(count / columns)) * height)
    bar.empty:SetShown(count == 0)
    bar.handle.label:SetText(view.demo and "D" or ":::")
    bar.handle.tip = view.demo and "Demo — no casting" or "Buff bar"
    for index, action in ipairs(actions) do
        local button = bar.buttons[index] or makeButton(index)
        bar.buttons[index] = button
        configure(button, action, view.demo)
    end
    for i = count + 1, #bar.buttons do
        local button = bar.buttons[i]
        if button:IsShown() then
            clear(button)
            button:Hide()
        end
    end
end

local function create()
    -- Blizzard controls visibility in combat. No Lua handler may change any
    -- protected frame or action until PLAYER_REGEN_ENABLED.
    local gate = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    gate:SetAllPoints(UIParent)
    RegisterStateDriver(gate, "visibility", "[combat] hide; show")
    bar = CreateFrame("Frame", "BetterPallyPowerBuffBar", gate)
    bar:Hide()
    bar:SetSize(80, height)
    bar:SetFrameStrata("MEDIUM")
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    position()
    bar.buttons = {}
    UI.Fill(bar, 0, 0, 0, 0.32)
    bar.empty = UI.Label(bar, "GameFontDisableSmall", "LEFT", 23, 0, "Empty")
    local handle = CreateFrame("Button", nil, bar)
    bar.handle = handle
    handle:SetSize(21, height)
    handle:SetPoint("TOPLEFT")
    handle.label = UI.Label(handle, "GameFontNormal", "CENTER", 0, 0)
    handle.detail = "Drag to move. Assign spells with /bpp."
    UI.Hover(handle)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        if not InCombatLockdown() then bar:StartMoving() end
    end)
    handle:SetScript("OnDragStop", function()
        if InCombatLockdown() then return end
        bar:StopMovingOrSizing()
        addon.settings.barX = bar:GetLeft() / UIParent:GetWidth()
        addon.settings.barY = bar:GetTop() / UIParent:GetHeight()
        position()
    end)
    -- Poll for range changes and edits made directly in PallyPower.
    driver = CreateFrame("Frame")
    local elapsed = 0
    driver:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 1 then
            elapsed = 0
            refresh()
        end
    end)
end

function UI.RefreshBar()
    if not addon.settings.barEnabled or InCombatLockdown() then return end
    if not bar then create() end
    refresh()
    bar:Show()
    driver:Show()
end

function UI.BarCommand(arg)
    if InCombatLockdown() then return addon.Print("Change the buff bar out of combat.") end
    if arg == "reset" then
        addon.settings.barX, addon.settings.barY = nil, nil
        if bar then position() end
        return
    end
    if arg ~= "" and arg ~= "on" and arg ~= "off" then return addon.Print("Usage: /bpp bar on|off|reset") end
    local enabled = arg == "on" or (arg == "" and not addon.settings.barEnabled)
    addon.settings.barEnabled = enabled
    if enabled then
        UI.RefreshBar()
    elseif bar then
        bar:Hide()
        driver:Hide()
        for _, button in ipairs(bar.buttons) do clear(button) end
    end
end
