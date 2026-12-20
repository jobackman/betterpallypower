local _, addon = ...
local UI = addon.UI
local panel
local width, rowHeight, maxRows = 670, 48, 8
local auraX, firstClassX, pitch = 183, 241, 48

local function classX(index)
    return firstClassX + (index - 1) * pitch
end

local function makeRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", 0, -49 - (index - 1) * rowHeight)
    row:SetSize(width - 10, rowHeight)
    row.tint = UI.Fill(row, 0, 0, 0, 0)
    row.tint:ClearAllPoints()
    row.tint:SetPoint("TOPLEFT", 5, 0)
    row.tint:SetPoint("BOTTOMRIGHT", -5, 0)
    row.name = UI.Label(row, "GameFontNormal", "LEFT", 19, 7)
    row.name:SetWidth(135)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.name:SetTextColor(0.96, 0.55, 0.73)
    row.role = UI.Label(row, "GameFontHighlightSmall", "LEFT", 19, -9)
    row.aura = UI.AssignmentCell(row, auraX, "AURA")
    row.cells = {}
    for i = 1, #addon.classes do
        local cell = UI.AssignmentCell(row, classX(i), addon.classes[i])
        cell.count = UI.Label(cell, "NumberFontNormal", "BOTTOMRIGHT", 3, -2)
        row.cells[i] = cell
    end
    UI.Hover(row)
    return row
end

local function warn(frame, detail, heading, body)
    frame.warning:SetShown(body ~= nil)
    if not body then return detail end
    return detail .. "\n\n|cffffd100" .. heading .. "|r\n" .. body
end

local function spellCell(cell, key, detail)
    local row = cell:GetParent()
    cell.caster, cell.roster = row.caster, row.roster
    local plan = panel.plan
    cell.value, cell.plan = key, plan
    cell.locked = row.locked or (plan and (plan.applying or not plan.capabilities[row.caster]))
    local changes = plan and plan.changes[row.caster]
    local change = changes and changes[cell.key]
    if change then
        local _, old = UI.Spell(change.old)
        detail = detail .. "\n\n|cffffd100" .. (key and "Replaces: " or "Clears: ") .. old .. "|r"
        if not cell.proposal then
            local glow = cell:CreateTexture(nil, "BACKGROUND", nil, -1)
            glow:SetPoint("CENTER")
            glow:SetSize(38, 38)
            glow:SetColorTexture(1, .77, .12, .9)
            cell.proposal = glow
        end
    end
    if cell.proposal then cell.proposal:SetShown(change ~= nil) end
    if row.locked then
        detail = detail .. "\n\n|cffaaaaaaRead only: " .. row.locked .. "|r"
    elseif plan and plan.applying then
        detail = detail .. "\nAuto Assign is applying"
    elseif cell.locked then
        detail = detail .. "\nRead only in this draft"
    else
        if plan then detail = detail .. "\nAuto Assign draft — changes wait for Apply" end
        detail = detail .. "\n\n|cffffd100Click to choose" ..
            (key and "  •  Right-click to clear" or "") .. "\nScroll to cycle|r"
    end
    local texture, name = UI.Spell(key)
    cell.tip, cell.detail = name, detail
    cell.icon:SetTexture(texture)
    cell.edge:SetShown(texture ~= nil or change ~= nil)
    if not texture and not cell.empty then
        cell.empty = UI.Label(cell, "GameFontDisable", "CENTER", 0, 0, "-")
    end
    if cell.empty then
        cell.empty:SetText(change and "|cffff7777X|r" or "-")
        cell.empty:SetShown(not texture)
    end
end

local roles = { TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage" }

local function drawRow(row, player, assignment, index, roster, warnings)
    row:Show()
    row.caster, row.roster = player.id, roster
    row.locked = not addon.demo and addon.EditBlock(player) or nil
    row.name:SetText(player.name)
    local role = player.leader and "Leader" or player.assistant and "Assistant" or ""
    if player.isPlayer then
        row.tint:SetColorTexture(0.78, 0.53, 0.09, 0.095)
        role = role == "" and "You" or "You  -  " .. role
        row.role:SetTextColor(1, 0.82, 0)
    else
        row.tint:SetColorTexture(0.8, 0.77, 0.72, index % 2 == 0 and 0.035 or 0)
        row.role:SetTextColor(0.78, 0.78, 0.78)
    end
    if row.locked then
        role = role == "" and "Read only" or role .. "  -  Read only"
    end
    row.role:SetText(role ~= "" and role or roles[player.role] or "Paladin")
    row.tip = player.name
    row.detail = assignment and "Hover over an icon to inspect its assignment." or "No assignments received."
    local overlapping = warnings.auras[player.id]
    local auraWarning
    if overlapping then
        local scope = roster.kind == "raid" and ("raid subgroup %d"):format(player.subgroup) or "this party"
        auraWarning = "Also assigned in " .. scope .. ": " .. table.concat(overlapping, ", ")
    end
    local auraDetail = warn(row.aura, player.name .. " - Aura", "Overlapping aura", auraWarning)
    spellCell(row.aura, assignment and assignment.aura, auraDetail)
    local exceptions = {}
    if assignment then
        for id, blessing in pairs(assignment.overrides) do
            local target = roster.byID[id]
            if target then
                local _, name = UI.Spell(blessing)
                local list = exceptions[target.class] or {}
                list[#list + 1] = target.name .. ": " .. name
                exceptions[target.class] = list
            end
        end
    end
    local duplicates = warnings.blessings[player.id] or {}
    for i, class in ipairs(addon.classes) do
        local key = assignment and assignment.classes[class]
        local detail = player.name .. " - " .. LOCALIZED_CLASS_NAMES_MALE[class]
        local list = exceptions[class]
        if list then
            table.sort(list)
            detail = detail .. "\n\n|cffffd100Player overrides|r\n" .. table.concat(list, "\n")
        end
        local conflicts
        if duplicates[class] then
            conflicts = {}
            for _, blessing in ipairs(addon.blessings) do
                local targets = duplicates[class][blessing]
                if targets then
                    local _, name = UI.Spell(blessing)
                    conflicts[#conflicts + 1] = name .. ": " .. table.concat(targets, ", ")
                end
            end
        end
        detail = warn(row.cells[i], detail, "Overlapping blessings",
            conflicts and table.concat(conflicts, "\n"))
        spellCell(row.cells[i], key, detail)
        row.cells[i].count:SetText(list and #list or "")
    end
end

local function updateCooldown(frame)
    local button = frame.refresh
    local remaining = frame.canRefresh and addon.RefreshRemaining() or 0
    button:SetEnabled(frame.canRefresh and remaining == 0)
    button:SetText(remaining > 0 and ("Refresh (%d)"):format(remaining) or "Refresh")
end

local function updateFreeAssignment(frame)
    local box = frame.free
    local pp, player = addon.Partner(), addon.live.roster.player
    local checked = addon.settings.free
    if pp then checked = pp.opt.freeassign end
    box:SetChecked(checked == true)
    box:SetShown(not frame.onSettings)
    local reason
    if addon.demo then reason = "Demo mode."
    elseif not player or player.class ~= "PALADIN" then reason = "Only available to paladins."
    elseif InCombatLockdown() then reason = "Change this out of combat."
    elseif frame.plan then reason = "Finish or cancel Auto Assign first."
    elseif not pp and not addon.LocalOnly() then reason = addon.SendBlock() end
    box:SetEnabled(not reason)
    box.detail = "Allow non-leaders to edit your assignments."
        .. (reason and "\n\n" .. reason or "")
end

local function showOverrides(hover)
    GameTooltip:SetOwner(hover, "ANCHOR_RIGHT")
    GameTooltip:SetText(hover.tip)
    GameTooltip:AddLine(hover.detail, 1, 1, 1)
    GameTooltip:Show()
end

local function hideOverrides(hover)
    if GameTooltip:IsOwned(hover) then GameTooltip:Hide() end
end

local function overrideSummary(roster, assignments)
    local count, groups = 0, {}
    for _, paladin in ipairs(roster.paladins) do
        local assignment = assignments[paladin.id]
        local lines = {}
        for id, blessing in pairs(assignment and assignment.overrides or {}) do
            local target = roster.byID[id]
            if target then
                local _, name = UI.Spell(blessing)
                lines[#lines + 1] = target.name .. ": " .. name
            end
        end
        if #lines > 0 then
            table.sort(lines)
            count = count + #lines
            groups[#groups + 1] = "|cffffd100" .. paladin.name .. "|r\n" .. table.concat(lines, "\n")
        end
    end
    return count, count > 0 and table.concat(groups, "\n\n") or "No player overrides."
end

local function refresh(frame)
    local view = addon.View()
    local plan = frame.plan
    if plan and (plan.roster ~= view.roster or plan.demo ~= view.demo) then
        addon.Print(("Auto Assign stopped: roster changed (%d applied)."):format(plan.done))
        UI.CloseMenu()
        frame.plan, plan = nil, nil
    end
    if plan then view = plan end
    local roster = view.roster
    local count = #roster.paladins
    local visible = math.min(count, maxRows)
    frame.offset = math.min(frame.offset, count - visible)
    local settings = frame.onSettings
    frame:SetHeight(settings and 603 or 158 + math.max(visible, 1) * rowHeight)
    frame.summary:SetText(("%s  |  %d %s  |  %d %s"):format(
        roster.kind == "raid" and "Raid" or roster.kind == "party" and "Party" or "Solo",
        #roster.members, #roster.members == 1 and "player" or "players",
        count, count == 1 and "paladin" or "paladins"))
    local mode = view.demo and "Demo raid" or addon.Partner() and "PallyPower"
        or addon.LocalOnly() and "Local only" or addon.SendBlock() and "Receive only" or "Group sync"
    if plan then
        mode = (view.demo and "Demo" or "Auto Assign") .. (plan.applying and " — Applying" or " — Edit Draft")
    end
    frame.mode:SetText(mode)
    frame.auto:SetShown(not settings and not plan)
    frame.refresh:SetShown(not settings and not plan)
    frame.preview:SetShown(not plan)
    frame.info:SetPoint("BOTTOMLEFT", plan and 17 or 115, 12)
    frame.overrideHover:SetShown(not settings and not plan)
    frame.apply:SetShown(not settings and plan ~= nil)
    frame.cancel:SetShown(not settings and plan ~= nil)
    frame.preview:SetText(view.demo and "Exit Demo" or "Demo")
    frame.canRefresh = not view.demo and roster.kind ~= "solo" and
        (addon.Partner() ~= nil or not addon.SendBlock())
    updateCooldown(frame)
    updateFreeAssignment(frame)

    if settings then
        frame.info:SetText(plan and "Return to Assignments to review Auto Assign."
            or view.demo and "Demo raid active. Tracker changes are visible immediately."
            or "Settings are saved automatically.")
        return
    end

    local warnings = addon.AssignmentWarnings(roster, view.assignments)
    local counts = {}
    for _, member in ipairs(roster.members) do
        counts[member.class] = (counts[member.class] or 0) + 1
    end
    for i, class in ipairs(addon.classes) do
        local header = frame.headers[i]
        header.count:SetText(counts[class] or "")
        header:SetAlpha(counts[class] and 1 or 0.45)
        header.detail = ("Group members: %d"):format(counts[class] or 0)
        local missing = count > 0 and warnings.missing[class] or nil
        header.detail = warn(header, header.detail, "No blessing assigned",
            missing and ("%d of %d: %s"):format(#missing, counts[class], table.concat(missing, ", ")))
        if counts[class] and not plan then header.detail = header.detail .. "\nClick to manage player overrides." end
    end
    for i = 1, visible do
        local row = frame.rows[i] or makeRow(frame.matrix, i)
        frame.rows[i] = row
        local player = roster.paladins[i + frame.offset]
        drawRow(row, player, view.assignments[player.id], i, roster, warnings)
    end
    for i = visible + 1, #frame.rows do frame.rows[i]:Hide() end
    frame.empty:SetShown(count == 0)
    local status = ""
    if plan then
        frame.apply:SetEnabled(not plan.applying and #plan.edits > 0)
        frame.cancel:SetText(plan.applying and "Stop" or "Cancel")
        frame.apply:SetText(plan.applying and ("%d / %d"):format(plan.done, #plan.edits) or "Apply")
        status = #plan.edits == 0 and "No changes to apply"
            or ("%d changes in gold  •  X = clear"):format(#plan.edits)
        if plan.missing > 0 then status = status .. ("  •  %d missing reports"):format(plan.missing) end
    else
        local overrides, detail = overrideSummary(roster, view.assignments)
        local summary = ("Overrides: %d"):format(overrides)
        local hover = frame.overrideHover
        local changed = hover.detail ~= detail or hover.tip ~= summary
        hover.tip, hover.detail = summary, detail
        hover.label:SetText(summary)
        if changed and GameTooltip:IsOwned(hover) then showOverrides(hover) end
        if count > maxRows then
            status = ("Rows %d-%d/%d"):format(frame.offset + 1, frame.offset + visible, count)
        end
    end
    frame.info:SetText(status)
end

local function cancel(frame)
    UI.CloseMenu()
    local plan = frame.plan
    frame.plan = nil
    if plan and plan.applying then
        addon.Print(("Auto Assign stopped. %d of %d changes applied."):format(plan.done, #plan.edits))
    end
end

local function apply(frame, plan)
    if not plan or frame.plan ~= plan then return end
    plan.applying = true
    local finished, reason = addon.ApplyAutoStep(plan)
    if finished == false then
        C_Timer.After(.3, function() apply(frame, plan) end)
    elseif finished then
        frame.plan = nil
        addon.Print(("Applied %d changes%s."):format(plan.done, plan.demo and " in demo only" or ""))
    else
        cancel(frame)
        addon.Print(reason)
    end
    UI.Refresh()
end

local function create()
    local frame = UI.Window("BetterPallyPowerFrame", "Better PallyPower", width, 350)
    frame.offset, frame.rows, frame.headers = 0, {}, {}
    local function sideTab(title, action)
        local tab = CreateFrame("Button", nil, frame, "LargeSideTabButtonTemplate")
        tab.tooltipText = title
        tab:SetFillToInterior(true)
        tab:SetScript("OnClick", action)
        return tab
    end
    frame.assignments = sideTab("Assignments", function() UI.Open("assignments") end)
    frame.assignments.Icon:SetTexture(626003)
    frame.assignments:SetPoint("TOPLEFT", frame, "TOPRIGHT", 1, -57)
    frame.settings = sideTab("Settings", UI.OpenSettings)
    frame.settings.Icon:SetAtlas("GM-icon-settings")
    frame.settings.Icon:SetVertexColor(1, .82, .32)
    frame.settings:SetPoint("TOPLEFT", frame.assignments, "BOTTOMLEFT", 0, -2)
    frame:SetClampRectInsets(0, frame.assignments:GetWidth(), 0, 0)
    frame.summary = UI.Label(frame, "GameFontNormal", "TOPLEFT", 68, -34)
    frame.mode = UI.Label(frame, "GameFontNormal", "TOPRIGHT", -20, -34)
    local free = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    frame.free = free
    free:SetSize(28, 28)
    free.Text:SetText("Free Assignment")
    free.Text:SetFontObject(GameFontHighlight)
    free:SetHitRectInsets(0, -free.Text:GetStringWidth(), 0, 0)
    free:SetMotionScriptsWhileDisabled(true)
    free.tip = "Free Assignment"
    UI.Hover(free)
    free:SetScript("OnClick", function(self)
        local checked = self:GetChecked()
        updateFreeAssignment(frame)
        if not self:IsEnabled() then return end
        local _, message = addon.EditCommand("free", checked and "on" or "off")
        addon.Print(message)
        refresh(frame)
    end)
    frame.settingsPage = UI.AttachSettings(frame.Inset)
    local inset = CreateFrame("Frame", nil, frame.Inset)
    inset:SetAllPoints()
    frame.matrix = inset
    UI.Label(inset, "GameFontNormal", "TOPLEFT", 19, -20, "Paladin")
    UI.Label(inset, "GameFontNormal", "TOP", auraX - (width - 10) / 2, -20, "Aura")
    local divider = inset:CreateTexture(nil, "BORDER")
    divider:SetPoint("TOPLEFT", 213, -10)
    divider:SetPoint("BOTTOMLEFT", 213, 10)
    divider:SetWidth(1)
    divider:SetColorTexture(0.64, 0.47, 0.22, 0.45)
    for i, class in ipairs(addon.classes) do
        local header = UI.Icon(inset, classX(i), -11, 30)
        header.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        header.icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[class]))
        header.class = class
        header.warning = UI.WarningBadge(header)
        header.tip = LOCALIZED_CLASS_NAMES_MALE[class]
        header:SetScript("OnClick", function(self) if not frame.plan then UI.ChooseTarget(self) end end)
        header:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        header.count = UI.Label(header, "NumberFontNormal", "BOTTOMRIGHT", 3, -2)
        frame.headers[i] = header
    end
    frame.empty = UI.Label(inset, "GameFontHighlight", "TOP", 0, -68, "No paladins in your group.")
    frame.info = UI.Label(frame, "GameFontHighlight", "BOTTOMLEFT", 115, 12)
    frame.overrideHover = CreateFrame("Frame", nil, frame)
    frame.overrideHover.label = UI.Label(frame.overrideHover, "GameFontHighlight", "CENTER", 0, 0)
    frame.overrideHover:SetPoint("TOP", 0, -31)
    frame.overrideHover:SetSize(110, 20)
    frame.overrideHover:EnableMouse(true)
    frame.overrideHover:SetScript("OnEnter", showOverrides)
    frame.overrideHover:SetScript("OnLeave", hideOverrides)
    frame.overrideHover:SetScript("OnHide", hideOverrides)
    frame.preview = UI.Button(frame, 92, "Demo", function() SlashCmdList.BETTERPALLYPOWER("demo") end)
    frame.preview:SetPoint("BOTTOMLEFT", 11, 8)
    frame.refresh = UI.Button(frame, 100, "Refresh", function() SlashCmdList.BETTERPALLYPOWER("refresh") end)
    frame.refresh:SetPoint("BOTTOMRIGHT", -11, 8)
    frame.auto = UI.Button(frame, 108, "Auto Assign", function()
        GameTooltip:Hide()
        UI.CloseMenu()
        local plan, reason = addon.AutoPreview()
        if not plan then return addon.Print(reason) end
        frame.plan = plan
        refresh(frame)
    end)
    frame.auto:SetPoint("RIGHT", frame.refresh, "LEFT", -5, 0)
    free:SetPoint("RIGHT", frame.auto, "LEFT", -free.Text:GetStringWidth() - 12, 0)
    frame.auto.tip = "Preview automatic assignments"
    frame.auto.detail = "Use known spells for editable paladins. Keeps player overrides. Refresh first to request spell reports."
    UI.Hover(frame.auto)
    frame.cancel = UI.Button(frame, 100, "Cancel", function() cancel(frame); refresh(frame) end)
    frame.cancel:SetPoint("BOTTOMRIGHT", -11, 8)
    frame.apply = UI.Button(frame, 100, "Apply", function()
        local plan = frame.plan
        if not plan or plan.applying or #plan.edits == 0 then return end
        UI.CloseMenu()
        apply(frame, plan)
    end)
    frame.apply:SetPoint("RIGHT", frame.cancel, "LEFT", -5, 0)
    frame:HookScript("OnHide", function()
        cancel(frame)
        addon.ExitDemo()
    end)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(self, delta)
        UI.CloseMenu()
        if self.onSettings then return end
        self.offset = math.max(0, self.offset - delta)
        refresh(self)
    end)
    -- PP can edit its own tables without a chat event. Only poll while visible.
    local elapsed = 0
    frame:SetScript("OnUpdate", function(self, dt)
        elapsed = elapsed + dt
        if elapsed >= 0.5 then
            elapsed = 0
            if addon.Partner() then
                refresh(self)
            else
                updateCooldown(self)
                updateFreeAssignment(self)
            end
        end
    end)
    return frame
end

function UI.Open(tab)
    UI.CloseMenu()
    panel = panel or create()
    -- Demo toggles reopen the current tab rather than replacing the window.
    local settings = tab == "settings" or (not tab and panel:IsShown() and panel.onSettings) or false
    if not panel:IsShown() or not tab then panel.offset = 0 end
    panel.onSettings = settings
    panel.matrix:SetShown(not settings)
    panel.settingsPage:SetShown(settings)
    panel.assignments:SetChecked(not settings)
    panel.settings:SetChecked(settings)
    if settings then UI.SyncSettings() end
    refresh(panel)
    panel:Show()
end

function UI.Toggle()
    if panel and panel:IsShown() and not panel.onSettings then panel:Hide() else UI.Open("assignments") end
end

function UI.Refresh()
    if panel and panel:IsShown() then
        refresh(panel)
        if panel.onSettings then UI.SyncSettings() end
    end
    UI.RefreshTracker()
end
