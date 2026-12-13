-- Loads addon files the way the game does: each file is a chunk called with (addonName, ns).
local ADDON_NAME = "ConsumablesCheck"
local ADDON_DIR = "ConsumablesCheck/"

local addon = { NAME = ADDON_NAME, DIR = ADDON_DIR }

function addon.load(fileName, ns)
    local chunk, err = loadfile(ADDON_DIR .. fileName)
    if not chunk then
        error(err, 2)
    end
    chunk(ADDON_NAME, ns)
    return ns
end

-- The file names the TOC lists, in load order.
function addon.tocFiles()
    local files = {}
    for line in io.lines(ADDON_DIR .. ADDON_NAME .. ".toc") do
        if line ~= "" and not line:match("^#") then
            files[#files + 1] = line
        end
    end
    return files
end

-- The value of one "## Key: value" line in the TOC.
function addon.tocField(key)
    for line in io.lines(ADDON_DIR .. ADDON_NAME .. ".toc") do
        local value = line:match("^## " .. key .. ":%s*(.-)%s*$")
        if value then
            return value
        end
    end
end

return addon
