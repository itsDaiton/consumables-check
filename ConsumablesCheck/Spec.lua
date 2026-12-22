-- Which list is active for a character. Pure Lua: Core.lua reads the talents and passes them in.
-- A tree is { key = stable token, name = what the player reads, points = points spent }.
local _, ns = ...

local Spec = {}
ns.Spec = Spec

-- The tree with the most points, or nil when no points are spent or two trees share the lead.
function Spec.primaryTree(trees)
    local best, tied = nil, false
    for _, tree in ipairs(trees) do
        if not best or tree.points > best.points then
            best, tied = tree, false
        elseif tree.points == best.points then
            tied = true
        end
    end
    if not best or best.points == 0 or tied then
        return nil
    end
    return best
end

Spec.GENERAL = "General"

-- The key of the active list and how it was chosen: "manual" (the character's override), "auto" (the
-- primary tree), or "fallback" (the class's General list, before any points or on a tie).
-- classFile is the game's language-independent class token, such as "WARRIOR".
function Spec.listKey(classFile, trees, override)
    if override then
        return override, "manual"
    end
    local tree = Spec.primaryTree(trees)
    if tree then
        return classFile .. ":" .. tree.key, "auto"
    end
    return classFile .. ":" .. Spec.GENERAL, "fallback"
end

local function trim(text)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The tree whose name starts with what the player typed (any case, spaces ignored), as in "/ccheck spec prot".
-- Returns the tree, or nil and the reason: "none" or "ambiguous" (the start fits more than one tree).
function Spec.findTree(trees, typed)
    local wanted = trim(typed or ""):lower()
    if wanted == "" then
        return nil, "none"
    end
    local found
    for _, tree in ipairs(trees) do
        if tree.name:lower():sub(1, #wanted) == wanted then
            if found then
                return nil, "ambiguous"
            end
            found = tree
        end
    end
    if not found then
        return nil, "none"
    end
    return found
end

-- How saved overrides are keyed: one entry per character, as "Name-Realm".
function Spec.characterKey(name, realm)
    return name .. "-" .. realm
end

-- Forever puts a class's three talent trees side by side in one trait tree (ADR-0004). nodes are
-- { posX, ranks } for every talent; returns the ranks bought per column, left to right, or nil when the
-- nodes don't have three columns. The columns are found by cutting the sorted x positions at their two
-- widest gaps.
function Spec.columnPoints(nodes)
    local xs, seen = {}, {}
    for _, n in ipairs(nodes) do
        if not seen[n.posX] then
            seen[n.posX] = true
            xs[#xs + 1] = n.posX
        end
    end
    table.sort(xs)
    if #xs < 3 then
        return nil
    end

    -- The index after which each of the two widest gaps falls.
    local widest, second = 0, 0
    for i = 1, #xs - 1 do
        local gap = xs[i + 1] - xs[i]
        if widest == 0 or gap > xs[widest + 1] - xs[widest] then
            widest, second = i, widest
        elseif second == 0 or gap > xs[second + 1] - xs[second] then
            second = i
        end
    end
    local firstCut = xs[math.min(widest, second) + 1]
    local secondCut = xs[math.max(widest, second) + 1]

    local points = { 0, 0, 0 }
    for _, n in ipairs(nodes) do
        local column = (n.posX >= secondCut and 3) or (n.posX >= firstCut and 2) or 1
        points[column] = points[column] + n.ranks
    end
    return points
end

-- Each class's tree keys in column order, left to right (ADR-0004). The key goes into saved list keys
-- ("WARRIOR:Fury"), so it never changes; the name the player reads is ns.L.TREES[key]. Only the warrior's
-- order is checked in game so far.
Spec.TREE_KEYS = {
    WARRIOR = { "Arms", "Fury", "Protection" },
    PALADIN = { "Holy", "Protection", "Retribution" },
    HUNTER = { "BeastMastery", "Marksmanship", "Survival" },
    ROGUE = { "Assassination", "Combat", "Subtlety" },
    PRIEST = { "Discipline", "Holy", "Shadow" },
    SHAMAN = { "Elemental", "Enhancement", "Restoration" },
    MAGE = { "Arcane", "Fire", "Frost" },
    WARLOCK = { "Affliction", "Demonology", "Destruction" },
    DRUID = { "Balance", "Feral", "Restoration" },
}

-- The class's three trees as Spec.listKey takes them: { key, name, points }. nil for a class not in
-- TREE_KEYS or talents without three columns; the list then falls back to General.
function Spec.trees(classFile, nodes)
    local keys = Spec.TREE_KEYS[classFile]
    local points = Spec.columnPoints(nodes)
    if not keys or not points then
        return nil
    end
    local trees = {}
    for column, key in ipairs(keys) do
        trees[column] = { key = key, name = ns.L.TREES[key], points = points[column] }
    end
    return trees
end

-- The keys of a class's lists, in the order the picker shows them: its trees left to right, then General.
function Spec.lists(classFile)
    local keys = {}
    for _, tree in ipairs(Spec.TREE_KEYS[classFile] or {}) do
        keys[#keys + 1] = classFile .. ":" .. tree
    end
    keys[#keys + 1] = classFile .. ":" .. Spec.GENERAL
    return keys
end
