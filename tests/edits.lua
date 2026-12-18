local command = SlashCmdList.BETTERPALLYPOWER

test("demo cells select, clear and cycle without touching live data", function()
    command("demo")
    local row = BetterPallyPowerFrame.rows[1]
    local cell = row.cells[1]
    assertEquals("MIGHT", cell.value)
    cell:Click("LeftButton")
    assert(BetterPallyPowerMenu:IsShown())
    BetterPallyPowerMenu.buttons[3]:Click()
    assertEquals("KINGS", cell.value)
    assert(not BetterPallyPowerMenu:IsShown())
    cell:Click("RightButton")
    assert(not cell.value)
    cell:GetScript("OnMouseWheel")(cell, -1)
    assertEquals("WISDOM", cell.value)
    row.aura:Click("LeftButton")
    BetterPallyPowerMenu.buttons[3]:Click()
    assertEquals("CONCENTRATION", row.aura.value)
    row.aura:Click("RightButton")
    assert(not row.aura.value)
    command("demo")
    command("demo")
    assertEquals("MIGHT", cell.value)
    assertEquals("DEVOTION", row.aura.value)
    BetterPallyPowerFrame:Hide()
end)

test("class header assigns and removes a single player's override", function()
    command("demo")
    local frame = BetterPallyPowerFrame
    local header = frame.headers[1]
    local cell = frame.rows[1].cells[1]
    header:Click()
    local menu = BetterPallyPowerMenu
    assertEquals("Alden", menu.buttons[1].label:GetText())
    menu.buttons[1]:Click()
    assertEquals("Lina Dawn", menu.buttons[1].label:GetText())
    menu.buttons[1]:Click()
    menu.buttons[3]:Click()
    assertEquals("1", cell.count:GetText())
    assert(cell.detail:find("Alden"))
    assertEquals("MIGHT", cell.value)
    header:Click()
    menu.buttons[1]:Click()
    menu.buttons[1]:Click()
    menu.buttons[8]:Click()
    assert(not cell.detail:find("Alden"))
    assertEquals("2", frame.rows[3].cells[1].count:GetText())
    frame:Hide()
end)

test("passive rows cannot open a spell picker", function()
    command("mode passive")
    command("")
    local frame = BetterPallyPowerFrame
    local cell = frame.rows[1].cells[1]
    assert(cell.locked)
    cell:Click("LeftButton")
    assert(not BetterPallyPowerMenu or not BetterPallyPowerMenu:IsShown())
    frame:Hide()
    command("mode auto")
end)
