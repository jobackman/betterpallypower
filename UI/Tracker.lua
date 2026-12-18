local _, addon = ...
local UI = addon.UI
local panel, driver
local enabled, moving, suspended
local width, rowHeight = 202, 36

local function timeLeft(expiry, now)
    local seconds = math.max(0, math.ceil(expiry - now))
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function position(frame)
    local db = addon.settings
    frame:ClearAllPoints()
    if type(db.trackerX) == "number" and type(db.trackerY) == "number" then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
            db.trackerX * UIParent:GetWidth(), db.trackerY * UIParent:GetHeight())
    else
        frame:SetPoint("TOPLEFT", UIParent, "LEFT", 32, 45)
    end
end

local function stopDrag()
    if not panel.dragging then return end
    panel.dragging = nil
    panel:StopMovingOrSizing()
    local x, y = panel:GetLeft(), panel:GetTop()
    if x and y then
        addon.settings.trackerX = x / UIParent:GetWidth()
        addon.settings.trackerY = y / UIParent:GetHeight()
        position(panel)
    end
end

local states = {
    missing = "|cffff9977Missing|r", active = "|cff87dc94Active|r", unknown = "Unknown",
    offline = "Offline", outOfRange = "Out of range", dead = "Dead", unassigned = "Unassigned",
}

local function details(row)
    local task = row.task
    if not task then return end
    GameTooltip:SetOwner(row, row:GetRight() > UIParent:GetWidth() / 2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    GameTooltip:SetText(row.label:GetText())
    local overrides
    for _, target in ipairs(task.targets or {}) do
        if target.override then overrides = true end
        local buff = target.buff
        local status = states[buff.status]
        if buff.expiresAt and buff.expiresAt > 0 then
            local color = buff.status == "expiring" and "|cffffcf55" or "|cff87dc94"
            status = color .. timeLeft(buff.expiresAt, GetTime()) .. "|r"
        end
        local icon = target.spell and ("|T%s:14|t "):format(UI.Spell(target.spell)) or ""
        GameTooltip:AddDoubleLine(icon .. target.name .. (target.override and " *" or ""),
            status or "Unknown", 1, 1, 1, .8, .8, .8)
    end
    if overrides then GameTooltip:AddLine("* Individual assignment", .8, .8, .8) end
    if task.class and row.symbols then
        GameTooltip:AddLine("Symbols of Kings: " .. row.symbols, 1, .82, 0)
    end
    if row.reason then
        GameTooltip:AddLine(row.reason, 1, .82, 0)
    else
        GameTooltip:AddLine("Target: " .. row.target, 1, 1, 1)
        for i, click in ipairs({"Left", "Right"}) do
            local id = row:GetAttribute("spell" .. i)
            if id then GameTooltip:AddLine(click .. ": " .. C_Spell.GetSpellName(id), 1, .82, 0) end
        end
    end
    GameTooltip:Show()
end

local function rowFrame()
    local row = CreateFrame("Button", nil, panel, "SecureActionButtonTemplate")
    row:SetSize(width, rowHeight)
    row:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "RightButtonDown", "RightButtonUp")
    UI.Fill(row, 0.02, 0.03, 0.04, 0.42)
    local line = row:CreateTexture(nil, "BORDER")
    line:SetColorTexture(1, 1, 1, .13)
    line:SetPoint("BOTTOMLEFT")
    line:SetSize(width, 1)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, .77, .05, .22)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(30, 30)
    row.icon:SetPoint("LEFT", 2, 0)
    row.label = UI.Label(row, "GameFontNormal", "LEFT", 39, 7)
    row.status = UI.Label(row, "GameFontHighlightSmall", "LEFT", 39, -7)
    row.spell = row:CreateTexture(nil, "ARTWORK")
    row.spell:SetSize(19, 19)
    row.spell:SetPoint("RIGHT", -7, 0)
    row:SetScript("OnEnter", details)
    row:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    return row
end

local function bind(row, unit, left, right)
    if row:GetAttribute("unit") == unit and row:GetAttribute("spell1") == left
        and row:GetAttribute("spell2") == right then return end
    row:SetAttribute("type1", nil)
    row:SetAttribute("type2", nil)
    row:SetAttribute("unit", unit)
    row:SetAttribute("spell1", left)
    row:SetAttribute("spell2", right)
    if left then row:SetAttribute("type1", "spell") end
    if right then row:SetAttribute("type2", "spell") end
end

local function configure(row, task, view)
    row.depleted = false
    if view.demo then return "Demo preview — casting disabled." end
    if moving then return "Lock the tracker to cast." end
    local member, left, right, depleted = addon.TrackerActions(task, view, row.symbols)
    row.depleted = depleted
    if depleted and not left then return "No symbols or normal blessing available." end
    if not left then return "Spell not learned." end
    local unit = member.isPlayer and "player" or member.unit
    if not unit then return "No available target." end
    if not member.isPlayer then
        local guid = UnitGUID(unit)
        if issecretvalue(guid) or not member.guid or guid ~= member.guid then
            return "Waiting for a readable target."
        end
    end
    row.target = member.name
    bind(row, unit, left.id, right and right.id)
end

local function draw(row, task, now, view, symbols)
    row.task, row.symbols = task, symbols
    row.reason = configure(row, task, view)
    if row.reason then bind(row, nil, nil, nil) end
    local icon, name = UI.Spell(task.spell)
    row.spell:SetShown(task.class ~= nil)
    if task.class then
        row.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        row.icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[task.class]))
        row.label:SetText(LOCALIZED_CLASS_NAMES_MALE[task.class] .. (row.depleted and "  |cffff9977No symbols|r" or ""))
        row.spell:SetTexture(icon)
        local status = {}
        if #task.missing > 0 then status[1] = #task.missing .. " missing" end
        if task.nextExpiry then status[#status + 1] = "Due " .. timeLeft(task.nextExpiry, now) end
        row.status:SetText(table.concat(status, "  ·  "))
    else
        row.icon:SetTexture(icon)
        row.icon:SetTexCoord(.05, .95, .05, .95)
        row.label:SetText(name)
        row.status:SetText("Switch aura")
    end
    row:Show()
    if GameTooltip:IsOwned(row) then details(row) end
end

local function retire(row)
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    bind(row, nil, nil, nil)
    row.task = nil
    row:Hide()
end

local function refresh()
    if not enabled or suspended or InCombatLockdown() then return end
    local view, now = addon.View(), GetTime()
    local snapshot
    snapshot, panel.cache = addon.TrackBuffs(view, now, panel.cache)
    local tasks = addon.BuffReminders(snapshot)
    local symbols = not view.demo and #tasks > 0 and addon.SymbolCount()
    local offset = moving and 1 or 0
    panel.handle:SetShown(not not moving)
    panel:SetHeight(math.max(1, #tasks + offset) * rowHeight)
    for i, task in ipairs(tasks) do
        local row = panel.rows[i] or rowFrame()
        panel.rows[i] = row
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -(i - 1 + offset) * rowHeight)
        draw(row, task, now, view, symbols)
    end
    for i = #tasks + 1, #panel.rows do retire(panel.rows[i]) end
    panel:SetShown(#tasks > 0 or moving == true)
end

local function create()
    local gate = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    gate:SetAllPoints(UIParent)
    RegisterStateDriver(gate, "visibility", "[combat] hide; show")
    panel = CreateFrame("Frame", "BetterPallyPowerTracker", gate)
    panel:SetWidth(width)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:Hide()
    panel.rows, panel.cache = {}, {}
    position(panel)

    local handle = CreateFrame("Button", nil, panel)
    panel.handle = handle
    handle:SetPoint("TOPLEFT")
    handle:SetSize(width, rowHeight)
    UI.Fill(handle, 0, 0, 0, 0.55)
    UI.Label(handle, "GameFontNormalSmall", "CENTER", 0, 0, "Drag to move  •  Right-click to lock")
    handle:RegisterForDrag("LeftButton")
    handle:RegisterForClicks("RightButtonUp")
    handle:SetScript("OnDragStart", function()
        panel.dragging = true
        panel:StartMoving()
    end)
    handle:SetScript("OnDragStop", stopDrag)
    handle:SetScript("OnClick", function()
        stopDrag()
        moving = false
        refresh()
    end)

    driver = CreateFrame("Frame")
    driver:SetScript("OnEvent", function(_, event)
        if event == "BAG_UPDATE_DELAYED" then return refresh() end
        suspended = event == "PLAYER_REGEN_DISABLED"
        if not suspended and not InCombatLockdown() then
            stopDrag()
            moving = false
            refresh()
        end
    end)
    driver:SetScript("OnUpdate", function(self, dt)
        if suspended then return end
        self.elapsed = self.elapsed + dt
        if self.elapsed >= 1 then
            self.elapsed = 0
            refresh()
        end
    end)
end

local function setEnabled(on)
    if on == enabled then return end
    enabled = on
    addon.settings.trackerEnabled = on
    if on then
        if not panel then create() end
        suspended = InCombatLockdown() == true
        driver.elapsed = 0
        driver:RegisterEvent("PLAYER_REGEN_DISABLED")
        driver:RegisterEvent("PLAYER_REGEN_ENABLED")
        driver:RegisterEvent("BAG_UPDATE_DELAYED")
        driver:Show()
        refresh()
    elseif panel then
        stopDrag()
        moving = false
        driver:UnregisterAllEvents()
        driver:Hide()
        panel.cache = {}
        for _, row in ipairs(panel.rows) do retire(row) end
        panel:Hide()
    end
end

function UI.InitTracker()
    if addon.settings.trackerEnabled and not InCombatLockdown() then setEnabled(true) end
end

function UI.ToggleTracker()
    UI.TrackerCommand("")
end

function UI.TrackerCommand(arg)
    if InCombatLockdown() or suspended and enabled then
        return addon.Print("Change the tracker out of combat.")
    end
    if arg == "move" then
        moving = true
        if enabled then refresh() else setEnabled(true) end
    elseif arg == "reset" then
        addon.settings.trackerX, addon.settings.trackerY = nil, nil
        if panel then position(panel) end
    elseif arg == "" or arg == "on" or arg == "off" then
        local on = arg == "on" or (arg == "" and not enabled)
        setEnabled(on)
        addon.Print(on and "Buff reminders on. Use /bpp tracker move to reposition."
            or "Buff reminders off.")
    else
        addon.Print("Usage: /bpp tracker on|off|move|reset")
    end
end

function UI.RefreshTracker()
    if enabled then refresh() else UI.InitTracker() end
end
