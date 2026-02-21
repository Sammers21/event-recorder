local _, ER = ...
if type(ER) ~= "table" then
    ER = _G.EvenRecorderRuntime or {}
    _G.EvenRecorderRuntime = ER
end

ER.Sanitize = ER.Sanitize or {}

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

function ER.Sanitize.Value(value)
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
