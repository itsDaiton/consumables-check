-- Development-only probe: records what the WoW Forever client offers, into ConsumablesCheckProbeDB.
-- Every WoW global is looked up by name and called through pcall, because any of them may be missing.
-- Nothing personal is saved: no character name, realm name or account name.
local addonName, ns = ...
local Lib = ns.ProbeLib

local MAX_LOG = 300
local TEST_ITEM_ID = 159 -- Refreshing Spring Water: a vendor item every client knows

-- Does each of these exist, and as what type?
local CANDIDATE_APIS = {
    "GetBuildInfo",
    "GetNumSpecGroups",
    "GetNumSpecializations",
    "GetPrimarySpecialization",
    "GetSpecialization",
    "GetSpecializationInfo",
    "GetActiveTalentGroup",
    "GetNumTalentTabs",
    "GetTalentTabInfo",
    "C_SpecializationInfo.GetSpecialization",
    "C_SpecializationInfo.GetSpecializationInfo",
    "C_SpecializationInfo.GetActiveSpecGroup",
    "C_SpecializationInfo.GetSpecIDs",
    "C_ClassTalents.GetActiveConfigID",
    "C_ClassTalents.GetConfigIDsBySpecID",
    "C_Traits.GetConfigInfo",
    "C_Traits.GetTreeInfo",
    "C_Traits.GetTreeNodes",
    "C_Traits.GetNodeInfo",
    "C_Traits.GetSubTreeInfo",
    "C_Traits.GetEntryInfo",
    "C_Traits.GetDefinitionInfo",
    "C_Traits.GetTreeCurrencyInfo",
    "C_Spell.GetSpellName",
    "C_Item.GetItemCount",
    "C_Item.GetItemNameByID",
    "C_Item.GetItemIconByID",
    "C_Item.GetItemInfoInstant",
    "C_Item.RequestLoadItemDataByID",
    "GetItemInfoFromHyperlink",
    "C_Container.GetContainerNumSlots",
    "C_Container.GetContainerItemInfo",
    "C_AddOns.GetAddOnMetadata",
    "GetAddOnMetadata",
    "GetNormalizedRealmName",
    "UnitClass",
    "UnitClassBase",
    "UnitLevel",
    "ChatEdit_InsertLink",
    "hooksecurefunc",
    "CharacterFrame",
    "PaperDollFrame",
}

-- Registering an unknown event throws on Forever, so each one is tried on its own.
local CANDIDATE_EVENTS = {
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_LEVEL_UP",
    "ACTIVE_TALENT_GROUP_CHANGED",
    "PLAYER_TALENT_UPDATE",
    "CHARACTER_POINTS_CHANGED",
    "PLAYER_SPECIALIZATION_CHANGED",
    "ACTIVE_PLAYER_SPECIALIZATION_CHANGED",
    "ACTIVE_COMBAT_CONFIG_CHANGED",
    "SPECIALIZATION_CHANGE_CAST_FAILED",
    "TRAIT_CONFIG_UPDATED",
    "TRAIT_CONFIG_LIST_UPDATED",
    "TRAIT_TREE_CHANGED",
    "TRAIT_NODE_CHANGED",
    "BAG_UPDATE",
    "BAG_UPDATE_DELAYED",
    "GET_ITEM_INFO_RECEIVED",
    "ITEM_DATA_LOAD_RESULT",
    "LEARNED_SPELL_IN_TAB", -- reported missing on the beta: a control for the pcall check
}

-- Too frequent to log one by one: only counted.
local COUNTED_ONLY = {
    BAG_UPDATE = true,
    BAG_UPDATE_DELAYED = true,
    TRAIT_NODE_CHANGED = true,
    GET_ITEM_INFO_RECEIVED = true,
    ITEM_DATA_LOAD_RESULT = true,
}

local db

local function api(path)
    return Lib.resolve(_G, path)
end

local function say(message)
    print("|cff33ff99CC probe|r " .. message)
end

local function now()
    return Lib.first(Lib.call(api("date"), "%Y-%m-%d %H:%M:%S"))
end

local function log(name, ...)
    if not db then
        return
    end
    local args = {}
    for i = 1, select("#", ...) do
        args[i] = tostring((select(i, ...)))
    end
    if #db.events < MAX_LOG then
        db.events[#db.events + 1] = { at = now(), time = Lib.first(Lib.call(api("GetTime"))), name = name, args = args }
    end
end

local function snapshotApis()
    local found = {}
    for _, path in ipairs(CANDIDATE_APIS) do
        found[path] = type(api(path))
    end
    return found
end

local function snapshotClient()
    return {
        buildInfo = Lib.call(api("GetBuildInfo")),
        projectID = api("WOW_PROJECT_ID"),
        mainlineProjectID = api("WOW_PROJECT_MAINLINE"),
    }
end

local function snapshotPlayer()
    local realm = Lib.first(Lib.call(api("GetNormalizedRealmName")))
    return {
        class = Lib.call(api("UnitClass"), "player"),
        classBase = Lib.call(api("UnitClassBase"), "player"),
        level = Lib.call(api("UnitLevel"), "player"),
        -- Only the shape of the realm name, never the name: is it usable as a "Name-Realm" key?
        realmNameType = type(realm),
        realmNameHasSpace = type(realm) == "string" and realm:find(" ") ~= nil or nil,
    }
end

-- The talent behind a purchased node: entry -> definition -> spell -> name.
local function describeNode(configID, node)
    local entryID = (node.activeEntry and node.activeEntry.entryID) or (node.entryIDs and node.entryIDs[1])
    local entry = entryID and Lib.first(Lib.call(api("C_Traits.GetEntryInfo"), configID, entryID))
    local definitionID = type(entry) == "table" and entry.definitionID or nil
    local definition = definitionID and Lib.first(Lib.call(api("C_Traits.GetDefinitionInfo"), definitionID))
    local spellID = type(definition) == "table" and definition.spellID or nil
    return {
        nodeID = node.ID,
        subTreeID = node.subTreeID,
        posX = node.posX,
        posY = node.posY,
        ranks = node.ranksPurchased,
        spellID = spellID,
        name = spellID and Lib.first(Lib.call(api("C_Spell.GetSpellName"), spellID)) or nil,
    }
end

local function snapshotTree(configID, treeID)
    local tree = {
        treeID = treeID,
        info = Lib.call(api("C_Traits.GetTreeInfo"), configID, treeID),
        currency = Lib.call(api("C_Traits.GetTreeCurrencyInfo"), configID, treeID, false),
        nodes = {}, -- "nodeID|posX|posY|subTreeID|purchased/max", one per node
        purchased = {},
        subTrees = {},
    }
    local nodeIDs = Lib.first(Lib.call(api("C_Traits.GetTreeNodes"), treeID))
    local summaries = {}
    for _, nodeID in ipairs(type(nodeIDs) == "table" and nodeIDs or {}) do
        local node = Lib.first(Lib.call(api("C_Traits.GetNodeInfo"), configID, nodeID))
        if type(node) == "table" then
            summaries[#summaries + 1] = { subTreeID = node.subTreeID, ranksPurchased = node.ranksPurchased }
            tree.nodes[#tree.nodes + 1] = table.concat({
                tostring(nodeID),
                tostring(node.posX),
                tostring(node.posY),
                tostring(node.subTreeID),
                tostring(node.ranksPurchased) .. "/" .. tostring(node.maxRanks),
            }, "|")
            if (node.ranksPurchased or 0) > 0 then
                tree.purchased[#tree.purchased + 1] = describeNode(configID, node)
            end
            if node.subTreeID and not tree.subTrees[node.subTreeID] then
                tree.subTrees[node.subTreeID] = Lib.call(api("C_Traits.GetSubTreeInfo"), configID, node.subTreeID)
            end
        end
    end
    tree.pointsBySubTree = Lib.pointsByGroup(summaries)
    return tree
end

local function snapshotTalents()
    local talents = {
        numSpecGroups = Lib.call(api("GetNumSpecGroups")),
        activeSpecGroup = Lib.call(api("C_SpecializationInfo.GetActiveSpecGroup")),
        specialization = Lib.call(api("C_SpecializationInfo.GetSpecialization")),
        primarySpecialization = Lib.call(api("GetPrimarySpecialization")),
        numSpecializations = Lib.call(api("GetNumSpecializations")),
        specializations = {},
        activeConfigID = Lib.call(api("C_ClassTalents.GetActiveConfigID")),
        trees = {},
    }
    local count = tonumber(Lib.first(talents.numSpecializations)) or 0
    for index = 1, count do
        talents.specializations[index] = Lib.call(api("C_SpecializationInfo.GetSpecializationInfo"), index)
    end
    local configID = Lib.first(talents.activeConfigID)
    if configID then
        talents.configInfo = Lib.call(api("C_Traits.GetConfigInfo"), configID)
        local config = Lib.first(talents.configInfo)
        local treeIDs = type(config) == "table" and config.treeIDs or {}
        for _, treeID in ipairs(treeIDs) do
            talents.trees[#talents.trees + 1] = snapshotTree(configID, treeID)
        end
    end
    return talents
end

local function snapshotItems()
    return {
        itemID = TEST_ITEM_ID,
        count = Lib.call(api("C_Item.GetItemCount"), TEST_ITEM_ID),
        countWithBank = Lib.call(api("C_Item.GetItemCount"), TEST_ITEM_ID, true),
        name = Lib.call(api("C_Item.GetItemNameByID"), TEST_ITEM_ID),
        icon = Lib.call(api("C_Item.GetItemIconByID"), TEST_ITEM_ID),
        instant = Lib.call(api("C_Item.GetItemInfoInstant"), TEST_ITEM_ID),
        backpackSlots = Lib.call(api("C_Container.GetContainerNumSlots"), 0),
    }
end

local function frameState(name)
    local frame = api(name)
    if type(frame) ~= "table" then
        return { exists = false }
    end
    return {
        exists = true,
        shown = Lib.first(Lib.call(frame.IsShown, frame)),
        width = Lib.first(Lib.call(frame.GetWidth, frame)),
        height = Lib.first(Lib.call(frame.GetHeight, frame)),
    }
end

local function summary(snapshot)
    local parts = {
        "spec group " .. tostring(Lib.first(snapshot.talents.activeSpecGroup)),
        "spec " .. tostring(Lib.first(snapshot.talents.specialization)),
    }
    for _, tree in ipairs(snapshot.talents.trees) do
        local points = {}
        for group, total in pairs(tree.pointsBySubTree) do
            points[#points + 1] = tostring(group) .. "=" .. total
        end
        parts[#parts + 1] = "tree " .. tostring(tree.treeID) .. " {" .. table.concat(points, " ") .. "}"
    end
    return table.concat(parts, ", ")
end

local function takeSnapshot(label)
    local snapshot = {
        at = now(),
        apis = snapshotApis(),
        client = snapshotClient(),
        player = snapshotPlayer(),
        talents = snapshotTalents(),
        items = snapshotItems(),
        characterFrame = frameState("CharacterFrame"),
        paperDollFrame = frameState("PaperDollFrame"),
    }
    db.snapshots[label] = Lib.plain(snapshot)
    say("saved snapshot '" .. label .. "': " .. summary(snapshot))
end

local function hookCharacterFrame()
    local frame = api("CharacterFrame")
    if type(frame) ~= "table" or type(frame.HookScript) ~= "function" then
        db.characterFrameHook = "no CharacterFrame:HookScript"
        return
    end
    local hooked = Lib.call(frame.HookScript, frame, "OnShow", function()
        log("CharacterFrame:OnShow")
    end)
    db.characterFrameHook = hooked.ok and "hooked" or ("failed: " .. tostring(hooked.error))
end

local function onAddonLoaded(registered)
    local wasLoaded = type(ConsumablesCheckProbeDB) == "table"
    ConsumablesCheckProbeDB = wasLoaded and ConsumablesCheckProbeDB or {}
    db = ConsumablesCheckProbeDB
    db.runs = (db.runs or 0) + 1
    db.loads = db.loads or {}
    db.loads[#db.loads + 1] = { run = db.runs, savedVariablesCameBack = wasLoaded, at = now() }
    db.events = db.events or {}
    db.eventCounts = db.eventCounts or {}
    db.snapshots = db.snapshots or {}
    db.registeredEvents = registered
    hookCharacterFrame()
    say(
        "run "
            .. db.runs
            .. ", saved data "
            .. (wasLoaded and "came back" or "did NOT come back")
            .. ". Type /ccprobe <label> to take a snapshot."
    )
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")

local registered = {}
for _, event in ipairs(CANDIDATE_EVENTS) do
    registered[event] = pcall(eventFrame.RegisterEvent, eventFrame, event)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local loadedName = ...
        if loadedName == addonName then
            onAddonLoaded(registered)
        end
        return
    end
    if not db then
        return
    end
    db.eventCounts[event] = (db.eventCounts[event] or 0) + 1
    if not COUNTED_ONLY[event] then
        log(event, ...)
        say("event " .. event)
    end
end)

SLASH_CCPROBE1 = "/ccprobe"
SlashCmdList.CCPROBE = function(message)
    if not db then
        say("not ready yet")
        return
    end
    local label = message and message:match("%S+")
    if not label then
        local count = 0
        for _ in pairs(db.snapshots) do
            count = count + 1
        end
        label = "snapshot" .. (count + 1)
    end
    takeSnapshot(label)
end
