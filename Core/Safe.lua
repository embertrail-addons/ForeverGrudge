local _, addon = ...
-- Small guards for the Forever client: some values are "secret" (issecretvalue) and
-- some functions may be missing. Everything that reads the game goes through here.
local Safe = {}
addon.Safe = Safe

function Safe.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

-- value, or nil when it is secret.
function Safe.Value(value)
    if Safe.IsSecret(value) then return nil end
    return value
end

function Safe.String(value)
    value = Safe.Value(value)
    if type(value) ~= "string" or value == "" then return nil end
    return value
end

function Safe.Number(value)
    value = Safe.Value(value)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return nil end
    return value
end

function Safe.Bool(value)
    value = Safe.Value(value)
    if type(value) ~= "boolean" then return nil end
    return value
end

-- Calls fn(...) when it exists; returns its results with secret values replaced by nil.
function Safe.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local results = {pcall(fn, ...)}
    if not results[1] then return nil end
    for index = 2, #results do results[index] = Safe.Value(results[index]) end
    return unpack(results, 2, table.maxn(results))
end

-- Lua patterns: escape magic characters of a literal.
function Safe.Literal(text)
    return (text:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
end
