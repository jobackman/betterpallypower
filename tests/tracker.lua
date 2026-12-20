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
    local tick = tracker:GetScript("OnUpdate")
    tick(tracker, .05)
    assert(tracker.rows[1]:GetHeight() < 36 and not tracker.rows[2]:IsShown())
    tick(tracker, 1)
    local seen = {}
    for _, row in ipairs(tracker.rows) do
        assert(row:IsMouseClickEnabled() and not row:GetAttribute("type1") and not row:GetAttribute("type2"))
        assert(not seen[row.task.class])
        seen[row.task.class] = true
        local targets = #row.task.missing > 0 and row.task.missing or row.task.expiring
        local label = row.label:GetText()
        local names = {}
        for i, target in ipairs(targets) do
            names[i] = target.name
            local more = i < #targets and " +" .. (#targets - i) or ""
            if label == table.concat(names, ", ") .. more then break end
            assert(i < #targets, "Unexpected tracker label: " .. label)
        end
        assert(row.label:GetStringWidth() <= 128)
    end
    local first = tracker.rows[1]
    first:GetScript("OnEnter")(first)
    assert(GameTooltip:IsOwned(first))
    first:GetScript("OnLeave")(first)

    BetterPallyPowerSettings.checks.trackerEnabled:Click()
    assert(not tracker:IsShown() and not BetterPallyPowerDB.trackerEnabled)
    BetterPallyPowerFrame:Hide()
end)

test("the tracker hides when no reminders remain", function()
    command("demo")
    command("tracker on")
    local tracker = BetterPallyPowerTracker
    local mine = BetterPallyPowerFrame.rows[1]
    mine.aura:GetScript("OnMouseWheel")(mine.aura, -1)
    assertEquals("Switch aura", tracker.rows[1].status:GetText())
    local tick = tracker:GetScript("OnUpdate")
    tick(tracker, 1)
    local aura, nextRow = tracker.rows[1], tracker.rows[2]
    local start = nextRow:GetTop()
    mine.aura:Click("RightButton")
    assert(tracker.rows[1] == nextRow and not aura:IsMouseClickEnabled())
    tick(tracker, .1)
    local halfway = nextRow:GetTop()
    tick(tracker, .2)
    assert(not aura:IsShown() and start < halfway and halfway < nextRow:GetTop())
    for _, cell in ipairs(mine.cells) do cell:Click("RightButton") end
    assert(tracker:IsShown() and #tracker.rows == 0)
    tick(tracker, 1)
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
    C_SpellBook.IsSpellKnown = function(id) return id == 20217 or id == 25898 or id == 465 or id == 25780 end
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
    assertEquals(25780, rows[2]:GetAttribute("spell1"))
    assertEquals("player", rows[2]:GetAttribute("unit"))
    assert(not rows[2]:GetAttribute("type2"))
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
    page.checks.preferNormal:Click()
    assertEquals(20217, row:GetAttribute("spell1"))
    assertEquals(25898, row:GetAttribute("spell2"))
    symbols = 0
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    assert(row.depleted and row.label:GetText():find("No symbols"))
    assertEquals(20217, row:GetAttribute("spell1"))
    assertEquals(20217, row:GetAttribute("spell2"))
    assertEquals(465, rows[1]:GetAttribute("spell1"))
    symbols = 10
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    assert(not row.depleted and row.symbols == 10)
    assertEquals(20217, row:GetAttribute("spell1"))
    assertEquals(25898, row:GetAttribute("spell2"))
    page.checks.preferNormal:Click()
    assertEquals(25898, row:GetAttribute("spell1"))
    assertEquals(20217, row:GetAttribute("spell2"))
    local tick = tracker:GetScript("OnUpdate")
    local click = row:GetScript("PreClick")
    click(row, "LeftButton")
    A_Admin.FireEvent("UNIT_SPELLCAST_SENT", "player", row.target, "Cast-1", 25898)
    tick(tracker, .01)
    A_Admin.FireEvent("UNIT_SPELLCAST_FAILED", "player", "Other", 25898)
    tick(tracker, .01)
    assert(not row.task.queue)
    A_Admin.FireEvent("UNIT_SPELLCAST_FAILED", "player", "Cast-1", 25898)
    tick(tracker, .01)
    assertEquals("Cast failed", row.task.missing[1].failure)
    local notReady = SPELL_FAILED_NOT_READY
    SPELL_FAILED_NOT_READY = "Not ready"
    click(row, "LeftButton")
    A_Admin.FireEvent("UNIT_SPELLCAST_FAILED", "player", "Cast-GCD", 25898)
    A_Admin.FireEvent("UI_ERROR_MESSAGE", 1, SPELL_FAILED_NOT_READY)
    tick(tracker, .01)
    SPELL_FAILED_NOT_READY = notReady
    assertEquals("Cast failed", row.task.missing[1].failure)
    local range = SPELL_FAILED_OUT_OF_RANGE
    SPELL_FAILED_OUT_OF_RANGE = "Too far"
    click(row, "RightButton")
    A_Admin.FireEvent("UI_ERROR_MESSAGE", 1, SPELL_FAILED_OUT_OF_RANGE)
    tick(tracker, .01)
    SPELL_FAILED_OUT_OF_RANGE = range
    assertEquals("Out of range", row.task.missing[1].failure)
    local reason = "|cffff9977Out of range|r"
    assert(row.status:GetText():find(reason, 1, true))
    assert(row.status:GetStringWidth() <= 128)
    local addLine, status = GameTooltip.AddDoubleLine
    GameTooltip.AddDoubleLine = function(_, _, text) status = text end
    row:GetScript("OnEnter")(row)
    row:GetScript("OnLeave")(row)
    GameTooltip.AddDoubleLine = addLine
    assert(status:find("Missing") and status:find(reason, 1, true))
    click(row, "RightButton")
    A_Admin.FireEvent("UNIT_SPELLCAST_SENT", "player", row.target, "Cast-2", 20217)
    A_Admin.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 20217)
    tick(tracker, .01)
    assert(not row.task.queue and not row.task.missing[1].failure)
    assertEquals("|cffffb6951 missing|r", row.status:GetText())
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
