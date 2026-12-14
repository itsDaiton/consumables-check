-- Slash command parsing: turns what the player types after /cc into an action table. Pure Lua: Core.lua
-- carries the action out, so this file never touches the WoW API.
local _, ns = ...

local Commands = {}
ns.Commands = Commands

-- An item is a shift-clicked link (|Hitem:13446:...|h[Name]|h) or a bare item ID.
local function itemID(text)
    return tonumber(text:match("|Hitem:(%d+)") or text)
end

-- Returns { action = "toggle" | "help" }, { action = "add", itemID, count }, { action = "remove", itemID },
-- or nil and the reason: "item" or "count". Whether the numbers are in range is Inventory.setWant's job.
function Commands.parse(text)
    text = text:match("^%s*(.-)%s*$")
    if text == "" then
        return { action = "toggle" }
    end
    local command, rest = text:match("^(%S+)%s*(.-)$")
    command = command:lower()
    if command == "add" then
        -- The count is the last word; everything before it is the item, since a link's name has spaces.
        local item, count = rest:match("^(.-)%s+(%S+)$")
        count = tonumber(count)
        if not count then
            return nil, "count"
        end
        local id = itemID(item)
        if not id then
            return nil, "item"
        end
        return { action = "add", itemID = id, count = count }
    end
    if command == "remove" then
        local id = itemID(rest)
        if not id then
            return nil, "item"
        end
        return { action = "remove", itemID = id }
    end
    return { action = "help" }
end
