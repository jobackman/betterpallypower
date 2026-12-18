local _, addon = ...
local UI = addon.UI
local button
local defaultAngle = -math.pi * 0.75

local function position()
    local angle = addon.settings.minimapAngle
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(angle) * (Minimap:GetWidth() / 2 + 5),
        math.sin(angle) * (Minimap:GetHeight() / 2 + 5))
end

local function drag()
    local x, y = GetCursorPosition()
    local cx, cy = Minimap:GetCenter()
    if not cx then return end
    local scale = Minimap:GetEffectiveScale()
    addon.settings.minimapAngle = math.atan2(y / scale - cy, x / scale - cx)
    position()
end

function UI.MinimapCommand(arg)
    local db = addon.settings
    if arg == "reset" then
        db.minimapAngle = defaultAngle
        db.hideMinimap = false
        position()
    elseif arg == "on" or arg == "off" then
        db.hideMinimap = arg == "off"
    elseif arg == "" then
        db.hideMinimap = not db.hideMinimap
    else
        return addon.Print("Usage: /bpp minimap on|off|reset")
    end
    button:SetShown(not db.hideMinimap)
    if db.hideMinimap then addon.Print("Minimap icon hidden. Use /bpp minimap on to restore it.") end
end

local function options()
    UI.Menu(button, "Better PallyPower", {
        { text = "Toggle assignments", action = UI.Toggle },
        { text = addon.demo and "Exit demo" or "Preview demo raid",
            action = function() SlashCmdList.BETTERPALLYPOWER("demo") end },
        { text = "Reset icon position", action = function() UI.MinimapCommand("reset") end },
        { text = "Hide minimap icon", action = function() UI.MinimapCommand("off") end },
        { text = "Toggle buff tracker", action = UI.ToggleTracker },
        { text = "Toggle buff bar", action = function() UI.BarCommand("") end },
    })
end

function UI.InitMinimap()
    local db = addon.settings
    if type(db.minimapAngle) ~= "number" then db.minimapAngle = defaultAngle end
    button = CreateFrame("Button", "BetterPallyPowerMinimapButton", Minimap)
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 10)
    button:SetHighlightTexture(136477)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER")
    icon:SetTexture(626003)
    local mask = button:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(136430)
    ring:SetSize(54, 54)
    ring:SetPoint("TOPLEFT", 0, 0)
    button.tip = "Better PallyPower"
    button.detail = "Left-click: Toggle assignments\nRight-click: Options\nDrag to move"
    UI.Hover(button)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(self, mouse)
        GameTooltip:Hide()
        if mouse == "RightButton" then
            options()
        else
            UI.Toggle()
        end
    end)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", drag)
    end)
    local function stop(self) self:SetScript("OnUpdate", nil) end
    button:SetScript("OnDragStop", stop)
    button:SetScript("OnHide", stop)
    Minimap:HookScript("OnSizeChanged", position)
    position()
    button:SetShown(not db.hideMinimap)
end
