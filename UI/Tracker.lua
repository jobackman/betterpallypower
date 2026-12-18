local _, addon = ...
local UI = addon.UI
local panel
local width, rowHeight, maxRows = 388, 38, 12
local buffX, coverageX = 184, 209
local colors = {
    active = "8fe078", expiring = "ffd100", missing = "ff765e", unknown = "c1b4e2",
    offline = "aaaaaa", dead = "aaaaaa", outOfRange = "aaaaaa", unassigned = "aaaaaa",
}
local labels = {
    active = "Active", expiring = "Expiring", missing = "Missing", unknown = "Unknown",
    offline = "Offline", dead = "Dead", outOfRange = "Out of range", unassigned = "Unassigned",
}
local statuses = { "active", "expiring", "missing", "unknown", "offline", "dead", "outOfRange", "unassigned" }

local function color(text, status)
    return "|cff" .. colors[status] .. text .. "|r"
end

local function timeLeft(expiry, now)
    local seconds = math.max(0, math.ceil(expiry - now))
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function describe(buff, now)
    local text = color(labels[buff.status], buff.status)
    if buff.expiresAt and buff.expiresAt > 0 then
        return text .. "  " .. timeLeft(buff.expiresAt, now)
    elseif buff.lastExpiresAt then
        local last = buff.lastExpiresAt > now and ("last seen ~" .. timeLeft(buff.lastExpiresAt, now))
            or "last seen timer elapsed"
        return text .. "  " .. last
    end
    return text
end

local function label(parent, font, point, x, y, limit)
    local text = UI.Label(parent, font, point, x, y)
    if limit then
        text:SetWidth(limit)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
    end
    return text
end

local function buffIcon(parent, x, y)
    local cell = UI.Icon(parent, x, y, 23)
    cell.timer = UI.Label(cell, "NumberFontNormal", "BOTTOM", 0, -11)
    cell.mark = UI.Label(cell, "GameFontNormal", "TOPRIGHT", 6, 3, "*")
    cell.empty = UI.Label(cell, "GameFontDisable", "CENTER", 0, 0, "-")
    return cell
end

local function drawBuff(cell, spell, expiry, now, muted, expiring, override)
    local texture, name = UI.Spell(spell)
    local timed = texture and expiry and expiry > 0
    cell.icon:SetTexture(texture)
    cell.icon:SetDesaturated(not not muted)
    cell.edge:SetShown(texture ~= nil)
    cell.empty:SetShown(texture == nil)
    cell.mark:SetShown(not not override)
    cell.timer:SetText(timed and timeLeft(expiry, now) or "")
    cell.timer:SetTextColor(1, expiring and 0.62 or 0.82, 0)
    return name
end

local function makeRow(frame, index)
    local row = CreateFrame("Button", nil, frame.Inset)
    row:SetPoint("TOPLEFT", 5, -31 - (index - 1) * rowHeight)
    row:SetSize(width - 20, rowHeight)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.tint = UI.Fill(row, 0.8, 0.77, 0.72, 0.06)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 7, 0)
    row.name = label(row, "GameFontNormal", "LEFT", 34, 0, 111)
    row.expand = row:CreateTexture(nil, "ARTWORK")
    row.expand:SetSize(14, 14)
    row.expand:SetPoint("LEFT", 145, 0)
    row.buff = buffIcon(row, buffX, -2)
    row.buff:EnableMouse(false) -- the entire class row is one expand target
    row.coverage = label(row, "GameFontHighlightSmall", "LEFT", coverageX, 0, 150)
    row.summary = label(row, "GameFontHighlightSmall", "LEFT", coverageX, -8, 150)
    UI.Hover(row)
    return row
end

local render

local function classRow(row, frame, group)
    local className = LOCALIZED_CLASS_NAMES_MALE[group.class]
    local counts = group.counts
    local hasOverrides
    for _, target in ipairs(group.targets) do
        if target.override then hasOverrides = true break end
    end
    local spell = drawBuff(row.buff, group.spell, group.nextExpiry, frame.now,
        group.active == 0, counts.expiring ~= nil, hasOverrides)
    if not group.spell and hasOverrides then spell = "Player overrides" end
    row.tint:Show()
    row.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
    row.icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[group.class]))
    row.expand:SetTexture(frame.expanded == group.class and "Interface\\Buttons\\UI-MinusButton-Up"
        or "Interface\\Buttons\\UI-PlusButton-Up")
    row.expand:Show()
    row.name:SetPoint("LEFT", 34, 0)
    row.name:SetText(className)
    local coverage = group.assigned > 0 and ("%d/%d active"):format(group.active, group.assigned) or "No assignment"
    local status = counts.missing and "missing" or counts.unknown and "unknown" or counts.expiring and "expiring"
    row.coverage:SetText(status and color(coverage, status) or coverage)
    local notes = {}
    local function note(count, text)
        if count and count > 0 and #notes < 2 then notes[#notes + 1] = count .. " " .. text end
    end
    note(counts.missing, "missing")
    note(counts.expiring, "expiring")
    note(counts.unknown, "unknown")
    note((counts.offline or 0) + (counts.dead or 0) + (counts.outOfRange or 0), "unavailable")
    row.coverage:SetPoint("LEFT", coverageX, #notes > 0 and 6 or 0)
    row.summary:SetText(table.concat(notes, "  •  "))
    local detail = {}
    for _, key in ipairs(statuses) do
        if counts[key] then detail[#detail + 1] = ("%s: %d"):format(labels[key], counts[key]) end
    end
    if group.nextExpiry then
        detail[#detail + 1] = "\nNext class expiry: " .. timeLeft(group.nextExpiry, frame.now)
    end
    if hasOverrides then detail[#detail + 1] = "* Includes player overrides." end
    row.tip = className .. " - " .. spell
    row.detail = table.concat(detail, "\n") .. "\n\nClick to show or hide players."
    row:SetScript("OnClick", function()
        if frame.expanded == group.class then frame.expanded = nil else frame.expanded = group.class end
        render(frame)
    end)
end

local function playerRow(row, frame, target)
    local buff = target.buff
    local active = buff.status == "active" or buff.status == "expiring"
    local spell = drawBuff(row.buff, target.spell, buff.expiresAt, frame.now,
        not active, buff.status == "expiring", target.override)
    row.tint:Hide()
    row.icon:SetTexture(nil)
    row.expand:Hide()
    row.name:SetPoint("LEFT", 44, 0)
    row.name:SetText("|cffffffff" .. target.name .. "|r")
    row.coverage:SetPoint("LEFT", coverageX, 0)
    row.coverage:SetText(color(labels[buff.status], buff.status))
    row.summary:SetText("")
    row.tip = target.name
    row.detail = spell .. (target.override and " (override)" or "") .. "\n" .. describe(buff, frame.now)
    row:SetScript("OnClick", nil)
end

render = function(frame)
    local snapshot, entries = frame.snapshot, {}
    local expanded
    for _, group in ipairs(snapshot.classes) do
        entries[#entries + 1] = { group = group }
        if frame.expanded == group.class then
            expanded = true
            for _, target in ipairs(group.targets) do entries[#entries + 1] = { target = target } end
        end
    end
    if not expanded then frame.expanded = nil end
    local visible = math.min(maxRows, #entries)
    frame.offset = math.max(0, math.min(frame.offset, #entries - visible))
    frame:SetHeight(130 + math.max(visible, 1) * rowHeight)
    for i = 1, visible do
        local entry = entries[frame.offset + i]
        local row = frame.rows[i] or makeRow(frame, i)
        frame.rows[i] = row
        if entry.group then classRow(row, frame, entry.group) else playerRow(row, frame, entry.target) end
        row:Show()
    end
    for i = visible + 1, #frame.rows do frame.rows[i]:Hide() end

    local aura = snapshot.auraBuff
    local active = aura and (aura.status == "active" or aura.status == "expiring")
    frame.auraIcon.tip = drawBuff(frame.auraIcon, snapshot.aura, aura and aura.expiresAt, frame.now,
        not active, aura and aura.status == "expiring")
    frame.auraIcon.detail = aura and describe(aura, frame.now) or "No aura assigned."
    frame.auraIcon:SetShown(not not snapshot.isPaladin)
    frame.aura:SetText(snapshot.isPaladin and "Your aura" or "Your assignments")
    frame.auraState:SetText(aura and color(labels[aura.status], aura.status)
        or snapshot.isPaladin and "Unassigned" or "")
    frame.empty:SetShown(visible == 0)
    frame.footer:SetText(#entries > maxRows and ("Scroll: %d–%d of %d"):format(
        frame.offset + 1, frame.offset + visible, #entries) or "Click a class to see individual buffs.")
end

local function refresh(frame)
    local view = addon.View()
    if frame.demo ~= view.demo then frame.expanded, frame.offset = nil, 0 end
    frame.demo = view.demo
    frame.mode:SetText(view.demo and "Demo raid" or "Live group")
    frame.now = GetTime()
    frame.snapshot, frame.cache = addon.TrackBuffs(view, frame.now, frame.cache)
    render(frame)
end

local function create()
    local frame = UI.Window("BetterPallyPowerTracker", "Better PallyPower — Buffs", width, 240)
    local backing = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    backing:SetPoint("TOPLEFT", 5, -4)
    backing:SetPoint("BOTTOMRIGHT", -5, 4)
    backing:SetColorTexture(0.055, 0.05, 0.045, 1)
    frame:SetToplevel(true)
    frame.rows, frame.cache, frame.offset = {}, {}, 0
    frame.auraIcon = buffIcon(frame, 79, -30)
    frame.aura = label(frame, "GameFontNormal", "TOPLEFT", 98, -31)
    frame.auraState = label(frame, "GameFontHighlightSmall", "TOPLEFT", 98, -47)
    frame.mode = label(frame, "GameFontNormal", "TOPRIGHT", -20, -34)
    label(frame.Inset, "GameFontNormalSmall", "TOPLEFT", 39, -11):SetText("Class / Player")
    label(frame.Inset, "GameFontNormalSmall", "TOP", 0, -11):SetText("Buff")
    label(frame.Inset, "GameFontNormalSmall", "TOPLEFT", coverageX + 5, -11):SetText("Coverage")
    frame.empty = UI.Label(frame.Inset, "GameFontHighlight", "TOP", 0, -40, "Only paladins have personal buff assignments.")
    frame.footer = label(frame, "GameFontHighlightSmall", "BOTTOMLEFT", 17, 12)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(self, delta)
        self.offset = self.offset - delta
        render(self)
    end)
    frame:HookScript("OnHide", function() GameTooltip:Hide() end)
    -- Avoid a permanent roster-wide aura scan when the tracker is hidden.
    frame:SetScript("OnUpdate", function(self, dt)
        self.elapsed = (self.elapsed or 0) + dt
        if self.elapsed >= 1 then
            self.elapsed = 0
            refresh(self)
        end
    end)
    return frame
end

function UI.ToggleTracker()
    panel = panel or create()
    if panel:IsShown() then
        panel:Hide()
    else
        panel.elapsed = 0
        refresh(panel)
        panel:Show()
        panel:Raise()
    end
end

function UI.RefreshTracker()
    -- Demo edits and mode changes are immediate. Live updates are picked up
    -- on the next tick rather than scanning the raid for every sync packet.
    if panel and panel:IsShown() and (addon.demo or panel.demo) then refresh(panel) end
end
