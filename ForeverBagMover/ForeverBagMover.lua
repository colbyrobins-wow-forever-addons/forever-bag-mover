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

local function Message(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff80d0ffForever Bag Mover:|r " .. text)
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

local function GetBagKey(frame)
    if frame == ContainerFrameCombinedBags then
        return "combined"
    end
    local id = frame.GetBagID and frame:GetBagID() or frame:GetID()
    if id == KEYRING_ID then
        return "keyring"
    end
    if type(id) == "number" and id >= 0 and id <= (NUM_TOTAL_BAG_FRAMES or 5) then
        return "bag" .. id
    end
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

-- A bag's saved position. Glued bags follow the open combined bag; while it
-- is closed they keep the last position they had beside it.
local function Resolve(key)
    local position = Positions()[key]
    if not HasPosition(position) then return nil end
    if key ~= "combined" and ForeverBagMoverLayout.ValidGlue(position.glue) then
        local anchor = CombinedRect()
        if anchor then
            position.x, position.y = ForeverBagMoverLayout.GluedPosition(position.glue, anchor)
        end
    end
    return position
end

local function BagScale(key)
    local overrides = draftScales or ForeverBagMoverDB.scales
    return overrides[key] or draftScale or ForeverBagMoverDB.scale
end

local function ApplyPosition(frame)
    if applying or not ready then return end
    -- Blizzard can relayout bags when opened in combat. Restore ordinary bag
    -- frames, but leave protected frames alone until PLAYER_REGEN_ENABLED.
    if InCombatLockdown() and (not frame.IsProtected or frame:IsProtected()) then return end
    local key = GetBagKey(frame)
    if key and frame:IsShown() and not InCombatLockdown() then
        applying = true
        frame:SetScale(BagScale(key) / 100)
        applying = false
    end
    local position = key and frame:IsShown() and Resolve(key)
    if not position then
        return
    end
    applying = true
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y = Clamp(position.x, position.y, frame:GetWidth() * scale, frame:GetHeight() * scale)
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    applying = false
    -- Whatever moved the combined bag, bring the bags glued to it along.
    if key == "combined" then
        for other in pairs(handles) do
            local otherPosition = other ~= frame and Positions()[GetBagKey(other) or ""]
            if otherPosition and otherPosition.glue then ApplyPosition(other) end
        end
    end
end

local function VisibleBags()
    local bags = {}
    for frame in pairs(handles) do
        local key = GetBagKey(frame)
        if key and frame:IsShown() then
            local position = Resolve(key)
            local right, top = frame:GetRight(), frame:GetTop()
            if HasPosition(position) or (right and top) then
                local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
                table.insert(bags, {key = key, frame = frame,
                    x = HasPosition(position) and position.x or right * scale,
                    y = HasPosition(position) and position.y or top * scale,
                    w = frame:GetWidth() * scale, h = frame:GetHeight() * scale})
            end
        end
    end
    table.sort(bags, function(a, b) return a.key < b.key end)
    return bags
end

-- Re-glue every open bag that has a saved position: touching the combined bag
-- glues it, anywhere else unglues it. Does nothing while the combined bag is
-- closed, so separate-bag layouts keep their glue for the next time.
local function UpdateGlue(positions, bags)
    local anchor
    for _, bag in ipairs(bags) do
        if bag.key == "combined" then anchor = bag end
    end
    if not anchor then return end
    for _, bag in ipairs(bags) do
        local position = positions[bag.key]
        if bag.key ~= "combined" and HasPosition(position) then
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
    local keyring = ShownBag("keyring")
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
    if C_Timer and C_Timer.After then C_Timer.After(0, SyncKeyring) else SyncKeyring() end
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
        if FreeMove() then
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
        if key ~= "bag0" and key ~= "combined" then return end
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
    filter:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Bag filter: " .. ForeverBagMoverFilters.options[ForeverBagMoverFilters.selected].label)
        GameTooltip:Show()
    end)
    filter:SetScript("OnLeave", function() GameTooltip:Hide() end)
    filter:SetScript("OnHide", function(self)
        if self.menu then self.menu:Hide() end
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    filter:SetScript("OnClick", function(self)
        local key = GetBagKey(frame)
        if InCombatLockdown() or (key ~= "bag0" and key ~= "combined") then return end
        GameTooltip:Hide()
        if not self.menu then
            local menu = CreateFrame("Frame", nil, self)
            self.menu = menu
            menu:SetSize(150, 200)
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
        if self.menu:IsShown() then self.menu:Hide() else self.menu:Show() end
    end)
    filter:Hide()
    handle:SetSize(120, 20)
    handle:SetFrameStrata("DIALOG")
    handle:SetMovable(true)
    handle:SetClampedToScreen(true)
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
        local x = handle:GetRight() + (handle.rightInset or 30)
        local y = handle:GetTop() + 4
        local bags = {}
        for _, bag in ipairs(VisibleBags()) do
            -- Bags glued to the combined bag move with it, so it must not snap to them.
            local position = Positions()[bag.key]
            if key ~= "combined" or not (position and position.glue) then table.insert(bags, bag) end
        end
        local width, height = UIParent:GetWidth(), UIParent:GetHeight() - 28
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if handle.groupStart then
            local origin = handle.groupOrigin
            local result = ForeverBagMoverLayout.Translate(handle.groupStart,
                x - origin.x, y - origin.y, width, height)
            if result then
                for bagKey, position in pairs(result) do Positions()[bagKey] = position end
            end
            ShowGuides()
        else
            local gx, gy
            if snapping and not IsAltKeyDown() then
                x, y, gx, gy = ForeverBagMoverLayout.Snap(
                    {key = key, x = x, y = y, w = frame:GetWidth() * scale,
                        h = frame:GetHeight() * scale}, bags, width, height, spacing)
            end
            Positions()[key] = {x = x, y = y}
            ShowGuides(gx, gy)
        end
        for other in pairs(handles) do ApplyPosition(other) end
        Refresh()
    end

    local function StopDragging()
        if handle.dragging then
            handle:StopMovingOrSizing()
            SavePosition()
            if CanDrag() and not InCombatLockdown() then UpdateGlue(Positions(), VisibleBags()) end
            handle.dragging = false
            handle.dragKey = nil
            handle.groupStart = nil
            ShowGuides()
            -- Free-move drops write saved positions directly; keep the alt copy current.
            if not draftPositions then RememberCharacter() end
            Refresh()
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
        grip.origin = nil
        GameTooltip:Hide()
    end
    grip.StopResize = StopResize
    grip:SetScript("OnHide", StopResize)
    grip:SetScript("OnDragStop", function()
        StopResize()
        if draftPositions and not InCombatLockdown() then UpdateGlue(draftPositions, VisibleBags()) end
    end)
    grip:SetScript("OnDragStart", function()
        local key = GetBagKey(frame)
        if not draftPositions or not key or InCombatLockdown() then return end
        StopDragging()
        -- Pin bags still at Blizzard's default; keep glue so attached bags follow.
        for _, bag in ipairs(VisibleBags()) do
            if not HasPosition(draftPositions[bag.key]) then
                draftPositions[bag.key] = {x = bag.x, y = bag.y}
            end
        end
        if not draftScales then
            draftScales = {}
            for bagKey, value in pairs(ForeverBagMoverDB.scales) do draftScales[bagKey] = value end
        end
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
            draftPositions[bag.key] = {x = newLeft + newWidth, y = newTop}
        end
        Refresh()
    end)
    grip:Hide()

    handle:SetScript("OnDragStart", function(self)
        local key = GetBagKey(frame)
        if CanDrag() and key and not InCombatLockdown() then
            handle.resize.StopResize()
            -- Detach visible bags from Blizzard's stack before moving one bag.
            for other in pairs(handles) do
                local otherKey = GetBagKey(other)
                if otherKey and other:IsShown() and not HasPosition(Positions()[otherKey]) then
                    local right, top = other:GetRight(), other:GetTop()
                    if right and top then
                        local scale = other:GetEffectiveScale() / UIParent:GetEffectiveScale()
                        Positions()[otherKey] = {x = right * scale, y = top * scale}
                    end
                end
            end
            for other in pairs(handles) do ApplyPosition(other) end
            -- Blizzard stacks the reagent bag against the combined bag; keep
            -- that (and any bag the player placed against it) attached.
            UpdateGlue(Positions(), VisibleBags())
            self.groupStart = moveGroup and VisibleBags() or nil
            self.groupOrigin = CopyPositions(Positions())[key]
            self.dragKey = key
            self.dragging = true
            UpdateHandleAlpha()
            self:StartMoving()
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
        if key == "bag0" or key == "combined" then SyncKeyringSoon() end
    end)
    frame:HookScript("OnShow", function()
        Refresh()
        local key = GetBagKey(frame)
        if key == "bag0" or key == "combined" then SyncKeyringSoon() end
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
        if not handle.dragging then
            local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local right, top, width = frame:GetRight(), frame:GetTop(), frame:GetWidth()
            if handle.lastScale ~= scale or handle.lastRight ~= right
                or handle.lastTop ~= top or handle.lastWidth ~= width then
                handle.lastScale, handle.lastRight, handle.lastTop, handle.lastWidth =
                    scale, right, top, width
                handle:ClearAllPoints()
                -- Keep dragging clear of the portrait, padlock/settings, and close button.
                local leftInset = 40 * scale
                handle.rightInset = (isFirstBag and 52 or 30) * scale
                local dragWidth = math.max(1, width * scale - leftInset - handle.rightInset)
                local dragHeight = 20 * scale
                handle:SetSize(dragWidth, dragHeight)
                local font = handle.baseFont
                if font and handle.lastFontScale ~= scale then
                    handle.lastFontScale = scale
                    handle.label:SetFont(font.path, font.size * scale, font.flags)
                end
                handle.label:SetText(dragWidth >= 90 * scale and "Drag to move" or (dragWidth >= 28 * scale and "Drag" or ""))
                handle:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT",
                    right * scale - handle.rightInset, top * scale - 4 * scale)
            end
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
        if isFirstBag and frame:IsShown() and not InCombatLockdown()
            and not ForeverBagMoverDB.hideButtons then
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

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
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
        Refresh()
        CreateMinimapButton()
        if event == "PLAYER_REGEN_ENABLED" then SyncKeyring() end
    end
end)

local function StopAllDragging()
    for _, handle in pairs(handles) do
        handle.StopDragging()
        handle.resize.StopResize()
    end
end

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
    Message("Default layout preview. Choose Done to save or Cancel to restore.")
end

-- Shows the current settings in the panel; does nothing until it is created.
local SyncPanel = function() end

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
    panel:SetSize(380, 356)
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
    local function AddPicker(name, top, names, prompt, empty, get, set)
        if DoesTemplateExist and DoesTemplateExist("WowStyle1DropdownTemplate") then
            local dropdown = CreateFrame("DropdownButton", name, panel, "WowStyle1DropdownTemplate")
            dropdown:SetPoint("LEFT", panel, "TOPLEFT", 84, top - 11)
            dropdown:SetWidth(196)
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
        button = AddButton(name, "", 84, top, 196, function(_, mouseButton)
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
        Refresh()
        UpdateGlue(draftPositions, VisibleBags())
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
    AddCheckbox("ForeverBagMoverSnap", "Snap to edges", 14, -82, function() return snapping end, function(checked)
        if InCombatLockdown() then return end
        snapping = checked
        ShowGuides()
    end)
    AddCheckbox("ForeverBagMoverGroup", "Move as group", 190, -82, function() return moveGroup end, function(checked)
        if InCombatLockdown() then return end
        StopAllDragging()
        moveGroup = checked
    end)
    Text("Drag a bag corner to resize. Hold Alt to bypass snapping.", 16, -106)

    local presetChoice, characterChoice
    local function Preview(snapshot)
        if not draftPositions or InCombatLockdown() then return end
        local restored = ForeverBagMoverPresets.Restore(snapshot, UIParent:GetWidth(), UIParent:GetHeight())
        if not restored then Message("That layout is missing or invalid.") return end
        StopAllDragging()
        draftPositions = restored
        Relayout()
        Message("Layout preview loaded. Choose Done to keep it or Cancel to restore.")
    end
    Heading("Saved layouts", "Presets are shared and save immediately", -132)
    Text("Preset", 16, -158)
    local nameBox = CreateFrame("EditBox", "ForeverBagMoverPresetName", panel, "InputBoxTemplate")
    AddPicker("ForeverBagMoverPresetSelect", -158,
        function() return ForeverBagMoverPresets.Names(ForeverBagMoverSharedDB.presets) end,
        "Choose a preset", "No saved presets",
        function() return presetChoice end,
        function(name)
            presetChoice = name
            nameBox:SetText(name)
        end)
    AddButton("ForeverBagMoverLoadPreset", "Load", 288, -158, 76, function()
        if not presetChoice then Message("Choose a preset to load first.") return end
        Preview(ForeverBagMoverSharedDB.presets[presetChoice])
    end)
    Text("Save as", 16, -186)
    nameBox:SetSize(188, 22)
    nameBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 91, -186)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(40)
    nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    AddButton("ForeverBagMoverSavePreset", "Save", 288, -186, 76, function()
        if not draftPositions or InCombatLockdown() then return end
        local name = ForeverBagMoverPresets.Name(nameBox:GetText())
        if not name then Message("Enter a preset name (1-40 characters; no | or control characters).") return end
        StopAllDragging()
        -- Include visible bags still using Blizzard's default positioning, and
        -- record which bags sit against the combined bag so the preset keeps them glued.
        local bags = VisibleBags()
        local positions = CopyPositions(draftPositions)
        for _, bag in ipairs(bags) do
            if not HasPosition(positions[bag.key]) then positions[bag.key] = {x = bag.x, y = bag.y} end
        end
        UpdateGlue(positions, bags)
        ForeverBagMoverSharedDB.presets[name] = ForeverBagMoverPresets.Capture(
            positions, UIParent:GetWidth(), UIParent:GetHeight())
        presetChoice = name
        SyncPanel()
        nameBox:ClearFocus()
        Message("Saved account-wide preset: " .. name)
    end)
    Text("Copy from", 16, -214)
    AddPicker("ForeverBagMoverCharacterSelect", -214,
        function() return ForeverBagMoverPresets.Names(ForeverBagMoverSharedDB.characters, CharacterKey()) end,
        "Choose a character", "No other characters yet",
        function() return characterChoice end,
        function(name) characterChoice = name end)
    AddButton("ForeverBagMoverCopyCharacter", "Copy", 288, -214, 76, function()
        if not characterChoice then Message("Log into an alt with this version, then choose it here.") return end
        Preview(ForeverBagMoverSharedDB.characters[characterChoice])
    end)

    Heading("Settings", "Saved immediately; Cancel does not undo", -242)
    AddCheckbox("ForeverBagMoverFreeMove", "Always movable", 14, -266, FreeMove, SetFreeMove)
    AddCheckbox("ForeverBagMoverKeyringWithBags", "Key ring with bags", 190, -266,
        function() return ForeverBagMoverDB.keyringWithBags end, SetKeyringWithBags)
    AddCheckbox("ForeverBagMoverButtonsVisibility", "Show bag buttons", 14, -290,
        function() return not ForeverBagMoverDB.hideButtons end,
        function(checked) SetButtonsHidden(not checked) end)
    AddCheckbox("ForeverBagMoverMinimapVisibility", "Show minimap icon", 190, -290,
        function() return not ForeverBagMoverDB.hideMinimap end,
        function(checked) SetMinimapHidden(not checked) end)

    AddButton("ForeverBagMoverReset", "Reset layout", 16, -322, 104, ResetLayout)
    AddButton("ForeverBagMoverCancel", "Cancel", 196, -322, 82, function() FinishArrange(false) end)
    AddButton("ForeverBagMoverDone", "Done", 282, -322, 82, function() FinishArrange(true) end)
end

BeginArrange = function()
    if InCombatLockdown() then
        Message("Arrange bags after leaving combat.")
        return
    end
    if not draftPositions then
        draftPositions = CopyPositions(ForeverBagMoverDB.positions)
    end
    RememberCharacter()
    CreatePanel()
    SyncPanel()
    if OpenAllBags then OpenAllBags() elseif OpenBackpack then OpenBackpack() end
    Refresh()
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
