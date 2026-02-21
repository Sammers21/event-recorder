local _, ER = ...
if type(ER) ~= "table" then
    ER = _G.EvenRecorderRuntime or {}
    _G.EvenRecorderRuntime = ER
end

ER.UI = ER.UI or {}
local UI = ER.UI

local copyFrame

local function syncEditBoxHeight(editBox)
    local minHeight = 20
    local textHeight = editBox:GetStringHeight() + 16
    if textHeight < minHeight then
        textHeight = minHeight
    end
    editBox:SetHeight(textHeight)
    editBox:GetParent():UpdateScrollChildRect()
end

local function createCopyFrame()
    if copyFrame then
        return copyFrame
    end

    local frame = CreateFrame("Frame", "EvenRecorderCopyFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(860, 520)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.title:SetPoint("LEFT", frame.TitleBg, "LEFT", 6, 0)
    frame.title:SetText("even-recorder: Copy Session")

    frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.hint:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -32)
    frame.hint:SetText("Ctrl+C to copy. Escape closes this window.")

    local scrollFrame = CreateFrame("ScrollFrame", "EvenRecorderCopyScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -52)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 12)

    local editBox = CreateFrame("EditBox", "EvenRecorderCopyEditBox", scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetAutoFocus(false)
    editBox:EnableMouse(true)
    editBox:EnableKeyboard(true)
    editBox:SetWidth(790)
    editBox:SetHeight(20)
    editBox:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    editBox:SetScript("OnTextChanged", function(self)
        syncEditBoxHeight(self)
    end)

    scrollFrame:SetScrollChild(editBox)

    frame.editBox = editBox
    copyFrame = frame

    return copyFrame
end

function UI.ShowCopy(text)
    local frame = createCopyFrame()
    frame:Show()
    frame.editBox:SetText(text or "")
    frame.editBox:HighlightText()
    frame.editBox:SetFocus()
end
