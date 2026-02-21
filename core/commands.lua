local _, ER = ...
if type(ER) ~= "table" then
    ER = _G.EvenRecorderRuntime or {}
    _G.EvenRecorderRuntime = ER
end

ER.Commands = ER.Commands or {}
local Commands = ER.Commands

local function printHelp()
    ER.Utils.Chat("Commands:")
    ER.Utils.Chat("/evenrec - open viewer + sessions menu")
    ER.Utils.Chat("/evenrec list - list recent sessions")
    ER.Utils.Chat("/evenrec menu - open sessions menu")
    ER.Utils.Chat("/evenrec show [index] - open session viewer")
    ER.Utils.Chat("/evenrec copy [index] - open copy window")
    ER.Utils.Chat("/evenrec stats [index] - print top event counts")
    ER.Utils.Chat("/evenrec clear - delete all saved sessions")
    ER.Utils.Chat("/evenrec minimap [show|hide|reset] - minimap icon control")
    ER.Utils.Chat("/evenrec status - show recorder state")
end

local function listSessions()
    local sessions = ER.DB.GetSessions()
    local total = #sessions
    if total == 0 then
        ER.Utils.Chat("No sessions recorded yet.")
        return
    end

    ER.Utils.Chat(string.format("Stored sessions: %d", total))
    local maxShow = math.min(total, 10)
    for i = 1, maxShow do
        local s = sessions[i]
        ER.Utils.Chat(string.format("[%d] #%d %s (%d events)", i, s.id or 0, s.startedAtText or "unknown", s.eventCount or 0))
    end
end

local function printSessionStats(index)
    local session = ER.DB.GetSessionByIndex(index)
    if not session then
        ER.Utils.Chat("Session index not found.")
        return
    end

    local topStats, distinctEvents = ER.DB.BuildTopEventStats(session, 10)
    ER.Utils.Chat(string.format("Session [%d] #%d has %d event lines across %d event types.", index, session.id or 0, session.eventCount or 0, distinctEvents))

    if #topStats == 0 then
        ER.Utils.Chat("No event stats yet for this session.")
        return
    end

    for i = 1, #topStats do
        ER.Utils.Chat(string.format("%d. %s", i, topStats[i]))
    end
end

function Commands.ClearSessions()
    local isRecording = ER.Recorder and ER.Recorder.IsRecording and ER.Recorder.IsRecording()
    if isRecording then
        ER.Utils.Chat("Cannot clear sessions while recording in arena.")
        return false
    end

    ER.DB.ClearSessions()
    ER.Utils.Chat("All saved sessions cleared.")

    if ER.UI and ER.UI.UpdateViewer then
        ER.UI.UpdateViewer()
    end

    return true
end

local function slashHandler(msg)
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "" then
        if ER.UI and ER.UI.ShowViewer then
            ER.UI.ShowViewer(1)
        end
        if ER.UI and ER.UI.ShowSessionMenu then
            ER.UI.ShowSessionMenu("cursor")
        end
        return
    end

    if cmd == "menu" then
        if ER.UI and ER.UI.ShowViewer then
            ER.UI.ShowViewer(1)
        end
        if ER.UI and ER.UI.ShowSessionMenu then
            ER.UI.ShowSessionMenu("cursor")
        end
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
        if ER.UI and ER.UI.ShowViewer then
            ER.UI.ShowViewer(index)
        end
        return
    end

    if cmd == "copy" then
        local index = tonumber(rest) or 1
        local session = ER.DB.GetSessionByIndex(index)
        if not session then
            ER.Utils.Chat("Session index not found.")
            return
        end

        if ER.UI and ER.UI.ShowCopy then
            ER.UI.ShowCopy(ER.DB.BuildSessionText(session))
        end
        return
    end

    if cmd == "stats" then
        local index = tonumber(rest) or 1
        printSessionStats(index)
        return
    end

    if cmd == "clear" then
        Commands.ClearSessions()
        return
    end

    if cmd == "minimap" then
        local action = (rest or ""):lower()
        if action == "" then
            ER.Utils.Chat("Usage: /evenrec minimap show|hide|reset")
            return
        end

        if action == "show" then
            if ER.UI and ER.UI.SetMinimapHidden then
                ER.UI.SetMinimapHidden(false)
                if ER.UI.InitMinimapButton then
                    ER.UI.InitMinimapButton()
                end
            end
            ER.Utils.Chat("Minimap icon shown.")
            return
        end

        if action == "hide" then
            if ER.UI and ER.UI.SetMinimapHidden then
                ER.UI.SetMinimapHidden(true)
            end
            ER.Utils.Chat("Minimap icon hidden.")
            return
        end

        if action == "reset" then
            if ER.UI and ER.UI.ResetMinimapPosition then
                ER.UI.ResetMinimapPosition()
                if ER.UI.InitMinimapButton then
                    ER.UI.InitMinimapButton()
                end
            end
            ER.Utils.Chat("Minimap icon reset near bottom-left of minimap.")
            return
        end

        ER.Utils.Chat("Usage: /evenrec minimap show|hide|reset")
        return
    end

    if cmd == "status" then
        local total = #ER.DB.GetSessions()
        local isRecording, session = ER.Recorder.IsRecording()
        if isRecording and session then
            ER.Utils.Chat(string.format("Recording in arena (session #%d). Stored sessions: %d", session.id or 0, total))
        else
            ER.Utils.Chat(string.format("Idle. Stored sessions: %d", total))
        end
        return
    end

    printHelp()
end

function Commands.RegisterSlash()
    SLASH_EVENRECORDER1 = "/evenrec"
    SLASH_EVENRECORDER2 = "/er"
    SlashCmdList.EVENRECORDER = slashHandler
end
