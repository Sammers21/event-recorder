local _, ER = ...
if type(ER) ~= "table" then
    ER = _G.EvenRecorderRuntime or {}
    _G.EvenRecorderRuntime = ER
end

ER.UI = ER.UI or {}
local UI = ER.UI

local minimapButton
local minimapInitAttempts = 0
local MAX_MINIMAP_INIT_ATTEMPTS = 15

local function atan2(y, x)
    if math.atan2 then
        return math.atan2(y, x)
    end

    if x > 0 then
        return math.atan(y / x)
    elseif x < 0 and y >= 0 then
        return math.atan(y / x) + math.pi
    elseif x < 0 and y < 0 then
        return math.atan(y / x) - math.pi
    elseif x == 0 and y > 0 then
        return math.pi / 2
    elseif x == 0 and y < 0 then
        return -math.pi / 2
    end

    return 0
end

local function getMinimapSettings()
    local db = ER.DB and ER.DB.Get and ER.DB.Get()
    if not db then
        return nil
    end

    db.minimap = db.minimap or {}
    if type(db.minimap.angle) ~= "number" then
        db.minimap.angle = 225
    end
    db.minimap.angle = db.minimap.angle % 360
    if type(db.minimap.hidden) ~= "boolean" then
        db.minimap.hidden = false
    end

    return db.minimap
end

local function updatePosition()
    if not minimapButton then
        return
    end

    if not Minimap then
        return
    end

    local settings = getMinimapSettings()
    if not settings then
        return
    end

    local angle = settings.angle or 225
    local radians = math.rad(angle)
    local radius = (Minimap:GetWidth() / 2) + 8
    local x = math.cos(radians) * radius
    local y = math.sin(radians) * radius

    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function onDragUpdate()
    local settings = getMinimapSettings()
    if not settings then
        return
    end

    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    cx = cx / scale
    cy = cy / scale

    local angle = math.deg(atan2(cy - my, cx - mx))
    settings.angle = angle % 360
    updatePosition()
end

local function onClick(_, button)
    if button == "RightButton" then
        if UI.ShowSessionMenu then
            UI.ShowSessionMenu("cursor")
        end
        return
    end

    if UI.ShowViewer then
        UI.ShowViewer(1)
    end
end

local function onEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("even-recorder")
    GameTooltip:AddLine("Left Click: Open sessions", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Right Click: Session quick menu", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Drag: Move icon", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

local function onLeave()
    GameTooltip:Hide()
end

function UI.InitMinimapButton()
    if minimapButton then
        updatePosition()
        local settings = getMinimapSettings()
        if settings and settings.hidden then
            minimapButton:Hide()
        else
            minimapButton:Show()
        end
        return
    end

    if not Minimap then
        if C_Timer and minimapInitAttempts < MAX_MINIMAP_INIT_ATTEMPTS then
            minimapInitAttempts = minimapInitAttempts + 1
            C_Timer.After(1, UI.InitMinimapButton)
        end
        return
    end

    local settings = getMinimapSettings()
    if not settings then
        return
    end

    local button = CreateFrame("Button", "EvenRecorderMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Note_05")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -7)
    icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -7, 7)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")

    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    highlight:SetBlendMode("ADD")
    highlight:SetSize(40, 40)
    highlight:SetPoint("CENTER", 0, 0)

    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", onEnter)
    button:SetScript("OnLeave", onLeave)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", onDragUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    minimapButton = button
    updatePosition()

    if settings.hidden then
        minimapButton:Hide()
    else
        minimapButton:Show()
    end
end

function UI.SetMinimapHidden(hidden)
    local settings = getMinimapSettings()
    if not settings then
        return
    end

    settings.hidden = hidden and true or false
    if minimapButton then
        if settings.hidden then
            minimapButton:Hide()
        else
            minimapButton:Show()
            updatePosition()
        end
    end
end

function UI.ResetMinimapPosition()
    local settings = getMinimapSettings()
    if not settings then
        return
    end

    settings.angle = 225
    UI.SetMinimapHidden(false)
    updatePosition()
end
