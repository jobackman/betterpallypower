local _, addon = ...
local UI = addon.UI
local panel, driver
local enabled, suspended
local width, rowHeight, gap = 202, 36, 4

local function timeLeft(expiry, now)
    local seconds = math.max(0, math.ceil(expiry - now))
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function position(frame)
    local db = addon.settings
    local scale = db.trackerScale / 100
    frame:SetScale(scale)
    local anchor = db.trackerUp and "BOTTOMLEFT" or "TOPLEFT"
    frame:ClearAllPoints()
    if type(db.trackerX) == "number" and type(db.trackerY) == "number" then
        frame:SetPoint(anchor, UIParent, "BOTTOMLEFT",
            db.trackerX * UIParent:GetWidth() / scale, db.trackerY * UIParent:GetHeight() / scale)
    else
        frame:SetPoint(anchor, UIParent, "LEFT", 32 / scale, 45 / scale)
    end
end

local function stopDrag()
    if not panel.dragging or InCombatLockdown() then return end
    panel.dragging = nil
    panel:StopMovingOrSizing()
    local x, y = panel:GetLeft(), addon.settings.trackerUp and panel:GetBottom() or panel:GetTop()
    if x and y then
        addon.settings.trackerX = x * panel:GetScale() / UIParent:GetWidth()
        addon.settings.trackerY = y * panel:GetScale() / UIParent:GetHeight()
        position(panel)
    end
end

local states = {
    missing = "|cffff9977Missing|r", active = "|cff87dc94Active|r", unknown = "Unknown",
    offline = "Offline", notVisible = "Not visible", phased = "Different phase",
    dead = "Dead", unassigned = "Unassigned",
}

-- Local range errors can arrive without a cast GUID. Only associate those
-- with the frame of a tracker click; later results must match a sent cast.
local click, sent, result, failure
local function resetClicks()
    click, sent, result, failure = nil, nil, nil, nil
end

local function trackClick(row, button)
    if suspended or InCombatLockdown() or row.reason or not row.task or not row.task.class then return end
    local spell = row:GetAttribute(button == "RightButton" and "spell2" or "spell1")
    if spell then
        click = { row = row, member = row.member, spell = spell, assignment = row.task.spell }
    end
end

local function castFailure(message)
    if issecretvalue(message) or not message then return end
    if message == SPELL_FAILED_OUT_OF_RANGE or message == ERR_OUT_OF_RANGE then return "Out of range" end
    if message == SPELL_FAILED_LINE_OF_SIGHT then return "Line of sight" end
    if message == SPELL_FAILED_BAD_TARGETS then return "Invalid target" end
    -- These failures won't benefit from trying a different player.
    if message == SPELL_FAILED_NOT_READY or message == SPELL_FAILED_NO_POWER
        or message == ERR_OUT_OF_MANA or message == SPELL_FAILED_SPELL_IN_PROGRESS then return false end
end

local function castEvent(event, unit, ...)
    if suspended or InCombatLockdown() or not (click or sent or result) then return end
    if event == "UI_ERROR_MESSAGE" then
        local reason = castFailure(...)
        if reason ~= nil then failure = reason end
        return
    end
    if issecretvalue(unit) or unit ~= "player" then return end
    if event == "UNIT_SPELLCAST_SENT" then
        local name, guid, spell = ...
        if not click or issecretvalue(name) or issecretvalue(guid) or issecretvalue(spell) then return end
        if guid and spell == click.spell and (name == click.member.name or name == click.member.display) then
            click.guid = guid
            sent = click
        end
        return
    end
    local guid, spell = ...
    if issecretvalue(guid) or issecretvalue(spell) then return end
    if sent and sent.guid == guid and sent.spell == spell then
        result, sent = sent, nil
        result.success = event == "UNIT_SPELLCAST_SUCCEEDED"
    elseif click and not click.guid and click.spell == spell and event == "UNIT_SPELLCAST_FAILED" then
        result, click = click, nil
    end
end

local function details(row)
    local task = row.task
    if not task then return end
    GameTooltip:SetOwner(row, row:GetRight() * panel:GetScale() > UIParent:GetWidth() / 2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    GameTooltip:SetText(task.class and LOCALIZED_CLASS_NAMES_MALE[task.class] or row.label:GetText())
    local overrides
    for _, target in ipairs(task.targets or {}) do
        if target.override then overrides = true end
        local buff = target.buff
        local status = states[buff.status]
        if buff.expiresAt and buff.expiresAt > 0 then
            local color = buff.status == "expiring" and "|cffffcf55" or "|cff87dc94"
            status = color .. timeLeft(buff.expiresAt, GetTime()) .. "|r"
        end
        if target.failure then
            status = status .. " · |cffff9977" .. target.failure .. "|r"
        end
        local icon = target.spell and ("|T%s:14|t "):format(UI.Spell(target.spell)) or ""
        if buff.visibilityBlock and buff.status ~= buff.visibilityBlock then
            status = (status or "Unknown") .. " · " .. states[buff.visibilityBlock]
        end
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
            if id then GameTooltip:AddLine(click .. ": " .. (C_Spell.GetSpellName(id) or row.label:GetText()), 1, .82, 0) end
        end
    end
    GameTooltip:Show()
end

-- White alpha silhouette, sized for a six-pixel corner radius at 202x36.
local rowTexture = "Interface\\AddOns\\BetterPallyPower\\Media\\TrackerRow.tga"

local function rowFrame()
    local row = CreateFrame("Button", nil, panel, "SecureActionButtonTemplate")
    row:SetSize(width, rowHeight)
    row:SetScript("PreClick", trackClick)
    row:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "RightButtonDown", "RightButtonUp")
    local background = row:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetTexture(rowTexture)
    row.background = background
    row.tint = row:CreateTexture(nil, "BORDER")
    row.tint:SetAllPoints()
    row.tint:SetTexture(rowTexture)
    row.accent = row:CreateTexture(nil, "ARTWORK")
    -- Sample only the left edge, preserving the row's corner radius.
    local stripe = 3
    row.accent:SetPoint("LEFT")
    row.accent:SetSize(stripe, rowHeight)
    row.accent:SetTexture(rowTexture)
    row.accent:SetTexCoord(0, stripe / width, 0, 1)
    -- Keep the glow above the tint but behind the icons and text.
    local highlight = row:CreateTexture(nil, "BORDER", nil, 1)
    highlight:SetAllPoints()
    highlight:SetTexture(rowTexture)
    highlight:SetGradient("HORIZONTAL", CreateColor(1, .75, .1, .28), CreateColor(1, .75, .1, .12))
    highlight:Hide()
    -- Reveal full-size icons and labels without squashing them.
    row:SetClipsChildren(true)
    local content = CreateFrame("Frame", nil, row)
    content:SetSize(width, rowHeight)
    content:SetPoint("CENTER")
    row.icon = content:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(30, 30)
    row.icon:SetPoint("LEFT", 6, 0)
    row.label = UI.Label(content, "GameFontNormal", "LEFT", 41, 7)
    row.status = UI.Label(content, "GameFontHighlightSmall", "LEFT", 41, -7)
    row.spell = content:CreateTexture(nil, "ARTWORK")
    row.spell:SetSize(22, 22)
    row.spell:SetPoint("RIGHT", -6, 0)
    row:SetScript("OnEnter", function(self)
        highlight:Show()
        details(self)
    end)
    local function clearHover(self)
        highlight:Hide()
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    row:SetScript("OnLeave", clearHover)
    row:SetScript("OnHide", clearHover)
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
    row.target, row.member = member.name, member
    bind(row, unit, left.id, right and right.id)
end

-- Leave a five-pixel gap between row text and the spell icon.
local textWidth = width - 41 - 5 - 22 - 6

-- Keep the cast target first.
local function showNames(row, task)
    local targets = task.queue or (#task.missing > 0 and task.missing or task.expiring)
    local warning = row.depleted and "|cffff9977No symbols|r" or ""
    local suffix = row.depleted and "  " .. warning or ""
    local names, best = "", nil
    for i, target in ipairs(targets) do
        names = i == 1 and target.name or names .. ", " .. target.name
        local more = i < #targets and " +" .. (#targets - i) or ""
        local candidate = names .. more .. suffix
        row.label:SetText(candidate)
        if row.label:GetStringWidth() > textWidth then break end
        best = candidate
    end
    if not best then
        best = targets[1].name .. suffix
        row.label:SetText(best)
        if row.label:GetStringWidth() > textWidth then
            best = row.depleted and warning or #targets .. " to buff"
        end
    end
    row.label:SetText(best)
end

local function draw(row, task, now, view, symbols)
    if not view.demo and task.class and row.task and row.task.queue then
        addon.UpdateCastQueue(task, row.task.queue)
    end
    row.task, row.symbols = task, symbols
    row.reason = configure(row, task, view)
    if row.reason then bind(row, nil, nil, nil) end
    local icon, name = UI.Spell(task.spell)
    local color = task.class and RAID_CLASS_COLORS[task.class] or RAID_CLASS_COLORS.PALADIN
    local opacity = addon.settings.trackerOpacity / 100
    local colored = addon.settings.trackerClassColors
    -- Apply opacity to the gradient stops themselves so both background layers fade.
    if row.colored ~= colored or row.opacity ~= opacity then
        row.tint:SetShown(colored)
        -- The tint adds opacity on the left but fades out completely on the right.
        local left = colored and CreateColor(.015, .02, .03, .55 * opacity)
            or CreateColor(0, 0, 0, .72 * opacity)
        row.background:SetGradient("HORIZONTAL", left, CreateColor(0, 0, 0, .16 * opacity))
    end
    if row.color ~= color or row.opacity ~= opacity then
        row.tint:SetGradient("HORIZONTAL", CreateColor(color.r, color.g, color.b, .2 * opacity),
            CreateColor(color.r, color.g, color.b, 0))
    end
    if row.color ~= color then row.accent:SetVertexColor(color.r, color.g, color.b, .95) end
    row.colored, row.opacity, row.color = colored, opacity, color
    row.spell:SetShown(task.class ~= nil)
    if task.class then
        row.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        row.icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[task.class]))
        showNames(row, task)
        row.spell:SetTexture(icon)
        local status = {}
        if #task.missing > 0 then status[1] = "|cffffb695" .. #task.missing .. " missing|r" end
        if task.nextExpiry then status[#status + 1] = "Due " .. timeLeft(task.nextExpiry, now) end
        -- A failed cast can rotate the queue. Only show a reason for the target now listed first.
        local target = task.queue and task.queue[1]
        local reason = target and target.failure and ("|cffff9977" .. target.failure .. "|r")
        if reason then status[#status + 1] = reason end
        row.status:SetText(table.concat(status, "  ·  "))
        if reason and row.status:GetStringWidth() > textWidth then row.status:SetText(reason) end
    else
        row.icon:SetTexture(icon)
        row.icon:SetTexCoord(.05, .95, .05, .95)
        row.label:SetText(name)
        row.status:SetText(task.personal and "Missing self buff" or "Switch aura")
    end
    if GameTooltip:IsOwned(row) then details(row) end
end

local function disarm(row)
    row:GetScript("OnLeave")(row)
    row:EnableMouse(false)
    bind(row, nil, nil, nil)
    row.task = nil
end

local contexts = { solo = "trackerSolo", party = "trackerParty", raid = "trackerRaid" }

local function allowed(view)
    local db = addon.settings
    if not view.demo then
        if db.trackerHideResting and IsResting() then return false end
        if db.trackerHideTaxi and UnitOnTaxi("player") then return false end
        if db.trackerHideDead then
            local dead = UnitIsDeadOrGhost("player")
            if not issecretvalue(dead) and dead then return false end
        end
    end
    local _, instance = IsInInstance()
    local key = not view.demo and instance == "pvp" and "trackerBG" or contexts[view.roster.kind]
    return db[key]
end

local function hidePanel()
    resetClicks()
    for _, row in ipairs(panel.stack) do
        disarm(row)
        row.progress = 0
        row:Hide()
    end
    wipe(panel.rows)
    wipe(panel.stack)
    panel.animating = false
    panel:Hide()
end

-- Use the entire footprint, including the gaps and the control strip.
-- Hidden buttons must not intercept clicks, and rows must never shift on hover.
local function updateControls()
    if suspended or InCombatLockdown() then return end
    local hover = panel.dragging or panel:IsMouseOver() == true
    local db = addon.settings
    if panel.handle:IsShown() ~= hover then panel.handle:SetShown(hover) end
    local showCog = hover and db.trackerSettings
    if panel.cog:IsShown() ~= showCog then panel.cog:SetShown(showCog) end
end

local duration, stagger = .17, .05

-- Keep departing rows in the layout, but never in the actionable list.
local function syncRows(tasks, now, view, symbols)
    local stack = {}
    local delay = 0
    wipe(panel.rows)
    for i, task in ipairs(tasks) do
        local key = task.class or (task.personal and "fury" or "aura")
        local row = panel.byKey[key]
        if not row then
            row = rowFrame()
            row.progress = 0
            panel.byKey[key] = row
        end
        if not row.task then
            row.delay = row.progress == 0 and delay or 0
            delay = delay + stagger
            row:EnableMouse(true)
        end
        panel.rows[i], stack[i] = row, row
        draw(row, task, now, view, symbols)
    end
    delay = 0
    for i, row in ipairs(panel.stack) do
        if row.task and not tContains(panel.rows, row) then
            disarm(row)
            row.delay = delay
            if row.progress > 0 then delay = delay + stagger end
        end
        if not row.task and row.progress > 0 then
            table.insert(stack, math.min(i, #stack + 1), row)
        end
    end
    panel.stack = stack
end

-- Each row contributes its eased height and gap to every following offset.
local function layout(dt)
    local up = addon.settings.trackerUp
    local anchor = up and "BOTTOMLEFT" or "TOPLEFT"
    local offset = 28
    panel.animating = false
    for _, row in ipairs(panel.stack) do
        local elapsed = math.max(0, dt - row.delay)
        row.delay = math.max(0, row.delay - dt)
        local p = row.progress + (row.task and elapsed or -elapsed) / duration
        p = math.max(0, math.min(1, p))
        row.progress = p
        if p ~= (row.task and 1 or 0) then panel.animating = true end
        -- A quick move through the middle with a soft landing in either direction.
        local fraction = p < .5 and 4 * p ^ 3 or 1 - 4 * (1 - p) ^ 3
        row:ClearAllPoints()
        row:SetPoint(anchor, panel, anchor, 0, up and offset or -offset)
        row:SetShown(p > 0)
        if p > 0 then
            row:SetHeight(rowHeight * fraction)
            row.accent:SetHeight(rowHeight * fraction)
            row:SetAlpha(fraction)
        end
        offset = offset + (rowHeight + gap) * fraction
    end
    panel:SetHeight(math.max(28, offset - gap))
    panel:SetShown(#panel.rows > 0 or panel.animating)
end

local function refresh()
    if not enabled or suspended or InCombatLockdown() or panel.dragging then return end
    local view, now = addon.View(), GetTime()
    if view.demo then resetClicks() end
    if not allowed(view) then
        if panel:IsShown() then hidePanel() end
        return
    end
    local snapshot
    snapshot, panel.cache = addon.TrackBuffs(view, now, panel.cache)
    local tasks = addon.BuffReminders(snapshot)
    local symbols = not view.demo and #tasks > 0 and addon.SymbolCount()
    local db = addon.settings
    local anchor = db.trackerUp and "BOTTOMLEFT" or "TOPLEFT"
    local function place(frame, x)
        frame:ClearAllPoints()
        frame:SetPoint(anchor, panel, anchor, x, 0)
    end
    place(panel.handle, (width - panel.handle:GetWidth()) / 2)
    place(panel.cog, width - panel.cog:GetWidth() - 3)
    syncRows(tasks, now, view, symbols)
    layout(0)
    updateControls()
end

-- Wait until the frame boundary so the error and cast events can arrive
-- in either order, and never rebind the secure button inside its click.
local function finishClick()
    local attempt, reason = result or (failure and click), failure
    click, result, failure = nil, nil, nil
    if not attempt or suspended or InCombatLockdown() then return end
    if attempt == sent then sent = nil end
    local row = attempt.row
    if not row.task or row.reason or row.member.id ~= attempt.member.id
        or row.task.spell ~= attempt.assignment then return end
    if attempt.success then
        if row.task.queue then row.task.queue[1].failure = nil end
    elseif reason ~= false then
        addon.RotateCastTarget(row.task, reason or "Cast failed")
    end
    refresh()
end

local function shortcut(title, action)
    local button = CreateFrame("Button", nil, panel)
    button:SetSize(26, 26)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("CENTER")
    button.icon:SetSize(21, 21)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.tip = title
    UI.Hover(button)
    button:SetScript("OnClick", function()
        GameTooltip:Hide()
        if not InCombatLockdown() then action() end
    end)
    return button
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
    panel.rows, panel.cache, panel.byKey, panel.stack = {}, {}, {}, {}
    position(panel)
    panel.cog = shortcut("Open Assignments", function() UI.Open("assignments") end)
    -- The unframed gear occupies only the center half of the atlas.
    panel.cog.icon:SetAtlas("GM-icon-settings")
    panel.cog.icon:SetSize(42, 42)
    panel.cog.icon:SetVertexColor(1, .82, .32)

    local handle = CreateFrame("Button", nil, panel)
    panel.handle = handle
    handle:SetSize(48, 26)
    for y = -3, 3, 6 do
        local ridge = handle:CreateTexture(nil, "ARTWORK")
        ridge:SetTexture(rowTexture)
        ridge:SetSize(22, 3)
        ridge:SetPoint("CENTER", 0, y)
        ridge:SetGradient("VERTICAL", CreateColor(.47, .32, .16, 1), CreateColor(1, .83, .49, 1))
    end
    local highlight = handle:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetTexture(rowTexture)
    highlight:SetSize(34, 17)
    highlight:SetPoint("CENTER")
    highlight:SetVertexColor(1, .83, .49, .15)
    handle.tip = "Drag to move tracker"
    UI.Hover(handle)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        if InCombatLockdown() then return end
        GameTooltip:Hide()
        panel.dragging = true
        panel:StartMoving()
    end)
    handle:SetScript("OnDragStop", stopDrag)
    panel:SetScript("OnUpdate", function(self, dt)
        if click or result or failure ~= nil then finishClick() end
        if self.animating and not self.dragging and not suspended and not InCombatLockdown() then
            layout(dt or 0)
        end
        updateControls()
    end)

    driver = CreateFrame("Frame")
    driver:SetScript("OnEvent", function(_, event, ...)
        if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_UPDATE_RESTING" then return refresh() end
        if event ~= "PLAYER_REGEN_DISABLED" and event ~= "PLAYER_REGEN_ENABLED" then
            return castEvent(event, ...)
        end
        resetClicks()
        suspended = event == "PLAYER_REGEN_DISABLED"
        if not suspended and not InCombatLockdown() then
            stopDrag()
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

function UI.ApplyTrackerSettings()
    if InCombatLockdown() then return end
    if panel then stopDrag() end
    local db = addon.settings
    enabled = db.trackerEnabled
    if enabled then
        if not panel then create() end
        position(panel)
        suspended = false
        driver.elapsed = 0
        driver:RegisterEvent("PLAYER_REGEN_DISABLED")
        driver:RegisterEvent("PLAYER_REGEN_ENABLED")
        driver:RegisterEvent("BAG_UPDATE_DELAYED")
        driver:RegisterEvent("PLAYER_UPDATE_RESTING")
        driver:RegisterEvent("UI_ERROR_MESSAGE")
        driver:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
        driver:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
        driver:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        driver:Show()
        refresh()
    elseif panel then
        driver:UnregisterAllEvents()
        driver:Hide()
        panel.cache = {}
        hidePanel()
    end
    UI.SyncSettings()
end

function UI.InitTracker()
    if addon.settings.trackerEnabled then UI.ApplyTrackerSettings() end
end

function UI.TrackerCommand(arg)
    if InCombatLockdown() or suspended and enabled then
        return addon.Print("Change the tracker out of combat.")
    end
    if arg == "reset" then
        addon.settings.trackerX, addon.settings.trackerY = nil, nil
        if panel then position(panel) end
    elseif arg == "" or arg == "on" or arg == "off" then
        local on = arg == "on" or (arg == "" and not enabled)
        addon.settings.trackerEnabled = on
        UI.ApplyTrackerSettings()
        addon.Print(on and "Buff reminders on. Hover and drag the center handle to reposition."
            or "Buff reminders off.")
    else
        addon.Print("Usage: /bpp tracker on|off|reset")
    end
end

function UI.RefreshTracker()
    if enabled then refresh() else UI.InitTracker() end
end
