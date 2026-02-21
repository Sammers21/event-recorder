local _, ER = ...
if type(ER) ~= "table" then
    ER = _G.EvenRecorderRuntime or {}
    _G.EvenRecorderRuntime = ER
end

ER.DB = ER.DB or {}
local DB = ER.DB

local function getDb()
    return ER.State and ER.State.db
end

function DB.Init()
    if type(EvenRecorderDB) ~= "table" then
        EvenRecorderDB = {}
    end

    local db = EvenRecorderDB
    db.version = ER.Constants.DB_VERSION

    if type(db.sessions) ~= "table" then
        db.sessions = {}
    end
    if type(db.nextSessionId) ~= "number" then
        db.nextSessionId = 1
    end
    if type(db.maxSessions) ~= "number" or db.maxSessions < 1 then
        db.maxSessions = ER.Constants.MAX_SESSIONS
    end

    if type(db.minimap) ~= "table" then
        db.minimap = {}
    end
    if type(db.minimap.angle) ~= "number" then
        db.minimap.angle = 225
    end
    if type(db.minimap.hidden) ~= "boolean" then
        db.minimap.hidden = false
    end

    ER.State.db = db
end

function DB.Get()
    return getDb()
end

function DB.GetSessions()
    local db = getDb()
    if not db or type(db.sessions) ~= "table" then
        return {}
    end
    return db.sessions
end

function DB.GetSessionByIndex(index)
    local sessions = DB.GetSessions()
    return sessions[index]
end

function DB.NextSessionId()
    local db = getDb()
    if not db then
        return 0
    end

    local id = db.nextSessionId or 1
    db.nextSessionId = id + 1
    return id
end

function DB.InsertSession(session)
    local db = getDb()
    if not db or not session then
        return
    end

    table.insert(db.sessions, 1, session)
    while #db.sessions > (db.maxSessions or ER.Constants.MAX_SESSIONS) do
        table.remove(db.sessions)
    end
end

function DB.ClearSessions()
    local db = getDb()
    if not db then
        return
    end
    db.sessions = {}
end

function DB.FormatByteSize(bytes)
    if type(bytes) ~= "number" or bytes < 1 then
        return "0 KB"
    end

    if bytes >= 1024 * 1024 then
        return string.format("%.2f MB", bytes / (1024 * 1024))
    end

    return string.format("%.1f KB", bytes / 1024)
end

function DB.GetSessionLineBytes(session)
    if not session then
        return 0
    end

    if type(session.lineBytes) == "number" and session.lineBytes >= 0 then
        return session.lineBytes
    end

    local total = 0
    local lines = session.lines or {}
    for i = 1, #lines do
        total = total + #lines[i] + 1
    end

    session.lineBytes = total
    return total
end

function DB.BuildTopEventStats(session, limit)
    if not session or type(session.eventStats) ~= "table" then
        return {}, 0
    end

    local rows = {}
    for name, count in pairs(session.eventStats) do
        rows[#rows + 1] = { name = name, count = count }
    end

    table.sort(rows, function(a, b)
        if a.count == b.count then
            return a.name < b.name
        end
        return a.count > b.count
    end)

    local out = {}
    local maxRows = math.min(#rows, limit or 20)
    for i = 1, maxRows do
        local row = rows[i]
        out[#out + 1] = string.format("%s: %d", row.name, row.count)
    end

    return out, #rows
end

function DB.BuildSessionText(session)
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
    out[#out + 1] = string.format("Log size: %s", DB.FormatByteSize(DB.GetSessionLineBytes(session)))

    local topStats, distinctEvents = DB.BuildTopEventStats(session, 25)
    out[#out + 1] = string.format("Distinct event types: %d", distinctEvents)

    if #topStats > 0 then
        out[#out + 1] = "Top event types:"
        for i = 1, #topStats do
            out[#out + 1] = "  - " .. topStats[i]
        end
    end

    out[#out + 1] = ""

    local lines = session.lines or {}
    for i = 1, #lines do
        out[#out + 1] = lines[i]
    end

    return table.concat(out, "\n")
end
