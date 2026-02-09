local addonName = ...

local DB_VERSION = 1
local MAX_SESSIONS = 100
local MAX_LINES_PER_SESSION = 25000

local controlFrame = CreateFrame("Frame")
local captureFrame = CreateFrame("Frame")

local db
local activeSession
local isRecording = false

local viewerFrame
local copyFrame
local sessionMenuFrame

local showViewer
local showSessionMenu

local function chat(msg)
    local prefix = "|cff4ec9b0even-recorder|r "
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(prefix .. msg)
    end
end

local function nowText()
    return date("%Y-%m-%d %H:%M:%S")
end

local function preciseClock()
    local t = GetTimePreciseSec()
    local sec = math.floor(t)
    local ms = math.floor((t - sec) * 1000)
    return date("%H:%M:%S", sec) .. string.format(".%03d", ms)
end

local function isArena()
    local inInstance, instanceType = IsInInstance()
    if inInstance and instanceType == "arena" then
        return true
    end
    if IsActiveBattlefieldArena and IsActiveBattlefieldArena() then
        return true
    end
    return false
end

local function looksLikeGuid(value)
    return value:match("^[%a_]+%-%d+%-%x+%-%x+%-%x+%-%x+%-%x+$") ~= nil
end

local function looksLikeEmail(value)
    return value:match("^[^%s@]+@[^%s@]+%.[^%s@]+$") ~= nil
end

local function looksLikeSecretToken(value)
    local lower = value:lower()
    if lower:find("password", 1, true)
        or lower:find("passwd", 1, true)
        or lower:find("secret", 1, true)
        or lower:find("token", 1, true)
        or lower:find("apikey", 1, true)
        or lower:find("api_key", 1, true)
        or lower:find("auth", 1, true)
        or lower:find("session", 1, true)
    then
        return true
    end

    if value:match("^%x+$") and #value >= 24 then
        return true
    end

    if value:match("^[A-Za-z0-9_%+/%-=]+$") and #value >= 32 then
        return true
    end

    return false
end

local function sanitizeString(value)
    if looksLikeGuid(value) then
        return "<SECRET:GUID>"
    end
    if looksLikeEmail(value) then
        return "<SECRET:EMAIL>"
    end
    if looksLikeSecretToken(value) then
        return "<SECRET:TEXT>"
    end

    local text = value:gsub("\r", "\\r"):gsub("\n", "\\n"):gsub("\t", "\\t")
    if #text > 180 then
        text = text:sub(1, 177) .. "..."
    end
    return "\"" .. text .. "\""
end

local function sanitizeValue(value)
    local kind = type(value)
    if kind == "nil" then
        return "nil"
    end
    if kind == "string" then
        return sanitizeString(value)
    end
    if kind == "number" or kind == "boolean" then
        return tostring(value)
    end
    if kind == "table" then
        return "<TABLE>"
    end
    if kind == "function" then
        return "<FUNCTION>"
    end
    if kind == "userdata" then
        return "<USERDATA>"
    end
    if kind == "thread" then
        return "<THREAD>"
    end
    return "<UNKNOWN>"
end

local function appendLine(session, line)
    if not session or not session.lines then
        return
    end

    if #session.lines >= MAX_LINES_PER_SESSION then
        if not session.truncated then
            session.truncated = true
            session.lines[#session.lines + 1] = "[SYSTEM] <SECRET:TRUNCATED> max event lines reached for this session"
        end
        return
    end

    session.lines[#session.lines + 1] = line
end

local function formatEventLine(eventName, ...)
    local parts = {}
    parts[#parts + 1] = string.format("[%s] %s", preciseClock(), eventName)

    local argCount = select("#", ...)
    for i = 1, argCount do
        local value = select(i, ...)
        parts[#parts + 1] = string.format("a%d=%s", i, sanitizeValue(value))
    end

    return table.concat(parts, " | ")
end

local function getSessionByIndex(index)
    if not db or not db.sessions then
        return nil
    end
    return db.sessions[index]
end

local function buildSessionText(session)
    if not session then
        return "No session selected."
    end

    local out = {}
    out[#out + 1] = string.format("Session #%d", session.id or 0)
    out[#out + 1] = string.format("Started: %s", session.startedAtText or "unknown")
    out[#out + 1] = string.format("Ended: %s", session.endedAtText or "in progress")
    out[#out + 1] = string.format("Zone: %s", session.zone or "unknown")
    out[#out + 1] = string.format("SubZone: %s", session.subZone or "unknown")
    out[#out + 1] = string.format("Recorded events: %d", session.eventCount or 0)
    if session.truncated then
        out[#out + 1] = "Note: this session hit the max line limit."
    end
    out[#out + 1] = ""

    local lines = session.lines or {}
    for i = 1, #lines do
        out[#out + 1] = lines[i]
    end

    return table.concat(out, "\n")
end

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

    frame.scrollFrame = scrollFrame
    frame.editBox = editBox
    copyFrame = frame

    return copyFrame
end

local function showCopyFrame(text)
    local frame = createCopyFrame()
    frame:Show()
    frame.editBox:SetText(text or "")
    frame.editBox:HighlightText()
    frame.editBox:SetFocus()
end

local function updateViewerText()
    if not viewerFrame then
        return
    end

    local total = db and db.sessions and #db.sessions or 0
    if total == 0 then
        viewerFrame.sessionLabel:SetText("No sessions")
        viewerFrame.editBox:SetText("No arena sessions recorded yet.")
        viewerFrame.copyButton:Disable()
        return
    end

    if viewerFrame.sessionIndex < 1 then
        viewerFrame.sessionIndex = 1
    elseif viewerFrame.sessionIndex > total then
        viewerFrame.sessionIndex = total
    end

    local session = getSessionByIndex(viewerFrame.sessionIndex)
    viewerFrame.sessionLabel:SetText(string.format("Session %d/%d", viewerFrame.sessionIndex, total))
    viewerFrame.editBox:SetText(buildSessionText(session))
    viewerFrame.copyButton:Enable()
end

local function createViewerFrame()
    if viewerFrame then
        return viewerFrame
    end

    local frame = CreateFrame("Frame", "EvenRecorderViewerFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(960, 580)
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

    local prevButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    prevButton:SetSize(32, 22)
    prevButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -32)
    prevButton:SetText("<")

    local nextButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    nextButton:SetSize(32, 22)
    nextButton:SetPoint("LEFT", prevButton, "RIGHT", 4, 0)
    nextButton:SetText(">")

    local sessionLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    sessionLabel:SetPoint("LEFT", nextButton, "RIGHT", 8, 0)
    sessionLabel:SetText("No sessions")

    local copyButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    copyButton:SetSize(90, 22)
    copyButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -32)
    copyButton:SetText("Copy All")

    local menuButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    menuButton:SetSize(90, 22)
    menuButton:SetPoint("RIGHT", copyButton, "LEFT", -6, 0)
    menuButton:SetText("Sessions")

    local scrollFrame = CreateFrame("ScrollFrame", "EvenRecorderViewerScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -58)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 12)

    local editBox = CreateFrame("EditBox", "EvenRecorderViewerEditBox", scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetAutoFocus(false)
    editBox:EnableMouse(true)
    editBox:EnableKeyboard(false)
    editBox:SetWidth(880)
    editBox:SetHeight(20)
    editBox:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    editBox:SetScript("OnTextChanged", function(self)
        syncEditBoxHeight(self)
    end)

    scrollFrame:SetScrollChild(editBox)

    frame.sessionIndex = 1
    frame.sessionLabel = sessionLabel
    frame.copyButton = copyButton
    frame.editBox = editBox

    prevButton:SetScript("OnClick", function()
        frame.sessionIndex = frame.sessionIndex + 1
        updateViewerText()
    end)

    nextButton:SetScript("OnClick", function()
        frame.sessionIndex = frame.sessionIndex - 1
        updateViewerText()
    end)

    copyButton:SetScript("OnClick", function()
        local session = getSessionByIndex(frame.sessionIndex)
        if session then
            showCopyFrame(buildSessionText(session))
        end
    end)

    menuButton:SetScript("OnClick", function(self)
        showSessionMenu(self)
    end)

    frame:SetScript("OnShow", function()
        updateViewerText()
    end)

    viewerFrame = frame
    return viewerFrame
end

showViewer = function(index)
    local frame = createViewerFrame()
    if db and db.sessions and #db.sessions > 0 then
        frame.sessionIndex = index or 1
    else
        frame.sessionIndex = 1
    end
    frame:Show()
    updateViewerText()
end

showSessionMenu = function(anchor)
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

    local total = db and db.sessions and #db.sessions or 0
    if total == 0 then
        menu[#menu + 1] = {
            text = "No sessions yet",
            disabled = true,
            notCheckable = true,
        }
    else
        for i = 1, total do
            local session = db.sessions[i]
            menu[#menu + 1] = {
                text = string.format("[%d] #%d %s (%d)", i, session.id or 0, session.startedAtText or "unknown", session.eventCount or 0),
                notCheckable = true,
                func = function()
                    showViewer(i)
                end,
            }
        end
    end

    local menuAnchor = anchor or "cursor"
    EasyMenu(menu, sessionMenuFrame, menuAnchor, 0, 0, "MENU")
end

local function startSession(reason)
    if isRecording then
        return
    end

    local id = db.nextSessionId or 1
    db.nextSessionId = id + 1

    local zone = GetRealZoneText() or "unknown"
    local subZone = GetSubZoneText() or "unknown"

    activeSession = {
        id = id,
        reason = reason or "arena",
        startedAt = time(),
        startedAtText = nowText(),
        zone = zone,
        subZone = subZone,
        eventCount = 0,
        lines = {},
    }

    table.insert(db.sessions, 1, activeSession)
    while #db.sessions > (db.maxSessions or MAX_SESSIONS) do
        table.remove(db.sessions)
    end

    isRecording = true
    captureFrame:RegisterAllEvents()

    appendLine(activeSession, string.format("[SYSTEM] Recording started (%s)", activeSession.reason))
    chat(string.format("Started arena recording. Session #%d", activeSession.id))
end

local function stopSession(reason)
    if not isRecording or not activeSession then
        return
    end

    appendLine(activeSession, string.format("[SYSTEM] Recording stopped (%s)", reason or "left arena"))
    activeSession.endedAt = time()
    activeSession.endedAtText = nowText()

    captureFrame:UnregisterAllEvents()
    isRecording = false

    chat(string.format("Stopped recording. Session #%d has %d events.", activeSession.id, activeSession.eventCount or 0))

    activeSession = nil
    if viewerFrame and viewerFrame:IsShown() then
        updateViewerText()
    end
end

local function refreshArenaState(trigger)
    if isArena() then
        startSession(trigger)
    else
        stopSession(trigger or "arena state changed")
    end
end

local function printHelp()
    chat("Commands:")
    chat("/evenrec - open viewer + sessions menu")
    chat("/evenrec list - list recent sessions")
    chat("/evenrec menu - open sessions menu")
    chat("/evenrec show [index] - open session viewer")
    chat("/evenrec copy [index] - open copy window")
    chat("/evenrec clear - delete all saved sessions")
    chat("/evenrec status - show recorder state")
end

local function listSessions()
    local total = db and db.sessions and #db.sessions or 0
    if total == 0 then
        chat("No sessions recorded yet.")
        return
    end

    chat(string.format("Stored sessions: %d", total))
    local maxShow = math.min(total, 10)
    for i = 1, maxShow do
        local s = db.sessions[i]
        chat(string.format("[%d] #%d %s (%d events)", i, s.id or 0, s.startedAtText or "unknown", s.eventCount or 0))
    end
end

local function clearSessions()
    if not db then
        return
    end

    if isRecording and activeSession then
        chat("Cannot clear sessions while recording in arena.")
        return
    end

    db.sessions = {}
    chat("All saved sessions cleared.")
    if viewerFrame and viewerFrame:IsShown() then
        updateViewerText()
    end
end

local function slashHandler(msg)
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "" then
        showViewer(1)
        showSessionMenu("cursor")
        return
    end

    if cmd == "menu" then
        showViewer(1)
        showSessionMenu("cursor")
        return
    end

    if cmd == "help" then
        printHelp()
        return
    end

    if cmd == "list" then
        listSessions()
        return
    end

    if cmd == "show" then
        local index = tonumber(rest) or 1
        showViewer(index)
        return
    end

    if cmd == "copy" then
        local index = tonumber(rest) or 1
        local session = getSessionByIndex(index)
        if not session then
            chat("Session index not found.")
            return
        end
        showCopyFrame(buildSessionText(session))
        return
    end

    if cmd == "clear" then
        clearSessions()
        return
    end

    if cmd == "status" then
        local total = db and db.sessions and #db.sessions or 0
        if isRecording and activeSession then
            chat(string.format("Recording in arena (session #%d). Stored sessions: %d", activeSession.id or 0, total))
        else
            chat(string.format("Idle. Stored sessions: %d", total))
        end
        return
    end

    printHelp()
end

local function initDb()
    if type(EvenRecorderDB) ~= "table" then
        EvenRecorderDB = {}
    end

    db = EvenRecorderDB
    db.version = DB_VERSION

    if type(db.sessions) ~= "table" then
        db.sessions = {}
    end
    if type(db.nextSessionId) ~= "number" then
        db.nextSessionId = 1
    end
    if type(db.maxSessions) ~= "number" then
        db.maxSessions = MAX_SESSIONS
    end
end

captureFrame:SetScript("OnEvent", function(_, event, ...)
    if not isRecording or not activeSession then
        return
    end

    activeSession.eventCount = (activeSession.eventCount or 0) + 1
    appendLine(activeSession, formatEventLine(event, ...))
end)

controlFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local loadedName = ...
        if loadedName ~= addonName then
            return
        end

        initDb()

        SLASH_EVENRECORDER1 = "/evenrec"
        SLASH_EVENRECORDER2 = "/er"
        SlashCmdList.EVENRECORDER = slashHandler

        chat("Loaded. Use /evenrec for sessions and copy tools.")
        return
    end

    if event == "PLAYER_ENTERING_WORLD"
        or event == "ZONE_CHANGED_NEW_AREA"
        or event == "ZONE_CHANGED"
    then
        refreshArenaState(event)
        return
    end

    if event == "PVP_MATCH_COMPLETE" then
        stopSession("PVP_MATCH_COMPLETE")
        return
    end

    if event == "PLAYER_LEAVING_WORLD" then
        stopSession("reload/logout")
    end
end)

controlFrame:RegisterEvent("ADDON_LOADED")
controlFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
controlFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
controlFrame:RegisterEvent("ZONE_CHANGED")
controlFrame:RegisterEvent("PVP_MATCH_COMPLETE")
controlFrame:RegisterEvent("PLAYER_LEAVING_WORLD")
