local addonName, ns = ...

local SoundAlerter = _G.SoundAlerter
local Minimap = _G.Minimap

local ICON = "Interface\\AddOns\\SoundAlerter\\Media\\minimap_icon.tga"
local BUTTON_SIZE = 31
local ICON_SIZE = 20
local DEFAULT_ANGLE = 220
local RADIUS = 80

local button

local function Clamp(value, minValue, maxValue)
    if value < minValue then return minValue end
    if value > maxValue then return maxValue end
    return value
end

local function GetMinimapSettings()
    local db = SoundAlerter and SoundAlerter.db1
    local profile = db and db.profile
    if not profile then return nil end
    local minimap = profile.minimap
    if type(minimap) ~= "table" then
        minimap = {}
        profile.minimap = minimap
    end
    if minimap.minimapPos == nil then minimap.minimapPos = DEFAULT_ANGLE end
    if minimap.hide == nil then minimap.hide = false end
    return minimap
end

local function UpdatePosition()
    if not button then return end
    local settings = GetMinimapSettings()
    local angle = math.rad((settings and settings.minimapPos) or DEFAULT_ANGLE)
    local x = math.cos(angle) * RADIUS
    local y = math.sin(angle) * RADIUS
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function RefreshVisibility()
    if not button then return end
    local settings = GetMinimapSettings()
    if settings and settings.hide then
        button:Hide()
    else
        button:Show()
        UpdatePosition()
    end
end

local function SetMinimapVisible(visible)
    local settings = GetMinimapSettings()
    if settings then settings.hide = not visible end
    if button then
        if visible then
            button:Show()
            UpdatePosition()
        else
            button:Hide()
        end
    end
end

local function GetCurrentSettingsCategoryName()
    local panel = _G.SettingsPanel
    if not panel or not panel.IsShown or not panel:IsShown() then return nil end
    if not panel.GetCurrentCategory then return nil end
    local ok, category = pcall(panel.GetCurrentCategory, panel)
    if not ok or not category then return nil end
    if type(category) == "string" then return category end
    if category.GetName then
        local nameOk, name = pcall(category.GetName, category)
        if nameOk and name then return name end
    end
    return category.name or category.Name or category.ID or category.id
end

local function OpenOptions()
    local aceDialog = LibStub("AceConfigDialog-3.0", true)
    local frame = aceDialog and aceDialog.OpenFrames and aceDialog.OpenFrames["SoundAlerter"]
    if frame and frame.IsShown and frame:IsShown() then
        pcall(aceDialog.Close, aceDialog, "SoundAlerter")
        return
    end
    local categoryName = GetCurrentSettingsCategoryName()
    if type(categoryName) == "string" and categoryName:lower():find("soundalerter", 1, true) then
        local panel = _G.SettingsPanel
        if panel.Close then
            pcall(panel.Close, panel)
        else
            pcall(_G.HideUIPanel, panel)
        end
        return
    end
    if SoundAlerter and SoundAlerter.ShowConfig then
        pcall(SoundAlerter.ShowConfig, SoundAlerter)
    end
end

local function CreateButton()
    if button or not Minimap then return end

    button = CreateFrame("Button", "SoundAlerterMinimapButton", Minimap)
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 10)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetMovable(true)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    -- Same construction as LibDBIcon-1.0: a 53x53 tracking-border overlay
    -- around a cropped 20x20 icon, with the frame name detected by
    -- MinimapButtonButton's "MinimapButton" pattern.
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(ICON)
    icon:SetSize(ICON_SIZE, ICON_SIZE)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    icon:SetPoint("TOPLEFT", 7, -5)
    button.icon = icon

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            SetMinimapVisible(false)
            print("|cffFF7D0ASoundAlerter|r: minimap icon hidden. Use |cffffff00/saminimap|r to show it again.")
        else
            OpenOptions()
        end
    end)

    button:SetScript("OnEnter", function(self)
        local tooltip = _G.GameTooltip
        if not tooltip then return end
        tooltip:SetOwner(self, "ANCHOR_LEFT")
        tooltip:SetText("SoundAlerter", 1, 0.49, 0.04)
        tooltip:AddLine("Left-click: options", 0.8, 0.8, 0.8)
        tooltip:AddLine("Drag: move", 0.8, 0.8, 0.8)
        tooltip:AddLine("Right-click: hide", 0.8, 0.8, 0.8)
        tooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        if _G.GameTooltip then _G.GameTooltip:Hide() end
    end)

    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            mx, my = mx / scale, my / scale
            local cx, cy = Minimap:GetCenter()
            if not cx or not cy then return end
            local settings = GetMinimapSettings()
            if not settings then return end
            local angle = math.deg(math.atan2(my - cy, mx - cx))
            settings.minimapPos = Clamp(angle, -180, 180)
            UpdatePosition()
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        UpdatePosition()
    end)

    RefreshVisibility()
end

if type(hooksecurefunc) == "function" and SoundAlerter and type(SoundAlerter.ChangeProfile) == "function" then
    hooksecurefunc(SoundAlerter, "ChangeProfile", function()
        if button then RefreshVisibility() end
    end)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    CreateButton()
end)

_G.SLASH_SAMINIMAP1 = "/saminimap"
_G.SLASH_SAMINIMAP2 = "/soundalerrminimap"
_G.SlashCmdList["SAMINIMAP"] = function()
    if not button then CreateButton() end
    if not button then return end
    SetMinimapVisible(not button:IsShown())
    print("|cffFF7D0ASoundAlerter|r: minimap icon " .. (button:IsShown() and "shown" or "hidden") .. ".")
end
