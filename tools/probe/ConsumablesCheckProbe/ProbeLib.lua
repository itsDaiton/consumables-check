-- Pure helpers for the probe. No WoW API here, so busted can test them.
local _, ns = ...

local Lib = {}
ns.ProbeLib = Lib

local MAX_DEPTH = 8
local MAX_ENTRIES = 500

-- Looks up a dotted name such as "C_Item.GetItemCount" in root. Returns nil if any part is missing.
function Lib.resolve(root, path)
    local value = root
    for part in path:gmatch("[^%.]+") do
        if type(value) ~= "table" then
            return nil
        end
        value = value[part]
    end
    return value
end

-- A copy that a SavedVariables file can hold: functions and other objects become "<type>",
-- and deep or huge tables are cut short.
function Lib.plain(value, depth)
    depth = depth or 0
    local kind = type(value)
    if kind == "nil" or kind == "boolean" or kind == "number" or kind == "string" then
        return value
    end
    if kind ~= "table" then
        return "<" .. kind .. ">"
    end
    if depth >= MAX_DEPTH then
        return "<table>"
    end
    local copy, count = {}, 0
    for key, item in pairs(value) do
        count = count + 1
        if count > MAX_ENTRIES then
            copy["..."] = "truncated"
            break
        end
        local keyKind = type(key)
        local plainKey = (keyKind == "string" or keyKind == "number") and key or tostring(key)
        copy[plainKey] = Lib.plain(item, depth + 1)
    end
    return copy
end

local function pack(...)
    return { n = select("#", ...), ... }
end

-- Calls fn(...) safely. Returns { missing = true } when fn isn't a function,
-- { ok = false, error = message } when it throws, or { ok = true, values = {...}, count = n }.
-- count keeps trailing nils visible: a function that returns nothing has count 0.
function Lib.call(fn, ...)
    if type(fn) ~= "function" then
        return { missing = true }
    end
    local result = pack(pcall(fn, ...))
    if not result[1] then
        return { ok = false, error = tostring(result[2]) }
    end
    local values = {}
    for i = 2, result.n do
        values[i - 1] = result[i]
    end
    return { ok = true, values = values, count = result.n - 1 }
end

-- The first value of a Lib.call result, or nil when the call failed or was missing.
function Lib.first(result)
    if result and result.ok then
        return result.values[1]
    end
    return nil
end

-- Adds up purchased ranks per subtree. Nodes without a subtree count under "none".
function Lib.pointsByGroup(nodes)
    local totals = {}
    for _, node in ipairs(nodes) do
        local group = node.subTreeID or "none"
        totals[group] = (totals[group] or 0) + (node.ranksPurchased or 0)
    end
    return totals
end
