local addonName, addon = ...

local version = C_AddOns.GetAddOnMetadata(addonName, "Version")
addon.version = version:sub(1, 1) == "@" and "dev" or version
addon.live = { assignments = {} }

-- Only the view switches. Client events always update live data.
function addon.View()
    if addon.demo then return addon.demo end
    if addon.Partner() then return addon.PartnerView() end
    return addon.live
end

function addon.Print(message)
    print("|cfff58cbaBetter PallyPower|r " .. message)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, name, ...)
    if event == "ADDON_LOADED" then
        if name ~= addonName then return end
        self:UnregisterEvent(event)
        if type(BetterPallyPowerDB) ~= "table" then
            BetterPallyPowerDB = {}
        end
        local db = BetterPallyPowerDB
        db.debug = db.debug == true
        db.free = db.free == true
        db.passive = db.passive == true
        if db.barEnabled then db.trackerEnabled = true end
        db.barEnabled, db.barX, db.barY = nil, nil, nil
        addon.settings = db
    elseif event == "PLAYER_LOGIN" then
        self:RegisterEvent("PLAYER_LOGOUT")
        self:RegisterEvent("SPELLS_CHANGED")
        self:RegisterEvent("GROUP_ROSTER_UPDATE")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("UNIT_NAME_UPDATE")
        self:RegisterEvent("PLAYER_ROLES_ASSIGNED")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        addon.live.roster = addon.ScanRoster()
        addon.StartObserver(self)
        addon.live.spells = addon.ScanSpells()
        addon.RestoreSoloForReload()
        addon.UpdateTransport()
        if addon.settings.debug then addon.Print("Logged in: " .. addon.version) end
        addon.UI.InitSettings()
        addon.UI.InitMinimap()
        addon.UI.InitTracker()
    elseif event == "PLAYER_LOGOUT" then
        addon.SaveForReload()
    elseif event == "CHAT_MSG_ADDON" then
        if addon.Observe(name, ...) then addon.UI.Refresh() end
    elseif event == "SPELLS_CHANGED" then
        addon.live.spells = addon.ScanSpells()
        if addon.UI.SyncSettings then addon.UI.SyncSettings() end
        addon.UI.RefreshTracker()
    else
        if event == "UNIT_NAME_UPDATE" and name ~= "player"
            and not name:match("^raid%d+$") and not name:match("^party%d+$") then return end
        local previousKind = addon.live.roster.kind
        addon.live.roster = addon.ScanRoster()
        addon.PruneObserver(previousKind)
        addon.UpdateTransport()
        addon.UI.Refresh()
        if addon.settings.debug then
            addon.Print(event .. ": " .. #addon.live.roster.members .. " group members")
        end
    end
end)

function addon.ExitDemo()
    if not addon.demo then return end
    addon.demo = nil
    addon.UpdateTransport()
    addon.UI.RefreshTracker()
    addon.Print("Demo off. Back to your live group.")
end

SLASH_BETTERPALLYPOWER1 = "/bpp"
SlashCmdList.BETTERPALLYPOWER = function(input)
    local command, args = input:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "" then
        addon.UI.Toggle()
    elseif command == "settings" then
        addon.UI.OpenSettings()
    elseif command == "tracker" or command == "bar" then
        addon.UI.TrackerCommand(args:lower())
    elseif command == "minimap" then
        addon.UI.MinimapCommand(args:lower())
    elseif command == "demo" then
        if not addon.demo and addon.settings.trackerEnabled and InCombatLockdown() then
            return addon.Print("Start demo out of combat while the tracker is enabled.")
        end
        if addon.demo then
            addon.ExitDemo()
        else
            addon.demo = addon.NewDemo(GetTime())
            local roster = addon.demo.roster
            addon.Print(("Demo on: %d players, %d paladins."):format(
                #roster.members, #roster.paladins))
            addon.UpdateTransport()
            addon.UI.RefreshTracker()
        end
        addon.UI.Open()
    elseif command == "mode" then
        local mode = args:lower()
        if mode ~= "auto" and mode ~= "passive" then
            return addon.Print("Usage: /bpp mode auto|passive")
        end
        addon.settings.passive = mode == "passive"
        addon.UpdateTransport()
        addon.UI.Refresh()
        addon.PrintSync()
    elseif command == "assign" or command == "aura" or command == "override" or command == "free" then
        local _, message = addon.EditCommand(command, args)
        addon.Print(message)
        addon.UI.Refresh()
    elseif command == "refresh" then
        local ok, reason = addon.Refresh(true)
        addon.Print(ok and "Sync queued." or reason)
        addon.UI.Refresh()
    elseif command == "sync" then
        addon.PrintSync()
    elseif command == "roster" then
        if addon.demo then addon.Print("Demo roster") end
        addon.PrintRoster(addon.View().roster)
    elseif command == "spells" then
        addon.PrintSpells(addon.live.spells)
    elseif command == "debug" then
        addon.settings.debug = not addon.settings.debug
        addon.Print(addon.settings.debug and "Debug on." or "Debug off.")
    else
        addon.Print(addon.version .. " loaded. Commands: settings, tracker, minimap, demo, roster, spells, sync, mode, refresh, assign, aura, override, free, debug")
    end
end
