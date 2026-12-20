local _, addon = ...
local UI = addon.UI
local page

local defaults = {
    trackerEnabled = false, trackerSolo = true, trackerParty = true,
    trackerRaid = true, trackerBG = true,
    trackerHideResting = false, trackerHideTaxi = false, trackerHideDead = false,
    trackerUp = false, trackerClassColors = true, trackerSettings = true,
    trackerFury = false, preferNormal = false, hideMinimap = false,
}

function UI.SyncSettings()
    for key, check in pairs(page.checks) do
        check:SetChecked(addon.settings[key])
    end
    local fury = page.checks.trackerFury
    local learned = addon.live.spells.RIGHTEOUS_FURY ~= nil
    fury:SetEnabled(learned)
    fury.Text:SetText(learned and "Righteous Fury reminder" or "|cff999999Righteous Fury (not learned)|r")
    page.syncing = true
    for key, slider in pairs(page.sliders) do
        local value = addon.settings[key]
        slider:SetValue(value)
        if not slider.input:HasFocus() then slider.input:SetText(tostring(value)) end
    end
    page.syncing = nil
end

local function slider(key, title, x, low, high, default)
    local function clamp(n)
        return math.max(low, math.min(high, math.floor(n + .5)))
    end
    local value = addon.settings[key]
    if type(value) ~= "number" or value ~= value then value = default end
    addon.settings[key] = clamp(value)

    UI.Label(page, "GameFontHighlight", "TOPLEFT", x, -234, title)
    local bar = CreateFrame("Slider", nil, page, "UISliderTemplate")
    bar:SetPoint("TOPLEFT", x, -253)
    bar:SetSize(124, 17)
    bar:SetMinMaxValues(low, high)
    bar:SetValueStep(1)
    bar:SetObeyStepOnDrag(true)
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", function(self, delta)
        if InCombatLockdown() then return end
        self:SetValue(clamp(self:GetValue() + delta))
    end)

    local input = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    bar.input = input
    input:SetPoint("LEFT", bar, "RIGHT", 12, 0)
    input:SetSize(47, 21)
    input:SetAutoFocus(false)
    input:SetNumeric(true)
    input:SetJustifyH("CENTER")
    local function reset(self)
        self:SetText(tostring(addon.settings[key]))
    end
    input:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    input:SetScript("OnEditFocusLost", reset)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnHide", input.ClearFocus)
    input:SetScript("OnEnterPressed", function(self)
        local n = tonumber(self:GetText())
        self:ClearFocus()
        reset(self)
        if n and not InCombatLockdown() then bar:SetValue(clamp(n)) end
    end)

    bar:SetScript("OnValueChanged", function(_, n)
        if page.syncing then return end
        input:ClearFocus()
        if InCombatLockdown() then return UI.SyncSettings() end
        addon.settings[key] = clamp(n)
        UI.ApplyTrackerSettings()
    end)
    page.sliders[key] = bar
end

local function check(key, text, x, y)
    local box = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    box:SetPoint("TOPLEFT", x, -y)
    box:SetSize(28, 28)
    box.Text:SetFontObject(GameFontHighlight)
    box.Text:SetText(text)
    box:SetHitRectInsets(0, -box.Text:GetStringWidth(), 0, 0)
    box:SetScript("OnClick", function(self)
        if InCombatLockdown() then
            UI.SyncSettings()
            return addon.Print("Change the tracker out of combat.")
        end
        if key == "hideMinimap" then return UI.MinimapCommand(self:GetChecked() and "off" or "on") end
        addon.settings[key] = self:GetChecked() == true
        UI.ApplyTrackerSettings()
    end)
    page.checks[key] = box
end

local function section(title, y)
    UI.Label(page, "GameFontNormal", "TOPLEFT", 12, -y, title)
    local line = page:CreateTexture(nil, "BACKGROUND")
    line:SetPoint("TOPLEFT", 12, -y - 19)
    line:SetPoint("TOPRIGHT", -16, -y - 19)
    line:SetHeight(1)
    line:SetColorTexture(.8, .65, .35, .35)
end

function UI.InitSettings()
    addon.settings.trackerSeal = nil
    addon.settings.trackerLocked, addon.settings.trackerKeepIcons, addon.settings.trackerAssignments = nil, nil, nil
    for key, value in pairs(defaults) do
        if type(addon.settings[key]) ~= "boolean" then addon.settings[key] = value end
    end
    page = CreateFrame("Frame", "BetterPallyPowerSettings", UIParent)
    page:Hide()
    page.checks, page.sliders = {}, {}
    UI.Label(page, "GameFontNormalLarge", "TOPLEFT", 12, -12, "Buff tracker")
    check("trackerEnabled", "Enable buff tracker", 8, 36)
    UI.Label(page, "GameFontHighlightSmall", "TOPLEFT", 214, -44, "The tracker always hides in combat.")
    check("trackerHideResting", "Hide in rest areas", 8, 63)
    check("trackerHideTaxi", "Hide on flight paths", 214, 63)
    check("trackerHideDead", "Hide when dead or a ghost", 420, 63)

    section("Show tracker in", 92)
    check("trackerSolo", "Solo", 8, 115)
    check("trackerParty", "Parties", 160, 115)
    check("trackerRaid", "Raids", 312, 115)
    check("trackerBG", "Battlegrounds", 464, 115)

    section("Tracker appearance and position", 154)
    check("trackerUp", "Grow upward", 8, 177)
    check("trackerClassColors", "Class-colored backgrounds", 214, 177)
    local reset = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    reset:SetPoint("TOPLEFT", 469, -179)
    reset:SetSize(134, 23)
    reset:SetText("Reset position")
    reset:SetScript("OnClick", function() UI.TrackerCommand("reset") end)
    UI.Label(page, "GameFontHighlightSmall", "TOPLEFT", 35, -207,
        "Hover over the tracker and drag the center grip to move it.")

    slider("trackerScale", "Scale (%)", 12, 60, 150, 100)
    slider("trackerOpacity", "Background opacity (%)", 218, 0, 100, 100)
    slider("rebuffSeconds", "Rebuff before (seconds)", 424, 0, 3600, 120)
    UI.Label(page, "GameFontHighlightSmall", "TOPLEFT", 12, -274,
        "Drag or scroll a slider, or type a value and press Enter.")

    section("Tracker controls", 289)
    check("trackerSettings", "Show Assignments shortcut on hover", 8, 312)
    section("Casting", 346)
    check("preferNormal", "Swap blessing clicks (normal left, greater right)", 8, 369)
    check("trackerFury", "Righteous Fury reminder", 8, 396)
    section("Minimap", 437)
    check("hideMinimap", "Hide minimap icon", 8, 460)
    local resetIcon = UI.Button(page, 134, "Reset icon", function() UI.MinimapCommand("reset") end)
    resetIcon:SetPoint("TOPLEFT", 469, -462)
    local launcher = CreateFrame("Frame", "BetterPallyPowerLauncher", UIParent)
    launcher:Hide()
    UI.Label(launcher, "GameFontNormalHuge", "CENTER", 0, 60, "Better PallyPower")
    UI.Label(launcher, "GameFontHighlight", "CENTER", 0, 27, "Version " .. addon.version)
    UI.Label(launcher, "GameFontHighlightLarge", "CENTER", 0, -6, "Open settings with /bpp settings")
    launcher.open = UI.Button(launcher, 240, "Open Settings", function()
        if InCombatLockdown() then return addon.Print("Open settings out of combat.") end
        HideUIPanel(SettingsPanel)
        UI.OpenSettings()
    end)
    launcher.open:SetHeight(36)
    launcher.open:SetNormalFontObject(GameFontNormalLarge)
    launcher.open:SetHighlightFontObject(GameFontHighlightLarge)
    launcher.open:SetPoint("CENTER", 0, -50)
    local category = Settings.RegisterCanvasLayoutCategory(launcher, "Better PallyPower")
    launcher.category = category
    Settings.RegisterAddOnCategory(category)
    UI.SyncSettings()
end

function UI.AttachSettings(inset)
    page:SetParent(inset)
    page:SetPoint("TOPLEFT", 8, -3)
    page:SetPoint("BOTTOMRIGHT", -8, 3)
    return page
end

function UI.OpenSettings()
    if InCombatLockdown() then return addon.Print("Open settings out of combat.") end
    UI.Open("settings")
end

function UI.ToggleSettings()
    if page:IsVisible() then
        BetterPallyPowerFrame:Hide()
    else
        UI.OpenSettings()
    end
end
