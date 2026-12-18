local command = SlashCmdList.BETTERPALLYPOWER

test("demo cells select, clear and cycle without touching live data", function()
    command("demo")
    local row = BetterPallyPowerFrame.rows[1]
    local cell = row.cells[1]
    assertEquals("MIGHT", cell.value)
    cell:Click("LeftButton")
    assert(BetterPallyPowerMenu:IsShown())
    assertEquals(4, #BetterPallyPowerMenu.entries)
    BetterPallyPowerMenu.buttons[3]:Click()
    assertEquals("KINGS", cell.value)
    cell:GetScript("OnMouseWheel")(cell, -1)
    assertEquals("WISDOM", cell.value)
    assert(not BetterPallyPowerMenu:IsShown())
    cell:Click("RightButton")
    assert(not cell.value)
    cell:GetScript("OnMouseWheel")(cell, -1)
    assertEquals("WISDOM", cell.value)
    row.aura:GetScript("OnMouseWheel")(row.aura, 1)
    assertEquals("FIRE", row.aura.value)
    row.aura:Click("LeftButton")
    assertEquals(7, #BetterPallyPowerMenu.entries)
    assertEquals("Clear assignment", BetterPallyPowerMenu.entries[7].text)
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
    local target = menu.buttons[1]
    target:GetScript("OnEnter")(target)
    local casters = menu.child
    assert(menu:IsShown() and menu.active == target)
    assertEquals("Lina Dawn", casters.buttons[1].label:GetText())
    casters.buttons[1]:Click()
    assert(casters:IsShown() and casters.child:IsShown())
    assertEquals("Cast by Lina Dawn", casters.child.title:GetText())
    casters.child.buttons[3]:Click()
    assert(not menu:IsShown() and not casters:IsShown() and not casters.child:IsShown())
    assertEquals("1", cell.count:GetText())
    assert(cell.detail:find("Alden"))
    assertEquals("MIGHT", cell.value)
    header:Click()
    menu.buttons[1]:Click()
    casters.buttons[1]:Click()
    assertEquals(5, #casters.child.entries)
    assert(casters.child.buttons[3].check:IsShown())
    casters.child.buttons[5]:Click()
    assert(not cell.detail:find("Alden"))
    assertEquals("2", frame.rows[3].cells[1].count:GetText())
    frame:Hide()
end)

test("hovering another player drops the old caster and spell path", function()
    command("demo")
    local frame = BetterPallyPowerFrame
    frame.headers[1]:Click()
    local menu = BetterPallyPowerMenu
    menu.buttons[1]:Click()
    menu.child.buttons[1]:Click()
    local nextTarget = menu.buttons[2]
    nextTarget:GetScript("OnEnter")(nextTarget)
    assert(menu.active == nextTarget and not menu.child.active)
    assert(not menu.child.child:IsShown())
    menu.child.buttons[1]:Click()
    menu.child.child.buttons[3]:Click()
    local detail = frame.rows[1].cells[1].detail
    assert(detail:find("Glen") and not detail:find("Alden"))
    frame:Hide()
end)

test("one caster opens blessings directly alongside the selected player", function()
    command("demo")
    local frame = BetterPallyPowerFrame
    local roster = frame.rows[1].roster
    roster.paladins = { roster.player }
    frame.headers[1]:Click()
    local menu = BetterPallyPowerMenu
    menu.buttons[1]:Click()
    assert(menu:IsShown() and menu.child:IsShown())
    assertEquals("Cast by Lina Dawn", menu.child.title:GetText())
    menu.child.buttons[3]:Click()
    assert(frame.rows[1].cells[1].detail:find("Alden"))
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
