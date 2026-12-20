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
