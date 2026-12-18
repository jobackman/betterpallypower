-- Optional: only run when the local simulator explicitly includes the port.
if not C_AddOns.IsAddOnLoaded("PallyPower") then return end

test("BPP commands update the installed Forever port", function()
    local name = GetUnitName("player", true)
    local target = GetUnitName("party1", true)
    local command = SlashCmdList.BETTERPALLYPOWER
    command("assign all kings")
    command("aura devotion")
    command("override wisdom " .. target)
    assertEquals(3, PallyPower_Assignments[name][1])
    assertEquals(3, PallyPower_Assignments[name][9])
    assertEquals(1, PallyPower_AuraAssignments[name])
    assertEquals(1, PallyPower_NormalAssignments[name][5][target])
    command("mode passive")
    command("aura concentration")
    assertEquals(1, PallyPower_AuraAssignments[name])
    command("mode auto")
    command("aura none")
    assertEquals(0, PallyPower_AuraAssignments[name])
end)
