local _, ER = ...
if type(ER) ~= "table" then
    ER = _G.EvenRecorderRuntime or {}
    _G.EvenRecorderRuntime = ER
end

ER.Recorder = ER.Recorder or {}
local Recorder = ER.Recorder

local function appendLine(session, line)
    if not session or not session.lines then
        return
    end

    session.lines[#session.lines + 1] = line
    session.lineBytes = (session.lineBytes or 0) + #line + 1
end

local function recordEventStat(session, eventName)
    if not session or type(eventName) ~= "string" then
        return
    end

    if type(session.eventStats) ~= "table" then
        session.eventStats = {}
    end

    local current = session.eventStats[eventName]
    if current then
        session.eventStats[eventName] = current + 1
        return
    end

    session.eventStats[eventName] = 1
    session.uniqueEventCount = (session.uniqueEventCount or 0) + 1
end

local function formatEventLine(eventName, ...)
    local parts = {}
    parts[#parts + 1] = string.format("[%s] %s", ER.Utils.PreciseClock(), eventName)

    local argCount = select("#", ...)
    for i = 1, argCount do
        local value = select(i, ...)
        parts[#parts + 1] = string.format("a%d=%s", i, ER.Sanitize.Value(value))
    end

    return table.concat(parts, " | ")
end

function Recorder.IsArena()
    local inInstance, instanceType = IsInInstance()
    if inInstance and instanceType == "arena" then
        return true
    end

    if IsActiveBattlefieldArena and IsActiveBattlefieldArena() then
        return true
    end

    return false
end

function Recorder.IsRecording()
    return ER.State.isRecording, ER.State.activeSession
end

function Recorder.StartSession(reason)
    if ER.State.isRecording then
        return
    end

    local db = ER.DB.Get()
    if not db then
        return
    end

    local session = {
        id = ER.DB.NextSessionId(),
        reason = reason or "arena",
        startedAt = time(),
        startedAtText = ER.Utils.NowText(),
        zone = GetRealZoneText() or "unknown",
        subZone = GetSubZoneText() or "unknown",
        eventCount = 0,
        uniqueEventCount = 0,
        eventStats = {},
        lineBytes = 0,
        lines = {},
    }

    ER.DB.InsertSession(session)

    ER.State.activeSession = session
    ER.State.isRecording = true
    ER.Frames.capture:RegisterAllEvents()

    appendLine(session, string.format("[SYSTEM] Recording started (%s)", session.reason))
    ER.Utils.Chat(string.format("Started arena recording. Session #%d", session.id))
end

function Recorder.StopSession(reason)
    if not ER.State.isRecording or not ER.State.activeSession then
        return
    end

    local session = ER.State.activeSession
    appendLine(session, string.format("[SYSTEM] Recording stopped (%s)", reason or "left arena"))

    session.endedAt = time()
    session.endedAtText = ER.Utils.NowText()

    ER.Frames.capture:UnregisterAllEvents()
    ER.State.isRecording = false
    ER.State.activeSession = nil

    ER.Utils.Chat(string.format("Stopped recording. Session #%d has %d events.", session.id, session.eventCount or 0))

    if ER.UI and ER.UI.UpdateViewer then
        ER.UI.UpdateViewer()
    end
end

function Recorder.RefreshArenaState(trigger)
    if Recorder.IsArena() then
        Recorder.StartSession(trigger)
    else
        Recorder.StopSession(trigger or "arena state changed")
    end
end

function Recorder.OnCaptureEvent(event, ...)
    if not ER.State.isRecording or not ER.State.activeSession then
        return
    end

    local session = ER.State.activeSession
    session.eventCount = (session.eventCount or 0) + 1
    recordEventStat(session, event)
    appendLine(session, formatEventLine(event, ...))
end
