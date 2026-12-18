local addonName, addon = ...

addon.version = C_AddOns.GetAddOnMetadata(addonName, "Version")
if addon.version:sub(1, 1) == "@" then
    addon.version = "dev"
end

SLASH_BETTERPALLYPOWER1 = "/bpp"
SlashCmdList.BETTERPALLYPOWER = function()
    print("Better PallyPower " .. addon.version .. " is loaded.")
end
