local command = SlashCmdList.BETTERPALLYPOWER

test("buff bar previews class and player actions without arming demo buttons", function()
    command("demo")
    command("bar on")
    local bar = BetterPallyPowerBuffBar
    assert(bar:IsShown() and #bar.buttons == 9)
    assertEquals("Aura", bar.buttons[1].label:GetText())
    assertEquals("Warrior", bar.buttons[2].label:GetText())
    BetterPallyPowerFrame.headers[1]:Click()
    local menu = BetterPallyPowerMenu
    menu.buttons[1]:Click()
    menu.child.buttons[1]:Click()
    menu.child.child.buttons[3]:Click()
    assertEquals("Alden", bar.buttons[2].label:GetText())
    for _, button in ipairs(bar.buttons) do
        assert(not button:GetAttribute("type1") and not button:GetAttribute("spell1"))
        assert(not button:GetAttribute("unit"))
    end
    command("bar off")
    assert(not bar:IsShown())
    BetterPallyPowerFrame:Hide()
end)

test("known live spell arms the secure button, demo and disable disarm it", function()
    local original = C_SpellBook.IsSpellKnown
    C_SpellBook.IsSpellKnown = function(id) return id == 465 end
    A_Admin.FireEvent("SPELLS_CHANGED")
    command("aura devotion")
    command("bar on")
    local button = BetterPallyPowerBuffBar.buttons[1]
    assert(button:IsShown())
    assertEquals("spell", button:GetAttribute("type1"))
    assertEquals("player", button:GetAttribute("unit"))
    assertEquals(465, button:GetAttribute("spell1"))
    local lockdown = InCombatLockdown
    InCombatLockdown = function() return true end
    command("bar off")
    command("demo")
    assert(BetterPallyPowerDB.barEnabled and button:GetAttribute("type1") == "spell")
    InCombatLockdown = lockdown
    command("demo")
    assert(not button:GetAttribute("type1") and not button:GetAttribute("unit"))
    BetterPallyPowerFrame:Hide()
    assertEquals("spell", button:GetAttribute("type1"))
    command("bar off")
    assert(not button:GetAttribute("type1") and not button:GetAttribute("spell1"))
    C_SpellBook.IsSpellKnown = original
    A_Admin.FireEvent("SPELLS_CHANGED")
end)
