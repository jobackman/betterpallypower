local _, addon = ...
local UI = addon.UI
local panel, driver
local enabled, moving, suspended, wasDemo
local width, rowHeight, limit = 214, 26, 4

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

local function place(row, index)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -(index - 1) * rowHeight)
end

local function rowFrame()
    local row = CreateFrame("Frame", nil, panel)
    row:SetSize(width, rowHeight)
    UI.Fill(row, 0, 0, 0, 0.26)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 4, 0)
    row.icon:SetTexCoord(0.055, 0.945, 0.055, 0.945)
    row.label = UI.Label(row, "GameFontHighlight", "LEFT", 30, 0)
    row.label:SetWidth(92)
    row.label:SetWordWrap(false)
    row.label:SetJustifyH("LEFT")
    row.status = UI.Label(row, "GameFontHighlightSmall", "RIGHT", -5, 0)
    for _, label in ipairs({ row.label, row.status }) do
        label:SetShadowColor(0, 0, 0, 1)
        label:SetShadowOffset(1, -1)
    end
    UI.Hover(row)
    row:SetMouseClickEnabled(false)
    return row
end

local function title(task)
    return task.class and LOCALIZED_CLASS_NAMES_MALE[task.class] or "Your aura"
end

local function taskDetails(task, now)
    local entries = {}
    local function add(label, targets)
        for _, target in ipairs(targets) do
            local timer = target.buff.expiresAt and (" (" .. timeLeft(target.buff.expiresAt, now) .. ")") or ""
            entries[#entries + 1] = label .. ": " .. target.name .. timer
        end
    end
    add("Missing", task.missing)
    add("Expiring", task.expiring)
    return table.concat(entries, "\n")
end

local function drawTask(row, task, now)
    local texture, spell = UI.Spell(task.spell)
    local label = title(task)
    row.icon:SetTexture(texture)
    row.label:SetText(label)
    local missing, expiring = #task.missing, #task.expiring
    if not task.class then
        row.status:SetText("|cffff8b73Switch aura|r")
    elseif missing > 0 then
        row.status:SetText(("|cffff8b73%d missing|r"):format(missing))
    else
        row.status:SetText(("|cffffd100%d due · %s|r"):format(expiring, timeLeft(task.nextExpiry, now)))
    end
    row.tip = label .. " — " .. spell
    row.detail = taskDetails(task, now)
end

local function updateTooltip(row)
    if GameTooltip:IsOwned(row) then row:GetScript("OnEnter")(row) end
end

local function conceal(frame)
    if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
    frame:Hide()
end

local function render(tasks, now)
    local visible = math.min(#tasks, limit)
    local overflow = #tasks > visible
    local offset = moving and 1 or 0
    panel.handle:SetShown(not not moving)
    panel:SetHeight(math.max(1, visible + (overflow and 1 or 0) + offset) * rowHeight)
    for i = 1, visible do
        local row = panel.rows[i] or rowFrame()
        panel.rows[i] = row
        place(row, i + offset)
        drawTask(row, tasks[i], now)
        row:Show()
        updateTooltip(row)
    end
    for i = visible + 1, #panel.rows do conceal(panel.rows[i]) end

    local more = panel.more
    if overflow then
        place(more, visible + offset + 1)
        local details = {}
        for i = visible + 1, #tasks do
            local task = tasks[i]
            local _, spell = UI.Spell(task.spell)
            details[#details + 1] = title(task) .. " — " .. spell .. "\n" .. taskDetails(task, now)
        end
        more.tip = ("%d more reminders"):format(#tasks - visible)
        more.detail = table.concat(details, "\n\n")
        more.label:SetText("+" .. more.tip)
        more:Show()
        updateTooltip(more)
    else
        conceal(more)
    end
    panel:SetShown(visible > 0 or moving == true)
end

local function refresh()
    if not enabled or suspended then return end
    local view = addon.View()
    wasDemo = view.demo
    local now = GetTime()
    local snapshot
    snapshot, panel.cache = addon.TrackBuffs(view, now, panel.cache)
    render(addon.BuffReminders(snapshot), now)
end

local function hidePanel()
    for _, row in ipairs(panel.rows) do conceal(row) end
    conceal(panel.more)
    panel:Hide()
end

local function create()
    panel = CreateFrame("Frame", "BetterPallyPowerTracker", UIParent)
    panel:SetSize(width, rowHeight)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:Hide()
    panel.rows, panel.cache = {}, {}
    position(panel)
    panel.more = rowFrame()
    panel.more.label:SetPoint("LEFT", 6, 0)
    panel.more.label:SetWidth(width - 12)
    panel.more:Hide()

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
        suspended = event == "PLAYER_REGEN_DISABLED"
        if suspended then
            stopDrag()
            moving = false
            hidePanel()
        else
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
        driver:Show()
        refresh()
    elseif panel then
        stopDrag()
        moving = false
        driver:UnregisterAllEvents()
        driver:Hide()
        panel.cache = {}
        hidePanel()
    end
end

function UI.InitTracker()
    if addon.settings.trackerEnabled == true then setEnabled(true) end
end

function UI.ToggleTracker()
    UI.TrackerCommand("")
end

function UI.TrackerCommand(arg)
    if arg == "move" then
        if InCombatLockdown() or suspended and enabled then return addon.Print("Move the tracker out of combat.") end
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
    -- Update demo edits immediately. Live sync bursts can wait for the next
    -- tick, which runs even when a clear overlay has hidden itself.
    if enabled and not suspended and (addon.demo or wasDemo) then refresh() end
end
