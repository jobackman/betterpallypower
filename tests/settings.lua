local command = SlashCmdList.BETTERPALLYPOWER

-- Supply a real reminder independent of the current group or assignments.
local function missingFury()
    local known, restricted = C_SpellBook.IsSpellKnown, C_Secrets.ShouldAurasBeSecret
    local getAura = C_UnitAuras.GetAuraDataByIndex
    C_SpellBook.IsSpellKnown = function(id) return id == 25780 end
    C_Secrets.ShouldAurasBeSecret = function() return false end
    C_UnitAuras.GetAuraDataByIndex = function() end
    A_Admin.FireEvent("SPELLS_CHANGED")
    BetterPallyPowerSettings.checks.trackerFury:Click()
    return function()
        BetterPallyPowerSettings.checks.trackerFury:Click()
        C_SpellBook.IsSpellKnown, C_Secrets.ShouldAurasBeSecret = known, restricted
        C_UnitAuras.GetAuraDataByIndex = getAura
        A_Admin.FireEvent("SPELLS_CHANGED")
    end
end

test("tabs preserve demo edits and preview tracker changes without arming casts", function()
    command("demo")
    local frame = BetterPallyPowerFrame
    local page = BetterPallyPowerSettings
    assert(frame.assignments.SelectedTexture:IsShown() and not frame.settings.SelectedTexture:IsShown())
    assert(frame.settings:GetTop() < frame.assignments:GetBottom())
    frame.rows[1].cells[1]:Click("RightButton")
    frame.settings:Click()
    assert(page:IsVisible() and not frame.rows[1]:IsVisible() and not frame.auto:IsShown())
    assert(frame.settings.SelectedTexture:IsShown() and not frame.assignments.SelectedTexture:IsShown())
    assertEquals("Demo raid", frame.mode:GetText())
    page.checks.trackerEnabled:Click()
    page.sliders.trackerScale:SetValue(120)
    local tracker = BetterPallyPowerTracker
    assert(tracker:IsVisible() and not tracker.rows[1]:GetAttribute("type1"))
    assert(math.abs(tracker:GetScale() - 1.2) < .001)
    page.sliders.trackerScale:SetValue(100)
    frame.assignments:Click()
    assert(frame.rows[1]:IsVisible() and not frame.rows[1].cells[1].value)
    frame.auto:Click()
    local plan = assert(frame.plan)
    command("settings")
    assert(page:IsVisible() and not frame.apply:IsVisible())
    tracker.cog:Click()
    assert(frame.plan == plan and frame.apply:IsVisible() and not page:IsVisible())
    frame.cancel:Click()
    frame.settings:Click()
    frame.preview:Click()
    assert(page:IsVisible() and frame.mode:GetText() ~= "Demo raid")
    frame.preview:Click()
    assert(page:IsVisible() and frame.mode:GetText() == "Demo raid")
    page.checks.trackerEnabled:Click()
    frame:Hide()
    command("")
    assert(frame.mode:GetText() ~= "Demo raid" and frame.matrix:IsVisible())
    frame:Hide()
end)

test("Blizzard AddOns launcher opens the manager on Settings", function()
    local launcher = BetterPallyPowerLauncher
    Settings.OpenToCategory(launcher.category:GetID())
    assert(launcher:IsVisible())
    launcher.open:Click()
    assert(not SettingsPanel:IsShown() and BetterPallyPowerSettings:IsVisible())
    BetterPallyPowerFrame:Hide()
end)

test("tracker sliders and typed values stay in sync and respect limits and combat", function()
    command("settings")
    local sliders = BetterPallyPowerSettings.sliders
    for _, setting in ipairs({{"trackerScale", 60, 150}, {"trackerOpacity", 0, 100}, {"rebuffSeconds", 0, 3600}}) do
        local key, low, high = unpack(setting)
        local bar, original = sliders[key], BetterPallyPowerDB[key]
        local scroll = assert(bar:GetScript("OnMouseWheel"))
        local input = bar.input
        local function typeValue(value, script)
            input:SetFocus()
            input:SetText(tostring(value))
            input:GetScript(script)(input)
        end
        local function expect(n)
            assertEquals(n, bar:GetValue())
            assertEquals(n, BetterPallyPowerDB[key])
            assertEquals(tostring(n), input:GetText())
        end
        bar:SetValue(low)
        scroll(bar, -1)
        expect(low)
        scroll(bar, 1)
        expect(low + 1)
        local middle = math.floor((high + low) / 2)
        typeValue(middle, "OnEnterPressed")
        expect(middle)
        typeValue(low, "OnEscapePressed")
        expect(middle)
        typeValue("", "OnEnterPressed")
        expect(middle)
        typeValue(high + 1, "OnEnterPressed")
        scroll(bar, 1)
        expect(high)
        scroll(bar, -1)
        expect(high - 1)
        local lockdown = InCombatLockdown
        InCombatLockdown = function() return true end
        scroll(bar, -1)
        typeValue(low, "OnEnterPressed")
        InCombatLockdown = lockdown
        expect(high - 1)
        bar:SetValue(original)
    end
    BetterPallyPowerFrame:Hide()
end)

local function trackGradient(texture)
    local original = texture.SetGradient
    local stops = {}
    texture.SetGradient = function(self, orientation, left, right)
        stops.left, stops.right = left.a, right.a
        original(self, orientation, left, right)
    end
    return stops, function() texture.SetGradient = original end
end

test("settings and tracker hover controls respect visibility and anchor", function()
    command("settings")
    local page = BetterPallyPowerSettings
    local boxes = page.checks
    assert(page:IsVisible())
    boxes.trackerEnabled:Click()
    local restore = missingFury()
    BetterPallyPowerFrame:Hide()
    local tracker = BetterPallyPowerTracker
    local original = tracker.IsMouseOver
    local hovering = true
    tracker.IsMouseOver = function() return hovering end
    tracker:GetScript("OnUpdate")(tracker)
    assert(tracker:IsShown() and tracker.handle:IsShown() and tracker.cog:IsShown())
    assert(not tracker.assignments and not boxes.trackerAssignments)
    assert(tracker.cog:GetLeft() > tracker.handle:GetRight())
    tracker.cog:Click()
    assert(BetterPallyPowerFrame.matrix:IsVisible() and not page:IsVisible())
    command("settings")
    boxes.trackerSettings:Click()
    assert(tracker.handle:IsShown() and not tracker.cog:IsShown())
    boxes.trackerSettings:Click()
    restore()
    BetterPallyPowerFrame:Hide()

    command("demo")
    assert(tracker:IsShown())
    tracker:GetScript("OnUpdate")(tracker, 1)
    assertEquals("TOPLEFT", tracker.rows[1]:GetPoint())
    local row = tracker.rows[1]
    local sliders = page.sliders
    local background, restoreBackground = trackGradient(row.background)
    local tint, restoreTint = trackGradient(row.tint)
    sliders.trackerScale:SetValue(125)
    sliders.trackerOpacity:SetValue(50)
    sliders.rebuffSeconds:SetValue(60)
    assertEquals(1.25, tracker:GetScale())
    assertEquals(.275, background.left)
    assertEquals(.08, background.right)
    assertEquals(.1, tint.left)
    assertEquals(0, tint.right)
    assertEquals(60, BetterPallyPowerDB.rebuffSeconds)
    sliders.trackerScale:SetValue(100)
    sliders.rebuffSeconds:SetValue(120)
    boxes.preferNormal:Click()
    assert(BetterPallyPowerDB.preferNormal and BetterPallyPowerFrame.free:IsShown() and not BetterPallyPowerFrame.free:IsEnabled())
    boxes.preferNormal:Click()
    assert(row.tint:IsShown() and boxes.trackerClassColors:GetChecked())
    boxes.trackerClassColors:Click()
    assert(not row.tint:IsShown() and row.accent:IsShown() and row.accent:GetWidth() == 3)
    assertEquals(.36, background.left)
    assertEquals(.08, background.right)
    sliders.trackerOpacity:SetValue(0)
    assertEquals(0, background.left)
    assertEquals(0, background.right)
    boxes.trackerClassColors:Click()
    assert(row.tint:IsShown() and row.accent:IsShown())
    assertEquals(0, background.left)
    assertEquals(0, tint.left)
    sliders.trackerOpacity:SetValue(100)
    restoreBackground()
    restoreTint()
    boxes.trackerUp:Click()
    assertEquals("BOTTOMLEFT", tracker:GetPoint())
    assertEquals("BOTTOMLEFT", tracker.cog:GetPoint())
    assertEquals("BOTTOMLEFT", tracker.rows[1]:GetPoint())
    assert(tracker.rows[1]:GetBottom() > tracker.cog:GetBottom())
    local bottom = tracker.rows[1]:GetBottom()
    assert(tracker.rows[2]:GetBottom() > tracker.rows[1]:GetTop())
    assert(tracker.handle:IsShown() and tracker.handle:GetRight() < tracker.cog:GetLeft())
    hovering = false
    tracker:GetScript("OnUpdate")(tracker)
    assert(not tracker.handle:IsShown() and not tracker.cog:IsShown())
    assertEquals(bottom, tracker.rows[1]:GetBottom())
    hovering = true
    boxes.trackerSettings:Click()
    assert(tracker.handle:IsShown() and not tracker.cog:IsShown())
    tracker.handle:GetScript("OnDragStart")(tracker.handle)
    hovering = false
    tracker:GetScript("OnUpdate")(tracker)
    assert(tracker.dragging and tracker.handle:IsShown())
    tracker.handle:GetScript("OnDragStop")(tracker.handle)
    assert(not tracker.dragging and BetterPallyPowerDB.trackerX)
    tracker.IsMouseOver = original
    command("tracker reset")
    boxes.trackerSettings:Click()
    boxes.trackerRaid:Click()
    assert(not tracker:IsShown())
    boxes.trackerRaid:Click()
    boxes.trackerUp:Click()
    BetterPallyPowerFrame:Hide()
    command("tracker off")
end)

test("rest areas can hide live reminders without disabling the tracker", function()
    local original, resting = IsResting, true
    IsResting = function() return resting end
    command("tracker on")
    local restore = missingFury()
    local tracker = BetterPallyPowerTracker
    local box = BetterPallyPowerSettings.checks.trackerHideResting
    assert(tracker:IsShown() and not box:GetChecked())
    box:Click()
    assert(not tracker:IsShown() and BetterPallyPowerDB.trackerEnabled)
    resting = false
    A_Admin.FireEvent("PLAYER_UPDATE_RESTING")
    assert(tracker:IsShown())
    resting = true
    A_Admin.FireEvent("PLAYER_UPDATE_RESTING")
    assert(not tracker:IsShown())
    box:Click()
    assert(tracker:IsShown())
    IsResting = original
    restore()
    command("tracker off")
end)

test("flight and death filters work independently and resume after landing or revival", function()
    local taxi, dead = UnitOnTaxi, UnitIsDeadOrGhost
    local flying, ghost = true, false
    UnitOnTaxi = function(unit) return unit == "player" and flying end
    UnitIsDeadOrGhost = function(unit) return unit == "player" and ghost end
    command("tracker on")
    local restore = missingFury()
    local boxes, tracker = BetterPallyPowerSettings.checks, BetterPallyPowerTracker
    assert(tracker:IsShown())
    boxes.trackerHideTaxi:Click()
    assert(not tracker:IsShown())
    flying = false
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    assert(tracker:IsShown())
    boxes.trackerHideTaxi:Click()
    boxes.trackerHideDead:Click()
    assert(tracker:IsShown())
    ghost = true
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    assert(not tracker:IsShown())
    ghost = false
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    assert(tracker:IsShown())
    boxes.trackerHideDead:Click()
    UnitOnTaxi, UnitIsDeadOrGhost = taxi, dead
    restore()
    command("tracker off")
end)

test("battlegrounds have independent visibility regardless of roster type", function()
    local boxes = BetterPallyPowerSettings.checks
    local instance, partySize = IsInInstance, GetNumSubgroupMembers
    local tracker = BetterPallyPowerTracker
    command("tracker on")
    local restore = missingFury()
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
    restore()
    command("tracker off")
    GetNumSubgroupMembers = partySize
    A_Admin.FireEvent("GROUP_ROSTER_UPDATE")
end)
