-- Whose lists a character uses: the ones all its account's characters share, or its own. No WoW API here.
local _, ns = ...

local Lists = {}
ns.Lists = Lists

-- A copy that shares no table with the original, so a change to one never shows in the other.
local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for key, inner in pairs(value) do
        out[key] = copy(inner)
    end
    return out
end

-- Whether the character uses its own lists. character: "Name-Realm" (Spec.characterKey), or nil while the
-- game can't say; that counts as no.
function Lists.isSeparate(db, character)
    local own = character and db.characters[character]
    return own ~= nil and own.separate
end

-- The lists the character uses, { [listKey] = rows }. It is the saved table itself, so changes to it are kept.
function Lists.of(db, character)
    if Lists.isSeparate(db, character) then
        return db.characters[character].lists
    end
    return db.lists
end

-- Turns the character's own lists on or off. The first time they start as a copy of the shared ones. Turning
-- them off keeps them, and turning them on again brings them back as they were.
function Lists.setSeparate(db, character, on)
    if not character then
        return
    end
    local own = db.characters[character]
    if own then
        own.separate = on
    elseif on then
        db.characters[character] = { separate = true, lists = copy(db.lists) }
    end
end
