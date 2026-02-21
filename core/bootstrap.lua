local addonName, ER = ...
if type(ER) ~= "table" then
    ER = _G.EvenRecorderRuntime or {}
    _G.EvenRecorderRuntime = ER
end

ER.addonName = addonName

ER.Constants = ER.Constants or {}
ER.Constants.DB_VERSION = 1
ER.Constants.MAX_SESSIONS = 100
ER.Constants.SESSION_ROWS_PER_PAGE = 12

ER.State = ER.State or {}
ER.State.db = ER.State.db or nil
ER.State.activeSession = ER.State.activeSession or nil
ER.State.isRecording = ER.State.isRecording or false

ER.Frames = ER.Frames or {}
ER.Frames.control = ER.Frames.control or CreateFrame("Frame")
ER.Frames.capture = ER.Frames.capture or CreateFrame("Frame")

ER.Utils = ER.Utils or {}

function ER.Utils.Chat(msg)
    local prefix = "|cff4ec9b0even-recorder|r "
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(prefix .. msg)
    end
end

function ER.Utils.NowText()
    return date("%Y-%m-%d %H:%M:%S")
end

function ER.Utils.PreciseClock()
    local t = GetTimePreciseSec()
    local sec = math.floor(t)
    local ms = math.floor((t - sec) * 1000)
    return date("%H:%M:%S", sec) .. string.format(".%03d", ms)
end

ER.Frames.capture:SetScript("OnEvent", function(_, event, ...)
    if ER.Recorder and ER.Recorder.OnCaptureEvent then
        ER.Recorder.OnCaptureEvent(event, ...)
    end
end)

ER.Frames.control:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local loadedName = ...
        if loadedName ~= addonName then
            return
        end

        if ER.DB and ER.DB.Init then
            ER.DB.Init()
        end

        if ER.Commands and ER.Commands.RegisterSlash then
            ER.Commands.RegisterSlash()
        end

        if ER.UI and ER.UI.InitMinimapButton then
            ER.UI.InitMinimapButton()
        end

        ER.Utils.Chat("Loaded. Use /evenrec for sessions and copy tools.")
        return
    end

    if event == "PLAYER_ENTERING_WORLD"
        or event == "ZONE_CHANGED_NEW_AREA"
        or event == "ZONE_CHANGED"
    then
        if ER.UI and ER.UI.InitMinimapButton then
            ER.UI.InitMinimapButton()
        end

        if ER.Recorder and ER.Recorder.RefreshArenaState then
            ER.Recorder.RefreshArenaState(event)
        end
        return
    end

    if event == "PVP_MATCH_COMPLETE" then
        if ER.Recorder and ER.Recorder.StopSession then
            ER.Recorder.StopSession("PVP_MATCH_COMPLETE")
        end
        return
    end

    if event == "PLAYER_LEAVING_WORLD" then
        if ER.Recorder and ER.Recorder.StopSession then
            ER.Recorder.StopSession("reload/logout")
        end
    end
end)

ER.Frames.control:RegisterEvent("ADDON_LOADED")
ER.Frames.control:RegisterEvent("PLAYER_ENTERING_WORLD")
ER.Frames.control:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ER.Frames.control:RegisterEvent("ZONE_CHANGED")
ER.Frames.control:RegisterEvent("PVP_MATCH_COMPLETE")
ER.Frames.control:RegisterEvent("PLAYER_LEAVING_WORLD")
