-- Events, saved variables, and the only place that calls the WoW API.
local addonName, ns = ...
local L = ns.L

local DB_VERSION = 1

local function newDefaults()
    return {
        version = DB_VERSION,
        enabled = true,
        lists = {},
        overrides = {},
    }
end

-- Fills in anything missing from the saved table and keeps everything already there.
function ns.InitDB(saved)
    local db = type(saved) == "table" and saved or {}
    for key, value in pairs(newDefaults()) do
        if db[key] == nil then
            db[key] = value
        end
    end
    return db
end

local function getVersion()
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = getMetadata and getMetadata(addonName, "Version")
    -- Running from the repo, the packager hasn't replaced the token yet.
    if not version or version:sub(1, 1) == "@" then
        return "dev"
    end
    return version
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, loadedName)
    if event == "ADDON_LOADED" and loadedName == addonName then
        self:UnregisterEvent("ADDON_LOADED")
        ConsumablesCheckDB = ns.InitDB(ConsumablesCheckDB)
        ns.db = ConsumablesCheckDB
        print(L.LOADED:format(L.ADDON_TITLE .. " " .. getVersion()))
    end
end)
