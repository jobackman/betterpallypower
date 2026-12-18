test("minimap toggles the manager, respects visibility and restores defaults", function()
    local button = BetterPallyPowerMinimapButton
    local command = SlashCmdList.BETTERPALLYPOWER
    assert(button:IsShown())
    if BetterPallyPowerFrame then BetterPallyPowerFrame:Hide() end
    button:Click("LeftButton")
    assert(BetterPallyPowerFrame:IsShown())
    button:Click("LeftButton")
    assert(not BetterPallyPowerFrame:IsShown())
    local angle = BetterPallyPowerDB.minimapAngle
    button:Click("RightButton")
    assert(BetterPallyPowerMenu:IsShown())
    BetterPallyPowerMenu.buttons[4]:Click()
    assert(not BetterPallyPowerMenu:IsShown())
    assert(not button:IsShown() and BetterPallyPowerDB.hideMinimap)
    BetterPallyPowerDB.minimapAngle = 0
    command("minimap reset")
    assert(button:IsShown())
    assertEquals(angle, BetterPallyPowerDB.minimapAngle)
end)
