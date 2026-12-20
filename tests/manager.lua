local command = SlashCmdList.BETTERPALLYPOWER

test("the native manager toggles and reuses the same panel", function()
    if BetterPallyPowerFrame then BetterPallyPowerFrame:Hide() end
    command("")
    local frame = BetterPallyPowerFrame
    assert(frame:IsShown())
    assertEquals("Better PallyPower", frame:GetTitleText():GetText())
    assertEquals(9, #frame.headers)
    command("")
    assert(not frame:IsShown())
    command("")
    assert(frame == BetterPallyPowerFrame and frame:IsShown())
    frame:Hide()
end)

test("Free Assignment uses the active profile and stays read-only in Demo", function()
    command("")
    local frame = BetterPallyPowerFrame
    local free = frame.free
    local profile, key = BetterPallyPowerDB, "free"
    local partySize = GetNumSubgroupMembers
    if C_AddOns.IsAddOnLoaded("PallyPower") then
        profile, key = PallyPower.opt, "freeassign"
    else
        GetNumSubgroupMembers = function() return 0 end
        A_Admin.FireEvent("GROUP_ROSTER_UPDATE")
    end
    local old = profile[key] == true
    assert(free:IsVisible() and free:IsEnabled(), free.detail)
    assertEquals("Free Assignment", free.Text:GetText())
    local _, freeY = free:GetCenter()
    local _, autoY = frame.auto:GetCenter()
    assertEquals(autoY, freeY)
    assert(free.Text:GetRight() < frame.auto:GetLeft())
    assert(frame.preview:GetTop() < frame.matrix:GetBottom())
    assert((free:GetChecked() == true) == old)
    free:Click()
    assert((profile[key] == true) ~= old, "click did not change permission")
    free:Click()
    assert((profile[key] == true) == old)
    command("demo")
    assert(free:IsVisible() and not free:IsEnabled())
    frame.settings:Click()
    assert(not free:IsVisible())
    frame:Hide()
    GetNumSubgroupMembers = partySize
    A_Admin.FireEvent("GROUP_ROSTER_UPDATE")
end)

test("demo displays four paladins and clears stale cells when returning live", function()
    command("demo")
    local frame = BetterPallyPowerFrame
    assert(frame:IsShown() and not frame.refresh:IsEnabled())
    assertEquals("Demo raid", frame.mode:GetText())
    assertEquals("Lina Dawn", frame.rows[1].name:GetText())
    assert(frame.rows[4]:IsShown())
    assertEquals("2", frame.rows[3].cells[1].count:GetText())
    assert(frame.rows[3].cells[1].detail:find("Alden"))
    assert(frame.rows[1].aura.icon:GetTexture())
    assert(frame.rows[1].cells[9].icon:GetTexture())
    command("demo")
    assert(not frame.rows[4]:IsShown())
    assert(frame.mode:GetText() ~= "Demo raid")
    frame:Hide()
end)

test("the header hover lists current overrides by caster and clears on tab change", function()
    command("demo")
    local frame = BetterPallyPowerFrame
    local hover = frame.overrideHover
    assert(hover:IsVisible() and hover:GetBottom() > frame.matrix:GetTop())
    assertEquals("Overrides: 2", hover.label:GetText())
    hover:GetScript("OnEnter")(hover)
    assert(GameTooltip:IsOwned(hover))
    assert(hover.detail:find("Rowan Vale") and hover.detail:find("Alden: Blessing of Sacrifice")
        and hover.detail:find("Iris: Blessing of Sacrifice"))

    frame.headers[1]:Click()
    local menu = BetterPallyPowerMenu
    menu.buttons[1]:Click() -- Alden
    menu.child.buttons[3]:Click() -- Rowan Vale
    local spells = menu.child.child
    spells.buttons[#spells.entries]:Click() -- Clear
    assertEquals("Overrides: 1", hover.label:GetText())
    assert(not hover.detail:find("Alden") and hover.detail:find("Iris"))

    hover:GetScript("OnEnter")(hover)
    frame.settings:Click()
    assert(not hover:IsVisible() and not GameTooltip:IsShown())
    frame:Hide()
end)

test("assignment badges update after clears and new assignments", function()
    command("demo")
    local frame = BetterPallyPowerFrame
    local mine, other = frame.rows[1], frame.rows[4]
    local mage, warlock = 7, 8
    assert(mine.aura.warning:IsShown() and other.aura.warning:IsShown())
    assert(mine.aura.detail:find("Mira Bell"))
    assert(frame.rows[2].cells[mage].warning:IsShown() and other.cells[mage].warning:IsShown())
    assert(frame.headers[warlock].warning:IsShown() and frame.headers[warlock].detail:find("4 of 4"))
    assert(not frame.headers[mage].warning:IsShown() and not mine.cells[warlock].warning:IsShown())

    other.aura:Click("RightButton")
    other.cells[mage]:Click("RightButton")
    assert(not mine.aura.warning:IsShown() and not other.aura.warning:IsShown())
    assert(not frame.rows[2].cells[mage].warning:IsShown() and not other.cells[mage].warning:IsShown())

    mine.cells[warlock]:Click("LeftButton")
    local menu = BetterPallyPowerMenu
    assert(not menu.buttons[#menu.entries]:IsEnabled())
    menu.buttons[3]:Click()
    assert(not frame.headers[warlock].warning:IsShown())
    frame:Hide()
end)

test("refresh shows the shared request cooldown", function()
    command("")
    local button = BetterPallyPowerFrame.refresh
    command("refresh")
    assert(not button:IsEnabled())
    assert(button:GetText():find("Refresh %(%d%)"))
    BetterPallyPowerFrame:Hide()
end)

test("closing the preview resumes live mode", function()
    command("demo")
    BetterPallyPowerFrame:Hide()
    command("")
    assert(BetterPallyPowerFrame.mode:GetText() ~= "Demo raid")
    BetterPallyPowerFrame:Hide()
end)
