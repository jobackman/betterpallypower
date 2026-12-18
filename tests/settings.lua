local command = SlashCmdList.BETTERPALLYPOWER

test("native settings and tracker shortcuts control visibility, anchor and locking", function()
    command("settings")
    local page = BetterPallyPowerSettings
    local boxes = page.checks
    assert(page:IsVisible())
    boxes.trackerEnabled:Click()
    boxes.trackerKeepIcons:Click()
    HideUIPanel(SettingsPanel)
    local tracker = BetterPallyPowerTracker
    assert(tracker:IsShown() and tracker.assignments:IsShown() and tracker.settings:IsShown())
    assert(tracker.settings:GetLeft() > tracker.assignments:GetRight() + 100)
    tracker.assignments:Click()
    assert(BetterPallyPowerFrame:IsShown())
    tracker.assignments:Click()
    tracker.settings:Click()
    assert(page:IsVisible())
    boxes.trackerAssignments:Click()
    assert(not tracker.assignments:IsShown() and tracker.settings:IsShown())
    boxes.trackerSettings:Click()
    assert(not tracker.settings:IsShown() and not tracker.assignments:IsShown())
    boxes.trackerSettings:Click()
    boxes.trackerAssignments:Click()
    boxes.trackerKeepIcons:Click()
    HideUIPanel(SettingsPanel)

    command("demo")
    assert(tracker:IsShown())
    assertEquals("TOPLEFT", tracker.rows[1]:GetPoint())
    boxes.trackerUp:Click()
    assertEquals("BOTTOMLEFT", tracker:GetPoint())
    assertEquals("BOTTOMLEFT", tracker.settings:GetPoint())
    assertEquals("BOTTOMLEFT", tracker.rows[1]:GetPoint())
    assert(tracker.rows[1]:GetBottom() > tracker.settings:GetBottom())
    boxes.trackerLocked:Click()
    assert(tracker.handle:IsShown())
    tracker.handle:Click("RightButton")
    assert(boxes.trackerLocked:GetChecked() and not tracker.handle:IsShown())
    boxes.trackerRaid:Click()
    assert(not tracker:IsShown())
    boxes.trackerRaid:Click()
    boxes.trackerUp:Click()
    BetterPallyPowerFrame:Hide()
    command("tracker off")
end)

test("battlegrounds have independent visibility regardless of roster type", function()
    local boxes = BetterPallyPowerSettings.checks
    local instance, partySize = IsInInstance, GetNumSubgroupMembers
    local tracker = BetterPallyPowerTracker
    command("tracker on")
    boxes.trackerKeepIcons:Click()
    boxes.trackerParty:Click()
    assert(not tracker:IsShown())
    IsInInstance = function() return true, "pvp" end
    A_Admin.FireEvent("PLAYER_ENTERING_WORLD")
    assert(tracker:IsShown())
    boxes.trackerBG:Click()
    boxes.trackerParty:Click()
    assert(not tracker:IsShown())
    IsInInstance = instance
    GetNumSubgroupMembers = function() return 0 end
    A_Admin.FireEvent("PLAYER_ENTERING_WORLD")
    assert(tracker:IsShown())
    boxes.trackerSolo:Click()
    assert(not tracker:IsShown())
    boxes.trackerSolo:Click()
    boxes.trackerBG:Click()
    boxes.trackerKeepIcons:Click()
    command("tracker off")
    GetNumSubgroupMembers = partySize
    A_Admin.FireEvent("GROUP_ROSTER_UPDATE")
end)
