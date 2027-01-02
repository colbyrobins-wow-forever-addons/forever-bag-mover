local addonName = ...
local events = CreateFrame("Frame")
local handles = {}
local applying = false
local ready = false
local draftPositions
local draftScale
local draftScales
local panel
local snapping = true
local moveGroup = false
local spacing = 8
local guides = {}
local Refresh
local UpdateHandleGeometry
local BeginArrange
local FinishArrange
-- The ready-made layout last picked for this draft, if it is still in use.
local designChoice
-- The bag whose size the panel shows, or nil for all bags.
local sizeKey
-- Unscaled sizes of bags seen open, to place closed ones when resizing them.
local knownSizes = {}
-- Shows the current settings in the panel; does nothing until it is created.
local SyncPanel = function() end
-- Shows only the bag size, which changes many times during a corner drag.
local SyncSize = function() end
-- Shows which preset the bags match after the draft layout changed; also does
-- nothing until the panel is created. Pass true when opening the panel to drop
-- an earlier pick.
local LayoutChanged = function() end

local function Message(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff80d0ffForever Bag Mover:|r " .. text)
end

-- Runs a callback once the game's current event or call has finished.
local function NextFrame(callback)
    if C_Timer and C_Timer.After then C_Timer.After(0, callback) else callback() end
end

local function CharacterKey()
    local name = UnitName("player")
    local realm = GetRealmName()
    if not name or not realm then return nil end
    return name .. " - " .. realm
end

local function RememberCharacter()
    local key = CharacterKey()
    if ready and key then
        ForeverBagMoverSharedDB.characters[key] = ForeverBagMoverPresets.Capture(
            ForeverBagMoverDB.positions, UIParent:GetWidth(), UIParent:GetHeight())
    end
end

local function AddControlBorder(control)
    for _, edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local line = control:CreateTexture(nil, "BORDER")
        line:SetColorTexture(1, 0.78, 0.3, 0.95)
        if edge == "TOP" or edge == "BOTTOM" then
            line:SetHeight(1)
            line:SetPoint(edge .. "LEFT", control, edge .. "LEFT")
            line:SetPoint(edge .. "RIGHT", control, edge .. "RIGHT")
        else
            line:SetWidth(1)
            line:SetPoint("TOP" .. edge, control, "TOP" .. edge)
            line:SetPoint("BOTTOM" .. edge, control, "BOTTOM" .. edge)
        end
    end
end

local KEYRING_ID = KEYRING_CONTAINER or -2

-- Blizzard reopens the bags while the setting is still changing, before the
-- CVar has its new value, so ask the bag code itself which style is in use.
local function UsingCombinedBags()
    local manager = ContainerFrameSettingsManager
    if manager and manager.IsUsingCombinedBags then return manager:IsUsingCombinedBags() end
    return GetCVarBool("combinedBags")
end

-- The reagent bag and key ring stay separate windows beside the combined bag;
-- there they use their own keys, apart from their place among separate bags.
local function GetBagKey(frame)
    if frame == ContainerFrameCombinedBags then
        return "combined"
    end
    local id = frame.GetBagID and frame:GetBagID() or frame:GetID()
    local key
    if id == KEYRING_ID then
        key = "keyring"
    elseif type(id) == "number" and id >= 0 and id <= (NUM_TOTAL_BAG_FRAMES or 5) then
        key = "bag" .. id
    end
    if key and key ~= "bag0" and UsingCombinedBags() then
        key = ForeverBagMoverLayout.CombinedPrefix .. key
    end
    return key
end

local COMBINED_KEYRING = ForeverBagMoverLayout.CombinedPrefix .. "keyring"

-- The reagent bag and key ring sit beside the combined bag until the player
-- places them.
local function BesideByDefault(key)
    return key:match("^combined%-") ~= nil
end

local function Positions()
    return draftPositions or ForeverBagMoverDB.positions
end

-- Bags within this distance of the combined bag are glued to it.
local function GlueTolerance()
    return math.max(spacing, 8) + 4
end

-- Free move lets bags be dragged without arrange mode; drops save directly.
local function FreeMove()
    return ready and ForeverBagMoverDB.freeMove == true
end

local function CanDrag()
    return draftPositions ~= nil or FreeMove()
end

local function CopyPositions(source)
    local result = {}
    for key, position in pairs(source) do
        if type(position) == "table" then
            local glue = ForeverBagMoverLayout.ValidGlue(position.glue) and position.glue
            result[key] = {x = position.x, y = position.y, glue = glue and
                {h = glue.h, v = glue.v, dx = glue.dx, dy = glue.dy} or nil}
        end
    end
    return result
end

local function HasPosition(db)
    return type(db) == "table" and type(db.x) == "number" and type(db.y) == "number"
        and db.x == db.x and db.y == db.y
        and math.abs(db.x) < math.huge and math.abs(db.y) < math.huge
end

-- Keeps a bag's top-right corner on screen, given its scaled size.
local function Clamp(x, y, width, height)
    return math.min(UIParent:GetWidth(), math.max(width, x)),
        math.min(UIParent:GetHeight() - 28, math.max(height, y))
end

-- Where the combined bag is (or will be) drawn, or nil while it is closed.
local function CombinedRect()
    local frame = ContainerFrameCombinedBags
    if not frame or not frame:IsShown() then return nil end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width, height = frame:GetWidth() * scale, frame:GetHeight() * scale
    local position = Positions().combined
    if HasPosition(position) then
        local x, y = Clamp(position.x, position.y, width, height)
        return {x = x, y = y, w = width, h = height}
    end
    local right, top = frame:GetRight(), frame:GetTop()
    if right and top then
        return {x = right * scale, y = top * scale, w = width, h = height}
    end
end

local function ScaledSize(frame)
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return frame:GetWidth() * scale, frame:GetHeight() * scale
end

-- A bag's saved position. Glued bags follow the open combined bag; while it
-- is closed they keep the last position they had beside it. Returns nil if the
-- bag was never placed, or if the screen edge would push it over that bag.
local function SavedSpot(key, frame)
    local position = Positions()[key]
    if not HasPosition(position) then return nil end
    local anchor = key ~= "combined" and ForeverBagMoverLayout.ValidGlue(position.glue) and CombinedRect()
    if anchor then
        local x, y = ForeverBagMoverLayout.GluedPosition(position.glue, anchor)
        local width, height = ScaledSize(frame)
        local shownX, shownY = Clamp(x, y, width, height)
        if (shownX ~= x or shownY ~= y) and ForeverBagMoverLayout.Overlaps(
            {x = shownX, y = shownY, w = width, h = height}, anchor) then return nil end
        position.x, position.y = x, y
    end
    return position
end

-- Where a bag goes: its saved position, or else a free spot beside the combined
-- bag. Returns nil when Blizzard places it.
local function Resolve(key, frame)
    local position = SavedSpot(key, frame)
    if position then return position end
    position = Positions()[key]
    local glued = HasPosition(position)
    -- Until the combined bag is moved, Blizzard places the bags beside it too.
    local anchor = (glued or BesideByDefault(key) and HasPosition(Positions().combined)) and CombinedRect()
    if not anchor then return nil end
    local taken = {anchor}
    for other in pairs(handles) do
        local otherKey = other ~= frame and other:IsShown() and GetBagKey(other)
        if otherKey and BesideByDefault(otherKey) then
            -- The key ring makes way for the reagent bag, which only makes way
            -- for a key ring the player placed.
            local spot
            if key == COMBINED_KEYRING then spot = Resolve(otherKey, other) else spot = SavedSpot(otherKey, other) end
            if spot then
                local width, height = ScaledSize(other)
                table.insert(taken, {x = spot.x, y = spot.y, w = width, h = height})
            end
        end
    end
    local width, height = ScaledSize(frame)
    local x, y = ForeverBagMoverLayout.Beside(width, height, taken, UIParent:GetWidth(), UIParent:GetHeight() - 28)
    if not glued then return {x = x, y = y} end
    -- The glue is kept, so the bag returns to its side once there is room.
    position.x, position.y = x, y
    return position
end

local function BagScale(key)
    local overrides = draftScales or ForeverBagMoverDB.scales
    return overrides[key] or draftScale or ForeverBagMoverDB.scale
end

local function DraftScales()
    if not draftScales then
        draftScales = {}
        for key, value in pairs(ForeverBagMoverDB.scales) do draftScales[key] = value end
    end
    return draftScales
end

-- Every bag of the style in use, open or not.
local function StyleKeys()
    if UsingCombinedBags() then
        local prefix = ForeverBagMoverLayout.CombinedPrefix
        return {"combined", prefix .. "bag5", COMBINED_KEYRING}
    end
    local keys = {}
    for id = 0, (NUM_TOTAL_BAG_FRAMES or 5) do table.insert(keys, "bag" .. id) end
    table.insert(keys, "keyring")
    return keys
end

local function BagLabel(key)
    if key == "combined" then return "Combined bag" end
    key = key:gsub("^combined%-", "")
    if key == "keyring" then return "Key ring" end
    if key == "bag0" then return "Backpack" end
    if key == "bag5" then return "Reagent bag" end
    return "Bag " .. key:match("%d+")
end

-- True when a bag moves with the combined bag: glued, or not yet placed.
local function IsAttached(key)
    local position = Positions()[key]
    if HasPosition(position) then return position.glue ~= nil end
    return BesideByDefault(key)
end

-- True when a bag has no spot of its own and the open combined bag carries it.
local function IsFollowing(key)
    return BesideByDefault(key) and not HasPosition(Positions()[key])
        and HasPosition(Positions().combined) and CombinedRect() ~= nil
end

-- A frame or hook can throw during layout. Always release the recursion guard
-- before propagating the error so later drags and presets can still apply.
local function GuardedApply(fn, ...)
    applying = true
    local ok, err = pcall(fn, ...)
    applying = false
    if not ok then error(err, 0) end
end

local function PlaceFrame(frame, position)
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y = Clamp(position.x, position.y, frame:GetWidth() * scale, frame:GetHeight() * scale)
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

local function ApplyPosition(frame)
    if applying or not ready then return end
    -- Blizzard can relayout bags when opened in combat. Restore ordinary bag
    -- frames, but leave protected frames alone until PLAYER_REGEN_ENABLED.
    if InCombatLockdown() and (not frame.IsProtected or frame:IsProtected()) then return end
    local key = GetBagKey(frame)
    if key and frame:IsShown() and not InCombatLockdown() then
        GuardedApply(frame.SetScale, frame, BagScale(key) / 100)
    end
    local position = key and frame:IsShown() and Resolve(key, frame)
    if not position then
        return
    end
    GuardedApply(PlaceFrame, frame, position)
    -- Whatever moved the combined bag, bring the bags attached to it along.
    -- The key ring also makes way for the reagent bag.
    if key == "combined" or (BesideByDefault(key) and key ~= COMBINED_KEYRING) then
        for other in pairs(handles) do
            local otherKey = other ~= frame and GetBagKey(other)
            if otherKey and IsAttached(otherKey) and (key == "combined" or otherKey == COMBINED_KEYRING) then
                ApplyPosition(other)
            end
        end
    end
end

local function VisibleBags()
    local bags = {}
    for frame in pairs(handles) do
        local key = GetBagKey(frame)
        if key and frame:IsShown() then
            local position = Resolve(key, frame)
            local right, top = frame:GetRight(), frame:GetTop()
            if HasPosition(position) or (right and top) then
                local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
                local width, height = ScaledSize(frame)
                knownSizes[key] = {w = frame:GetWidth(), h = frame:GetHeight()}
                local x, y
                if HasPosition(position) then x, y = Clamp(position.x, position.y, width, height)
                else x, y = right * scale, top * scale end
                table.insert(bags, {key = key, frame = frame, x = x, y = y, w = width, h = height,
                    placed = HasPosition(position)})
            end
        end
    end
    table.sort(bags, function(a, b) return a.key < b.key end)
    return bags
end

-- Blizzard's column can reach above the limit in Clamp, which would push its top
-- bag onto the one below. Lowers the touching bags under it by the same amount.
local function LowerColumn(positions, bags, bag)
    local drop = bag.y - (UIParent:GetHeight() - 28)
    if drop <= 0 then return end
    while bag do
        positions[bag.key] = {x = bag.x, y = bag.y - drop}
        local below
        for _, other in ipairs(bags) do
            local gap = bag.y - bag.h - other.y
            if other ~= bag and math.abs(other.x - bag.x) <= 1 and gap > -1 and gap <= 12 then below = other end
        end
        bag = below
    end
end

-- Gives open bags still at Blizzard's default a position of their own. Bags
-- kept beside the combined bag stay that way, and the key ring always does,
-- since it may not touch the combined bag. `key` is the bag being changed.
local function PinBags(positions, bags, key)
    local placed = HasPosition(positions.combined)
    local pinned = {}
    for _, bag in ipairs(bags) do
        local follows = bag.key ~= key and BesideByDefault(bag.key) and (placed or bag.key == COMBINED_KEYRING)
        if not follows and not HasPosition(positions[bag.key]) then
            positions[bag.key] = {x = bag.x, y = bag.y}
            table.insert(pinned, bag)
        end
    end
    if UsingCombinedBags() then return end
    for _, bag in ipairs(pinned) do LowerColumn(positions, bags, bag) end
end

-- Glue every open bag that was placed against the combined bag. Moving a bag
-- itself drops its glue first, so bags that only follow keep theirs, even while
-- the screen edge has them on another side.
local function UpdateGlue(positions, bags)
    local anchor
    for _, bag in ipairs(bags) do
        if bag.key == "combined" then anchor = bag end
    end
    if not anchor then return end
    for _, bag in ipairs(bags) do
        local position = positions[bag.key]
        if bag.key ~= "combined" and HasPosition(position) and not position.glue then
            position.glue = ForeverBagMoverLayout.Glue(bag, anchor, GlueTolerance())
        end
    end
end

local function ShowGuides(x, y)
    for index, coordinate in ipairs({x or false, y or false}) do
        local guide = guides[index]
        if coordinate then
            if not guide then
                guide = CreateFrame("Frame", nil, UIParent)
                guide:SetFrameStrata("TOOLTIP")
                local texture = guide:CreateTexture(nil, "OVERLAY")
                texture:SetAllPoints()
                texture:SetColorTexture(0.2, 0.9, 1, 0.8)
                guides[index] = guide
            end
            guide:ClearAllPoints()
            guide:SetSize(index == 1 and 1 or UIParent:GetWidth(),
                index == 1 and UIParent:GetHeight() or 1)
            guide:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT",
                index == 1 and coordinate or 0, index == 2 and coordinate or 0)
            guide:Show()
        elseif guide then guide:Hide() end
    end
end

local function ShownBag(key)
    for frame in pairs(handles) do
        if frame:IsShown() and GetBagKey(frame) == key then return frame end
    end
end

-- Opt-in "Key ring with bags": the key ring opens with the backpack (or the
-- combined bag) and closes with it. Skipped in combat, so addon code never
-- opens or closes bag windows there; PLAYER_REGEN_ENABLED catches up.
local function SyncKeyring()
    if not ready or not ForeverBagMoverDB.keyringWithBags or InCombatLockdown() then return end
    local keyring = ShownBag("keyring") or ShownBag(COMBINED_KEYRING)
    if ShownBag("bag0") or ShownBag("combined") then
        if not keyring then
            if ToggleKeyRing then ToggleKeyRing()
            elseif OpenBag then OpenBag(KEYRING_ID) end
        end
    elseif keyring then
        if CloseBag then CloseBag(KEYRING_ID) else keyring:Hide() end
    end
end

-- Run after Blizzard finishes opening or closing bags, outside its call stack.
local function SyncKeyringSoon()
    NextFrame(SyncKeyring)
end

local function Attach(frame)
    if not frame or handles[frame] then
        return
    end
    local handle = CreateFrame("Button", nil, UIParent)
    handles[frame] = handle
    local toggle = CreateFrame("Button", nil, frame)
    handle.toggle = toggle
    toggle:SetSize(20, 20)
    toggle:SetFrameStrata("DIALOG")
    toggle:SetFrameLevel(frame:GetFrameLevel() + 20)
    toggle:ClearAllPoints()
    toggle:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -28, -2)
    local backdrop = toggle:CreateTexture(nil, "BACKGROUND")
    backdrop:SetAllPoints()
    backdrop:SetColorTexture(0.035, 0.025, 0.015, 0.95)
    AddControlBorder(toggle)
    -- Code-drawn padlock avoids relying on client-specific icon atlases.
    local function Part(width, height, x, y, r, g, b)
        local texture = toggle:CreateTexture(nil, "ARTWORK")
        texture:SetSize(width, height)
        texture:SetPoint("TOPLEFT", toggle, "TOPLEFT", x, y)
        texture:SetColorTexture(r, g, b, 1)
        return texture
    end
    toggle.lockParts = {
        Part(14, 10, 3, -8, 0.65, 0.40, 0.08),
        Part(12, 8, 4, -9, 1, 0.80, 0.30),
        Part(2, 4, 9, -11, 0.15, 0.10, 0.04),
        Part(10, 2, 5, -2, 1, 0.93, 0.65),
        Part(2, 7, 13, -2, 1, 0.93, 0.65),
        Part(2, 7, 5, -2, 1, 0.93, 0.65),
    }
    toggle.shackle = toggle.lockParts[6]
    -- With free move on, a sliders icon opens the arrange panel instead.
    toggle.settingsParts = {}
    for _, bar in ipairs({{-4, 9}, {-9, 4}, {-14, 11}}) do
        table.insert(toggle.settingsParts, Part(14, 2, 3, bar[1], 1, 0.80, 0.30))
        table.insert(toggle.settingsParts, Part(4, 4, bar[2] - 1, bar[1] + 1, 1, 0.93, 0.65))
    end
    for _, texture in ipairs(toggle.settingsParts) do texture:Hide() end
    local hover = toggle:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 0.85, 0.5, 0.35)
    toggle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if InCombatLockdown() then
            GameTooltip:SetText("Arrange bags after combat")
        elseif FreeMove() then
            GameTooltip:SetText(draftPositions and "Save and close arrange panel"
                or "Arrange bags (presets, layouts, resize)")
        else
            GameTooltip:SetText(draftPositions and "Save and lock bags" or "Unlock bag movement")
        end
        GameTooltip:Show()
    end)
    toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
    toggle:SetScript("OnHide", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    toggle:SetScript("OnClick", function()
        local key = GetBagKey(frame)
        if InCombatLockdown() or (key ~= "bag0" and key ~= "combined") then return end
        GameTooltip:Hide()
        if draftPositions then FinishArrange(true) else BeginArrange() end
    end)
    toggle:Hide()
    local filter = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    handle.filter = filter
    filter:SetSize(28, 26)
    filter:SetText("")
    filter:SetFrameStrata("DIALOG")
    -- A small gold funnel distinguishes filtering from the cleanup broom.
    for _, part in ipairs({
        {16, 2, 0, 5}, {12, 2, 0, 3}, {8, 2, 0, 1},
        {4, 6, 0, -3}, {2, 2, 1, -7},
    }) do
        local texture = filter:CreateTexture(nil, "OVERLAY")
        texture:SetSize(part[1], part[2])
        texture:SetPoint("CENTER", filter, "CENTER", part[3], part[4])
        texture:SetColorTexture(1, 0.82, 0.3, 1)
    end
    -- The filter in effect. A text filter ends once its search term is replaced.
    local function ActiveFilter()
        local option = ForeverBagMoverFilters.options[ForeverBagMoverFilters.selected]
        if not option or option.category then return option end
        local searchBox = frame.SearchBox or BagItemSearchBox
        if searchBox and searchBox.GetText and searchBox:GetText() == option.query then return option end
    end
    filter:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local active = ActiveFilter()
        GameTooltip:SetText("Bag filter: " .. (active and active.label or "None"))
        GameTooltip:AddLine("Right-click to reset the filter.")
        if InCombatLockdown() then
            GameTooltip:AddLine("Filter menu available after combat.")
        end
        GameTooltip:Show()
    end)
    filter:SetScript("OnLeave", function() GameTooltip:Hide() end)
    filter:SetScript("OnHide", function(self)
        if self.menu then self.menu:Hide() end
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    filter:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local function ClearFilter()
        local active = ActiveFilter()
        local searchBox = frame.SearchBox or BagItemSearchBox
        -- Only remove the search term we applied, not a player's replacement.
        if active and not active.category and searchBox.SetText then
            searchBox:SetText("")
        end
        ForeverBagMoverFilters.Reset()
        if filter.menu then filter.menu:Hide() end
        GameTooltip:Hide()
    end
    filter:SetScript("OnClick", function(self, button)
        local key = GetBagKey(frame)
        if key ~= "bag0" and key ~= "combined" then return end
        if button == "RightButton" then
            ClearFilter()
            return
        end
        if InCombatLockdown() then return end
        GameTooltip:Hide()
        if not self.menu then
            local menu = CreateFrame("Frame", nil, self)
            self.menu = menu
            menu:SetSize(150, 8 + #ForeverBagMoverFilters.options * 24)
            menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
            menu:SetFrameStrata("DIALOG")
            menu:SetFrameLevel(self:GetFrameLevel() + 30)
            local background = menu:CreateTexture(nil, "BACKGROUND")
            background:SetAllPoints()
            background:SetColorTexture(0.035, 0.025, 0.015, 1)
            AddControlBorder(menu)
            menu.entries = {}
            for index, option in ipairs(ForeverBagMoverFilters.options) do
                local entry = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
                menu.entries[index] = entry
                entry:SetSize(140, 22)
                entry:SetPoint("TOPLEFT", menu, "TOPLEFT", 5, -5 - (index - 1) * 24)
                entry:SetText(option.label)
                entry:SetScript("OnClick", function()
                    if InCombatLockdown() then return end
                    if option == ActiveFilter() then
                        ClearFilter()
                        return
                    end
                    local searchBox = frame.SearchBox or BagItemSearchBox
                    if not searchBox or not searchBox.SetText then
                        Message("This client does not expose a bag search box.")
                        menu:Hide()
                        return
                    end
                    if option.category and (not C_Container or
                        not (frame.EnumerateValidItems or frame.Items)) then
                        Message("This client does not expose category filtering for bags.")
                        menu:Hide()
                        return
                    end
                    ForeverBagMoverFilters.selected = index
                    searchBox:SetText(option.query)
                    searchBox:ClearFocus()
                    menu:Hide()
                    Refresh()
                end)
            end
            menu:Hide()
        end
        local active = ActiveFilter()
        for index, option in ipairs(ForeverBagMoverFilters.options) do
            self.menu.entries[index]:SetText(option == active and ("Clear " .. option.label) or option.label)
        end
        if self.menu:IsShown() then self.menu:Hide() else self.menu:Show() end
    end)
    filter:Hide()
    handle:SetSize(120, 20)
    handle:SetFrameStrata("DIALOG")
    handle:RegisterForDrag("LeftButton")
    local highlight = handle:CreateTexture(nil, "BACKGROUND")
    highlight:SetAllPoints()
    highlight:SetColorTexture(0.04, 0.22, 0.36, 0.92)
    AddControlBorder(handle)
    local label = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    handle.label = label
    label:SetPoint("CENTER")
    label:SetText("Drag")
    local basePath, baseSize, baseFlags = label:GetFont()
    handle.baseFont = {path = basePath, size = baseSize, flags = baseFlags}

    -- In arrange mode the handle is a visible bar; with free move alone it
    -- stays invisible over the title, even while hovered or dragged, so bags
    -- look unmodified.
    local function UpdateHandleAlpha()
        handle:SetAlpha(draftPositions and 1 or 0)
    end
    handle.UpdateAlpha = UpdateHandleAlpha

    local function SavePosition()
        local key = handle.dragKey
        if not key or key ~= GetBagKey(frame) then return end
        if not CanDrag() or InCombatLockdown() then return end
        -- The bag follows the cursor, and its drag bar follows the bag, so they
        -- stay together when the bag snaps or stops at a screen edge.
        local origin = handle.dragOrigin
        local cursorX, cursorY = GetCursorPosition()
        local dx = cursorX / UIParent:GetEffectiveScale() - origin.cursorX
        local dy = cursorY / UIParent:GetEffectiveScale() - origin.cursorY
        local width, height = UIParent:GetWidth(), UIParent:GetHeight() - 28
        if handle.groupStart then
            local result = ForeverBagMoverLayout.Translate(handle.groupStart, dx, dy, width, height)
            if result then
                for bagKey, position in pairs(result) do
                    if not IsFollowing(bagKey) then Positions()[bagKey] = position end
                end
            end
            ShowGuides()
        else
            local x, y, gx, gy = origin.x + dx, origin.y + dy, nil, nil
            local bagWidth, bagHeight = ScaledSize(frame)
            if snapping and not IsAltKeyDown() then
                -- Bags without a spot of their own make way for others, and bags
                -- attached to the combined bag move with it. Snapping to a bag
                -- that moves in response would make both shake.
                local bags = {}
                for _, bag in ipairs(VisibleBags()) do
                    if SavedSpot(bag.key, bag.frame) and (key ~= "combined" or not IsAttached(bag.key)) then
                        table.insert(bags, bag)
                    end
                end
                x, y, gx, gy = ForeverBagMoverLayout.Snap(
                    {key = key, x = x, y = y, w = bagWidth, h = bagHeight}, bags, width, height, spacing)
            end
            x, y = Clamp(x, y, bagWidth, bagHeight)
            Positions()[key] = {x = x, y = y}
            ShowGuides(gx, gy)
        end
        for other in pairs(handles) do ApplyPosition(other) end
        Refresh()
    end

    local function StopDragging()
        if handle.dragging then
            SavePosition()
            if CanDrag() and not InCombatLockdown() then UpdateGlue(Positions(), VisibleBags()) end
            handle.dragging = false
            handle.dragKey = nil
            handle.groupStart = nil
            ShowGuides()
            -- Free-move drops write saved positions directly; keep the alt copy current.
            if not draftPositions then RememberCharacter() end
            Refresh()
            LayoutChanged()
        end
    end
    handle.StopDragging = StopDragging
    local grip = CreateFrame("Button", nil, UIParent)
    handle.resize = grip
    grip:SetSize(20, 20)
    grip:SetFrameStrata("DIALOG")
    grip:RegisterForDrag("LeftButton")
    -- Three diagonal strokes form a triangular bottom-right resize grip.
    -- Small textures keep the icon independent of client-specific atlases.
    for _, length in ipairs({5, 10, 15}) do
        for offset = 0, length - 1 do
            local pixel = grip:CreateTexture(nil, "OVERLAY")
            pixel:SetSize(2, 2)
            pixel:SetPoint("BOTTOMRIGHT", grip, "BOTTOMRIGHT",
                -2 - length + offset, 2 + offset)
            pixel:SetColorTexture(1, 0.78, 0.3, 0.95)
        end
    end
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(moveGroup and "Drag to resize the whole group together (50-150%)"
            or "Drag to resize this bag (50-150%)")
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local function StopResize()
        GameTooltip:Hide()
        if not grip.origin then return end
        grip.origin = nil
        if draftPositions and not InCombatLockdown() then
            UpdateGlue(draftPositions, VisibleBags())
            Refresh()
            LayoutChanged()
        end
    end
    grip.StopResize = StopResize
    grip:SetScript("OnHide", StopResize)
    grip:SetScript("OnDragStop", StopResize)
    grip:SetScript("OnDragStart", function()
        local key = GetBagKey(frame)
        if not draftPositions or not key or InCombatLockdown() then return end
        StopDragging()
        -- Pin bags still at Blizzard's default; keep glue so attached bags follow.
        PinBags(draftPositions, VisibleBags(), key)
        for other in pairs(handles) do ApplyPosition(other) end
        UpdateGlue(draftPositions, VisibleBags())
        DraftScales()
        sizeKey = not moveGroup and key or nil
        SyncSize(true)
        SyncPanel()
        local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local x, y = GetCursorPosition()
        local left, top = frame:GetRight() * ratio - frame:GetWidth() * ratio, frame:GetTop() * ratio
        local width, height = frame:GetWidth() * ratio, frame:GetHeight() * ratio
        -- In group mode, scale every visible bag together around this bag's
        -- own top-left corner so their relative spacing is preserved and
        -- growing one bag can't make it overlap its neighbors.
        local group = {{key = key, left = left, top = top, width = width, height = height, scale = BagScale(key)}}
        if moveGroup then
            group = {}
            for _, bag in ipairs(VisibleBags()) do
                table.insert(group, {key = bag.key, left = bag.x - bag.w, top = bag.y,
                    width = bag.w, height = bag.h, scale = BagScale(bag.key)})
            end
        end
        grip.origin = {key = key, cursorX = x / UIParent:GetEffectiveScale(),
            cursorY = y / UIParent:GetEffectiveScale(), scale = BagScale(key),
            width = width, height = height, left = left, top = top, group = group}
        GameTooltip:Hide()
    end)
    grip:SetScript("OnUpdate", function()
        local origin = grip.origin
        if not origin then return end
        if not draftPositions or InCombatLockdown() or GetBagKey(frame) ~= origin.key then
            StopResize()
            return
        end
        local x, y = GetCursorPosition()
        local dx = x / UIParent:GetEffectiveScale() - origin.cursorX
        local dy = origin.cursorY - y / UIParent:GetEffectiveScale()
        local factor = 1 + (dx * origin.width + dy * origin.height)
            / (origin.width * origin.width + origin.height * origin.height)
        local value = math.max(50, math.min(150, math.floor(origin.scale * factor + 0.5)))
        local effectiveFactor = value / origin.scale
        for _, bag in ipairs(origin.group) do
            draftScales[bag.key] = math.max(50, math.min(150,
                math.floor(bag.scale * effectiveFactor + 0.5)))
            local newWidth = bag.width * effectiveFactor
            local newLeft = origin.left + (bag.left - origin.left) * effectiveFactor
            local newTop = origin.top + (bag.top - origin.top) * effectiveFactor
            if not IsFollowing(bag.key) then
                draftPositions[bag.key] = {x = newLeft + newWidth, y = newTop}
            end
        end
        SyncSize()
        Refresh()
    end)
    grip:Hide()

    handle:SetScript("OnDragStart", function(self)
        local key = GetBagKey(frame)
        if CanDrag() and key and not InCombatLockdown() then
            handle.resize.StopResize()
            -- Detach visible bags from Blizzard's stack before moving one bag.
            PinBags(Positions(), VisibleBags(), key)
            for other in pairs(handles) do ApplyPosition(other) end
            -- Blizzard stacks the reagent bag against the combined bag; keep
            -- that (and any bag the player placed against it) attached.
            UpdateGlue(Positions(), VisibleBags())
            local bags = VisibleBags()
            local origin
            for _, bag in ipairs(bags) do
                if bag.key == key then origin = bag end
            end
            if not origin then return end
            local cursorX, cursorY = GetCursorPosition()
            self.dragOrigin = {x = origin.x, y = origin.y, cursorX = cursorX / UIParent:GetEffectiveScale(),
                cursorY = cursorY / UIParent:GetEffectiveScale()}
            self.groupStart = moveGroup and bags or nil
            self.dragKey = key
            self.dragging = true
            UpdateHandleAlpha()
        end
    end)
    handle:SetScript("OnDragStop", StopDragging)
    handle:SetScript("OnHide", StopDragging)
    handle:SetScript("OnUpdate", function(self)
        if self.dragging then
            SavePosition()
        end
    end)
    handle:Hide()
    frame:HookScript("OnHide", function()
        handle:Hide()
        grip:Hide()
        toggle:Hide()
        filter:Hide()
        local key = GetBagKey(frame)
        if key == "bag0" or key == "combined" then
            -- Blizzard clears its search box here, which ends Food, Drinks, and
            -- Potions. End the other filters too, so they all behave the same.
            ForeverBagMoverFilters.Reset()
            SyncKeyringSoon()
        end
        -- Ready-made layouts are offered only for separate bags.
        if key == "combined" and draftPositions then SyncPanel() end
        if key and draftPositions then NextFrame(LayoutChanged) end
    end)
    frame:HookScript("OnShow", function()
        Refresh()
        local key = GetBagKey(frame)
        if key == "bag0" or key == "combined" then SyncKeyringSoon() end
        if key == "combined" and draftPositions then SyncPanel() end
        if key and draftPositions then NextFrame(LayoutChanged) end
    end)
    -- Resync the drag handle/grip whenever this frame moves, and re-assert our
    -- saved position if something else (e.g. Blizzard's own deferred default
    -- placement) moves it out from under us. ApplyPosition is cheap and a no-op
    -- when we have no saved position, so this is safe to call on every move -
    -- unlike a full Refresh(), which would recursively multiply every routine
    -- Refresh pass's own SetPoint calls.
    hooksecurefunc(frame, "SetPoint", function()
        ApplyPosition(frame)
        UpdateHandleGeometry(frame, handle)
    end)
end

-- Repositions one bag's drag handle and resize grip to match its current
-- frame geometry. Cheap to call often: the memoized fields make a no-op pass
-- (unchanged scale/position) skip all the Set* calls below.
UpdateHandleGeometry = function(frame, handle)
    if not ready then return end
    local key = GetBagKey(frame)
    local isFirstBag = key == "bag0" or key == "combined"
    -- A frame Blizzard just generated may not be anchored yet; GetRight/GetTop are nil until it is.
    local positioned = frame:GetRight() ~= nil and frame:GetTop() ~= nil
    local grip = handle.resize
    if draftPositions and not InCombatLockdown() and frame:IsShown() and key and positioned then
        local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        grip:ClearAllPoints()
        grip:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT",
            frame:GetRight() * ratio, (frame:GetTop() - frame:GetHeight()) * ratio)
        grip:Show()
    else
        grip:Hide()
    end
    if handle.dragging and (handle.dragKey ~= key or not CanDrag()) then
        handle.StopDragging()
    end
    handle.UpdateAlpha()
    if CanDrag() and not InCombatLockdown() and frame:IsShown() and key and positioned then
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local right, top, width = frame:GetRight(), frame:GetTop(), frame:GetWidth()
        if handle.lastScale ~= scale or handle.lastRight ~= right
            or handle.lastTop ~= top or handle.lastWidth ~= width then
            handle.lastScale, handle.lastRight, handle.lastTop, handle.lastWidth =
                scale, right, top, width
            handle:ClearAllPoints()
            -- Keep dragging clear of the portrait, padlock/settings, and close button.
            local leftInset = 40 * scale
            local rightInset = (isFirstBag and 52 or 30) * scale
            local dragWidth = math.max(1, width * scale - leftInset - rightInset)
            local dragHeight = 20 * scale
            handle:SetSize(dragWidth, dragHeight)
            local font = handle.baseFont
            if font and handle.lastFontScale ~= scale then
                handle.lastFontScale = scale
                handle.label:SetFont(font.path, font.size * scale, font.flags)
            end
            handle.label:SetText(dragWidth >= 90 * scale and "Drag to move" or (dragWidth >= 28 * scale and "Drag" or ""))
            handle:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT",
                right * scale - rightInset, top * scale - 4 * scale)
        end
        handle:Show()
    else
        handle:Hide()
    end
end

local minimapButton

local function CreateMinimapButton()
    if minimapButton or not Minimap then return end
    minimapButton = CreateFrame("Button", "ForeverBagMoverMinimapButton", Minimap)
    -- Standard minimap-button geometry: the tracking border's ring sits in the
    -- top-left of its texture, so the backdrop and icon use matching offsets.
    minimapButton:SetSize(31, 31)
    minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetFrameLevel(8)
    local function Place()
        local x, y = ForeverBagMoverLayout.MinimapOffset(ForeverBagMoverDB.minimapAngle,
            (Minimap:GetWidth() or 140) / 2 + 10)
        minimapButton:ClearAllPoints()
        minimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
    end
    Place()
    minimapButton:RegisterForClicks("LeftButtonUp")
    -- Drag around the minimap edge; the angle saves per character on release.
    minimapButton:RegisterForDrag("LeftButton")
    minimapButton:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local centerX, centerY = Minimap:GetCenter()
            local cursorX, cursorY = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            ForeverBagMoverDB.minimapAngle = ForeverBagMoverLayout.MinimapAngle(
                cursorX / scale - centerX, cursorY / scale - centerY)
            Place()
        end)
    end)
    minimapButton:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local backdrop = minimapButton:CreateTexture(nil, "BACKGROUND")
    backdrop:SetSize(20, 20)
    backdrop:SetPoint("TOPLEFT", minimapButton, "TOPLEFT", 7, -5)
    backdrop:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = minimapButton:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", minimapButton, "TOPLEFT", 7, -6)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    minimapButton.icon = icon
    local border = minimapButton:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", minimapButton, "TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    minimapButton:SetScript("OnClick", function()
        GameTooltip:Hide()
        if draftPositions then FinishArrange(true) else BeginArrange() end
    end)
    minimapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Forever Bag Mover")
        GameTooltip:AddLine(draftPositions and "Click to save and close settings."
            or "Click to open settings.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move this button.", 1, 1, 1)
        GameTooltip:Show()
    end)
    minimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    minimapButton:SetScript("OnHide", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    if ForeverBagMoverDB.hideMinimap then minimapButton:Hide() end
end

Refresh = function()
    if not ready then return end
    if panel then
        if draftPositions and not InCombatLockdown() then panel:Show() else panel:Hide() end
    end
    Attach(ContainerFrameCombinedBags)
    for index = 1, (NUM_CONTAINER_FRAMES or 13) do
        Attach(_G["ContainerFrame" .. index])
    end
    for frame, handle in pairs(handles) do
        ApplyPosition(frame)
        local key = GetBagKey(frame)
        if key then ForeverBagMoverFilters.Apply(frame, frame.GetBagID and frame:GetBagID() or frame:GetID()) end
        local isFirstBag = key == "bag0" or key == "combined"
        local showSettings = FreeMove()
        for _, texture in ipairs(handle.toggle.lockParts) do
            if showSettings then texture:Hide() else texture:Show() end
        end
        for _, texture in ipairs(handle.toggle.settingsParts) do
            if showSettings then texture:Show() else texture:Hide() end
        end
        handle.toggle.shackle:SetHeight(draftPositions and 3 or 7)
        if InCombatLockdown() and handle.filter.menu then handle.filter.menu:Hide() end
        if isFirstBag and frame:IsShown() and not ForeverBagMoverDB.hideButtons then
            handle.toggle:SetFrameLevel(frame:GetFrameLevel() + 20)
            handle.toggle:Show()
            local searchBox = frame.SearchBox or BagItemSearchBox
            if searchBox and searchBox:IsShown() then
                local cleanup = frame.AutoSortButton or BagItemAutoSortButton
                handle.filter:SetSize(cleanup and cleanup:GetWidth() or 28,
                    cleanup and cleanup:GetHeight() or 26)
                handle.filter:ClearAllPoints()
                handle.filter:SetPoint("RIGHT", searchBox, "LEFT", -4, 0)
                handle.filter:SetFrameLevel(frame:GetFrameLevel() + 20)
                handle.filter:Show()
            else
                handle.filter:Hide()
            end
        else
            handle.toggle:Hide()
            handle.filter:Hide()
        end
        UpdateHandleGeometry(frame, handle)
    end
end

local hooked = false
local function InstallHook()
    if not hooked and type(UpdateContainerFrameAnchors) == "function" then
        hooksecurefunc("UpdateContainerFrameAnchors", Refresh)
        hooked = true
    end
end

local function StopAllDragging()
    for _, handle in pairs(handles) do
        handle.StopDragging()
        handle.resize.StopResize()
    end
    -- Every layout change starts here; a number typed before it is outdated.
    SyncSize(true)
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
-- Clients without this event raise an error.
pcall(events.RegisterEvent, events, "USE_COMBINED_BAGS_CHANGED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        if type(ForeverBagMoverSharedDB) ~= "table" then ForeverBagMoverSharedDB = {} end
        if type(ForeverBagMoverSharedDB.presets) ~= "table" then ForeverBagMoverSharedDB.presets = {} end
        if type(ForeverBagMoverSharedDB.characters) ~= "table" then ForeverBagMoverSharedDB.characters = {} end
        if type(ForeverBagMoverDB) ~= "table" then ForeverBagMoverDB = {} end
        if type(ForeverBagMoverDB.positions) ~= "table" then
            ForeverBagMoverDB.positions = {}
            if HasPosition(ForeverBagMoverDB) then
                for _, key in ipairs({"bag0", "combined"}) do
                    ForeverBagMoverDB.positions[key] = {
                        x = ForeverBagMoverDB.x, y = ForeverBagMoverDB.y,
                    }
                end
            end
        end
        for _, position in pairs(ForeverBagMoverDB.positions) do
            if type(position) == "table" and not ForeverBagMoverLayout.ValidGlue(position.glue) then
                position.glue = nil
            end
        end
        ForeverBagMoverLayout.SplitStyles(ForeverBagMoverDB.positions)
        local savedScale = ForeverBagMoverDB.scale
        if type(savedScale) ~= "number" or savedScale ~= savedScale
            or savedScale < 50 or savedScale > 150 then
            ForeverBagMoverDB.scale = 100
        end
        if type(ForeverBagMoverDB.scales) ~= "table" then ForeverBagMoverDB.scales = {} end
        for key, value in pairs(ForeverBagMoverDB.scales) do
            if type(value) ~= "number" or value ~= value or value < 50 or value > 150 then
                ForeverBagMoverDB.scales[key] = nil
            end
        end
        if not ForeverBagMoverDB.scalesSplit then
            ForeverBagMoverLayout.SplitScales(ForeverBagMoverDB.scales)
            ForeverBagMoverDB.scalesSplit = true
        end
        ForeverBagMoverDB.freeMove = ForeverBagMoverDB.freeMove == true
        ForeverBagMoverDB.hideButtons = ForeverBagMoverDB.hideButtons == true
        ForeverBagMoverDB.minimapAngle =
            ForeverBagMoverLayout.ValidMinimapAngle(ForeverBagMoverDB.minimapAngle)
        ForeverBagMoverDB.hideMinimap = ForeverBagMoverDB.hideMinimap == true
        ForeverBagMoverDB.keyringWithBags = ForeverBagMoverDB.keyringWithBags == true
        if not HasPosition(ForeverBagMoverDB.panelPosition) then ForeverBagMoverDB.panelPosition = nil end
        ForeverBagMoverDB.x = nil
        ForeverBagMoverDB.y = nil
        ready = true
    end
    if ready then
        if event == "PLAYER_LOGIN" then RememberCharacter() end
        InstallHook()
        -- Combat lockdown starts only after this event: finish any drag while
        -- that is still allowed, then hide the controls.
        if event == "PLAYER_REGEN_DISABLED" then
            StopAllDragging()
            NextFrame(Refresh)
        end
        Refresh()
        CreateMinimapButton()
        if event == "PLAYER_REGEN_ENABLED" then SyncKeyring() end
        -- Place the reopened bags once the switch has finished.
        if event == "USE_COMBINED_BAGS_CHANGED" then
            local function Update()
                Refresh()
                SyncPanel()
            end
            NextFrame(Update)
        end
    end
end)

local function Relayout()
    if UpdateContainerFrameAnchors then UpdateContainerFrameAnchors() end
    Refresh()
end

FinishArrange = function(save)
    if InCombatLockdown() then
        Message("Finish arranging after leaving combat.")
        return
    end
    if not draftPositions then return end
    StopAllDragging()
    if save then
        ForeverBagMoverDB.scales = draftScales or ForeverBagMoverDB.scales
        ForeverBagMoverDB.scale = draftScale or ForeverBagMoverDB.scale
        ForeverBagMoverDB.positions = draftPositions
        RememberCharacter()
    end
    draftPositions = nil
    draftScale = nil
    draftScales = nil
    Relayout()
    Message(save and "Layout saved." or "Changes canceled.")
end

local function ResetLayout()
    if InCombatLockdown() then
        Message("Reset after leaving combat.")
        return
    end
    if not draftPositions then
        draftPositions = CopyPositions(ForeverBagMoverDB.positions)
    end
    StopAllDragging()
    draftPositions = {}
    draftScales = {}
    draftScale = 100
    designChoice = nil
    SyncPanel()
    Relayout()
    -- The primary bag (bag0/combined) has no sibling to stack against, so
    -- Blizzard's own default placement for it can run a deferred second pass
    -- that moves it again after we've already relaid out. Pin wherever its
    -- first pass actually put it so that later move gets overridden back.
    for frame in pairs(handles) do
        local key = GetBagKey(frame)
        if (key == "bag0" or key == "combined") and frame:IsShown() then
            local right, top = frame:GetRight(), frame:GetTop()
            if right and top then
                local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
                draftPositions[key] = {x = right * scale, y = top * scale}
            end
        end
    end
    Relayout()
    LayoutChanged()
    Message("Default layout preview. Choose Done to save or Cancel to restore.")
end

local function SetButtonsHidden(hidden)
    if not ready then return end
    if InCombatLockdown() then
        Message("Change button visibility after leaving combat.")
        return
    end
    ForeverBagMoverDB.hideButtons = hidden
    SyncPanel()
    Refresh()
    Message(hidden
        and "Bag buttons hidden. Use /fbm to arrange bags or /fbm buttons show to restore them."
        or "Bag buttons shown.")
end

-- The launcher is not a protected frame, so this works in combat too.
local function SetMinimapHidden(hidden)
    if not ready then return end
    ForeverBagMoverDB.hideMinimap = hidden
    SyncPanel()
    if minimapButton then
        if hidden then minimapButton:Hide() else minimapButton:Show() end
    end
    Message(hidden
        and "Minimap icon hidden. Use /fbm to open settings or /fbm minimap show to restore it."
        or "Minimap icon shown.")
end

local function SetKeyringWithBags(enabled)
    if not ready then return end
    if InCombatLockdown() then
        Message("Change key ring opening after leaving combat.")
        return
    end
    ForeverBagMoverDB.keyringWithBags = enabled and true or false
    SyncPanel()
    SyncKeyring()
    Message(enabled and "The key ring now opens and closes with your bags."
        or "The key ring no longer opens with your bags.")
end

local function SetFreeMove(enabled)
    if InCombatLockdown() then
        Message("Change free move after leaving combat.")
        return
    end
    StopAllDragging()
    ForeverBagMoverDB.freeMove = enabled and true or false
    SyncPanel()
    Refresh()
    Message(enabled and "Bags are always movable. Drag a bag's title to move it; it saves when you let go."
        or "Bags are locked. Use the padlock on the backpack to arrange them.")
end

local PANEL_NAME = "ForeverBagMoverArrangePanel"

local function PlacePanel()
    local position = ForeverBagMoverDB.panelPosition
    panel:ClearAllPoints()
    if HasPosition(position) then
        panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", position.x, position.y)
    else
        panel:SetPoint("TOP", UIParent, "TOP", 0, -60)
    end
end

-- The movable window frame: title bar, close button, and Escape to close.
local function CreatePanelFrame()
    -- Blizzard's titled window, or a plain one on clients without the template.
    local framed, window = pcall(CreateFrame, "Frame", PANEL_NAME, UIParent, "BasicFrameTemplateWithInset")
    panel = framed and window or CreateFrame("Frame", PANEL_NAME, UIParent)
    panel:SetSize(380, 412)
    panel:SetFrameStrata("DIALOG")
    -- The bags' drag bars and padlocks share this strata; stay above them.
    panel:SetFrameLevel(500)
    if not framed then
        local background = panel:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(0.05, 0.05, 0.05, 0.95)
        AddControlBorder(panel)
    end
    local title = panel.TitleText
    if not title then
        title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", 0, -6)
    end
    title:SetText("Forever Bag Mover")
    local close = panel.CloseButton
    if not close then
        close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
        panel.CloseButton = close
    end
    close:SetScript("OnClick", function() FinishArrange(false) end)

    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    local moving = false
    local function StopMoving()
        if not moving then return end
        moving = false
        panel:StopMovingOrSizing()
        -- Saved here, not in the client's layout cache, which only restores
        -- frames that exist at login.
        panel:SetUserPlaced(false)
        local position = {x = panel:GetLeft(), y = panel:GetTop()}
        if HasPosition(position) then ForeverBagMoverDB.panelPosition = position end
        PlacePanel()
    end
    panel:SetScript("OnDragStart", function()
        moving = true
        panel:StartMoving()
    end)
    panel:SetScript("OnDragStop", StopMoving)
    -- Escape hides the panel directly, so cancel the draft here. Combat and
    -- hiding the whole interface (Alt-Z) also hide it, but keep the draft.
    panel:SetScript("OnHide", function(self)
        StopMoving()
        if draftPositions and not InCombatLockdown() and not self:IsShown() then FinishArrange(false) end
    end)
    table.insert(UISpecialFrames, PANEL_NAME)
    PlacePanel()
end

local function CreatePanel()
    if panel then return end
    CreatePanelFrame()
    -- Every control is placed by its left and top edge inside the panel.
    local function Text(text, x, top, font)
        local label = panel:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
        label:SetPoint("LEFT", panel, "TOPLEFT", x, top - 11)
        label:SetText(text)
        return label
    end
    -- The note says whether Cancel undoes what is below the heading.
    local function Heading(text, note, top)
        Text(text, 16, top, "GameFontNormal")
        local detail = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        detail:SetPoint("RIGHT", panel, "TOPRIGHT", -16, top - 11)
        detail:SetText(note)
        local line = panel:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(1, 0.78, 0.3, 0.35)
        line:SetSize(348, 1)
        line:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, top - 20)
        return detail
    end
    local function AddButton(name, text, x, top, width, action)
        local button = CreateFrame("Button", name, panel, "UIPanelButtonTemplate")
        button:SetSize(width, 22)
        button:SetPoint("TOPLEFT", panel, "TOPLEFT", x, top)
        button:SetText(text)
        button:SetScript("OnClick", action)
        return button
    end
    local syncs = {}
    SyncPanel = function()
        for _, sync in ipairs(syncs) do sync() end
    end
    local function AddCheckbox(name, text, x, top, get, set)
        local box = CreateFrame("CheckButton", name, panel, "UICheckButtonTemplate")
        box:SetSize(24, 24)
        box:SetPoint("TOPLEFT", panel, "TOPLEFT", x, top)
        local label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", box, "RIGHT", 2, 0)
        label:SetText(text)
        -- Clicking the label works too.
        box:SetHitRectInsets(0, -(label:GetStringWidth() + 4), 0, 0)
        local function Sync() box:SetChecked(get()) end
        box:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            -- A change refused in combat puts the check mark back.
            Sync()
        end)
        table.insert(syncs, Sync)
    end
    -- A dropdown of names, or a button that cycles through them (right-click
    -- goes back) on clients without the dropdown template.
    local function AddPicker(name, top, width, names, prompt, empty, get, set)
        if DoesTemplateExist and DoesTemplateExist("WowStyle1DropdownTemplate") then
            local dropdown = CreateFrame("DropdownButton", name, panel, "WowStyle1DropdownTemplate")
            dropdown:SetPoint("LEFT", panel, "TOPLEFT", 84, top - 11)
            dropdown:SetWidth(width)
            dropdown:SetupMenu(function(_, root)
                if root.SetScrollMode then root:SetScrollMode(300) end
                local choices = names()
                if #choices == 0 then root:CreateTitle(empty) end
                for _, choice in ipairs(choices) do
                    root:CreateRadio(choice, function() return get() == choice end,
                        function() set(choice) end, choice)
                end
            end)
            table.insert(syncs, function()
                dropdown:SetDefaultText(#names() > 0 and prompt or empty)
                dropdown:GenerateMenu()
            end)
            return
        end
        local button
        local function Sync() button:SetText(get() or (#names() > 0 and prompt or empty)) end
        button = AddButton(name, "", 84, top, width, function(_, mouseButton)
            local choices = names()
            if #choices == 0 then return end
            local step = mouseButton == "RightButton" and -1 or 1
            local selected = step == 1 and 0 or 1
            for index, choice in ipairs(choices) do
                if choice == get() then selected = index end
            end
            set(choices[(selected - 1 + step) % #choices + 1])
            Sync()
        end)
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        table.insert(syncs, Sync)
    end

    local function Arrange(mode)
        if not draftPositions or InCombatLockdown() then return end
        StopAllDragging()
        local result = ForeverBagMoverLayout.Arrange(VisibleBags(), mode, spacing,
            UIParent:GetWidth(), UIParent:GetHeight() - 28)
        if not result then
            Message("That layout will not fit on screen. Try Grid or a smaller gap.")
            return
        end
        for key, position in pairs(result) do draftPositions[key] = position end
        designChoice = nil
        SyncPanel()
        Refresh()
        UpdateGlue(draftPositions, VisibleBags())
        LayoutChanged()
    end
    -- Blizzard only counts the right action bars in their default spot, so
    -- also look at where the bars really are.
    local function RightBarWidth()
        local width = EditModeUtil and EditModeUtil.GetRightActionBarWidth
            and EditModeUtil:GetRightActionBarWidth() or 0
        local bars = {}
        for _, name in ipairs({"MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7",
            "MultiBarBottomLeft", "MultiBarBottomRight", "MainActionBar", "MainMenuBar", "PetActionBar", "StanceBar"}) do
            local bar = _G[name]
            local left = bar and bar:IsVisible() and bar:GetLeft()
            if left then
                local scale = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
                local w, h = bar:GetWidth() * scale, bar:GetHeight() * scale
                table.insert(bars, {left = left * scale, right = left * scale + w, w = w, h = h})
            end
        end
        return math.max(width, ForeverBagMoverLayout.RightBarWidth(bars, UIParent:GetWidth()))
    end
    local function ApplyDesign(name)
        if not draftPositions or InCombatLockdown() then return end
        StopAllDragging()
        local bags = VisibleBags()
        if #bags == 0 then Message("Open your bags first.") return end
        local result = ForeverBagMoverLayout.Design(bags, name, spacing, UIParent:GetWidth(),
            UIParent:GetHeight() - 28, RightBarWidth() + 10, CONTAINER_OFFSET_Y or 85)
        if not result then
            Message(name .. " will not fit on screen. Try a smaller gap, smaller bags, or another layout.")
            return
        end
        for key, position in pairs(result) do draftPositions[key] = position end
        designChoice = name
        Refresh()
        LayoutChanged()
    end
    Heading("Arrange", "Preview until you click Done", -30)
    AddButton("ForeverBagMoverRow", "Row", 16, -56, 68, function() Arrange("row") end)
    AddButton("ForeverBagMoverColumn", "Column", 88, -56, 68, function() Arrange("column") end)
    AddButton("ForeverBagMoverGrid", "Grid", 160, -56, 68, function() Arrange("grid") end)
    local gapLabel = Text("", 240, -56)
    local gap = CreateFrame("Slider", "ForeverBagMoverGap", panel)
    gap:SetSize(78, 16)
    gap:SetPoint("LEFT", panel, "TOPLEFT", 286, -67)
    gap:SetOrientation("HORIZONTAL")
    gap:SetMinMaxValues(0, 24)
    gap:SetValueStep(4)
    gap:SetObeyStepOnDrag(true)
    gap:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local track = gap:CreateTexture(nil, "BACKGROUND")
    track:SetSize(78, 6)
    track:SetPoint("CENTER")
    track:SetColorTexture(0.25, 0.25, 0.3, 1)
    gap:SetScript("OnValueChanged", function(_, value)
        spacing = math.max(0, math.min(24, math.floor(value / 4 + 0.5) * 4))
        gapLabel:SetText("Gap: " .. spacing)
    end)
    gap:SetValue(spacing)
    Text("Layout", 16, -84)
    AddPicker("ForeverBagMoverDesign", -84, 196,
        function() return UsingCombinedBags() and {} or ForeverBagMoverLayout.Designs end,
        "Choose a layout", "Separate bags only",
        function() return not UsingCombinedBags() and designChoice or nil end, ApplyDesign)
    AddCheckbox("ForeverBagMoverSnap", "Snap to edges", 14, -110, function() return snapping end, function(checked)
        if InCombatLockdown() then return end
        snapping = checked
        ShowGuides()
    end)
    AddCheckbox("ForeverBagMoverGroup", "Move as group", 190, -110, function() return moveGroup end, function(checked)
        if InCombatLockdown() then return end
        StopAllDragging()
        moveGroup = checked
    end)
    Text("Size", 16, -138)
    -- Previews a size for one bag, or for every bag of this style when key is nil.
    -- Returns false, changing nothing, if the open bags would not fit.
    -- Blizzard's own stack and ready-made layouts are laid out again at the new
    -- size, which keeps their gaps; other layouts grow or shrink as a whole.
    local function SetBagSize(key, value)
        StopAllDragging()
        local bags = VisibleBags()
        local positions = CopyPositions(draftPositions)
        PinBags(positions, bags, key)
        UpdateGlue(positions, bags)
        local group = {}
        for _, bag in ipairs(bags) do
            local position = positions[bag.key]
            -- Bags that follow the combined bag find their own spot.
            if (not key or bag.key == key) and HasPosition(position) then
                local x, y = Clamp(position.x, position.y, bag.w, bag.h)
                table.insert(group, {key = bag.key, x = x, y = y, w = bag.w, h = bag.h, ratio = value / BagScale(bag.key)})
            end
        end
        -- Closed bags with a saved spot move along, so they fit when reopened.
        -- One not opened this session has no known size, so it is left alone.
        local seen, skipped, skippedNames = {}, {}, {}
        for _, bag in ipairs(bags) do seen[bag.key] = true end
        for _, bagKey in ipairs(key and {} or StyleKeys()) do
            local position = positions[bagKey]
            local size, scale = knownSizes[bagKey], BagScale(bagKey)
            if not seen[bagKey] and HasPosition(position) and not size then
                skipped[bagKey] = true
                table.insert(skippedNames, BagLabel(bagKey))
            elseif not seen[bagKey] and HasPosition(position) then
                local w, h = size.w * scale / 100, size.h * scale / 100
                local x, y = position.x, position.y
                local beside = bagKey ~= "combined" and position.glue and CombinedRect()
                if beside then x, y = ForeverBagMoverLayout.GluedPosition(position.glue, beside) end
                x, y = Clamp(x, y, w, h)
                table.insert(group, {key = bagKey, x = x, y = y, w = w, h = h, ratio = value / scale})
            end
        end
        -- Without the combined bag in the group, its glued bags go by their glue.
        local glued, rest, anchored = {}, {}, false
        for _, bag in ipairs(group) do anchored = anchored or bag.key == "combined" end
        for _, bag in ipairs(group) do
            local glue = not anchored and positions[bag.key].glue
            if glue then
                local resized = ForeverBagMoverLayout.ResizeGlue(glue, bag.w, bag.h, bag.ratio)
                glued[bag.key] = {x = bag.x + resized.dx - glue.dx, y = bag.y + resized.dy - glue.dy, glue = resized}
            else
                table.insert(rest, bag)
            end
        end
        group = rest
        -- Layouts go by bag order, which closed bags added last would upset.
        table.sort(group, function(a, b) return a.key < b.key end)
        local width, height, result = UIParent:GetWidth(), UIParent:GetHeight() - 28, nil
        local function Design(name, resize)
            local sized = {}
            for index, bag in ipairs(group) do
                local ratio = resize and bag.ratio or 1
                sized[index] = {key = bag.key, x = bag.x, y = bag.y, w = bag.w * ratio, h = bag.h * ratio}
            end
            -- Equipped bags closed before they had a spot get one in the layout,
            -- or they would reopen on top of the bags that moved up.
            local slots = resize and C_Container and C_Container.GetContainerNumSlots
            for id = 0, slots and (NUM_TOTAL_BAG_FRAMES or 5) or -1 do
                local bagKey = "bag" .. id
                local size = not HasPosition(positions[bagKey]) and knownSizes[bagKey]
                if size and (slots(id) or 0) > 0 then
                    table.insert(sized, {key = bagKey, x = 0, y = 0, w = size.w * value / 100, h = size.h * value / 100})
                end
            end
            table.sort(sized, function(a, b) return a.key < b.key end)
            return ForeverBagMoverLayout.Design(sized, name, spacing, width, height,
                RightBarWidth() + 10, CONTAINER_OFFSET_Y or 85)
        end
        -- The layout the bags are in, if any: the one picked, Blizzard's own
        -- stack, or one saved earlier. Any bag moved since means none.
        local design
        if not key and not UsingCombinedBags() then
            local stacked = true
            for _, bag in ipairs(group) do
                if HasPosition(draftPositions[bag.key]) then
                    -- Reset gives the backpack a position, but it still starts
                    -- the stack unless the player moved it. Blizzard's first
                    -- pass can leave it a little higher than its final spot.
                    local right = width - RightBarWidth() - 10
                    local lift = bag.y - bag.h - (CONTAINER_OFFSET_Y or 85)
                    if bag.key ~= "bag0" or math.abs(bag.x - right) > 2 or math.abs(lift) > 24 then stacked = false end
                end
            end
            local function InUse(name)
                local spots = Design(name, false)
                for _, bag in ipairs(group) do
                    local spot = spots and spots[bag.key]
                    if not spot or math.abs(spot.x - bag.x) > 1 or math.abs(spot.y - bag.y) > 1 then return false end
                end
                return true
            end
            if designChoice and InUse(designChoice) then design = designChoice
            elseif stacked then design = "Classic Stack"
            else
                for _, name in ipairs(ForeverBagMoverLayout.Designs) do
                    if not design and InUse(name) then design = name end
                end
            end
        end
        if design then result = Design(design, true) end
        result = result or ForeverBagMoverLayout.Resize(group, width, height)
        if not result then return false end
        local anchor
        for _, bag in ipairs(group) do
            if bag.key == "combined" then
                anchor = {x = result.combined.x, y = result.combined.y, w = bag.w * bag.ratio, h = bag.h * bag.ratio}
            end
        end
        for bagKey, position in pairs(result) do
            -- A glued bag stays glued on its side of the combined bag.
            local glue = anchor and bagKey ~= "combined" and positions[bagKey].glue
            if glue then
                local x, y = ForeverBagMoverLayout.GluedPosition({h = glue.h, v = glue.v, dx = 0, dy = 0}, anchor)
                position.glue = {h = glue.h, v = glue.v, dx = position.x - x, dy = position.y - y}
            end
            positions[bagKey] = position
        end
        for bagKey, position in pairs(glued) do positions[bagKey] = position end
        local scales = DraftScales()
        for _, bagKey in ipairs(key and {key} or StyleKeys()) do
            -- Keeps its size even where that was only the shared default.
            scales[bagKey] = skipped[bagKey] and BagScale(bagKey) or value
        end
        draftPositions = positions
        Refresh()
        UpdateGlue(draftPositions, VisibleBags())
        Refresh()
        LayoutChanged()
        SyncPanel()
        if #skippedNames > 0 then
            Message("Not resized, because it is closed and has not been opened yet: " .. table.concat(skippedNames, ", ")
                .. ". Open it and set the size again to include it.")
        end
        return true
    end
    local function SizeKeys()
        local open = {}
        for _, bag in ipairs(VisibleBags()) do open[bag.key] = true end
        local keys = {}
        for _, key in ipairs(StyleKeys()) do
            if open[key] then table.insert(keys, key) end
        end
        return keys
    end
    -- A bag that was closed, or belongs to the other style, is no longer chosen.
    local function SizeKey()
        for _, key in ipairs(SizeKeys()) do
            if key == sizeKey then return key end
        end
    end
    -- Once the chosen bag closes, a number typed for it must not reach all bags.
    table.insert(syncs, function()
        if sizeKey and not SizeKey() then
            sizeKey = nil
            SyncSize(true)
        end
    end)
    AddPicker("ForeverBagMoverSize", -138, 116,
        function()
            local names = {"All bags"}
            for _, key in ipairs(SizeKeys()) do table.insert(names, BagLabel(key)) end
            return names
        end, "All bags", "All bags",
        function() return SizeKey() and BagLabel(SizeKey()) or "All bags" end,
        function(name)
            sizeKey = nil
            for _, key in ipairs(SizeKeys()) do
                if BagLabel(key) == name then sizeKey = key end
            end
            SyncSize(true)
        end)
    local sizeBox = CreateFrame("EditBox", "ForeverBagMoverSizeBox", panel, "InputBoxTemplate")
    sizeBox:SetSize(36, 22)
    sizeBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 212, -138)
    sizeBox:SetAutoFocus(false)
    sizeBox:SetMaxLetters(5)
    Text("%", 251, -138)
    local typing = false
    -- Leaves a number being typed alone, unless told to replace it. All bags
    -- show a number only when every open bag has that size.
    SyncSize = function(replace)
        if typing and not replace then return end
        typing = false
        local size
        local key = SizeKey()
        for _, bagKey in ipairs(key and {key} or SizeKeys()) do
            local value = BagScale(bagKey)
            if size and size ~= value then size = nil break end
            size = value
        end
        sizeBox:SetText(size and tostring(size) or "")
    end
    table.insert(syncs, function() SyncSize() end)
    local function StopTyping()
        sizeBox:ClearFocus()
        SyncSize(true)
    end
    -- Applies a size, or the typed one. Returns false if it was refused.
    local function ApplySize(fixed)
        if not draftPositions or InCombatLockdown() then StopTyping() return false end
        if sizeKey and not SizeKey() then
            Message("That bag is closed. Nothing was resized.")
            StopTyping()
            SyncPanel()
            return false
        end
        local value = fixed or tonumber(sizeBox:GetText():match("^%s*(%d+)%s*%%?%s*$"))
        local applied = value and value >= 50 and value <= 150
        if not applied then
            Message("Enter a bag size from 50 to 150.")
        else
            applied = SetBagSize(SizeKey(), value)
            if not applied then Message("Bags that size will not fit on screen. Try a smaller size or another layout.") end
        end
        StopTyping()
        return applied
    end
    sizeBox:SetScript("OnTextChanged", function(_, byPlayer)
        if byPlayer then typing = true end
    end)
    sizeBox:SetScript("OnEnterPressed", function() ApplySize() end)
    sizeBox:SetScript("OnEscapePressed", StopTyping)
    AddButton("ForeverBagMoverSetSize", "Set", 266, -138, 42, function() ApplySize() end)
    local resetSize = AddButton("ForeverBagMoverResetSize", "Reset", 310, -138, 54, function() ApplySize(100) end)
    resetSize:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Back to 100% size")
        GameTooltip:AddLine("For the bag picked here, or all bags.", 1, 1, 1)
        GameTooltip:Show()
    end)
    resetSize:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Text("Drag a bag corner to resize. Hold Alt to bypass snapping.", 16, -162)

    local presetChoice, characterChoice
    -- The bag style a preset needs, if that is not the one in use.
    local function OtherStyle(snapshot)
        local style = ForeverBagMoverPresets.Style(snapshot)
        if style and style ~= (UsingCombinedBags() and "combined" or "separate") then
            return style == "combined" and "the combined bag" or "separate bags"
        end
    end
    -- True when loading a preset would leave every open bag where it is.
    local function Matches(snapshot)
        if OtherStyle(snapshot) then return false end
        local restored = ForeverBagMoverPresets.Restore(snapshot, UIParent:GetWidth(), UIParent:GetHeight())
        if not restored then return false end
        local bags, draft, wanted = VisibleBags(), draftPositions, {}
        draftPositions = restored
        for _, bag in ipairs(VisibleBags()) do wanted[bag.key] = bag end
        draftPositions = draft
        local found = false
        for _, bag in ipairs(bags) do
            local target = wanted[bag.key]
            if target and target.placed then
                if math.abs(target.x - bag.x) > 1 or math.abs(target.y - bag.y) > 1 then return false end
                found = true
            elseif bag.placed then
                return false
            end
        end
        return found
    end
    -- The preset shown because the bags match it. A preset picked to load or
    -- delete stays picked while the layout changes.
    local matching
    LayoutChanged = function(opening)
        if not draftPositions or not (opening or VisibleBags()[1]) then return end
        local presets, match = ForeverBagMoverSharedDB.presets, nil
        if presetChoice and Matches(presets[presetChoice]) then
            match = presetChoice
        else
            for _, name in ipairs(ForeverBagMoverPresets.Names(presets)) do
                if Matches(presets[name]) then match = name break end
            end
        end
        if match or opening or presetChoice == matching then presetChoice = match end
        matching = match
        SyncPanel()
    end
    local function Preview(snapshot)
        if not draftPositions or InCombatLockdown() then return end
        local restored = ForeverBagMoverPresets.Restore(snapshot, UIParent:GetWidth(), UIParent:GetHeight())
        if not restored then Message("That layout is missing or invalid.") return end
        StopAllDragging()
        draftPositions = restored
        designChoice = nil
        SyncPanel()
        Relayout()
        LayoutChanged()
        Message("Layout preview loaded. Choose Done to keep it or Cancel to restore.")
    end
    local presetNote = Heading("Saved layouts", "", -188)
    local function SyncPresetNote()
        local other = presetChoice and OtherStyle(ForeverBagMoverSharedDB.presets[presetChoice])
        presetNote:SetText(other and "|cffff5050This preset is for " .. other .. "|r"
            or "Presets are shared and save immediately")
    end
    table.insert(syncs, SyncPresetNote)
    Text("Preset", 16, -214)
    local nameBox = CreateFrame("EditBox", "ForeverBagMoverPresetName", panel, "InputBoxTemplate")
    AddPicker("ForeverBagMoverPresetSelect", -214, 144,
        function() return ForeverBagMoverPresets.Names(ForeverBagMoverSharedDB.presets) end,
        "Choose a preset", "No saved presets",
        function() return presetChoice end,
        function(name)
            presetChoice = name
            SyncPresetNote()
        end)
    AddButton("ForeverBagMoverLoadPreset", "Load", 232, -214, 60, function()
        if not presetChoice then Message("Choose a preset to load first.") return end
        local other = OtherStyle(ForeverBagMoverSharedDB.presets[presetChoice])
        if other then
            Message("The preset " .. presetChoice .. " was saved with " .. other .. ". Switch to " .. other
                .. " from the menu on the backpack's icon, then load it. Nothing was changed.")
            return
        end
        Preview(ForeverBagMoverSharedDB.presets[presetChoice])
    end)
    -- Deleting cannot be undone, so it takes a second click. Moving off the
    -- button calls it off, and an accidental double-click does not count.
    local confirming, askedAt
    local deleteButton = AddButton("ForeverBagMoverDeletePreset", "Delete", 296, -214, 68, function(self)
        if not presetChoice then Message("Choose a preset to delete first.") return end
        if confirming ~= presetChoice then
            confirming, askedAt = presetChoice, GetTime()
            self:SetText("Confirm?")
            Message("Click again to delete the preset " .. presetChoice .. " for all your characters.")
            return
        end
        if GetTime() - askedAt < 0.3 then return end
        local name = presetChoice
        ForeverBagMoverSharedDB.presets[name] = nil
        presetChoice = nil
        SyncPanel()
        Message("Deleted preset: " .. name)
    end)
    local function StopConfirming()
        confirming = nil
        deleteButton:SetText("Delete")
    end
    deleteButton:SetScript("OnLeave", StopConfirming)
    deleteButton:SetScript("OnHide", StopConfirming)
    table.insert(syncs, StopConfirming)
    Text("Save as", 16, -242)
    nameBox:SetSize(188, 22)
    nameBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 91, -242)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(40)
    nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    -- Says which bags a new preset leaves out: closed ones that were never placed.
    -- The reagent bag follows the combined bag, and the key ring is often closed
    -- on purpose, so neither counts there.
    local function MissingNote(snapshot)
        local subject
        if snapshot.style == "combined" then
            if snapshot.positions.combined then return "" end
            subject = "The closed combined bag is"
        else
            local slots = C_Container and C_Container.GetContainerNumSlots
            if not slots then return "" end
            local missing = 0
            for id = 0, (NUM_TOTAL_BAG_FRAMES or 5) do
                if not snapshot.positions["bag" .. id] and (slots(id) or 0) > 0 then missing = missing + 1 end
            end
            if missing == 0 then return "" end
            subject = missing == 1 and "1 closed bag is" or missing .. " closed bags are"
        end
        return ". " .. subject .. " not included. Open all your bags and save again to include every bag."
    end
    AddButton("ForeverBagMoverSavePreset", "Save", 288, -242, 76, function()
        if not draftPositions or InCombatLockdown() then return end
        local name = ForeverBagMoverPresets.Name(nameBox:GetText())
        if not name then Message("Enter a preset name (1-40 characters; no | or control characters).") return end
        StopAllDragging()
        -- Include visible bags still using Blizzard's default positioning, and
        -- record which bags sit against the combined bag so the preset keeps them glued.
        local bags = VisibleBags()
        local positions = CopyPositions(draftPositions)
        PinBags(positions, bags)
        UpdateGlue(positions, bags)
        local snapshot = ForeverBagMoverPresets.Capture(positions, UIParent:GetWidth(), UIParent:GetHeight())
        snapshot.style = UsingCombinedBags() and "combined" or "separate"
        ForeverBagMoverSharedDB.presets[name] = snapshot
        presetChoice, matching = name, name
        SyncPanel()
        nameBox:SetText("")
        nameBox:ClearFocus()
        Message("Saved account-wide preset: " .. name .. MissingNote(snapshot))
    end)
    Text("Copy from", 16, -270)
    AddPicker("ForeverBagMoverCharacterSelect", -270, 196,
        function() return ForeverBagMoverPresets.Names(ForeverBagMoverSharedDB.characters, CharacterKey()) end,
        "Choose a character", "No other characters yet",
        function() return characterChoice end,
        function(name) characterChoice = name end)
    AddButton("ForeverBagMoverCopyCharacter", "Copy", 288, -270, 76, function()
        if not characterChoice then Message("Log into an alt with this version, then choose it here.") return end
        Preview(ForeverBagMoverSharedDB.characters[characterChoice])
    end)

    Heading("Settings", "Saved immediately; Cancel does not undo", -298)
    AddCheckbox("ForeverBagMoverFreeMove", "Always movable", 14, -322, FreeMove, SetFreeMove)
    AddCheckbox("ForeverBagMoverKeyringWithBags", "Key ring with bags", 190, -322,
        function() return ForeverBagMoverDB.keyringWithBags end, SetKeyringWithBags)
    AddCheckbox("ForeverBagMoverButtonsVisibility", "Show bag buttons", 14, -346,
        function() return not ForeverBagMoverDB.hideButtons end,
        function(checked) SetButtonsHidden(not checked) end)
    AddCheckbox("ForeverBagMoverMinimapVisibility", "Show minimap icon", 190, -346,
        function() return not ForeverBagMoverDB.hideMinimap end,
        function(checked) SetMinimapHidden(not checked) end)

    AddButton("ForeverBagMoverReset", "Reset layout", 16, -378, 104, ResetLayout)
    AddButton("ForeverBagMoverCancel", "Cancel", 196, -378, 82, function() FinishArrange(false) end)
    AddButton("ForeverBagMoverDone", "Done", 282, -378, 82, function()
        -- A size typed without pressing Enter still counts.
        if typing and sizeBox:GetText() ~= "" and not ApplySize() then return end
        FinishArrange(true)
    end)
end

BeginArrange = function()
    if InCombatLockdown() then
        Message("Arrange bags after leaving combat.")
        return
    end
    local opening = not draftPositions
    if opening then
        draftPositions = CopyPositions(ForeverBagMoverDB.positions)
        designChoice, sizeKey = nil, nil
    end
    RememberCharacter()
    CreatePanel()
    SyncPanel()
    if OpenAllBags then OpenAllBags() elseif OpenBackpack then OpenBackpack() end
    Refresh()
    LayoutChanged(opening)
    Message(FreeMove() and "Arrange mode. Drag titles or corners, then choose Done to save."
        or "All bags unlocked. Drag their highlighted titles, then choose Done to save.")
end

SLASH_FOREVERBAGMOVER1 = "/fbm"
SlashCmdList.FOREVERBAGMOVER = function(input)
    local command = input:lower():match("^%s*(.-)%s*$")
    if command == "" or command == "arrange" or command == "unlock" then
        BeginArrange()
    elseif command == "done" or command == "lock" then
        FinishArrange(true)
    elseif command == "cancel" then
        FinishArrange(false)
    elseif command == "reset" then
        BeginArrange()
        ResetLayout()
    elseif command == "buttons hide" or command == "buttons show" then
        SetButtonsHidden(command == "buttons hide")
    elseif command == "minimap hide" or command == "minimap show" then
        SetMinimapHidden(command == "minimap hide")
    elseif command == "keyring" or command == "keyring on" or command == "keyring off" then
        if command == "keyring" then
            SetKeyringWithBags(not ForeverBagMoverDB.keyringWithBags)
        else
            SetKeyringWithBags(command == "keyring on")
        end
    elseif command == "free" or command == "free on" or command == "free off" then
        if command == "free" then
            SetFreeMove(not FreeMove())
        else
            SetFreeMove(command == "free on")
        end
    else
        Message("Commands: /fbm, /fbm done, /fbm cancel, /fbm reset, /fbm free [on|off], /fbm keyring [on|off], /fbm buttons [hide|show], /fbm minimap [hide|show]")
    end
end
