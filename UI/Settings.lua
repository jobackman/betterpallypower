local _, addon = ...
local UI = addon.UI
local page

local defaults = {
    trackerEnabled = false, trackerSolo = true, trackerParty = true,
    trackerRaid = true, trackerBG = true,
    trackerUp = false, trackerClassColors = true, trackerAssignments = true, trackerSettings = true,
    trackerFury = false, preferNormal = false, hideMinimap = false,
}

function UI.SyncSettings()
    for key, check in pairs(page.checks) do
        check:SetChecked(addon.settings[key])
    end
    local pp = addon.Partner()
    if pp then page.checks.free:SetChecked(pp.opt.freeassign == true) end
    local player = addon.live.roster.player
    page.checks.free:SetEnabled(player and player.class == "PALADIN" and not addon.demo
        and not addon.settings.passive or false)
    local seal = addon.settings.trackerSeal
    local known = addon.live.spells[seal]
    page.seal:SetText(known and select(2, UI.Spell(seal)) or "Off")
    local fury = page.checks.trackerFury
    local learned = addon.live.spells.RIGHTEOUS_FURY ~= nil
    fury:SetEnabled(learned)
    fury.Text:SetText(learned and "Righteous Fury reminder" or "|cff999999Righteous Fury (not learned)|r")
    page.syncing = true
    for key, slider in pairs(page.sliders) do
        slider:SetValue(addon.settings[key])
        slider.updateLabel(addon.settings[key])
    end
    page.syncing = nil
end

local function slider(key, title, x, low, high, step, default, suffix)
    local value = addon.settings[key]
    if type(value) ~= "number" or not (value >= low and value <= high) then
        addon.settings[key] = default
    end
    local bar = CreateFrame("Slider", nil, page, "UISliderTemplate")
    bar:SetPoint("TOPLEFT", x, -253)
    bar:SetSize(178, 17)
    bar:SetMinMaxValues(low, high)
    bar:SetValueStep(step)
    bar:SetObeyStepOnDrag(true)
    local label = UI.Label(page, "GameFontHighlight", "TOPLEFT", x, -234)
    bar.updateLabel = function(n) label:SetText(title .. ": " .. n .. suffix) end
    bar:SetScript("OnValueChanged", function(self, n)
        if page.syncing then return end
        if InCombatLockdown() then return UI.SyncSettings() end
        addon.settings[key] = math.floor(n + .5)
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
        if key == "free" then
            local ok, message = addon.EditCommand("free", self:GetChecked() and "on" or "off")
            UI.SyncSettings()
            if not ok then addon.Print(message) end
            return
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

local function chooseSeal()
    if InCombatLockdown() then return end
    local entries = {}
    local function option(key)
        local icon, name = UI.Spell(key)
        entries[#entries + 1] = {
            text = key and name or "Off", icon = icon,
            checked = key == addon.settings.trackerSeal,
            action = function()
                if InCombatLockdown() then return end
                addon.settings.trackerSeal = key
                UI.ApplyTrackerSettings()
            end,
        }
    end
    option()
    for _, key in ipairs(addon.seals) do
        if addon.live.spells[key] then option(key) end
    end
    UI.Menu(page.seal, "Seal reminder", entries)
end

function UI.InitSettings()
    addon.settings.trackerLocked, addon.settings.trackerKeepIcons = nil, nil
    for key, value in pairs(defaults) do
        if type(addon.settings[key]) ~= "boolean" then addon.settings[key] = value end
    end
    page = CreateFrame("Frame", "BetterPallyPowerSettings", UIParent)
    page:Hide()
    page.checks, page.sliders = {}, {}
    UI.Label(page, "GameFontNormalLarge", "TOPLEFT", 12, -12, "Buff tracker")
    check("trackerEnabled", "Enable buff tracker", 8, 36)
    UI.Label(page, "GameFontHighlightSmall", "TOPLEFT", 35, -65,
        "Click reminders to cast before a pull. The tracker hides in combat.")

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

    slider("trackerScale", "Scale", 12, 60, 150, 5, 100, "%")
    slider("trackerOpacity", "Background", 218, 0, 100, 5, 100, "%")
    slider("rebuffSeconds", "Rebuff before", 424, 0, 300, 15, 120, "s")

    section("Tracker shortcuts on hover", 286)
    check("trackerAssignments", "Assignments", 8, 309)
    check("trackerSettings", "Settings", 214, 309)
    section("Casting and assignments", 346)
    check("preferNormal", "Prefer normal blessings on left-click", 8, 369)
    check("free", "Allow non-leaders to edit my assignments", 8, 396)
    UI.Label(page, "GameFontHighlight", "TOPLEFT", 12, -431, "Seal reminder")
    page.seal = UI.Button(page, 190, "Off", chooseSeal)
    page.seal:SetPoint("TOPLEFT", 118, -426)
    check("trackerFury", "Righteous Fury reminder", 351, 423)
    section("Minimap", 464)
    check("hideMinimap", "Hide minimap icon", 8, 487)
    local resetIcon = UI.Button(page, 134, "Reset icon", function() UI.MinimapCommand("reset") end)
    resetIcon:SetPoint("TOPLEFT", 469, -489)
    page:SetScript("OnHide", UI.CloseMenu)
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
