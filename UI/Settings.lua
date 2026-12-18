local _, addon = ...
local UI = addon.UI
local page, category

local defaults = {
    trackerEnabled = false, trackerSolo = true, trackerParty = true,
    trackerRaid = true, trackerBG = true,
    trackerUp = false, trackerClassColors = true, trackerAssignments = true, trackerSettings = true,
    trackerKeepIcons = false, hideMinimap = false,
}

function UI.SyncSettings()
    for key, check in pairs(page.checks) do
        check:SetChecked(addon.settings[key])
    end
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
    addon.settings.trackerLocked = nil
    for key, value in pairs(defaults) do
        if type(addon.settings[key]) ~= "boolean" then addon.settings[key] = value end
    end
    page = CreateFrame("Frame", "BetterPallyPowerSettings", UIParent)
    page:Hide()
    page.checks = {}
    UI.Label(page, "GameFontNormalLarge", "TOPLEFT", 12, -12, "Better PallyPower")
    check("trackerEnabled", "Enable buff tracker", 8, 44)
    UI.Label(page, "GameFontHighlightSmall", "TOPLEFT", 35, -75,
        "Click reminders to cast before a pull. The tracker hides in combat.")

    section("Show tracker in", 112)
    check("trackerSolo", "Solo", 8, 138)
    check("trackerParty", "Parties", 138, 138)
    check("trackerRaid", "Raids", 268, 138)
    check("trackerBG", "Battlegrounds", 398, 138)

    section("Tracker appearance and position", 192)
    check("trackerUp", "Grow upward", 8, 218)
    check("trackerClassColors", "Class-colored backgrounds", 170, 218)
    local reset = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    reset:SetPoint("TOPLEFT", 398, -220)
    reset:SetSize(134, 23)
    reset:SetText("Reset position")
    reset:SetScript("OnClick", function() UI.TrackerCommand("reset") end)
    UI.Label(page, "GameFontHighlightSmall", "TOPLEFT", 35, -253,
        "Hover over the tracker and drag the center grip to move it.")

    section("Tracker shortcuts on hover", 292)
    check("trackerAssignments", "Assignments", 8, 318)
    check("trackerSettings", "Settings", 208, 318)
    check("trackerKeepIcons", "Keep shortcuts visible when all buffs are covered", 8, 350)
    section("Minimap", 402)
    check("hideMinimap", "Hide minimap icon", 8, 428)
    local resetIcon = UI.Button(page, 134, "Reset icon", function() UI.MinimapCommand("reset") end)
    resetIcon:SetPoint("TOPLEFT", 398, -430)
    page:SetScript("OnShow", UI.SyncSettings)
    category = Settings.RegisterCanvasLayoutCategory(page, "Better PallyPower")
    Settings.RegisterAddOnCategory(category)
    UI.SyncSettings()
end

function UI.OpenSettings()
    if InCombatLockdown() then return addon.Print("Open settings out of combat.") end
    UI.CloseMenu()
    Settings.OpenToCategory(category:GetID())
end

function UI.ToggleSettings()
    if page:IsVisible() then
        HideUIPanel(SettingsPanel)
    else
        UI.OpenSettings()
    end
end
