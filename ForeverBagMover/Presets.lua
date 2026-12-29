-- Account-wide snapshots store normalized coordinates for different UI sizes.
ForeverBagMoverPresets = {}

local function Finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function ValidKey(key)
    if type(key) ~= "string" then return false end
    if key == "combined" then return true end
    key = key:gsub("^combined%-", "")
    return key == "keyring" or key:match("^bag%d+$") ~= nil
end

-- Glue offsets are UI pixels, like bag sizes, so they are not normalized.
local function CopyGlue(glue)
    if ForeverBagMoverLayout.ValidGlue(glue) then
        return {h = glue.h, v = glue.v, dx = glue.dx, dy = glue.dy}
    end
end

function ForeverBagMoverPresets.Capture(positions, width, height)
    local snapshot = {version = 1, positions = {}}
    for key, position in pairs(positions) do
        if ValidKey(key) and type(position) == "table" and Finite(position.x) and Finite(position.y) then
            snapshot.positions[key] = {x = position.x / width, y = position.y / height,
                glue = CopyGlue(position.glue)}
        end
    end
    return snapshot
end

function ForeverBagMoverPresets.Restore(snapshot, width, height)
    if type(snapshot) ~= "table" or snapshot.version ~= 1 or type(snapshot.positions) ~= "table" then
        return nil
    end
    local positions = {}
    for key, position in pairs(snapshot.positions) do
        if ValidKey(key) and type(position) == "table" and Finite(position.x) and Finite(position.y) then
            positions[key] = {
                x = math.max(0, math.min(1, position.x)) * width,
                y = math.max(0, math.min(1, position.y)) * height,
                glue = CopyGlue(position.glue),
            }
        else
            return nil
        end
    end
    ForeverBagMoverLayout.SplitStyles(positions)
    return positions
end

-- The bag style a preset was saved with, "combined" or "separate". Presets from
-- before that was recorded count only if they hold a single style; else nil.
function ForeverBagMoverPresets.Style(snapshot)
    if type(snapshot) ~= "table" then return nil end
    if snapshot.style == "combined" or snapshot.style == "separate" then return snapshot.style end
    if type(snapshot.positions) ~= "table" then return nil end
    local combined, separate = snapshot.positions.combined ~= nil, false
    for key in pairs(snapshot.positions) do
        -- The reagent bag (bag5) and key ring were shared by both styles.
        if type(key) == "string" and key:match("^bag[0-4]$") then separate = true end
    end
    if combined == separate then return nil end
    return combined and "combined" or "separate"
end

function ForeverBagMoverPresets.Name(value)
    local name = value:match("^%s*(.-)%s*$")
    if name == "" or #name > 40 or name:find("[%c|]") then return nil end
    return name
end

function ForeverBagMoverPresets.Names(entries, excluded)
    local names = {}
    for name in pairs(entries) do
        if type(name) == "string" and name ~= excluded then table.insert(names, name) end
    end
    table.sort(names)
    return names
end
