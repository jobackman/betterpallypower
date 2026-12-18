local addonName, addon = ...

local version = C_AddOns.GetAddOnMetadata(addonName, "Version")
addon.version = version:sub(1, 1) == "@" and "dev" or version
addon.live = {}

function addon.Print(message)
    print("|cfff58cbaBetter PallyPower|r " .. message)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= addonName then return end
        self:UnregisterEvent(event)
        if type(BetterPallyPowerDB) ~= "table" then
            BetterPallyPowerDB = {}
        end
        local db = BetterPallyPowerDB
        db.debug = db.debug == true
        addon.settings = db
    elseif event == "PLAYER_LOGIN" then
        if addon.settings.debug then addon.Print("Logged in: " .. addon.version) end
    end
end)

SLASH_BETTERPALLYPOWER1 = "/bpp"
SlashCmdList.BETTERPALLYPOWER = function(input)
    local command = input:lower():match("^%s*(%S*)")
    if command == "debug" then
        addon.settings.debug = not addon.settings.debug
        addon.Print(addon.settings.debug and "Debug on." or "Debug off.")
    else
        addon.Print(addon.version .. " loaded. Commands: debug")
    end
end
