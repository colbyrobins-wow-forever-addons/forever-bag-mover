ForeverBagMoverFilters = {}
local filters = ForeverBagMoverFilters
filters.options = {
    {label = "Campfire", category = "campfire", query = ""},
    {label = "All items", query = ""},
    {label = "Food", query = "food"},
    {label = "Drinks", query = "drink"},
    {label = "Potions", query = "potion"},
    {label = "Quest items", category = "quest", query = ""},
    {label = "Reagents", category = "reagents", query = ""},
    {label = "Equipment", category = "equipment", query = ""},
    {label = "Junk", category = "junk", query = ""},
}
-- All items: the filter in use until another is picked.
filters.default = 2
filters.selected = filters.default
-- Category dimming uses an overlay texture we own. Calling Blizzard's
-- SetMatchesSearch (or hooking it) from addon code taints the item button's
-- search/context fields, and the secure right-click path then blocks
-- UseContainerItem for consumables ("Interface action failed").
local overlays = setmetatable({}, {__mode = "k"})

local function SetDimmed(button, dimmed)
    local overlay = overlays[button]
    if not overlay then
        if not dimmed then return end
        overlay = button:CreateTexture(nil, "OVERLAY", nil, 7)
        overlay:SetAllPoints()
        overlay:SetColorTexture(0, 0, 0, 0.8)
        overlays[button] = overlay
    end
    if dimmed then overlay:Show() else overlay:Hide() end
end

function filters.IsDimmed(button)
    local overlay = overlays[button]
    return overlay ~= nil and overlay:IsShown()
end

-- Newer clients report items that cannot be equipped as NON_EQUIP_IGNORE. Bags,
-- quivers, and ammo have a slot but are not gear.
local notGear = {
    [""] = true,
    INVTYPE_NON_EQUIP = true,
    INVTYPE_NON_EQUIP_IGNORE = true,
    INVTYPE_BAG = true,
    INVTYPE_QUIVER = true,
    INVTYPE_AMMO = true,
}

-- Campfire kits and everything placed beside a campfire, by item ID (Forever
-- 1.60.1). Camp items added in later builds belong here too.
local campfireItems = {}
for _, id in ipairs({
    279981, 279961, 279974, -- Basic, Journeyman, and Expert Campfire Kit
    279957, 279982, -- Cooking: Cookie's Feast, Iron Oven
    279956, 279970, 279990, -- Alchemy: Mana Well, Fermenter, Alchemy Laboratory
    279944, 279988, 279955, -- Blacksmithing: Sharpening Wheel, Anvil, Master Forge
    279976, 279985, 279987, -- Enchanting: Enchanted Lute, Arcane Salvager, Arcane Forge
    279950, 279949, 279989, -- Engineering: Reagent Bot, Repair Bot, Anarchist's Workbench
    279968, 279940, 279951, -- First Aid: First Aid Kit, Toxin Study, Plague Doctor's Laboratory
    279967, 279965, 279966, -- Fishing: Fish Bowl, Fishing Rack, Fishing Hut
    279962, 279964, 279947, -- Herbalism: Incense Candle, Greenhouse, Seed Hybridizer
    279978, 279941, 279945, -- Leatherworking: Camp Tent, Tanning Rack, Sewing Machine
    279960, 279948, 279952, -- Mining: Lodestone, Rock Garden, Molten Foundry
    279979, 279969, 279938, -- Skinning: Camp Chair, Field Guide, Trapper's Workbench
    279972, 279973, 279943, 279959, -- Tailoring: Faction Banner (one per faction), Spinning Wheel, Loom
}) do campfireItems[id] = true end

function filters.Matches(category, info, classID, equipLoc, quest)
    if not category then return true end
    if not info or not info.itemID then return false end
    if category == "campfire" then return campfireItems[info.itemID] == true end
    if category == "junk" then return info.quality == 0 end
    if category == "quest" then
        return classID == 12 or (quest and (quest.isQuestItem or quest.questID ~= nil)) or false
    end
    if category == "reagents" then return classID == 5 or classID == 7 end
    if category == "equipment" then
        return equipLoc ~= nil and not notGear[equipLoc]
    end
    return false
end

local function ApplyButton(button, bagID)
    local category = filters.options[filters.selected].category
    if not category or not C_Container then
        SetDimmed(button, false)
        return
    end
    local bag = button.GetBagID and button:GetBagID() or bagID
    if type(bag) ~= "number" or bag < 0 or bag > (NUM_TOTAL_BAG_FRAMES or 5) then return end
    local slot = button:GetID()
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local classID, equipLoc
    if info and info.itemID then
        local getInfo = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
        if getInfo then
            local _, _, _, location, _, itemClass = getInfo(info.itemID)
            equipLoc, classID = location, itemClass
        end
    end
    local quest = category == "quest" and C_Container.GetContainerItemQuestInfo
        and C_Container.GetContainerItemQuestInfo(bag, slot)
    SetDimmed(button, not filters.Matches(category, info, classID, equipLoc, quest))
end

-- Back to All items, clearing every dimmed slot, including ones in closed bags.
function filters.Reset()
    filters.selected = filters.default
    for _, overlay in pairs(overlays) do overlay:Hide() end
end

function filters.Apply(frame, bagID)
    if not frame:IsShown() then return end
    if frame.EnumerateValidItems then
        for _, button in frame:EnumerateValidItems() do ApplyButton(button, bagID) end
    elseif frame.Items then
        for _, button in ipairs(frame.Items) do ApplyButton(button, bagID) end
    end
end
