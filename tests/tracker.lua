local command = SlashCmdList.BETTERPALLYPOWER

test("buff reminders show a single interactive class list of actionable buffs", function()
    command("demo")
    command("tracker on")
    local tracker = BetterPallyPowerTracker
    assert(tracker:IsShown() and BetterPallyPowerDB.trackerEnabled)
    assert(not tracker.handle:IsShown())
    assert(#tracker.rows > 4 and #tracker.rows <= 9)
    assert(tracker:GetWidth() < 240)
    assert(tracker.rows[1].icon:GetTexture())
    assert(tracker.rows[1].status:GetText():find("missing"))
    local seen = {}
    for _, row in ipairs(tracker.rows) do
        assert(row:IsMouseClickEnabled() and not row:GetAttribute("type1") and not row:GetAttribute("type2"))
        assert(not seen[row.task.class])
        seen[row.task.class] = true
    end
    local first = tracker.rows[1]
    first:GetScript("OnEnter")(first)
    assert(GameTooltip:IsOwned(first))
    first:GetScript("OnLeave")(first)

    BetterPallyPowerSettings.checks.trackerEnabled:Click()
    assert(not tracker:IsShown() and not BetterPallyPowerDB.trackerEnabled)
    BetterPallyPowerFrame:Hide()
end)

test("tracker fades reverse smoothly, settle once and respect the animation switch", function()
    command("demo")
    command("tracker on")
    local tracker = BetterPallyPowerTracker
    local row = tracker.rows[1]
    local tick = tracker:GetScript("OnUpdate")
    local original = tracker.IsMouseOver
    tracker.IsMouseOver = function() return true end
    row:GetScript("OnEnter")(row)
    tick(tracker, .04)
    local level = row.highlight:GetAlpha()
    assert(level > 0 and level < 1 and tracker.handle:GetAlpha() < 1)
    row:GetScript("OnLeave")(row)
    assertEquals(level, row.highlight:GetAlpha())
    tick(tracker, .05)
    assert(row.highlight:GetAlpha() > 0 and row.highlight:GetAlpha() < level)
    tick(tracker, .2)
    assertEquals(0, row.highlight:GetAlpha())
    assertEquals(1, tracker.handle:GetAlpha())

    -- Simulate a higher count at the previous scan, then refresh twice.
    table.insert(row.task.missing, row.task.missing[1])
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    assert(row.flash:GetAlpha() > 0)
    tick(tracker, .2)
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    tick(tracker, .2)
    assertEquals(0, row.flash:GetAlpha())
    local animations = BetterPallyPowerSettings.checks.trackerAnimations
    row:GetScript("OnEnter")(row)
    animations:Click()
    assertEquals(1, row.highlight:GetAlpha())
    row:GetScript("OnLeave")(row)
    assertEquals(0, row.highlight:GetAlpha())
    animations:Click()
    tracker.IsMouseOver = original
    command("tracker off")
    BetterPallyPowerFrame:Hide()
end)

test("the tracker hides when no reminders remain", function()
    command("demo")
    command("tracker on")
    local tracker = BetterPallyPowerTracker
    local mine = BetterPallyPowerFrame.rows[1]
    mine.aura:GetScript("OnMouseWheel")(mine.aura, -1)
    assertEquals("Switch aura", tracker.rows[1].status:GetText())
    mine.aura:Click("RightButton")
    for _, cell in ipairs(mine.cells) do cell:Click("RightButton") end
    assert(not tracker:IsShown() and BetterPallyPowerDB.trackerEnabled)

    command("tracker off")
    BetterPallyPowerFrame:Hide()
end)

test("live tracker binds both clicks, pauses in combat and disarms on demo or disable", function()
    local partySize = GetNumSubgroupMembers
    GetNumSubgroupMembers = function() return 0 end
    A_Admin.FireEvent("GROUP_ROSTER_UPDATE")
    local count, symbols = C_Item.GetItemCount, 1
    C_Item.GetItemCount = function(id) if id == 21177 then return symbols end return count(id) end
    local known, restricted = C_SpellBook.IsSpellKnown, C_Secrets.ShouldAurasBeSecret
    local getAura = C_UnitAuras.GetAuraDataByIndex
    C_SpellBook.IsSpellKnown = function(id) return id == 20217 or id == 25898 or id == 465 or id == 25780 or id == 20166 end
    C_Secrets.ShouldAurasBeSecret = function() return false end
    C_UnitAuras.GetAuraDataByIndex = function() end
    A_Admin.FireEvent("SPELLS_CHANGED")
    command("assign paladin kings")
    command("aura devotion")
    command("tracker on")
    local rows = BetterPallyPowerTracker.rows
    assertEquals(465, rows[1]:GetAttribute("spell1"))
    assert(not rows[1]:GetAttribute("type2"))
    command("settings")
    local page = BetterPallyPowerSettings
    page.checks.trackerFury:Click()
    page.seal:Click()
    assertEquals(2, #BetterPallyPowerMenu.entries)
    assert(BetterPallyPowerMenu.entries[2].text ~= "Off")
    BetterPallyPowerMenu.buttons[2]:Click()
    assertEquals(25780, rows[2]:GetAttribute("spell1"))
    assertEquals(20166, rows[3]:GetAttribute("spell1"))
    assertEquals("player", rows[3]:GetAttribute("unit"))
    assert(not rows[3]:GetAttribute("type2"))
    page.seal:Click()
    BetterPallyPowerMenu.buttons[1]:Click()
    page.checks.trackerFury:Click()
    BetterPallyPowerFrame:Hide()
    local row = rows[2]
    assertEquals("player", row:GetAttribute("unit"))
    assertEquals("spell", row:GetAttribute("type1"))
    assertEquals("spell", row:GetAttribute("type2"))
    assertEquals(25898, row:GetAttribute("spell1"))
    assertEquals(20217, row:GetAttribute("spell2"))
    local tracker = BetterPallyPowerTracker
    local original = tracker.IsMouseOver
    tracker.IsMouseOver = function() return true end
    tracker:GetScript("OnUpdate")(tracker)
    tracker.IsMouseOver = original
    assert(tracker.handle:IsShown() and row:GetAttribute("type2") == "spell")
    assertEquals(25898, row:GetAttribute("spell1"))
    assertEquals(1, row.symbols)
    symbols = 0
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    assert(row.depleted and row.label:GetText():find("No symbols"))
    assertEquals(20217, row:GetAttribute("spell1"))
    assertEquals(20217, row:GetAttribute("spell2"))
    assertEquals(465, rows[1]:GetAttribute("spell1"))
    symbols = 10
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    assert(not row.depleted and row.symbols == 10)
    assertEquals(25898, row:GetAttribute("spell1"))
    local lockdown = InCombatLockdown
    InCombatLockdown = function() return true end
    A_Admin.FireEvent("PLAYER_REGEN_DISABLED")
    command("tracker off")
    command("demo")
    assert(BetterPallyPowerDB.trackerEnabled and row:GetAttribute("spell1") == 25898)
    InCombatLockdown = lockdown
    A_Admin.FireEvent("PLAYER_REGEN_ENABLED")
    command("demo")
    assert(not row:GetAttribute("type1") and not row:GetAttribute("type2") and not row:GetAttribute("unit"))
    BetterPallyPowerFrame:Hide()
    assertEquals(25898, row:GetAttribute("spell1"))
    command("tracker off")
    assert(not row:GetAttribute("type1") and not row:GetAttribute("spell2"))
    C_SpellBook.IsSpellKnown, C_Secrets.ShouldAurasBeSecret = known, restricted
    C_Item.GetItemCount = count
    GetNumSubgroupMembers = partySize
    A_Admin.FireEvent("GROUP_ROSTER_UPDATE")
    C_UnitAuras.GetAuraDataByIndex = getAura
    A_Admin.FireEvent("SPELLS_CHANGED")
end)
