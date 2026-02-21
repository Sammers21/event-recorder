local _, ER = ...
if type(ER) ~= "table" then
    ER = _G.EvenRecorderRuntime or {}
    _G.EvenRecorderRuntime = ER
end

ER.UI = ER.UI or {}
local UI = ER.UI

local viewerFrame
local sessionMenuFrame

local function syncEditBoxHeight(editBox)
    local minHeight = 20
    local textHeight = editBox:GetStringHeight() + 16
    if textHeight < minHeight then
        textHeight = minHeight
    end
    editBox:SetHeight(textHeight)
    editBox:GetParent():UpdateScrollChildRect()
end

local function setButtonEnabled(button, enabled)
    if enabled then
        button:Enable()
    else
        button:Disable()
    end
end

local function updateViewerText()
    if not viewerFrame then
        return
    end

    local sessions = ER.DB.GetSessions()
    local total = #sessions

    if total == 0 then
        viewerFrame.sessionLabel:SetText("No arena sessions")
        viewerFrame.pageLabel:SetText("Page 1/1")
        viewerFrame.editBox:SetText("No arena sessions recorded yet.")
        setButtonEnabled(viewerFrame.copyButton, false)
        setButtonEnabled(viewerFrame.clearButton, false)
        setButtonEnabled(viewerFrame.prevPageButton, false)
        setButtonEnabled(viewerFrame.nextPageButton, false)

        for i = 1, #viewerFrame.rows do
            local row = viewerFrame.rows[i]
            row.sessionIndex = nil
            row.indexText:SetText("")
            row.timeText:SetText("")
            row.zoneText:SetText("")
            row.linesText:SetText("")
            row.sizeText:SetText("")
            row.bg:SetColorTexture(0, 0, 0, 0.12)
        end

        return
    end

    setButtonEnabled(viewerFrame.clearButton, true)

    if viewerFrame.sessionIndex < 1 then
        viewerFrame.sessionIndex = 1
    elseif viewerFrame.sessionIndex > total then
        viewerFrame.sessionIndex = total
    end

    local totalPages = math.max(1, math.ceil(total / viewerFrame.rowsPerPage))
    if viewerFrame.currentPage < 1 then
        viewerFrame.currentPage = 1
    elseif viewerFrame.currentPage > totalPages then
        viewerFrame.currentPage = totalPages
    end

    local selectedPage = math.floor((viewerFrame.sessionIndex - 1) / viewerFrame.rowsPerPage) + 1
    if selectedPage ~= viewerFrame.currentPage then
        viewerFrame.currentPage = selectedPage
    end

    local pageStart = ((viewerFrame.currentPage - 1) * viewerFrame.rowsPerPage) + 1
    setButtonEnabled(viewerFrame.prevPageButton, viewerFrame.currentPage > 1)
    setButtonEnabled(viewerFrame.nextPageButton, viewerFrame.currentPage < totalPages)

    viewerFrame.sessionLabel:SetText(string.format("Sessions: %d (use [index], #id shown in table)", total))
    viewerFrame.pageLabel:SetText(string.format("Page %d/%d", viewerFrame.currentPage, totalPages))

    for i = 1, #viewerFrame.rows do
        local row = viewerFrame.rows[i]
        local sessionIndex = pageStart + i - 1

        if sessionIndex <= total then
            local session = sessions[sessionIndex]
            row.sessionIndex = sessionIndex
            row.indexText:SetText(string.format("[%d] #%d", sessionIndex, session.id or 0))
            row.timeText:SetText(session.startedAtText or "unknown")

            local zone = session.zone or "unknown"
            local subZone = session.subZone
            if subZone and subZone ~= "" and subZone ~= zone then
                row.zoneText:SetText(zone .. " / " .. subZone)
            else
                row.zoneText:SetText(zone)
            end

            row.linesText:SetText(tostring(session.eventCount or 0))
            row.sizeText:SetText(ER.DB.FormatByteSize(ER.DB.GetSessionLineBytes(session)))

            if sessionIndex == viewerFrame.sessionIndex then
                row.bg:SetColorTexture(0.19, 0.42, 0.74, 0.45)
            elseif i % 2 == 0 then
                row.bg:SetColorTexture(0, 0, 0, 0.2)
            else
                row.bg:SetColorTexture(0, 0, 0, 0.12)
            end
        else
            row.sessionIndex = nil
            row.indexText:SetText("")
            row.timeText:SetText("")
            row.zoneText:SetText("")
            row.linesText:SetText("")
            row.sizeText:SetText("")
            row.bg:SetColorTexture(0, 0, 0, 0.12)
        end
    end

    local session = ER.DB.GetSessionByIndex(viewerFrame.sessionIndex)
    viewerFrame.editBox:SetText(ER.DB.BuildSessionText(session))
    setButtonEnabled(viewerFrame.copyButton, session ~= nil)
end

local function createViewerFrame()
    if viewerFrame then
        return viewerFrame
    end

    local frame = CreateFrame("Frame", "EvenRecorderViewerFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(980, 640)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.title:SetPoint("LEFT", frame.TitleBg, "LEFT", 6, 0)
    frame.title:SetText("even-recorder: Arena Sessions")

    local sessionLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    sessionLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -34)
    sessionLabel:SetText("No sessions")

    local prevPageButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    prevPageButton:SetSize(68, 22)
    prevPageButton:SetPoint("LEFT", sessionLabel, "RIGHT", 12, 0)
    prevPageButton:SetText("< Page")

    local nextPageButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    nextPageButton:SetSize(68, 22)
    nextPageButton:SetPoint("LEFT", prevPageButton, "RIGHT", 4, 0)
    nextPageButton:SetText("Page >")

    local pageLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pageLabel:SetPoint("LEFT", nextPageButton, "RIGHT", 8, 0)
    pageLabel:SetText("Page 1/1")

    local copyButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    copyButton:SetSize(90, 22)
    copyButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -32)
    copyButton:SetText("Copy All")

    local clearButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    clearButton:SetSize(90, 22)
    clearButton:SetPoint("RIGHT", copyButton, "LEFT", -6, 0)
    clearButton:SetText("Clear All")

    local menuButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    menuButton:SetSize(90, 22)
    menuButton:SetPoint("RIGHT", clearButton, "LEFT", -6, 0)
    menuButton:SetText("Sessions")

    local headerY = -62

    local indexHeader = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    indexHeader:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, headerY)
    indexHeader:SetText("Index / ID")

    local timeHeader = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    timeHeader:SetPoint("TOPLEFT", frame, "TOPLEFT", 112, headerY)
    timeHeader:SetText("Time")

    local zoneHeader = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    zoneHeader:SetPoint("TOPLEFT", frame, "TOPLEFT", 318, headerY)
    zoneHeader:SetText("Zone")

    local linesHeader = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    linesHeader:SetPoint("TOPLEFT", frame, "TOPLEFT", 698, headerY)
    linesHeader:SetText("Lines")

    local sizeHeader = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sizeHeader:SetPoint("TOPLEFT", frame, "TOPLEFT", 793, headerY)
    sizeHeader:SetText("Log Size")

    local rows = {}
    for i = 1, ER.Constants.SESSION_ROWS_PER_PAGE do
        local row = CreateFrame("Button", nil, frame)
        row:SetSize(948, 21)
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -(72 + ((i - 1) * 22)))

        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetColorTexture(0, 0, 0, 0.12)

        row.indexText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.indexText:SetPoint("LEFT", row, "LEFT", 2, 0)
        row.indexText:SetWidth(96)
        row.indexText:SetJustifyH("LEFT")

        row.timeText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.timeText:SetPoint("LEFT", row, "LEFT", 98, 0)
        row.timeText:SetWidth(200)
        row.timeText:SetJustifyH("LEFT")

        row.zoneText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.zoneText:SetPoint("LEFT", row, "LEFT", 304, 0)
        row.zoneText:SetWidth(340)
        row.zoneText:SetJustifyH("LEFT")

        row.linesText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.linesText:SetPoint("LEFT", row, "LEFT", 648, 0)
        row.linesText:SetWidth(90)
        row.linesText:SetJustifyH("RIGHT")

        row.sizeText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.sizeText:SetPoint("LEFT", row, "LEFT", 743, 0)
        row.sizeText:SetWidth(125)
        row.sizeText:SetJustifyH("RIGHT")

        row:SetScript("OnClick", function(self)
            if not self.sessionIndex then
                return
            end
            frame.sessionIndex = self.sessionIndex
            updateViewerText()
        end)

        rows[i] = row
    end

    local detailsLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    detailsLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -346)
    detailsLabel:SetText("Selected Session Details")

    local scrollFrame = CreateFrame("ScrollFrame", "EvenRecorderViewerScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -366)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 12)

    local editBox = CreateFrame("EditBox", "EvenRecorderViewerEditBox", scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetAutoFocus(false)
    editBox:EnableMouse(true)
    editBox:EnableKeyboard(false)
    editBox:SetWidth(900)
    editBox:SetHeight(20)
    editBox:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    editBox:SetScript("OnTextChanged", function(self)
        syncEditBoxHeight(self)
    end)

    scrollFrame:SetScrollChild(editBox)

    frame.rowsPerPage = ER.Constants.SESSION_ROWS_PER_PAGE
    frame.currentPage = 1
    frame.sessionIndex = 1
    frame.rows = rows
    frame.sessionLabel = sessionLabel
    frame.pageLabel = pageLabel
    frame.copyButton = copyButton
    frame.clearButton = clearButton
    frame.prevPageButton = prevPageButton
    frame.nextPageButton = nextPageButton
    frame.editBox = editBox

    prevPageButton:SetScript("OnClick", function()
        if frame.currentPage > 1 then
            frame.currentPage = frame.currentPage - 1
            frame.sessionIndex = ((frame.currentPage - 1) * frame.rowsPerPage) + 1
        end
        updateViewerText()
    end)

    nextPageButton:SetScript("OnClick", function()
        local total = #ER.DB.GetSessions()
        local totalPages = math.max(1, math.ceil(total / frame.rowsPerPage))
        if frame.currentPage < totalPages then
            frame.currentPage = frame.currentPage + 1
            frame.sessionIndex = ((frame.currentPage - 1) * frame.rowsPerPage) + 1
        end
        updateViewerText()
    end)

    copyButton:SetScript("OnClick", function()
        local session = ER.DB.GetSessionByIndex(frame.sessionIndex)
        if session and UI.ShowCopy then
            UI.ShowCopy(ER.DB.BuildSessionText(session))
        end
    end)

    clearButton:SetScript("OnClick", function()
        if ER.Commands and ER.Commands.ClearSessions then
            ER.Commands.ClearSessions()
        end
    end)

    menuButton:SetScript("OnClick", function(self)
        if UI.ShowSessionMenu then
            UI.ShowSessionMenu(self)
        end
    end)

    frame:SetScript("OnShow", function()
        updateViewerText()
    end)

    viewerFrame = frame
    return viewerFrame
end

function UI.ShowViewer(index)
    local frame = createViewerFrame()

    local sessions = ER.DB.GetSessions()
    if #sessions > 0 then
        local selectedIndex = index or 1
        if selectedIndex < 1 then
            selectedIndex = 1
        elseif selectedIndex > #sessions then
            selectedIndex = #sessions
        end

        frame.sessionIndex = selectedIndex
        frame.currentPage = math.floor((selectedIndex - 1) / frame.rowsPerPage) + 1
    else
        frame.currentPage = 1
        frame.sessionIndex = 1
    end

    frame:Show()
    updateViewerText()
end

function UI.ShowSessionMenu(anchor)
    if not EasyMenu then
        return
    end

    if not sessionMenuFrame then
        sessionMenuFrame = CreateFrame("Frame", "EvenRecorderSessionMenuFrame", UIParent, "UIDropDownMenuTemplate")
    end

    local menu = {
        {
            text = "Arena Sessions",
            isTitle = true,
            notCheckable = true,
        },
    }

    local sessions = ER.DB.GetSessions()
    if #sessions == 0 then
        menu[#menu + 1] = {
            text = "No sessions yet",
            disabled = true,
            notCheckable = true,
        }
    else
        for i = 1, #sessions do
            local menuIndex = i
            local session = sessions[menuIndex]
            local rowText = string.format(
                "[%d] #%d | %s | %s | %d | %s",
                menuIndex,
                session.id or 0,
                session.startedAtText or "unknown",
                session.zone or "unknown",
                session.eventCount or 0,
                ER.DB.FormatByteSize(ER.DB.GetSessionLineBytes(session))
            )

            menu[#menu + 1] = {
                text = rowText,
                notCheckable = true,
                func = function()
                    UI.ShowViewer(menuIndex)
                end,
            }
        end
    end

    EasyMenu(menu, sessionMenuFrame, anchor or "cursor", 0, 0, "MENU")
end

UI.UpdateViewer = updateViewerText
