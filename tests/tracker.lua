local command = SlashCmdList.BETTERPALLYPOWER

test("buff reminders show a bounded click-through list of actionable buffs", function()
    command("demo")
    command("tracker on")
    local tracker = BetterPallyPowerTracker
    assert(tracker:IsShown() and BetterPallyPowerDB.trackerEnabled)
    assert(not tracker.handle:IsShown())
    assertEquals(4, #tracker.rows)
    assert(tracker:GetHeight() <= 130 and tracker:GetWidth() < 240)
    assert(tracker.rows[1].icon:GetTexture())
    assert(tracker.rows[1].status:GetText():find("missing"))
    assert(not tracker.rows[1]:IsMouseClickEnabled())
    assert(tracker.more:IsShown() and not tracker.more:IsMouseClickEnabled())
    for _, row in ipairs(tracker.rows) do
        assert(not row.detail:find("Unknown") and not row.detail:find("Offline"))
    end

    A_Admin.FireEvent("PLAYER_REGEN_DISABLED")
    assert(not tracker:IsShown())
    A_Admin.FireEvent("PLAYER_REGEN_ENABLED")
    assert(tracker:IsShown())

    local minimap = BetterPallyPowerMinimapButton
    minimap:Click("RightButton")
    BetterPallyPowerMenu.buttons[5]:Click()
    assert(not tracker:IsShown() and not BetterPallyPowerDB.trackerEnabled)
    BetterPallyPowerFrame:Hide()
end)

test("empty reminders disappear and move mode can still reveal a handle", function()
    command("demo")
    command("tracker on")
    local tracker = BetterPallyPowerTracker
    local mine = BetterPallyPowerFrame.rows[1]
    mine.aura:GetScript("OnMouseWheel")(mine.aura, -1)
    assertEquals("Your aura", tracker.rows[1].label:GetText())
    mine.aura:Click("RightButton")
    for _, cell in ipairs(mine.cells) do cell:Click("RightButton") end
    assert(not tracker:IsShown() and BetterPallyPowerDB.trackerEnabled)

    command("tracker move")
    assert(tracker:IsShown() and tracker.handle:IsShown())
    tracker.handle:Click("RightButton")
    assert(not tracker:IsShown())
    command("tracker off")
    BetterPallyPowerFrame:Hide()
end)
