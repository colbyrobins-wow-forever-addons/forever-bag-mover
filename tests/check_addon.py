"""Run focused addon checks using lupa: python tests/check_addon.py."""

from pathlib import Path
import logging
import sys

ROOT = Path(__file__).resolve().parents[1]
# Appended so an installed lupa (CI, Docker) wins over a local Windows build.
sys.path.append(str(ROOT / ".test-deps"))
from lupa.lua51 import LuaRuntime


def main() -> None:
    """Check saved positions, drag behavior, reset, and combat deferral."""
    runtime = LuaRuntime()
    runtime.execute('''
        frames = {}
        combat = false
        function UnitName() return 'Tester' end
        function GetRealmName() return 'Realm' end
        function IsAltKeyDown() return altDown or false end
        function InCombatLockdown() return combat end
        local methods = {}
        function methods:SetScript(name, fn) self.scripts[name] = fn end
        function methods:HookScript(name, fn) self.scripts[name] = fn end
        function methods:SetPoint(...) self.point = {...} end
        function methods:IsShown() return self.shown end
        function methods:Show()
            local wasShown = self.shown
            self.shown = true
            if not wasShown and self.scripts.OnShow then self.scripts.OnShow(self) end
        end
        function methods:GetFrameLevel() return self.level or 1 end
        function methods:IsProtected() return self.protected or false end
        function methods:SetFrameLevel(level) self.level = level end
        function methods:Hide()
            local wasShown = self.shown
            self.shown = false
            if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
        end
        function methods:GetEffectiveScale() return self.scale or 1 end
        function methods:SetScale(scale) self.scale = scale end
        function methods:GetWidth() return self.width or 200 end
        function methods:GetHeight() return self.height or 300 end
        function methods:GetRight() return self.right or 800 end
        function methods:GetTop() return self.top or 500 end
        function methods:GetBottom() return self.bottom or 504 end
        function methods:GetID() return self.id or 0 end
        function methods:CreateTexture()
            return setmetatable({scripts = {}, shown = true}, {__index = methods})
        end
        function methods:CreateFontString()
            return setmetatable({scripts = {}, shown = true}, {__index = methods})
        end
        function methods:GetLeft() return self.left or 100 end
        function methods:GetStringWidth() return 80 end
        function methods:SetChecked(checked) self.checked = checked and true or false end
        function methods:GetChecked() return self.checked end
        function methods:SetValue(value)
            self.value = value
            if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
        end
        for _, name in ipairs({'EnableMouse', 'SetUserPlaced', 'SetHitRectInsets', 'SetOrientation',
            'SetMinMaxValues', 'SetValueStep', 'SetObeyStepOnDrag', 'SetThumbTexture'}) do
            methods[name] = function() end
        end
        UISpecialFrames = {}
        cvars = {}
        function GetCVarBool(name) return cvars[name] or false end
        now = 100
        function GetTime() return now end
        function methods:IsVisible() return self.shown end
        -- The client flips a check button before running its click handler.
        function Click(box)
            box:SetChecked(not box:GetChecked())
            box.scripts.OnClick(box)
        end
        function methods:SetHeight(height) self.height = height end
        function methods:SetWidth(width) self.width = width end
        function methods:GetText() return self.text or '' end
        function methods:SetText(text) self.text = text end
        function methods:GetFont() return 'font', 10, '' end
        function methods:SetFont(path, size, flags) self.fontSize = size end
        function methods:SetAlpha(alpha) self.alpha = alpha end
        for _, name in ipairs({'SetSize', 'SetFrameStrata', 'SetMovable',
            'SetClampedToScreen', 'RegisterForDrag', 'SetAllPoints',
            'SetColorTexture', 'ClearAllPoints', 'StartMoving',
            'RegisterForClicks', 'SetHighlightTexture', 'SetTexCoord', 'AddLine',
            'StopMovingOrSizing', 'RegisterEvent', 'SetAutoFocus', 'SetMaxLetters', 'ClearFocus', 'SetTexture'}) do
            methods[name] = function() end
        end
        function CreateFrame(kind, name)
            local frame = setmetatable({scripts = {}, shown = true}, {
                __index = methods
            })
            if name then _G[name] = frame end
            table.insert(frames, frame)
            return frame
        end
        cursorX, cursorY = 0, 0
        function GetCursorPosition() return cursorX, cursorY end
        -- Moves the cursor to where the dragged bag's top-right corner goes to x, y.
        function CursorTo(handle, x, y)
            local origin = handle.dragOrigin
            cursorX, cursorY = origin.cursorX + x - origin.x, origin.cursorY + y - origin.y
        end
        function Drag(handle, x, y)
            handle.scripts.OnDragStart(handle)
            CursorTo(handle, x, y)
            handle.scripts.OnUpdate(handle)
            handle.scripts.OnDragStop(handle)
        end
        GameTooltip = CreateFrame()
        function GameTooltip:SetOwner(owner) self.owner = owner end
        function GameTooltip:IsOwned(owner) return self.owner == owner end
        table.remove(frames)
        UIParent = CreateFrame()
        UIParent.width = 1920
        UIParent.height = 1080
        ContainerFrame1 = CreateFrame()
        ContainerFrame1.GetBagID = function() return 0 end
        NUM_CONTAINER_FRAMES = 1
        DEFAULT_CHAT_FRAME = {AddMessage = function() end}
        SlashCmdList = {}
        function UpdateContainerFrameAnchors()
            ContainerFrame1:SetPoint('DEFAULT')
        end
        function hooksecurefunc(target, name, callback)
            if type(target) == 'string' then
                local original = _G[target]
                _G[target] = function(...)
                    original(...)
                    name(...)
                end
            else
                local original = target[name]
                target[name] = function(...)
                    original(...)
                    callback(...)
                end
            end
        end
    ''')
    runtime.execute((ROOT / "ForeverBagMover/Layout.lua").read_text())
    runtime.execute((ROOT / "ForeverBagMover/Presets.lua").read_text())
    runtime.execute((ROOT / "ForeverBagMover/Filters.lua").read_text())
    runtime.execute(
        (ROOT / "ForeverBagMover/ForeverBagMover.lua").read_text(),
        "ForeverBagMover",
    )
    runtime.execute('''
        ForeverBagMoverDB = {x = 600, y = 700}
        local events = frames[3]
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        local handle = frames[4]
        assert(not handle:IsShown())
        assert(handle.toggle:IsShown() and handle.toggle.shackle.height == 7)
        assert(handle.toggle.point[1] == 'TOPRIGHT' and handle.toggle.point[2] == ContainerFrame1)
        assert(handle.toggle.point[4] == -28 and handle.toggle.point[5] == -2)
        assert(not handle.filter:IsShown(), 'Hide filter when search UI is unavailable')
        BagItemSearchBox = CreateFrame()
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        assert(handle.filter:IsShown() and handle.filter.point[1] == 'RIGHT')
        assert(handle.filter.point[2] == BagItemSearchBox)
        assert(handle.filter.point[3] == 'LEFT' and handle.filter.point[4] == -4)
        handle.filter.scripts.OnClick(handle.filter)
        local menu = handle.filter.menu
        assert(menu:IsShown() and #menu.entries == 8)
        assert(ForeverBagMoverFilters.options[1].label == 'Campfire', 'Campfire tops the list')
        assert(ForeverBagMoverFilters.selected == nil, 'No filter until one is picked')
        for index = 2, 4 do
            menu.entries[index].scripts.OnClick()
            assert(BagItemSearchBox:GetText() == ForeverBagMoverFilters.options[index].query)
            assert(not menu:IsShown())
        end
        ContainerFrame1.SearchBox = CreateFrame()
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        assert(handle.filter.point[2] == ContainerFrame1.SearchBox)
        menu.entries[2].scripts.OnClick()
        assert(ContainerFrame1.SearchBox:GetText() == 'food')
        ContainerFrame1.SearchBox = nil
        handle.filter.scripts.OnClick(handle.filter, 'RightButton')
        BagItemSearchBox = nil
        menu.entries[2].scripts.OnClick() -- Missing search UI must fail gracefully.
        assert(ForeverBagMoverFilters.selected == nil)
        ContainerFrame1:Hide()
        assert(not handle.toggle:IsShown())
        assert(not handle.filter:IsShown())
        ContainerFrame1:Show()
        assert(handle.toggle:IsShown(), 'Reopening backpack must restore its toggle without bag updates')
        assert(ForeverBagMoverDB.positions.bag0.x == 600)
        assert(ForeverBagMoverDB.positions.combined.x == 600)
        handle.scripts.OnDragStart(handle)
        assert(not handle.dragging)
        handle.toggle.scripts.OnEnter(handle.toggle)
        assert(GameTooltip.text == 'Unlock bag movement')
        handle.toggle.scripts.OnClick()
        handle.toggle.scripts.OnEnter(handle.toggle)
        assert(GameTooltip.text == 'Save and lock bags')
        handle.toggle.scripts.OnLeave()
        assert(not GameTooltip:IsShown())
        assert(handle.toggle.shackle.height == 3)
        assert(handle:IsShown() and ForeverBagMoverArrangePanel:IsShown())
        -- A failed frame operation must not disable subsequent drag or preset updates.
        do
            local original = ContainerFrame1.SetScale
            ContainerFrame1.SetScale = function() error('interrupted scale') end
            local ok, err = pcall(events.scripts.OnEvent, events, 'BAG_UPDATE_DELAYED')
            ContainerFrame1.SetScale = original
            assert(not ok and tostring(err):find('interrupted scale'), 'Surface the original error')
        end
        Drag(handle, 900, 700)
        assert(ContainerFrame1.point[4] == 900)
        assert(ForeverBagMoverDB.positions.bag0.x == 600, 'Draft must not save early')
        SlashCmdList.FOREVERBAGMOVER('')
        ForeverBagMoverCancel.scripts.OnClick()
        assert(ContainerFrame1.point[4] == 600)
        assert(not handle:IsShown() and not ForeverBagMoverArrangePanel:IsShown())
        SlashCmdList.FOREVERBAGMOVER('')
        Drag(handle, 900, 700)
        handle.toggle.scripts.OnClick()
        assert(handle.toggle:IsShown() and handle.toggle.shackle.height == 7)
        assert(ForeverBagMoverDB.positions.bag0.x == 900)
        assert(ForeverBagMoverDB.positions.combined.x == 600)
        SlashCmdList.FOREVERBAGMOVER('')
        ForeverBagMoverReset.scripts.OnClick()
        assert(ContainerFrame1.point[4] == 800, 'Reset pins the primary bag where Blizzard placed it')
        ForeverBagMoverCancel.scripts.OnClick()
        assert(ContainerFrame1.point[4] == 900)
        SlashCmdList.FOREVERBAGMOVER('')
        BagItemSearchBox = CreateFrame()
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        handle.filter.scripts.OnClick(handle.filter)
        combat = true
        events.scripts.OnEvent(events, 'PLAYER_REGEN_DISABLED')
        assert(not menu:IsShown(), 'Combat closes an open dropdown')
        ContainerFrame1:Hide()
        ContainerFrame1:SetPoint('DEFAULT')
        ContainerFrame1:Show()
        UpdateContainerFrameAnchors()
        assert(ContainerFrame1.point[4] == 900, 'Saved position must survive combat bag layout')
        handle.scripts.OnDragStart(handle)
        assert(not handle.dragging, 'Combat must still block user dragging')
        ContainerFrame1.protected = true
        ContainerFrame1:SetPoint('PROTECTED_DEFAULT')
        assert(ContainerFrame1.point[1] == 'PROTECTED_DEFAULT')
        ContainerFrame1.protected = false
        assert(not handle:IsShown() and not ForeverBagMoverArrangePanel:IsShown())
        handle.toggle.scripts.OnClick()
        assert(handle.toggle:IsShown() and handle.filter:IsShown(), 'Keep both bag icons in combat')
        handle.filter.scripts.OnClick(handle.filter)
        assert(not menu:IsShown(), 'No dropdown in combat')
        BagItemSearchBox = nil
        SlashCmdList.FOREVERBAGMOVER('done')
        combat = false
        events.scripts.OnEvent(events, 'PLAYER_REGEN_ENABLED')
        assert(handle:IsShown() and ForeverBagMoverArrangePanel:IsShown())

        ContainerFrame2 = CreateFrame()
        ContainerFrame2.id = 1
        NUM_CONTAINER_FRAMES = 2
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        local second = frames[#frames - 3]
        assert(second:IsShown() and not second.toggle:IsShown())
        handle.toggle.scripts.OnClick()
        assert(not handle:IsShown() and not second:IsShown())
        assert(handle.toggle:IsShown() and not second.toggle:IsShown())
        handle.toggle.scripts.OnClick()
        assert(handle:IsShown() and second:IsShown())
        assert(handle.toggle.shackle.height == 3 and not second.toggle:IsShown())
        Drag(second, 1200, 800)
        assert(ForeverBagMoverDB.positions.bag1 == nil)
        assert(ContainerFrame1.point[4] == 900)
        SlashCmdList.FOREVERBAGMOVER('done')
        assert(ForeverBagMoverDB.positions.bag1.x == 1200)
        ContainerFrame2.id = 2
        ContainerFrame2:SetPoint('DEFAULT')
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        assert(ContainerFrame2.point[1] == 'DEFAULT')
        ContainerFrame2.id = 1
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        assert(ContainerFrame2.point[4] == 1200)
        SlashCmdList.FOREVERBAGMOVER('')
        ContainerFrame2.id = -1
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        assert(not second:IsShown())
        ContainerFrame2.id = 1
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        second.scripts.OnDragStart(second)
        ContainerFrame2.id = 3
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        assert(not second.dragging)
        SlashCmdList.FOREVERBAGMOVER('done')
        assert(ForeverBagMoverDB.positions.bag3 == nil)
        SlashCmdList.FOREVERBAGMOVER('reset')
        assert(ForeverBagMoverDB.positions.bag0.x == 900)
        ForeverBagMoverDone.scripts.OnClick()
        assert(ForeverBagMoverDB.positions.bag0.x == 800 and ForeverBagMoverDB.positions.bag1 == nil)
    ''')
    runtime.execute('''
        local geometry = ForeverBagMoverLayout
        local bags = {
            {key = 'bag0', x = 400, y = 600, w = 200, h = 300},
            {key = 'bag1', x = 608, y = 600, w = 200, h = 200},
            {key = 'bag2', x = 816, y = 600, w = 100, h = 250},
        }
        local row = geometry.Arrange(bags, 'row', 8, 1920, 1052)
        assert(row.bag1.x - 200 - row.bag0.x == 8)
        assert(row.bag0.y == row.bag2.y)
        local column = geometry.Arrange(bags, 'column', 8, 1920, 1052)
        assert(column.bag1.y == column.bag0.y - 300 - 8)
        local grid = geometry.Arrange(bags, 'grid', 8, 1920, 1052)
        assert(grid.bag2.y == grid.bag0.y - 300 - 8)
        assert(geometry.Arrange(bags, 'row', 8, 300, 400) == nil)
        -- Ready-made layouts: backpack, bags 1-4, and the reagent bag.
        local six = {}
        for index = 0, 5 do six[index + 1] = {key = 'bag' .. index, x = 0, y = 0, w = 200, h = 200 + index * 10} end
        local function Design(name, set, width, height)
            return geometry.Design(set or six, name, 8, width or 1920, height or 1052, 50, 85)
        end
        for _, name in ipairs(geometry.Designs) do
            assert(Design(name), name .. ' fits a normal screen')
            assert(Design(name, nil, 500, 300) == nil, name .. ' refuses a tiny screen')
            assert(next(Design(name, {})) == nil, name .. ' accepts no bags')
        end
        assert(Design('Nonsense') == nil)
        local d = Design('Classic Stack')
        assert(d.bag0.x == 1870 and d.bag0.y - 200 == 85 and d.bag3.x == 1870)
        assert(d.bag1.y - 210 == d.bag0.y + 8, 'Classic Stack fills upward')
        assert(d.bag4.x == 1870 - 208 and d.bag4.y - 240 == 85, 'A full column continues to the left')
        assert(d.bag5.x == d.bag4.x and d.bag5.y - 250 == d.bag4.y + 8)
        d = Design('One Apart')
        assert(d.bag5.x - 200 == 10 and d.bag5.y - 250 == 85, 'The last bag sits alone on the left')
        assert(d.bag0.x == 1870 and d.bag4.x == 1870 - 208)
        d = Design('One Apart', {six[1], six[2], {key = 'keyring', x = 0, y = 0, w = 100, h = 90}})
        assert(d.bag1.x == 210 and d.keyring.x == 1870, 'The key ring stays with the stack')
        assert(Design('One Apart', {six[1]}).bag0.x == 1870, 'A single bag stays on the right')
        -- Right-side bars count wherever they are; other bars do not.
        local function Bars(...)
            local bars = {}
            for index, bar in ipairs({...}) do
                bars[index] = {left = bar[1], right = bar[1] + bar[2], w = bar[2], h = bar[3]}
            end
            return geometry.RightBarWidth(bars, 1920)
        end
        assert(Bars() == 0)
        assert(Bars({1870, 40, 500}, {1700, 40, 500}) == 220, 'The bar farthest in decides')
        assert(Bars({1500, 400, 40}) == 0, 'Horizontal bars are ignored')
        assert(Bars({100, 40, 500}) == 0 and Bars({1300, 40, 500}) == 0, 'Bars elsewhere are ignored')
        d = Design('Bottom Row')
        assert(d.bag0.x == 1870 and d.bag0.y - 200 == 85, 'Clears the right and bottom action bars')
        assert(d.bag1.x == 1870 - 208 and d.bag5.x == 1870 - 5 * 208 and d.bag5.y - 250 == 85)
        d = Design('Corner Block')
        assert(d.bag2.x == 1870 - 416 and d.bag3.x == 1870)
        assert(d.bag3.y - 230 == 85 + 220 + 8, 'The second row clears the tallest bag below')
        d = Design('L-Shape')
        assert(d.bag2.x == 1870 and d.bag1.y - 210 == d.bag0.y + 8 and d.bag2.y - 220 == d.bag1.y + 8)
        assert(d.bag3.x == 1870 - 208 and d.bag3.y - 230 == 85 and d.bag5.x == 1870 - 3 * 208)
        d = Design('Split Sides')
        assert(d.bag2.x == 1870 and d.bag3.x - 200 == 10 and d.bag3.y - 230 == 85)
        assert(d.bag5.x - 200 == 10 and d.bag5.y > d.bag4.y)
        d = Design('Center Grid')
        assert(d.bag0.y == d.bag2.y and d.bag3.x == d.bag0.x and d.bag3.y == d.bag0.y - 220 - 8)
        assert(d.bag0.x - 200 == 1920 - d.bag2.x, 'Centered sideways')
        assert(1052 - d.bag0.y == d.bag5.y - 250, 'Centered up and down')
        -- A wider bag up the column pushes the L-Shape row clear of it.
        six[2].w = 300
        assert(Design('L-Shape').bag3.x == 1870 - 308)
        six[2].w = 200
        -- Missing bags close up, and the key ring always goes last.
        local few = {six[1], six[3], six[4], {key = 'keyring', x = 0, y = 0, w = 100, h = 90}}
        d = Design('Split Sides', few)
        assert(d.bag0.x == 1870 and d.bag2.x == 1870 and d.bag3.x == 210 and d.keyring.x == 110)
        d = Design('Split Sides', {six[1], six[2], few[4]})
        assert(d.bag0.x == 1870 and d.bag1.x == 210, 'The key ring does not count toward the halves')

        local moved = geometry.Translate(bags, -1000, 1000, 1920, 1052)
        assert(moved.bag0.x == 200 and moved.bag0.y == 1052)
        assert(moved.bag1.x - moved.bag0.x == 208)
        assert(moved.bag2.y - moved.bag0.y == 0)
        local x, y, gx, gy = geometry.Snap(
            {key = 'bag0', x = 405, y = 596, w = 200, h = 300},
            bags, 1920, 1052, 8)
        assert(x == 400 and y == 600 and gx ~= nil and gy ~= nil)
        x, y = geometry.Snap({key = 'only', x = 1915, y = 1048, w = 200, h = 300},
            {}, 1920, 1052, 8)
        assert(x == 1920 and y == 1052)

        SlashCmdList.FOREVERBAGMOVER('')
        ForeverBagMoverRow.scripts.OnClick()
        assert(ForeverBagMoverDB.positions.bag0.x == 800, 'Layout must remain a preview')
        assert(ContainerFrame1.point[4] == 210)
        ForeverBagMoverCancel.scripts.OnClick()
        assert(ForeverBagMoverDB.positions.bag0.x == 800)
        SlashCmdList.FOREVERBAGMOVER('')
        ForeverBagMoverGrid.scripts.OnClick()
        Click(ForeverBagMoverGroup)
        local handle = frames[4]
        local firstX, firstY = ContainerFrame1.point[4], ContainerFrame1.point[5]
        local secondX, secondY = ContainerFrame2.point[4], ContainerFrame2.point[5]
        Drag(handle, firstX + 40, firstY - 50)
        assert(ContainerFrame1.point[4] == firstX + 40)
        assert(ContainerFrame2.point[4] == secondX + 40)
        assert(ContainerFrame2.point[5] == secondY - 50)
        ForeverBagMoverDone.scripts.OnClick()
        assert(ForeverBagMoverDB.positions.bag0.x == firstX + 40)
        SlashCmdList.FOREVERBAGMOVER('')
        combat = true
        local previousX = ContainerFrame1.point[4]
        ForeverBagMoverRow.scripts.OnClick()
        assert(ContainerFrame1.point[4] == previousX)
        combat = false
        ForeverBagMoverCancel.scripts.OnClick()
        SlashCmdList.FOREVERBAGMOVER('')
        Click(ForeverBagMoverGroup)
        altDown = true
        handle.scripts.OnDragStart(handle)
        CursorTo(handle, 1915, 700)
        handle.scripts.OnUpdate(handle)
        assert(ContainerFrame1.point[4] == 1915, 'Alt must bypass the screen-edge snap')
        altDown = false
        handle.scripts.OnUpdate(handle)
        assert(ContainerFrame1.point[4] == 1920, 'Releasing Alt must restore snapping')
        handle.scripts.OnDragStop(handle)
        ForeverBagMoverCancel.scripts.OnClick()
    ''')
    runtime.execute('''
        local presets = ForeverBagMoverPresets
        assert(presets.Name('  Banking  ') == 'Banking')
        assert(presets.Name('   ') == nil)
        assert(presets.Name('|bad') == nil)
        local source = {bag0 = {x = 800, y = 600}, combined = {x = 900, y = 700}}
        local snapshot = presets.Capture(source, 1600, 1000)
        source.bag0.x = 1
        local restored = presets.Restore(snapshot, 800, 500)
        assert(restored.bag0.x == 400 and restored.bag0.y == 300)
        restored.bag0.x = 0
        assert(snapshot.positions.bag0.x == 0.5)
        assert(presets.Restore({version = 2}, 800, 500) == nil)
        local function Style(style, ...)
            local positions = {}
            for _, key in ipairs({...}) do positions[key] = {x = 1, y = 1} end
            return presets.Style({version = 1, style = style, positions = positions})
        end
        assert(Style('separate', 'combined') == 'separate' and Style('combined', 'bag0') == 'combined')
        assert(Style(nil, 'combined', 'bag5', 'keyring') == 'combined' and Style(nil, 'bag2') == 'separate')
        assert(Style(nil, 'combined', 'bag0') == nil and Style('odd', 'keyring') == nil, 'Unknown is not guessed')
        assert(presets.Style({}) == nil and presets.Style(nil) == nil)
        assert(presets.Restore({version = 1, positions = {bag0 = {x = 'oops', y = 1}}}, 800, 500) == nil)

        SlashCmdList.FOREVERBAGMOVER('')
        ForeverBagMoverRow.scripts.OnClick()
        local previous = ForeverBagMoverDB.positions.bag0.x
        ForeverBagMoverPresetName:SetText('Questing')
        ForeverBagMoverSavePreset.scripts.OnClick()
        assert(ForeverBagMoverSharedDB.presets.Questing.version == 1)
        assert(ForeverBagMoverSharedDB.presets.Questing.style == 'separate')
        assert(ForeverBagMoverPresetName:GetText() == '', 'Saving clears the name box')
        assert(ForeverBagMoverDB.positions.bag0.x == previous)
        ForeverBagMoverCancel.scripts.OnClick()
        SlashCmdList.FOREVERBAGMOVER('')
        assert(ForeverBagMoverPresetSelect.text == 'Choose a preset', 'The bags do not match the preset')
        do
            local events = frames[3]
            local original = ContainerFrame1.SetPoint
            ContainerFrame1.SetPoint = function() error('interrupted placement') end
            local ok, err = pcall(events.scripts.OnEvent, events, 'BAG_UPDATE_DELAYED')
            ContainerFrame1.SetPoint = original
            assert(not ok and tostring(err):find('interrupted placement'), 'Surface the placement error')
        end
        ForeverBagMoverPresetSelect.scripts.OnClick(ForeverBagMoverPresetSelect, 'LeftButton')
        ForeverBagMoverLoadPreset.scripts.OnClick()
        assert(ForeverBagMoverPresetSelect.text == 'Questing')
        assert(ContainerFrame1.point[4] == 210)
        assert(ForeverBagMoverDB.positions.bag0.x == previous)
        ForeverBagMoverCancel.scripts.OnClick()
        assert(ForeverBagMoverDB.positions.bag0.x == previous)

        ForeverBagMoverSharedDB.characters['Alt - OtherRealm'] = snapshot
        SlashCmdList.FOREVERBAGMOVER('')
        ForeverBagMoverCharacterSelect.scripts.OnClick(ForeverBagMoverCharacterSelect)
        ForeverBagMoverCopyCharacter.scripts.OnClick()
        assert(ContainerFrame1.point[4] == 960)
        assert(ForeverBagMoverDB.positions.bag0.x == previous)
        ForeverBagMoverDone.scripts.OnClick()
        assert(ForeverBagMoverDB.positions.bag0.x == 960)
        assert(ForeverBagMoverSharedDB.characters['Tester - Realm'].positions.bag0.x == 0.5)
        assert(ForeverBagMoverSharedDB.characters['Alt - OtherRealm'].positions.bag0.x == 0.5)
        SlashCmdList.FOREVERBAGMOVER('')
        combat = true
        ForeverBagMoverPresetName:SetText('Blocked')
        ForeverBagMoverSavePreset.scripts.OnClick()
        assert(ForeverBagMoverSharedDB.presets.Blocked == nil)
        assert(ForeverBagMoverPresetName:GetText() == 'Blocked', 'A refused save keeps the typed name')
        ForeverBagMoverPresetName:SetText('')
        ForeverBagMoverLoadPreset.scripts.OnClick()
        assert(ContainerFrame1.point[4] == 960)
        combat = false
        ForeverBagMoverCancel.scripts.OnClick()
    ''')
    runtime.execute('''
        local filters = ForeverBagMoverFilters
        local info = {itemID = 1, quality = 0}
        assert(filters.Matches('junk', info))
        assert(not filters.Matches('junk', {itemID = 2, quality = 1}))
        assert(filters.Matches('quest', info, 12))
        assert(filters.Matches('quest', info, 0, '', {questID = 42}))
        assert(not filters.Matches('quest', info, 0, '', {}))
        assert(filters.Matches('reagents', info, 7))
        assert(filters.Matches('reagents', info, 5))
        assert(not filters.Matches('reagents', info, 2))
        assert(filters.Matches('equipment', info, 4, 'INVTYPE_HEAD'))
        assert(filters.Matches('equipment', info, 2, 'INVTYPE_2HWEAPON'))
        assert(not filters.Matches('equipment', info, 4, ''))
        assert(not filters.Matches('equipment', info, 0, nil))
        for _, location in ipairs({'INVTYPE_NON_EQUIP', 'INVTYPE_NON_EQUIP_IGNORE',
            'INVTYPE_BAG', 'INVTYPE_QUIVER', 'INVTYPE_AMMO'}) do
            assert(not filters.Matches('equipment', info, 0, location), location .. ' is not equipment')
        end
        assert(not filters.Matches('junk', nil))
        -- A campfire kit, a buff object, both Faction Banners, and a station.
        for _, id in ipairs({279981, 279956, 279972, 279973, 279959}) do
            assert(filters.Matches('campfire', {itemID = id, quality = 1}, 0), id .. ' belongs to a campfire')
        end
        for _, id in ipairs({4470, 273085, 279980}) do -- Simple Wood, a Blueprint, an ID between two camp items
            assert(not filters.Matches('campfire', {itemID = id, quality = 1}, 0), id .. ' does not')
        end
        assert(not filters.Matches('campfire', nil))
        local button = CreateFrame()
        button.GetBagID = function() return 0 end
        button.SetMatchesSearch = function() error('Calling Blizzard SetMatchesSearch taints item use') end
        ContainerFrame1.Items = {button}
        C_Container = {GetContainerItemInfo = function() return info end}
        filters.selected = nil
        filters.Apply(ContainerFrame1, 0)
        assert(not filters.IsDimmed(button), 'No filter must not dim or touch buttons')
        filters.selected = 1
        filters.Apply(ContainerFrame1, 0)
        assert(filters.IsDimmed(button), 'Campfire must dim other items')
        info.itemID = 279981
        filters.Apply(ContainerFrame1, 0)
        assert(not filters.IsDimmed(button), 'Campfire must not dim a campfire kit')
        info.itemID = 1
        filters.selected = 8
        filters.Apply(ContainerFrame1, 0)
        assert(not filters.IsDimmed(button), 'Junk must stay undimmed')
        info.quality = 1
        filters.Apply(ContainerFrame1, 0)
        assert(filters.IsDimmed(button), 'Non-junk must be dimmed')
        filters.selected = nil
        filters.Apply(ContainerFrame1, 0)
        assert(not filters.IsDimmed(button), 'Removing the filter must clear dimming')
        local savedItem = C_Item
        local location = 'INVTYPE_NON_EQUIP_IGNORE'
        C_Item = {GetItemInfoInstant = function(id) return id, '', '', location, 1, 0, 0 end}
        filters.selected = 7
        filters.Apply(ContainerFrame1, 0)
        assert(filters.IsDimmed(button), 'Equipment must dim items that cannot be equipped')
        location = 'INVTYPE_HEAD'
        filters.Apply(ContainerFrame1, 0)
        assert(not filters.IsDimmed(button), 'Equipment must not dim gear')
        C_Item = savedItem
        filters.selected = nil
        filters.Apply(ContainerFrame1, 0)

        -- Closing the backpack clears the filter, like Blizzard's own search.
        local other = CreateFrame()
        other.GetBagID = function() return 1 end
        ContainerFrame2.Items = {other}
        assert(ContainerFrame1:IsShown() and ContainerFrame2:IsShown())
        for index = 1, #filters.options do
            filters.selected = index
            filters.Apply(ContainerFrame1, 0)
            filters.Apply(ContainerFrame2, 1)
            local dims = filters.options[index].category ~= nil
            assert(filters.IsDimmed(button) == dims and filters.IsDimmed(other) == dims)
            ContainerFrame2:Hide()
            assert(filters.selected == index, 'Closing another bag must keep the filter')
            ContainerFrame2:Show()
            assert(filters.IsDimmed(other) == dims)
            ContainerFrame1:Hide()
            assert(filters.selected == nil, 'Closing the backpack must reset the filter')
            assert(not filters.IsDimmed(button), 'Closed bags must not keep dimmed items')
            assert(not filters.IsDimmed(other), 'Bags left open must be cleared too')
            ContainerFrame1:Show()
            assert(filters.selected == nil and not filters.IsDimmed(button))
        end
        local funnel = frames[4].filter
        BagItemSearchBox = CreateFrame()
        for index, option in ipairs(filters.options) do
            if option.category then
                local entry = funnel.menu.entries[index]
                entry.scripts.OnClick()
                assert(filters.selected == index and BagItemSearchBox:GetText() == '')
                funnel.scripts.OnClick(funnel, 'LeftButton')
                assert(entry:GetText() == 'Clear ' .. option.label)
                entry.scripts.OnClick()
                assert(filters.selected == nil, 'Repeat clears category')
                entry.scripts.OnClick()
                combat = true
                funnel.scripts.OnClick(funnel, 'RightButton')
                assert(filters.selected == nil, 'Right-click clears category')
                assert(not filters.IsDimmed(button) and not filters.IsDimmed(other))
                combat = false
            elseif option.query ~= '' then
                local entry = funnel.menu.entries[index]
                entry.scripts.OnClick()
                funnel.scripts.OnClick(funnel, 'LeftButton')
                assert(entry:GetText() == 'Clear ' .. option.label)
                entry.scripts.OnClick()
                assert(filters.selected == nil and BagItemSearchBox:GetText() == '', 'Repeat clears text filter')
                -- Emptying the search box by hand ends the filter, so the entry applies it again.
                entry.scripts.OnClick()
                BagItemSearchBox:SetText('')
                funnel.scripts.OnEnter(funnel)
                assert(GameTooltip.text == 'Bag filter: None')
                funnel.scripts.OnClick(funnel, 'LeftButton')
                assert(entry:GetText() == option.label)
                entry.scripts.OnClick()
                assert(BagItemSearchBox:GetText() == option.query)
                funnel.scripts.OnClick(funnel, 'RightButton')
                for _, inCombat in ipairs({false, true}) do
                    entry.scripts.OnClick()
                    assert(BagItemSearchBox:GetText() == option.query)
                    combat = inCombat
                    funnel.scripts.OnClick(funnel, 'RightButton')
                    assert(BagItemSearchBox:GetText() == '', 'Right-click clears ' .. option.label)
                    assert(filters.selected == nil)
                    combat = false
                end
                ContainerFrame1.SearchBox = CreateFrame()
                entry.scripts.OnClick()
                ContainerFrame1.SearchBox:SetText('my own search')
                funnel.scripts.OnClick(funnel, 'RightButton')
                assert(ContainerFrame1.SearchBox:GetText() == 'my own search')
                assert(filters.selected == nil)
                ContainerFrame1.SearchBox = nil
            end
        end
        BagItemSearchBox = nil
        local lines = {}
        local addLine = GameTooltip.AddLine
        GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
        funnel.scripts.OnEnter(funnel)
        assert(GameTooltip.text == 'Bag filter: None')
        assert(lines[1] == 'Right-click to reset the filter.' and #lines == 1)
        filters.selected, combat, lines = 1, true, {}
        funnel.scripts.OnEnter(funnel)
        assert(GameTooltip.text == 'Bag filter: Campfire')
        assert(lines[1] == 'Right-click to reset the filter.' and #lines == 2, 'Combat adds the menu note')
        filters.selected, combat = nil, false
        GameTooltip.AddLine = addLine
        funnel.scripts.OnLeave()
        for _, option in ipairs(filters.options) do assert(option.label ~= 'All items') end
        ContainerFrame2.Items = nil
    ''')
    runtime.execute("""
        cursorX, cursorY = 800, 200
        function GetCursorPosition() return cursorX, cursorY end
        SlashCmdList.FOREVERBAGMOVER('')
        local grip = frames[4].resize
        assert(grip:IsShown())
        grip.scripts.OnDragStart()
        cursorX, cursorY = 840, 140
        grip.scripts.OnUpdate()
        assert(ContainerFrame1.scale == 1.2)
        assert(ContainerFrame2.scale == 1)
        grip.scripts.OnDragStop()
        ForeverBagMoverCancel.scripts.OnClick()
        assert(ContainerFrame1.scale == 1)
        SlashCmdList.FOREVERBAGMOVER('')
        grip.scripts.OnDragStart()
        cursorX, cursorY = 2000, -2000
        grip.scripts.OnUpdate()
        assert(ContainerFrame1.scale == 1.5)
        ForeverBagMoverDone.scripts.OnClick()
        assert(ForeverBagMoverDB.scales.bag0 == 150)
        assert(not grip:IsShown() and grip.origin == nil)
        SlashCmdList.FOREVERBAGMOVER('')
        grip.scripts.OnDragStart()
        combat = true
        cursorX = 0
        grip.scripts.OnUpdate()
        assert(grip.origin == nil and ContainerFrame1.scale == 1.5)
        combat = false
        ForeverBagMoverCancel.scripts.OnClick()
    """)
    runtime.execute("""
        -- Typed sizes.
        local geometry = ForeverBagMoverLayout
        local pair = {{key = 'a', x = 1900, y = 300, w = 200, h = 200, ratio = 1.5},
            {key = 'b', x = 1900, y = 508, w = 200, h = 200, ratio = 1.5}}
        local sized = geometry.Resize(pair, 1920, 1052)
        assert(sized.a.x == 1900 and sized.a.y == 400, 'Bags at the lower right keep that corner')
        assert(sized.b.x == 1900 and sized.b.y - 300 == sized.a.y + 8, 'The gap is kept')
        pair[1].ratio = 0.5
        sized = geometry.Resize(pair, 1920, 1052)
        assert(sized.b.y - 300 >= sized.a.y, 'Different old sizes do not overlap either')
        -- One bag at half size among full ones: making them match moves only what it must.
        local grid = {{key = 'a', x = 400, y = 600, w = 200, h = 200, ratio = 1}, {key = 'b', x = 608, y = 600, w = 200, h = 200, ratio = 1},
            {key = 'c', x = 400, y = 392, w = 100, h = 100, ratio = 2}, {key = 'd', x = 608, y = 392, w = 200, h = 200, ratio = 1}}
        sized = geometry.Resize(grid, 1920, 1052)
        for _, bag in ipairs(grid) do
            assert(sized[bag.key].x == bag.x and sized[bag.key].y == bag.y, 'Bags already the right size stay put')
        end
        -- A small bag alone in its column grows into its own hole, above or below it.
        for _, y in ipairs({761, 673}) do
            local stack = {{key = 'a', x = 1900, y = 305, w = 178, h = 220, ratio = 1}, {key = 'b', x = 1900, y = 533, w = 178, h = 220, ratio = 1},
                {key = 'c', x = 1900, y = y, w = 107, h = 132, ratio = 5 / 3}, {key = 'd', x = 1900, y = 989, w = 178, h = 220, ratio = 1}}
            sized = geometry.Resize(stack, 1920, 1052)
            assert(sized.a.y == 305 and sized.b.y == 533 and math.abs(sized.c.y - 761) < 0.01 and math.abs(sized.d.y - 989) < 0.01,
                'The column closes up again')
        end
        -- Bags on opposite sides of the screen do not push each other off it.
        local spread = {{key = 'a', x = 210, y = 1040, w = 200, h = 300, ratio = 1.5}, {key = 'b', x = 1910, y = 310, w = 200, h = 300, ratio = 1.5}}
        sized = geometry.Resize(spread, 1920, 1052)
        assert(sized.a.x == 310 and sized.a.y == 1040 and sized.b.x == 1910 and sized.b.y == 460, 'Each keeps its own corner')
        pair[1].ratio, pair[2].ratio = 3, 3
        assert(geometry.Resize(pair, 1920, 1052) == nil, 'Refuse what cannot fit')

        local box, said = ForeverBagMoverSizeBox
        local addMessage = DEFAULT_CHAT_FRAME.AddMessage
        DEFAULT_CHAT_FRAME.AddMessage = function(_, text) said = text end
        local function Type(text)
            box:SetText(text)
            box.scripts.OnTextChanged(box, true)
            box.scripts.OnEnterPressed(box)
        end
        local function Pick(label)
            for _ = 1, 10 do
                if ForeverBagMoverSize.text == label then return end
                ForeverBagMoverSize.scripts.OnClick(ForeverBagMoverSize, 'LeftButton')
            end
            error('No such bag: ' .. label)
        end
        SlashCmdList.FOREVERBAGMOVER('')
        Pick('All bags')
        assert(box:GetText() == '', 'Mixed sizes show no number')
        Pick('Backpack')
        assert(box:GetText() == '150')
        Type('85')
        assert(ContainerFrame1.scale == 0.85 and ContainerFrame2.scale == 1, 'Only the chosen bag changes')
        assert(ForeverBagMoverDB.scales.bag0 == 150, 'It is a preview')
        for _, bad in ipairs({'49', '151', 'abc', '', '80.5', '-80'}) do
            said = nil
            Type(bad)
            assert(ContainerFrame1.scale == 0.85 and said:find('50 to 150', 1, true), 'Refused: ' .. bad)
            assert(box:GetText() == '85', 'The box goes back to the real size')
        end
        ForeverBagMoverCancel.scripts.OnClick()
        assert(ContainerFrame1.scale == 1.5, 'Cancel undoes it')
        SlashCmdList.FOREVERBAGMOVER('')
        assert(ForeverBagMoverSize.text == 'All bags', 'The panel opens on all bags')
        box:SetText(' 90% ')
        ForeverBagMoverSetSize.scripts.OnClick()
        assert(ContainerFrame1.scale == 0.9 and ContainerFrame2.scale == 0.9 and box:GetText() == '90')
        -- Reset goes back to 100% for the picked bag, then for all of them.
        Pick('Backpack')
        box:SetText('60')
        box.scripts.OnTextChanged(box, true)
        ForeverBagMoverResetSize.scripts.OnClick(ForeverBagMoverResetSize)
        assert(ContainerFrame1.scale == 1 and ContainerFrame2.scale == 0.9 and box:GetText() == '100', 'Only the picked bag resets')
        Pick('All bags')
        ForeverBagMoverResetSize.scripts.OnClick(ForeverBagMoverResetSize)
        assert(ContainerFrame1.scale == 1 and ContainerFrame2.scale == 1 and box:GetText() == '100')
        assert(ForeverBagMoverDB.scales.bag0 == 150, 'Still a preview')
        Type('90')
        combat = true
        ForeverBagMoverResetSize.scripts.OnClick(ForeverBagMoverResetSize)
        assert(ContainerFrame1.scale == 0.9, 'Not in combat')
        combat = false
        ForeverBagMoverResetSize.scripts.OnEnter(ForeverBagMoverResetSize)
        assert(GameTooltip.text == 'Back to 100% size')
        ForeverBagMoverResetSize.scripts.OnLeave()
        -- The number follows a corner drag.
        local grip = frames[4].resize
        cursorX, cursorY = 800, 200
        grip.scripts.OnDragStart()
        assert(ForeverBagMoverSize.text == 'Backpack')
        cursorX, cursorY = 840, 140
        grip.scripts.OnUpdate()
        assert(box:GetText() == tostring(ContainerFrame1.scale * 100) and box:GetText() ~= '90')
        grip.scripts.OnDragStop()
        -- Closing the chosen bag must not send its size to every bag.
        for _, synced in ipairs({false, true}) do
            Pick('Bag 3')
            box:SetText('60')
            box.scripts.OnTextChanged(box, true)
            if synced then ContainerFrame2:Hide() else ContainerFrame2.shown = false end
            box.scripts.OnEnterPressed(box)
            assert(ContainerFrame1.scale ~= 0.6, 'The other bags keep their size')
            assert(ForeverBagMoverSize.text == 'All bags')
            ContainerFrame2:Show()
            assert(ContainerFrame2.scale ~= 0.6)
        end
        -- A number typed before a later drag or layout change is dropped.
        box:SetText('60')
        box.scripts.OnTextChanged(box, true)
        cursorX, cursorY = 800, 200
        grip.scripts.OnDragStart()
        assert(box:GetText() ~= '60')
        grip.scripts.OnDragStop()
        box:SetText('60')
        box.scripts.OnTextChanged(box, true)
        ForeverBagMoverGrid.scripts.OnClick()
        assert(box:GetText() ~= '60')
        -- A number still being typed is not lost on Done.
        Pick('All bags')
        box:SetText('20')
        box.scripts.OnTextChanged(box, true)
        ForeverBagMoverDone.scripts.OnClick()
        assert(ForeverBagMoverArrangePanel:IsShown(), 'Done waits for a valid number')
        box:SetText('80')
        box.scripts.OnTextChanged(box, true)
        ForeverBagMoverDone.scripts.OnClick()
        assert(not ForeverBagMoverArrangePanel:IsShown())
        local scales = ForeverBagMoverDB.scales
        assert(scales.bag0 == 80 and scales.bag4 == 80 and scales.keyring == 80, 'Closed bags are included')
        assert(scales.combined == nil and scales['combined-bag5'] == nil, 'The other bag style is not')
        SlashCmdList.FOREVERBAGMOVER('')
        combat = true
        Type('100')
        assert(ContainerFrame1.scale == 0.8, 'No size changes in combat')
        combat = false
        ForeverBagMoverCancel.scripts.OnClick()
        -- A placed bag never opened this session has no known size: leave it alone.
        local placed = ForeverBagMoverDB.positions
        placed.bag4 = {x = 500, y = 900}
        for _, open in ipairs({true, false}) do
            SlashCmdList.FOREVERBAGMOVER('')
            if not open then ContainerFrame1:Hide() ContainerFrame2:Hide() end
            said = nil
            Type('120')
            assert(said:find('Bag 4', 1, true) and not said:find('Backpack', 1, true), 'It says which bag was left out')
            ForeverBagMoverDone.scripts.OnClick()
            local saved = ForeverBagMoverDB
            assert(saved.scales.bag4 == 80 and saved.scales.bag0 == 120, 'Only that bag keeps its size')
            assert(saved.positions.bag4.x == 500 and saved.positions.bag4.y == 900, 'And its spot')
            ContainerFrame1:Show()
            ContainerFrame2:Show()
            scales = saved.scales
            scales.bag0, scales.bag1, scales.bag3 = 80, 80, 80
        end
        ForeverBagMoverDB.positions.bag4 = nil
        DEFAULT_CHAT_FRAME.AddMessage = addMessage
        -- Later checks expect these sizes.
        for key in pairs(scales) do scales[key] = nil end
        scales.bag0 = 150
        frames[3].scripts.OnEvent(frames[3], 'BAG_UPDATE_DELAYED')
    """)
    runtime.execute("""
        -- Free move: drag any time outside arrange mode; drops save directly.
        local handle = frames[4]
        local events = frames[3]
        local toggle = handle.toggle
        assert(ForeverBagMoverDB.freeMove == false, 'Free move defaults off')
        assert(not handle:IsShown())
        assert(toggle.lockParts[1]:IsShown() and not toggle.settingsParts[1]:IsShown())
        SlashCmdList.FOREVERBAGMOVER('free on')
        assert(ForeverBagMoverDB.freeMove == true)
        assert(handle:IsShown() and handle.alpha == 0, 'Free-move handle is invisible')
        assert(not handle.resize:IsShown(), 'Resize stays limited to arrange mode')
        assert(not ForeverBagMoverArrangePanel:IsShown())
        assert(not toggle.lockParts[1]:IsShown() and toggle.settingsParts[1]:IsShown())
        toggle.scripts.OnEnter(toggle)
        assert(GameTooltip.text == 'Arrange bags (presets, layouts, resize)')
        toggle.scripts.OnLeave()
        assert(handle.scripts.OnEnter == nil, 'Hovering does not reveal the free-move bar')

        altDown = true
        handle.scripts.OnDragStart(handle)
        CursorTo(handle, 1078, 604)
        assert(handle.dragging and handle.alpha == 0, 'Free-move dragging shows no bar')
        handle.scripts.OnUpdate(handle)
        handle.scripts.OnDragStop(handle)
        altDown = false
        assert(ForeverBagMoverDB.positions.bag0.x == 1078, 'Free-move drop saves immediately')
        assert(ForeverBagMoverDB.positions.bag0.y == 604)
        assert(ContainerFrame1.point[4] == 1078 / 1.5)
        assert(ForeverBagMoverSharedDB.characters['Tester - Realm'].positions.bag0.x == 1078 / 1920)
        assert(handle.alpha == 0 and not ForeverBagMoverArrangePanel:IsShown())

        combat = true
        events.scripts.OnEvent(events, 'PLAYER_REGEN_DISABLED')
        assert(not handle:IsShown())
        handle.scripts.OnDragStart(handle)
        assert(not handle.dragging, 'Combat blocks free-move dragging')
        SlashCmdList.FOREVERBAGMOVER('free off')
        assert(ForeverBagMoverDB.freeMove == true, 'Setting cannot change in combat')
        combat = false
        events.scripts.OnEvent(events, 'PLAYER_REGEN_ENABLED')
        assert(handle:IsShown())

        toggle.scripts.OnClick()
        assert(ForeverBagMoverArrangePanel:IsShown() and handle.alpha == 1)
        assert(handle.resize:IsShown())
        assert(ForeverBagMoverFreeMove:GetChecked() == true)
        toggle.scripts.OnEnter(toggle)
        assert(GameTooltip.text == 'Save and close arrange panel')
        toggle.scripts.OnLeave()
        altDown = true
        Drag(handle, 978, 604)
        altDown = false
        assert(ForeverBagMoverDB.positions.bag0.x == 1078, 'Arrange mode still drafts')
        ForeverBagMoverCancel.scripts.OnClick()
        assert(ForeverBagMoverDB.freeMove == true, 'Cancel keeps the free-move setting')
        assert(ContainerFrame1.point[4] == 1078 / 1.5)
        assert(handle:IsShown() and handle.alpha == 0)

        SlashCmdList.FOREVERBAGMOVER('')
        Click(ForeverBagMoverFreeMove)
        assert(ForeverBagMoverDB.freeMove == false)
        assert(ForeverBagMoverFreeMove:GetChecked() == false)
        ForeverBagMoverCancel.scripts.OnClick()
        assert(not handle:IsShown())
        handle.scripts.OnDragStart(handle)
        assert(not handle.dragging, 'Locked bags cannot be dragged')
        assert(toggle.lockParts[1]:IsShown() and not toggle.settingsParts[1]:IsShown())
        SlashCmdList.FOREVERBAGMOVER('free')
        assert(ForeverBagMoverDB.freeMove == true, 'Bare /fbm free toggles')
        SlashCmdList.FOREVERBAGMOVER('free')
        assert(ForeverBagMoverDB.freeMove == false)

        ForeverBagMoverDB.freeMove = 'yes'
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(ForeverBagMoverDB.freeMove == false, 'Invalid saved value resets to off')
        ForeverBagMoverDB.freeMove = true
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(ForeverBagMoverDB.freeMove == true and handle:IsShown())

        BagItemSearchBox = CreateFrame()
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        assert(ForeverBagMoverDB.hideButtons == false)
        assert(handle.toggle:IsShown() and handle.filter:IsShown())
        handle.filter.scripts.OnClick(handle.filter)
        SlashCmdList.FOREVERBAGMOVER('buttons hide')
        assert(ForeverBagMoverDB.hideButtons == true)
        assert(not handle.toggle:IsShown() and not handle.filter:IsShown())
        assert(not handle.filter.menu:IsShown(), 'Hiding closes the filter menu')
        ContainerFrame1:Hide()
        ContainerFrame1:Show()
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(ForeverBagMoverDB.hideButtons == true, 'Saved preference survives initialization')
        assert(not handle.toggle:IsShown() and not handle.filter:IsShown())
        SlashCmdList.FOREVERBAGMOVER('')
        assert(ForeverBagMoverArrangePanel:IsShown(), 'Slash command remains accessible')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        combat = true
        SlashCmdList.FOREVERBAGMOVER('buttons show')
        assert(ForeverBagMoverDB.hideButtons == true, 'Combat blocks visibility changes')
        combat = false
        events.scripts.OnEvent(events, 'PLAYER_REGEN_ENABLED')
        assert(not handle.toggle:IsShown() and not handle.filter:IsShown())
        SlashCmdList.FOREVERBAGMOVER('buttons show')
        assert(handle.toggle:IsShown() and handle.filter:IsShown())
        ForeverBagMoverDB.hideButtons = 'yes'
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(ForeverBagMoverDB.hideButtons == false, 'Invalid preference defaults to visible')
        SlashCmdList.FOREVERBAGMOVER('buttons show')
        SlashCmdList.FOREVERBAGMOVER('')
        local visibility = ForeverBagMoverButtonsVisibility
        assert(visibility:GetChecked() == true)
        Click(visibility)
        assert(ForeverBagMoverDB.hideButtons and not visibility:GetChecked())
        assert(not handle.toggle:IsShown() and not handle.filter:IsShown())
        SlashCmdList.FOREVERBAGMOVER('cancel')
        assert(ForeverBagMoverDB.hideButtons, 'Visibility saves immediately, including Cancel')
        SlashCmdList.FOREVERBAGMOVER('')
        assert(visibility:GetChecked() == false)
        combat = true
        Click(visibility)
        assert(ForeverBagMoverDB.hideButtons, 'Menu setting is blocked in combat')
        assert(visibility:GetChecked() == false, 'A change refused in combat restores the check mark')
        combat = false
        SlashCmdList.FOREVERBAGMOVER('buttons show')
        assert(visibility:GetChecked() == true, 'Slash command updates the menu')
        Click(visibility)
        Click(visibility)
        assert(not ForeverBagMoverDB.hideButtons and handle.toggle:IsShown())
        SlashCmdList.FOREVERBAGMOVER('done')
        assert(ForeverBagMoverMinimapButton == nil, 'Missing minimap must be harmless')
        Minimap = CreateFrame()
        events.scripts.OnEvent(events, 'PLAYER_LOGIN')
        local launcher = ForeverBagMoverMinimapButton
        assert(launcher and launcher.point[2] == Minimap)
        local edge = (Minimap:GetWidth() / 2 + 10) * math.cos(math.rad(45))
        assert(math.abs(launcher.point[4] + edge) < 0.01
            and math.abs(launcher.point[5] + edge) < 0.01,
            'Launcher sits just outside the lower-left minimap edge')
        local iconPoint = launcher.icon.point
        assert(iconPoint[1] == 'TOPLEFT' and iconPoint[2] == launcher
            and iconPoint[4] == 7 and iconPoint[5] == -6,
            'Icon is centered inside the tracking-border ring')
        local geometry = ForeverBagMoverLayout
        assert(ForeverBagMoverDB.minimapAngle == 225, 'Launcher angle defaults to lower-left')
        assert(geometry.ValidMinimapAngle('bad') == 225 and geometry.ValidMinimapAngle(360) == 225
            and geometry.ValidMinimapAngle(0 / 0) == 225 and geometry.ValidMinimapAngle(90) == 90)
        assert(math.abs(geometry.MinimapAngle(-1, -1) - 225) < 0.01
            and math.abs(geometry.MinimapAngle(1, 0)) < 0.01
            and math.abs(geometry.MinimapAngle(0, -1) - 270) < 0.01)
        function Minimap:GetCenter() return 500, 400 end
        Minimap.scale = 2
        cursorX, cursorY = 1000, 1200
        launcher.scripts.OnDragStart(launcher)
        launcher.scripts.OnUpdate(launcher)
        local radius = Minimap:GetWidth() / 2 + 10
        assert(math.abs(ForeverBagMoverDB.minimapAngle - 90) < 0.01, 'Dragging follows the cursor angle')
        assert(math.abs(launcher.point[4]) < 0.01 and math.abs(launcher.point[5] - radius) < 0.01,
            'Dragged launcher stays on the minimap edge')
        launcher.scripts.OnDragStop(launcher)
        assert(launcher.scripts.OnUpdate == nil, 'Releasing the drag stops tracking')
        Minimap.scale = nil
        local frameCount = #frames
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        assert(#frames == frameCount, 'Events must not duplicate the minimap button')
        SlashCmdList.FOREVERBAGMOVER('buttons hide')
        assert(launcher:IsShown(), 'Bag button preference must leave the launcher accessible')
        launcher.scripts.OnEnter(launcher)
        assert(GameTooltip.text == 'Forever Bag Mover' and GameTooltip:IsShown())
        launcher.scripts.OnLeave()
        assert(not GameTooltip:IsShown())
        launcher.scripts.OnClick()
        assert(ForeverBagMoverArrangePanel:IsShown(), 'Minimap click opens settings')
        local savedPositions = ForeverBagMoverDB.positions
        combat = true
        launcher.scripts.OnClick()
        combat = false
        assert(ForeverBagMoverDB.positions == savedPositions, 'Combat blocks saving from the minimap icon')
        launcher.scripts.OnClick()
        assert(not ForeverBagMoverArrangePanel:IsShown(), 'Second minimap click closes settings')
        assert(ForeverBagMoverDB.positions ~= savedPositions, 'Closing from the minimap icon saves the draft')
        combat = true
        launcher.scripts.OnClick()
        assert(not ForeverBagMoverArrangePanel:IsShown(), 'Combat blocks minimap settings access')
        combat = false
        launcher.scripts.OnClick()
        assert(ForeverBagMoverArrangePanel:IsShown())
        assert(ForeverBagMoverDB.hideMinimap == false, 'Minimap icon defaults to shown')
        local minimapToggle = ForeverBagMoverMinimapVisibility
        assert(minimapToggle:GetChecked() == true)
        SlashCmdList.FOREVERBAGMOVER('minimap hide')
        assert(ForeverBagMoverDB.hideMinimap and not launcher:IsShown(), 'Slash command hides the icon')
        assert(minimapToggle:GetChecked() == false, 'Slash command updates the menu')
        combat = true
        Click(minimapToggle)
        combat = false
        assert(not ForeverBagMoverDB.hideMinimap and launcher:IsShown(),
            'Menu toggle restores the icon, including in combat')
        assert(minimapToggle:GetChecked() == true)
        Click(minimapToggle)
        SlashCmdList.FOREVERBAGMOVER('cancel')
        assert(ForeverBagMoverDB.hideMinimap and not launcher:IsShown(), 'Visibility saves immediately, including Cancel')
        SlashCmdList.FOREVERBAGMOVER('minimap show')
        assert(launcher:IsShown())
        SlashCmdList.FOREVERBAGMOVER('')
        SlashCmdList.FOREVERBAGMOVER('done')
    """)
    runtime.execute("""
        local events = frames[3]
        local panel = ForeverBagMoverArrangePanel
        local registered = 0
        for _, name in ipairs(UISpecialFrames) do
            if name == 'ForeverBagMoverArrangePanel' then registered = registered + 1 end
        end
        assert(registered == 1, 'Escape closes the panel')

        -- Escape hides the frame directly; the draft must not outlive it.
        local saved = ForeverBagMoverDB.positions
        local savedX = saved.bag0.x
        SlashCmdList.FOREVERBAGMOVER('')
        ForeverBagMoverColumn.scripts.OnClick()
        panel:Hide()
        assert(ForeverBagMoverDB.positions == saved and saved.bag0.x == savedX, 'Escape discards the draft')
        assert(not frames[4].resize:IsShown(), 'Escape leaves arrange mode')
        SlashCmdList.FOREVERBAGMOVER('')
        assert(panel:IsShown())
        panel.CloseButton.scripts.OnClick()
        assert(not panel:IsShown() and not frames[4].resize:IsShown(), 'The close button leaves arrange mode')
        assert(ForeverBagMoverDB.positions == saved, 'The close button discards the draft')

        -- Combat and Alt-Z also hide the panel, but keep the draft.
        SlashCmdList.FOREVERBAGMOVER('')
        combat = true
        events.scripts.OnEvent(events, 'PLAYER_REGEN_DISABLED')
        assert(not panel:IsShown())
        combat = false
        events.scripts.OnEvent(events, 'PLAYER_REGEN_ENABLED')
        assert(panel:IsShown() and frames[4].resize:IsShown(), 'The draft survives combat')
        panel.scripts.OnHide(panel) -- A hidden parent leaves IsShown() true.
        assert(frames[4].resize:IsShown(), 'Hiding the interface keeps the draft')

        -- Dragging saves the window position at once, even with Cancel.
        assert(panel.point[1] == 'TOP' and ForeverBagMoverDB.panelPosition == nil)
        panel.scripts.OnDragStop(panel)
        assert(ForeverBagMoverDB.panelPosition == nil, 'Nothing saves without a drag')
        panel.scripts.OnDragStart(panel)
        panel.left, panel.top = 40, 900
        panel.scripts.OnDragStop(panel)
        SlashCmdList.FOREVERBAGMOVER('cancel')
        assert(ForeverBagMoverDB.panelPosition.x == 40 and ForeverBagMoverDB.panelPosition.y == 900)
        assert(panel.point[1] == 'TOPLEFT' and panel.point[4] == 40 and panel.point[5] == 900)
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(ForeverBagMoverDB.panelPosition.x == 40, 'The window position survives a reload')
        ForeverBagMoverDB.panelPosition = {x = 'bad', y = 1}
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(ForeverBagMoverDB.panelPosition == nil, 'An invalid window position is dropped')

        -- The gap slider feeds the layout buttons, in steps of 4.
        SlashCmdList.FOREVERBAGMOVER('')
        assert(ForeverBagMoverSnap:GetChecked() == true and ForeverBagMoverGroup:GetChecked() == false)
        local function RowGap(value)
            ForeverBagMoverGap:SetValue(value)
            ForeverBagMoverRow.scripts.OnClick()
            local first, second = ContainerFrame1.point[4] * ContainerFrame1.scale,
                ContainerFrame2.point[4] * ContainerFrame2.scale
            return second - ContainerFrame2:GetWidth() * ContainerFrame2.scale - first
        end
        assert(math.abs(RowGap(0)) < 0.01)
        assert(math.abs(RowGap(15) - 16) < 0.01, 'The gap rounds to a step of 4')
        assert(math.abs(RowGap(8) - 8) < 0.01)
        combat = true
        Click(ForeverBagMoverSnap)
        combat = false
        assert(ForeverBagMoverSnap:GetChecked() == true, 'Snap cannot change in combat')

        -- Picking a ready-made layout previews it at once.
        EditModeUtil = {GetRightActionBarWidth = function() return 40 end}
        local design, before = ForeverBagMoverDesign, ForeverBagMoverDB.positions.bag0.x
        assert(design.text == 'Choose a layout')
        design.scripts.OnClick(design, 'LeftButton')
        assert(design.text == 'Classic Stack')
        local function Right(frame) return frame.point[4] * frame.scale end
        assert(math.abs(Right(ContainerFrame1) - 1870) < 0.01, 'Clears the right action bars')
        assert(math.abs(Right(ContainerFrame2) - 1870) < 0.01)
        -- A right-side bar moved inward pushes the bags farther left.
        MultiBarRight = CreateFrame()
        MultiBarRight.left, MultiBarRight.width, MultiBarRight.height, MultiBarRight.scale = 850, 20, 250, 2
        design.scripts.OnClick(design, 'LeftButton')
        assert(design.text == 'Bottom Row')
        assert(math.abs(Right(ContainerFrame1) - 1690) < 0.01, 'Clears a bar moved in Edit Mode, at its own scale')
        MultiBarRight:Hide()
        design.scripts.OnClick(design, 'RightButton')
        design.scripts.OnClick(design, 'LeftButton')
        assert(math.abs(Right(ContainerFrame1) - 1870) < 0.01, 'Hidden bars take no room')
        assert(math.abs(Right(ContainerFrame2) - (1870 - 300 - 8)) < 0.01, 'Uses bag sizes and the gap')
        assert(ForeverBagMoverDB.positions.bag0.x == before, 'A ready-made layout stays a preview')
        ForeverBagMoverRow.scripts.OnClick()
        assert(design.text == 'Choose a layout', 'Another layout clears the choice')
        design.scripts.OnClick(design, 'RightButton')
        assert(design.text == 'Center Grid')
        local held = Right(ContainerFrame1)
        UIParent.width = 400
        design.scripts.OnClick(design, 'RightButton')
        UIParent.width = 1920
        assert(design.text == 'Center Grid' and Right(ContainerFrame1) == held, 'A layout that cannot fit changes nothing')
        combat = true
        design.scripts.OnClick(design, 'LeftButton')
        combat = false
        assert(design.text == 'Center Grid', 'Combat blocks layouts')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        assert(ForeverBagMoverDB.positions.bag0.x == before)
        SlashCmdList.FOREVERBAGMOVER('')
        assert(design.text == 'Choose a layout', 'A new draft starts without a choice')

        -- Without the dropdown template, the selectors cycle both ways.
        ForeverBagMoverSharedDB.presets = {A = {}, B = {}, C = {}}
        local select = ForeverBagMoverPresetSelect
        select.scripts.OnClick(select, 'LeftButton')
        assert(select.text == 'A' and ForeverBagMoverPresetName:GetText() == '', 'Picking a preset leaves the name box alone')
        select.scripts.OnClick(select, 'RightButton')
        assert(select.text == 'C', 'Right-click goes back')
        select.scripts.OnClick(select, 'LeftButton')
        assert(select.text == 'A')

        -- Deleting a preset takes a second, separate click.
        local presets, delete = ForeverBagMoverSharedDB.presets, ForeverBagMoverDeletePreset
        local function Delete() delete.scripts.OnClick(delete) end
        Delete()
        assert(presets.A and delete.text == 'Confirm?', 'The first click only asks')
        now = now + 0.2
        Delete()
        assert(presets.A, 'A double-click does not delete')
        now = now + 1
        delete.scripts.OnLeave(delete)
        assert(delete.text == 'Delete')
        Delete()
        assert(presets.A, 'Leaving the button calls it off')
        select.scripts.OnClick(select, 'LeftButton')
        now = now + 1
        Delete()
        assert(select.text == 'B' and presets.A and presets.B, 'Picking another preset asks again')
        now = now + 0.4 -- A quick but deliberate second click counts.
        Delete()
        assert(presets.B == nil and presets.A and presets.C, 'The second click deletes only that preset')
        assert(delete.text == 'Delete' and select.text == 'Choose a preset')
        now = now + 1
        Delete()
        assert(delete.text == 'Delete' and presets.A and presets.C, 'Nothing chosen, nothing deleted')
        SlashCmdList.FOREVERBAGMOVER('cancel')
    """)
    logging.basicConfig(level=logging.INFO)
    logging.info("Arrange-mode checks passed (mocked WoW APIs).")
    check_glue_and_keyring()
    logging.info("Glue and key ring checks passed (mocked WoW APIs).")


def check_glue_and_keyring() -> None:
    """Bags touching the combined bag follow it; the key ring is movable."""
    runtime = LuaRuntime()
    runtime.execute('''
        frames = {}
        function UnitName() return 'Tester' end
        function GetRealmName() return 'Realm' end
        function IsAltKeyDown() return altDown or false end
        function InCombatLockdown() return combat or false end
        local methods = {}
        function methods:SetScript(name, fn) self.scripts[name] = fn end
        function methods:HookScript(name, fn) self.scripts[name] = fn end
        function methods:SetPoint(...) self.point = {...} end
        function methods:IsShown() return self.shown end
        function methods:Show()
            local wasShown = self.shown
            self.shown = true
            if not wasShown and self.scripts.OnShow then self.scripts.OnShow(self) end
        end
        function methods:Hide()
            local wasShown = self.shown
            self.shown = false
            if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
        end
        function methods:GetFrameLevel() return 1 end
        function methods:GetEffectiveScale() return self.scale or 1 end
        function methods:SetScale(scale) self.scale = scale end
        function methods:GetWidth() return self.width or 200 end
        function methods:GetHeight() return self.height or 300 end
        -- Bag frames report the corner they were anchored to, like the client.
        function methods:GetRight()
            if self.bag and self.point and self.point[2] == UIParent then return self.point[4] end
            return self.right or 800
        end
        function methods:GetTop()
            if self.bag and self.point and self.point[2] == UIParent then return self.point[5] end
            return self.top or 500
        end
        function methods:GetID() return self.id or 0 end
        function methods:CreateTexture()
            return setmetatable({scripts = {}, shown = true}, {__index = methods})
        end
        allText = {}
        function methods:CreateFontString()
            local text = setmetatable({scripts = {}, shown = true}, {__index = methods})
            table.insert(allText, text)
            return text
        end
        function methods:GetLeft() return self.left or 100 end
        function methods:GetStringWidth() return 80 end
        function methods:SetChecked(checked) self.checked = checked and true or false end
        function methods:GetChecked() return self.checked end
        function methods:SetValue(value)
            self.value = value
            if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
        end
        for _, name in ipairs({'EnableMouse', 'SetUserPlaced', 'SetHitRectInsets', 'SetOrientation',
            'SetMinMaxValues', 'SetValueStep', 'SetObeyStepOnDrag', 'SetThumbTexture'}) do
            methods[name] = function() end
        end
        UISpecialFrames = {}
        cvars = {}
        function GetCVarBool(name) return cvars[name] or false end
        now = 100
        function GetTime() return now end
        function methods:IsVisible() return self.shown end
        -- The client flips a check button before running its click handler.
        function Click(box)
            box:SetChecked(not box:GetChecked())
            box.scripts.OnClick(box)
        end
        function methods:SetHeight(height) self.height = height end
        function methods:SetWidth(width) self.width = width end
        function methods:GetText() return self.text or '' end
        function methods:SetText(text) self.text = text end
        function methods:GetFont() return 'font', 10, '' end
        for _, name in ipairs({'SetSize', 'SetFrameStrata', 'SetMovable', 'SetFrameLevel',
            'SetClampedToScreen', 'RegisterForDrag', 'SetAllPoints', 'SetFont', 'SetAlpha',
            'SetColorTexture', 'ClearAllPoints', 'StartMoving', 'IsProtected',
            'RegisterForClicks', 'SetHighlightTexture', 'SetTexCoord', 'AddLine',
            'StopMovingOrSizing', 'RegisterEvent', 'SetAutoFocus', 'SetMaxLetters',
            'ClearFocus', 'SetTexture'}) do
            methods[name] = function() end
        end
        function CreateFrame(kind, name)
            local frame = setmetatable({scripts = {}, shown = true}, {__index = methods})
            if name then _G[name] = frame end
            table.insert(frames, frame)
            return frame
        end
        cursorX, cursorY = 0, 0
        function GetCursorPosition() return cursorX, cursorY end
        -- Moves the cursor to where the dragged bag's top-right corner goes to x, y.
        function CursorTo(handle, x, y)
            local origin = handle.dragOrigin
            cursorX, cursorY = origin.cursorX + x - origin.x, origin.cursorY + y - origin.y
        end
        function Drag(handle, x, y)
            handle.scripts.OnDragStart(handle)
            CursorTo(handle, x, y)
            handle.scripts.OnUpdate(handle)
            handle.scripts.OnDragStop(handle)
        end
        GameTooltip = CreateFrame()
        function GameTooltip:SetOwner(owner) self.owner = owner end
        function GameTooltip:IsOwned(owner) return self.owner == owner end
        UIParent = CreateFrame()
        UIParent.width, UIParent.height = 1920, 1080
        local function Bag(id, width, height)
            local frame = CreateFrame()
            frame.bag, frame.id, frame.width, frame.height = true, id, width, height
            return frame
        end
        ContainerFrameCombinedBags = Bag(0, 400, 500)
        ContainerFrame1 = Bag(5, 200, 200) -- reagent bag
        ContainerFrame2 = Bag(-2, 150, 100) -- key ring
        NUM_CONTAINER_FRAMES = 2
        addonFrameStart = #frames
        function DoesTemplateExist(name) return name == 'WowStyle1DropdownTemplate' end
        function methods:SetupMenu(generator) self.generator = generator end
        function methods:SetDefaultText(text) self.defaultText = text end
        function methods:GenerateMenu()
            local menu = {}
            self.menuEntries = menu
            self.generator(self, {
                CreateTitle = function(_, text) menu[#menu + 1] = {title = text} end,
                CreateRadio = function(_, text, isSelected, choose)
                    menu[#menu + 1] = {text = text, isSelected = isSelected, choose = choose}
                end,
            })
        end
        DEFAULT_CHAT_FRAME = {AddMessage = function() end}
        SlashCmdList = {}
        -- Blizzard's default: combined at the lower right, reagent bag stacked
        -- on top of it, key ring stacked on top of that.
        function UpdateContainerFrameAnchors()
            local combined = ContainerFrameCombinedBags
            combined.right, combined.top = 1800, combined.height + 100
            combined:SetPoint('BOTTOMRIGHT', 'DEFAULT')
            ContainerFrame1.right, ContainerFrame1.top = combined:GetRight(),
                combined:GetTop() + 3 + ContainerFrame1.height
            ContainerFrame1:SetPoint('BOTTOMRIGHT', combined, 'TOPRIGHT')
            ContainerFrame2.right, ContainerFrame2.top = ContainerFrame1:GetRight(),
                ContainerFrame1:GetTop() + 3 + ContainerFrame2.height
            ContainerFrame2:SetPoint('BOTTOMRIGHT', ContainerFrame1, 'TOPRIGHT')
        end
        function hooksecurefunc(target, name, callback)
            if type(target) == 'string' then
                local original = _G[target]
                _G[target] = function(...) original(...) name(...) end
            else
                local original = target[name]
                target[name] = function(...) original(...) callback(...) end
            end
        end
    ''')
    for name in ("Layout", "Presets", "Filters"):
        runtime.execute((ROOT / f"ForeverBagMover/{name}.lua").read_text())
    runtime.execute(
        (ROOT / "ForeverBagMover/ForeverBagMover.lua").read_text(),
        "ForeverBagMover",
    )
    runtime.execute('''
        local geometry = ForeverBagMoverLayout
        local anchor = {x = 1000, y = 700, w = 400, h = 500}
        local above = {x = 1000, y = 908, w = 200, h = 200}
        assert(geometry.Touching(above, anchor, 12))
        assert(not geometry.Touching({x = 1000, y = 950, w = 200, h = 200}, anchor, 12),
            'A bag farther than the tolerance is not touching')
        assert(not geometry.Touching({x = 1210, y = 910, w = 200, h = 200}, anchor, 12),
            'Corner-only contact is not touching')
        local glue = geometry.Glue(above, anchor, 12)
        assert(glue.h == 'right' and glue.v == 'top' and glue.dx == 0 and glue.dy == 208)
        glue = geometry.Glue({x = 592, y = 700, w = 200, h = 200}, anchor, 12)
        assert(glue.h == 'left' and glue.v == 'top' and glue.dx == -8 and glue.dy == 0,
            'A bag on the left follows the left edge')
        glue = geometry.Glue({x = 800, y = 192, w = 200, h = 200}, anchor, 12)
        assert(glue.h == 'left' and glue.v == 'bottom' and glue.dy == -8,
            'A left-aligned bag below follows the left and bottom edges')
        local taller = {x = 1000, y = 700, w = 400, h = 600}
        local x, y = geometry.GluedPosition(glue, taller)
        assert(x == 800 and y == 92, 'Glued bag stays below a taller combined bag')
        assert(geometry.ValidGlue(glue) and not geometry.ValidGlue({h = 'up', v = 'top', dx = 0, dy = 0})
            and not geometry.ValidGlue({h = 'left', v = 'top', dx = 0 / 0, dy = 0}))

        local presets = ForeverBagMoverPresets
        local snapshot = presets.Capture({combined = {x = 960, y = 540},
            bag5 = {x = 960, y = 748, glue = {h = 'right', v = 'top', dx = 0, dy = 208}},
            keyring = {x = 100, y = 200}}, 1920, 1080)
        assert(snapshot.positions.keyring, 'Presets keep the key ring')
        local restored = presets.Restore(snapshot, 1920, 1080)
        assert(restored['combined-bag5'].glue.dy == 208, 'Glue offsets are kept in UI pixels')
        assert(restored.bag5.x == 960 and restored.bag5.glue == nil, 'Older presets serve both bag styles')
        local again = presets.Restore(presets.Capture(restored, 1920, 1080), 1920, 1080)
        assert(again['combined-bag5'].glue.dy == 208 and again.bag5.glue == nil)
        assert(not next(presets.Capture({['combined-nope'] = {x = 1, y = 1}}, 1920, 1080).positions))
        local function Beside(w, h, ...)
            local x, y = geometry.Beside(w, h, {...}, 1920, 1052)
            return x .. ',' .. y
        end
        local middle, edge = {x = 1000, y = 700, w = 400, h = 500}, {x = 450, y = 700, w = 400, h = 500}
        assert(Beside(200, 150, middle) == '589,350', 'Left of the combined bag, bottoms level')
        assert(Beside(200, 150, edge) == '661,350', 'Right of it when the left has no room')
        assert(Beside(100, 80, middle, {x = 589, y = 350, w = 200, h = 150}) == '378,280', 'Past a taken spot')
        assert(Beside(100, 80, edge, {x = 661, y = 350, w = 200, h = 150}) == '772,280')
        assert(Beside(100, 80, middle, {x = 200, y = 900, w = 100, h = 100}) == '589,280', 'A bag far away is not in the way')
        local wide = {x = 1900, y = 700, w = 1880, h = 500}
        assert(Beside(200, 150, wide) == '1900,861', 'Above when neither side has room')
        assert(Beside(200, 150, {x = 1900, y = 1040, w = 1880, h = 500}) == '1900,529', 'Below as a last resort')
        assert(restored.keyring.x == 100 and restored.keyring.glue == nil)
        snapshot.positions.bag5.glue = {h = 'nope'}
        assert(presets.Restore(snapshot, 1920, 1080).bag5.glue == nil, 'Invalid glue is dropped')
    ''')
    runtime.execute('''
        cvars.combinedBags = true
        ForeverBagMoverDB = {freeMove = true}
        local events = frames[addonFrameStart + 1]
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        events.scripts.OnEvent(events, 'PLAYER_LOGIN')
        UpdateContainerFrameAnchors()
        local function HandleFor(bag)
            for _, frame in ipairs(frames) do
                if frame.toggle and frame.toggle.point and frame.toggle.point[2] == bag then return frame end
            end
        end
        local combinedHandle = HandleFor(ContainerFrameCombinedBags)
        local reagentHandle = HandleFor(ContainerFrame1)
        local keyringHandle = HandleFor(ContainerFrame2)
        local positions = ForeverBagMoverDB.positions
        assert(ContainerFrame1.point[2] == ContainerFrameCombinedBags, 'Blizzard stacks the reagent bag')

        -- Moving the combined bag brings the reagent bag Blizzard stacked on it.
        altDown = true
        Drag(combinedHandle, 1000, 700)
        assert(positions.combined.x == 1000 and positions.combined.y == 700)
        assert(positions['combined-bag5'].glue and positions['combined-bag5'].glue.v == 'top', 'Reagent bag is glued')
        assert(ContainerFrame1.point[4] == 1000 and ContainerFrame1.point[5] == 903,
            'Reagent bag moved with the combined bag')
        assert(positions['combined-keyring'] == nil and ContainerFrame2.point[4] == 589
            and ContainerFrame2.point[5] == 300, 'The key ring moves along beside the combined bag')
        Drag(combinedHandle, 1200, 800)
        assert(ContainerFrame1.point[4] == 1200 and ContainerFrame1.point[5] == 1003)

        -- Place the reagent bag below the combined bag; it stays there even
        -- when the combined bag grows on a later open.
        Drag(reagentHandle, 1200, 800 - 500 - 8)
        assert(positions['combined-bag5'].glue.v == 'bottom' and positions['combined-bag5'].glue.dy == -8)
        ContainerFrameCombinedBags:Hide()
        ContainerFrame1:Hide()
        ContainerFrameCombinedBags.height = 550
        ContainerFrameCombinedBags:Show()
        ContainerFrame1:Show()
        UpdateContainerFrameAnchors()
        assert(ContainerFrameCombinedBags.point[4] == 1200 and ContainerFrameCombinedBags.point[5] == 800)
        assert(ContainerFrame1.point[2] == UIParent and ContainerFrame1.point[5] == 800 - 550 - 8,
            'Glued bag is placed against the restored combined bag')

        -- Glue survives a reload of saved variables.
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(ForeverBagMoverDB.positions['combined-bag5'].glue.v == 'bottom', 'Saved glue survives reload')
        assert(ForeverBagMoverSharedDB.characters['Tester - Realm'].positions['combined-bag5'].glue,
            'Character copy includes glue')

        -- Dragging the reagent bag away unglues it.
        positions = ForeverBagMoverDB.positions
        Drag(reagentHandle, 500, 900)
        assert(positions['combined-bag5'].glue == nil)
        Drag(combinedHandle, 1300, 700)
        assert(ContainerFrame1.point[4] == 500 and ContainerFrame1.point[5] == 900,
            'Unglued bag stays put')

        -- Glued bags keep their last spot while the combined bag is closed.
        Drag(reagentHandle, 1300, 908)
        assert(positions['combined-bag5'].glue)
        ContainerFrameCombinedBags:Hide()
        ContainerFrame1:SetPoint('DEFAULT')
        assert(ContainerFrame1.point[4] == 1300 and ContainerFrame1.point[5] == 908)
        ContainerFrameCombinedBags:Show()

        -- The key ring is a movable bag with its own saved position.
        Drag(keyringHandle, 400, 300)
        assert(positions['combined-keyring'].x == 400 and positions['combined-keyring'].y == 300)
        assert(ContainerFrame2.point[4] == 400 and ContainerFrame2.point[5] == 300)
        ContainerFrame2:SetPoint('DEFAULT')
        assert(ContainerFrame2.point[4] == 400, 'Key ring position is re-applied')
        Drag(keyringHandle, 1300 - 400 - 8, 700)
        assert(positions['combined-keyring'].glue and positions['combined-keyring'].glue.h == 'left',
            'The key ring can be glued to the combined bag too')
        altDown = false

        -- Presets saved in arrange mode keep the glue.
        SlashCmdList.FOREVERBAGMOVER('')
        local design = ForeverBagMoverDesign
        assert(design.defaultText == 'Separate bags only' and design.menuEntries[1].title == 'Separate bags only',
            'The combined bag has no ready-made layouts')
        ContainerFrameCombinedBags:Hide()
        assert(design.defaultText == 'Separate bags only', 'Closing the combined bag does not offer them')
        cvars.combinedBags = false
        events.scripts.OnEvent(events, 'USE_COMBINED_BAGS_CHANGED', false)
        assert(design.defaultText == 'Choose a layout' and #design.menuEntries == 7, 'Separate bags offer every layout')
        cvars.combinedBags = true
        ContainerFrameCombinedBags:Show()
        assert(design.defaultText == 'Separate bags only')
        local presets, characters = ForeverBagMoverPresetSelect, ForeverBagMoverCharacterSelect
        assert(presets.defaultText == 'No saved presets' and presets.menuEntries[1].title == 'No saved presets')
        assert(characters.defaultText == 'No other characters yet', 'This character is not listed')
        ForeverBagMoverPresetName:SetText('Glued')
        ForeverBagMoverSavePreset.scripts.OnClick()
        local preset = ForeverBagMoverSharedDB.presets.Glued
        assert(preset.positions['combined-bag5'].glue and preset.positions['combined-keyring'].glue)
        assert(#presets.menuEntries == 1 and presets.menuEntries[1].text == 'Glued'
            and presets.menuEntries[1].isSelected(), 'A saved preset is listed and selected')
        ForeverBagMoverSharedDB.presets.Bank = ForeverBagMoverPresets.Capture(
            {combined = {x = 960, y = 540}}, 1920, 1080)
        presets:GenerateMenu()
        assert(presets.menuEntries[1].text == 'Bank' and not presets.menuEntries[1].isSelected())
        presets.menuEntries[1].choose()
        assert(presets.menuEntries[1].isSelected())
        ForeverBagMoverLoadPreset.scripts.OnClick()
        assert(ContainerFrameCombinedBags.point[4] == 960, 'Load previews the chosen preset')
        assert(ContainerFrame1.point[4] == 960 - 400 - 11, 'A reagent bag the preset lacks sits beside the combined bag')
        ForeverBagMoverDeletePreset.scripts.OnClick(ForeverBagMoverDeletePreset)
        now = now + 1
        ForeverBagMoverDeletePreset.scripts.OnClick(ForeverBagMoverDeletePreset)
        assert(#presets.menuEntries == 1 and presets.menuEntries[1].text == 'Glued'
            and not presets.menuEntries[1].isSelected(), 'A deleted preset leaves the dropdown')
        assert(ContainerFrameCombinedBags.point[4] == 960, 'Deleting a preset does not move bags')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        -- Key ring with bags: opt-in, opens and closes with the combined bag.
        assert(ForeverBagMoverDB.keyringWithBags == false, 'Off by default')
        local toggles = 0
        function ToggleKeyRing() toggles = toggles + 1 ContainerFrame2:Show() end
        function CloseBag(id) assert(id == -2) ContainerFrame2:Hide() end
        ContainerFrameCombinedBags:Hide()
        ContainerFrame2:Hide()
        ContainerFrameCombinedBags:Show()
        assert(not ContainerFrame2:IsShown() and toggles == 0, 'Off leaves the key ring alone')
        SlashCmdList.FOREVERBAGMOVER('keyring on')
        assert(ForeverBagMoverDB.keyringWithBags and toggles == 1 and ContainerFrame2:IsShown(),
            'Turning it on opens the key ring beside open bags')
        ContainerFrameCombinedBags:Hide()
        assert(not ContainerFrame2:IsShown(), 'Key ring closes with the bags')
        ContainerFrameCombinedBags:Show()
        assert(ContainerFrame2:IsShown() and toggles == 2, 'Key ring opens with the bags')
        ContainerFrame2:Hide()
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        assert(not ContainerFrame2:IsShown() and toggles == 2,
            'A key ring closed by hand stays closed until the bags reopen')
        ContainerFrameCombinedBags:Hide()
        ContainerFrameCombinedBags:Show()
        assert(ContainerFrame2:IsShown() and toggles == 3)
        combat = true
        events.scripts.OnEvent(events, 'PLAYER_REGEN_DISABLED')
        ContainerFrameCombinedBags:Hide()
        assert(ContainerFrame2:IsShown(), 'Combat skips closing the key ring')
        ContainerFrameCombinedBags:Show()
        SlashCmdList.FOREVERBAGMOVER('keyring off')
        assert(ForeverBagMoverDB.keyringWithBags, 'Setting cannot change in combat')
        ContainerFrameCombinedBags:Hide()
        combat = false
        events.scripts.OnEvent(events, 'PLAYER_REGEN_ENABLED')
        assert(not ContainerFrame2:IsShown(), 'Leaving combat closes the key ring with the bags')
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(ForeverBagMoverDB.keyringWithBags == true, 'Setting survives reload')
        ContainerFrameCombinedBags:Show()
        SlashCmdList.FOREVERBAGMOVER('')
        local button = ForeverBagMoverKeyringWithBags
        assert(button:GetChecked() == true)
        Click(button)
        assert(ForeverBagMoverDB.keyringWithBags == false and button:GetChecked() == false)
        SlashCmdList.FOREVERBAGMOVER('cancel')
        assert(ForeverBagMoverDB.keyringWithBags == false, 'Setting saves immediately, including Cancel')
        local opened = toggles
        ContainerFrameCombinedBags:Hide()
        ContainerFrameCombinedBags:Show()
        assert(toggles == opened, 'Turned off, bags open without the key ring')
        SlashCmdList.FOREVERBAGMOVER('keyring')
        assert(ForeverBagMoverDB.keyringWithBags == true, 'Bare /fbm keyring toggles')
        ForeverBagMoverDB.keyringWithBags = 'yes'
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(ForeverBagMoverDB.keyringWithBags == false, 'Invalid saved value resets to off')

        -- Each bag style keeps its own spot for the reagent bag.
        local function At(frame, x, y) return frame.point[4] == x and frame.point[5] == y end
        ContainerFrameCombinedBags:Show()
        ContainerFrame1:Show()
        ForeverBagMoverDB.positions = {combined = {x = 1300, y = 700}, bag5 = {x = 300, y = 900}}
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        assert(At(ContainerFrame1, 889, 350), 'A separate-bag spot does not hold the reagent bag back')
        ContainerFrame2:Show()
        assert(At(ContainerFrame2, 678, 250), 'The key ring sits beside the reagent bag, not over it')
        ContainerFrame1:Hide()
        UpdateContainerFrameAnchors()
        assert(At(ContainerFrame2, 889, 250), 'Without a reagent bag it takes the spot by the combined bag')
        ContainerFrame1:Show()
        assert(At(ContainerFrame1, 889, 350) and At(ContainerFrame2, 678, 250), 'It makes way again')
        altDown = true
        Drag(combinedHandle, 1400, 800)
        assert(At(ContainerFrame1, 989, 450), 'It follows the combined bag')
        assert(At(ContainerFrame2, 778, 350), 'So does the key ring')
        assert(ForeverBagMoverDB.positions['combined-keyring'] == nil)
        altDown = false
        Drag(combinedHandle, 1400, 800)
        assert(At(ContainerFrameCombinedBags, 1400, 800), 'The combined bag does not snap to bags that follow it')
        altDown = true
        Drag(reagentHandle, 700, 1000)
        assert(At(ContainerFrame2, 989, 350), 'The key ring takes the spot the reagent bag left')
        altDown = false
        positions = ForeverBagMoverDB.positions
        assert(positions['combined-bag5'].x == 700 and positions.bag5.x == 300)
        cvars.combinedBags = false
        ContainerFrameCombinedBags:Hide()
        ContainerFrame1:SetPoint('DEFAULT')
        assert(At(ContainerFrame1, 300, 900), 'Separate bags keep their own spot')
        cvars.combinedBags = true
        ContainerFrameCombinedBags:Show()
        assert(At(ContainerFrame1, 700, 1000), 'A spot chosen beside the combined bag is kept')

        -- Switching reopens the bags before the CVar changes; the reagent bag
        -- must move at once, without closing the bags first.
        ForeverBagMoverDB.positions = {combined = {x = 1300, y = 700}, bag5 = {x = 300, y = 900}}
        local usingCombined = false
        ContainerFrameSettingsManager = {IsUsingCombinedBags = function() return usingCombined end}
        local function Reopen(combined)
            ContainerFrame1:Hide()
            ContainerFrameCombinedBags:Hide()
            usingCombined = combined
            if combined then ContainerFrameCombinedBags:Show() end
            ContainerFrame1:Show()
            UpdateContainerFrameAnchors()
        end
        cvars.combinedBags = true
        Reopen(false)
        assert(At(ContainerFrame1, 300, 900), 'Switching to separate bags moves the reagent bag at once')
        cvars.combinedBags = false
        Reopen(true)
        assert(At(ContainerFrame1, 889, 350), 'Switching to the combined bag moves the reagent bag at once')
        -- Without that manager, the bags are placed right after the switch.
        ContainerFrameSettingsManager = nil
        local later
        C_Timer = {After = function(delay, callback) assert(delay == 0) later = callback end}
        ContainerFrame1:SetPoint('DEFAULT')
        assert(At(ContainerFrame1, 300, 900))
        events.scripts.OnEvent(events, 'USE_COMBINED_BAGS_CHANGED', true)
        cvars.combinedBags = true
        later()
        assert(At(ContainerFrame1, 889, 350), 'The bags are placed again once the switch finishes')
        C_Timer = nil

        -- Older data shared one spot; a glued one belonged to the combined bag.
        ForeverBagMoverDB.positions = {combined = {x = 1300, y = 700},
            bag5 = {x = 1300, y = 908, glue = {h = 'right', v = 'top', dx = 0, dy = 208}}}
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        positions = ForeverBagMoverDB.positions
        assert(positions['combined-bag5'].glue.dy == 208 and positions.bag5.glue == nil)
        assert(At(ContainerFrame1, 1300, 908), 'A glued reagent bag stays glued after updating')

        -- Older sizes were shared too. They are copied once, so a size reset
        -- later is not brought back.
        local function LoadWith(saved)
            ForeverBagMoverDB.positions = saved
            events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
            positions = ForeverBagMoverDB.positions
        end
        ForeverBagMoverDB.scales = {bag0 = 80, bag5 = 60, keyring = 70, ['combined-keyring'] = 90}
        ForeverBagMoverDB.scalesSplit = nil
        LoadWith({combined = {x = 1000, y = 700},
            bag5 = {x = 1128, y = 270, glue = {h = 'right', v = 'bottom', dx = 128, dy = 120}}})
        local scales = ForeverBagMoverDB.scales
        assert(scales['combined-bag5'] == 60 and scales.bag5 == 60 and scales['combined-bag0'] == nil)
        assert(scales['combined-keyring'] == 90, 'A size already set for the combined bag is kept')
        assert(ContainerFrame1.scale == 0.6 and math.abs(ContainerFrame1.point[4] * 0.6 - 1128) < 0.01,
            'The reagent bag keeps its size, clear of the combined bag')
        scales['combined-bag5'] = nil
        LoadWith(positions)
        assert(ForeverBagMoverDB.scales['combined-bag5'] == nil, 'Sizes are copied only once')
        ForeverBagMoverDB.scales = {}

        -- Moving or resizing as a group leaves following bags following.
        altDown = true
        LoadWith({combined = {x = 1300, y = 700}})
        SlashCmdList.FOREVERBAGMOVER('')
        Click(ForeverBagMoverGroup)
        Drag(combinedHandle, 1200, 700)
        assert(At(ContainerFrame1, 789, 350) and At(ContainerFrame2, 578, 250), 'The group moves together')
        local grip = combinedHandle.resize
        local function Resize()
            grip.scripts.OnDragStart()
            cursorX, cursorY = cursorX - 80, cursorY + 110
            grip.scripts.OnUpdate()
            grip.scripts.OnDragStop()
        end
        Resize()
        assert(ContainerFrameCombinedBags.scale == 0.8 and ContainerFrame1.scale == 0.8
            and ContainerFrame2.scale == 0.8, 'The group resizes together')
        Click(ForeverBagMoverGroup)
        SlashCmdList.FOREVERBAGMOVER('done')
        positions = ForeverBagMoverDB.positions
        assert(positions['combined-bag5'] == nil and positions['combined-keyring'] == nil)
        ForeverBagMoverDB.scales = {}
        LoadWith(positions)
        Drag(combinedHandle, 1500, 800)
        assert(At(ContainerFrame1, 1089, 450) and At(ContainerFrame2, 878, 350), 'Both still follow the combined bag')
        -- So does resizing the combined bag before it was ever moved.
        LoadWith({})
        UpdateContainerFrameAnchors()
        SlashCmdList.FOREVERBAGMOVER('')
        Resize()
        ForeverBagMoverPresetName:SetText('Fresh')
        ForeverBagMoverSavePreset.scripts.OnClick()
        SlashCmdList.FOREVERBAGMOVER('done')
        assert(ForeverBagMoverDB.positions.combined and ForeverBagMoverDB.positions['combined-keyring'] == nil)
        assert(ForeverBagMoverSharedDB.presets.Fresh.positions['combined-keyring'] == nil)
        ForeverBagMoverDB.scales = {}

        local geometry = ForeverBagMoverLayout
        -- Typing one size for every bag keeps glued bags glued and clear.
        for _, glued in ipairs({true, false}) do
            LoadWith({combined = {x = 1300, y = 700}, ['combined-bag5'] = glued
                and {x = 1300, y = 908, glue = {h = 'right', v = 'top', dx = 0, dy = 208}} or nil})
            SlashCmdList.FOREVERBAGMOVER('')
            for _, size in ipairs({'50', '130', '100'}) do
                ForeverBagMoverSizeBox:SetText(size)
                ForeverBagMoverSetSize.scripts.OnClick()
                local scale = tonumber(size) / 100
                local function Rect(bag)
                    assert(bag.scale == scale, 'Every bag gets the size')
                    return {x = bag.point[4] * scale, y = bag.point[5] * scale, w = bag.width * scale, h = bag.height * scale}
                end
                local combined, reagent, ring = Rect(ContainerFrameCombinedBags), Rect(ContainerFrame1), Rect(ContainerFrame2)
                assert(not geometry.Overlaps(combined, reagent) and not geometry.Overlaps(combined, ring)
                    and not geometry.Overlaps(reagent, ring), 'Nothing overlaps at ' .. size)
            end
            SlashCmdList.FOREVERBAGMOVER('done')
            local reagent = ForeverBagMoverDB.positions['combined-bag5']
            if glued then assert(reagent.glue and reagent.glue.v == 'top', 'The reagent bag stays glued')
            else assert(reagent == nil, 'A following bag keeps following') end
            ForeverBagMoverDB.scales = {}
        end

        local function PickSize(label)
            for _, entry in ipairs(ForeverBagMoverSize.menuEntries) do
                if entry.text == label then entry.choose() return end
            end
            error('No such bag: ' .. label)
        end
        -- Also with the combined bag closed, for one bag or all of them.
        for _, choice in ipairs({'Reagent bag', 'All bags'}) do
            LoadWith({combined = {x = 1300, y = 700}, ['combined-bag5'] = {x = 1300, y = 908, glue = {h = 'right', v = 'top', dx = 0, dy = 208}}})
            SlashCmdList.FOREVERBAGMOVER('')
            ContainerFrame2:Hide()
            ContainerFrameCombinedBags:Hide()
            PickSize(choice)
            ForeverBagMoverSizeBox:SetText('120')
            ForeverBagMoverSetSize.scripts.OnClick()
            SlashCmdList.FOREVERBAGMOVER('done')
            ContainerFrameCombinedBags:Show()
            local spot, big = ContainerFrame1.point, ContainerFrameCombinedBags
            local small = {x = spot[4] * 1.2, y = spot[5] * 1.2, w = 240, h = 240}
            local window = {x = big.point[4] * big.scale, y = big.point[5] * big.scale, w = big.width * big.scale, h = big.height * big.scale}
            assert(big.scale == (choice == 'All bags' and 1.2 or 1) and ContainerFrame1.scale == 1.2)
            assert(ForeverBagMoverDB.positions['combined-bag5'].glue, 'Still glued with the combined bag closed')
            assert(not geometry.Overlaps(small, window) and geometry.Touching(small, window, 12), 'And beside it once open')
            ForeverBagMoverDB.scales = {}
            ContainerFrame2:Show()
        end
        -- Sizing only a glued bag keeps it beside the combined bag, on any side.
        for _, case in ipairs({{1300, 600, 'right', 'top', 0, 208}, {1300, 800, 'right', 'top', 0, 208},
            {1300, 600, 'left', 'bottom', -8, 200}, {1300, 1000, 'left', 'top', -8, 0},
            {700, 700, 'left', 'bottom', -8, 200}, {700, 700, 'right', 'bottom', 208, 200}}) do
            for _, size in ipairs({60, 120}) do
                LoadWith({combined = {x = case[1], y = case[2]},
                    ['combined-bag5'] = {x = 0, y = 0, glue = {h = case[3], v = case[4], dx = case[5], dy = case[6]}}})
                ContainerFrame2:Hide()
                SlashCmdList.FOREVERBAGMOVER('')
                PickSize('Reagent bag')
                ForeverBagMoverSizeBox:SetText(tostring(size))
                ForeverBagMoverSetSize.scripts.OnClick()
                SlashCmdList.FOREVERBAGMOVER('done')
                local scale, spot, big = ContainerFrame1.scale, ContainerFrame1.point, ContainerFrameCombinedBags
                assert(scale == size / 100 and big.scale == 1, 'Only the reagent bag changes')
                local small = {x = spot[4] * scale, y = spot[5] * scale, w = 200 * scale, h = 200 * scale}
                local window = {x = big.point[4], y = big.point[5], w = big.width, h = big.height}
                assert(ForeverBagMoverDB.positions['combined-bag5'].glue, 'It stays glued')
                assert(geometry.Touching(small, window, 12) and not geometry.Overlaps(small, window), 'And stays beside the window')
                ForeverBagMoverDB.scales = {}
                ContainerFrame2:Show()
            end
        end

        -- A glued bag pushed over the combined bag by the screen edge moves to a
        -- free side, and returns when there is room again.
        LoadWith({combined = {x = 1300, y = 700},
            ['combined-bag5'] = {x = 889, y = 350, glue = {h = 'left', v = 'bottom', dx = -11, dy = 200}}})
        assert(At(ContainerFrame1, 889, 350))
        Drag(combinedHandle, 400, 700)
        assert(At(ContainerFrame1, 611, 350) and At(ContainerFrame2, 772, 250), 'Both move to the right side')
        LoadWith(positions)
        assert(At(ContainerFrame1, 611, 350), 'They stay there after a reload')
        Drag(combinedHandle, 1300, 700)
        assert(At(ContainerFrame1, 889, 350) and At(ContainerFrame2, 678, 250), 'And return to the left')
        -- Both glued to the same side: the key ring still makes way.
        LoadWith({combined = {x = 400, y = 700},
            ['combined-bag5'] = {x = 0, y = 0, glue = {h = 'left', v = 'bottom', dx = -11, dy = 200}},
            ['combined-keyring'] = {x = 0, y = 0, glue = {h = 'left', v = 'top', dx = -11, dy = 0}}})
        assert(At(ContainerFrame1, 611, 350) and At(ContainerFrame2, 772, 250))
        LoadWith({combined = {x = 1300, y = 1000},
            ['combined-bag5'] = {x = 0, y = 0, glue = {h = 'right', v = 'top', dx = 0, dy = 203}}})
        assert(At(ContainerFrame1, 889, 650), 'The top edge counts too')
        altDown = false

        -- The drag bar stays on its bag when the bag stops at an edge or snaps.
        local function BarOffset(handle, bag)
            return bag.point[4] - handle.point[4], bag.point[5] - handle.point[5]
        end
        LoadWith({combined = {x = 1300, y = 700}})
        combinedHandle.scripts.OnDragStart(combinedHandle)
        for _, spot in ipairs({{-300, 700}, {2500, 700}, {1300, 1500}, {1300, -200}, {1913, 700}}) do
            CursorTo(combinedHandle, spot[1], spot[2])
            combinedHandle.scripts.OnUpdate(combinedHandle)
            local right, top = BarOffset(combinedHandle, ContainerFrameCombinedBags)
            assert(right == 52 and top == 4, 'The drag bar stays put on the bag')
        end
        assert(ContainerFrameCombinedBags.point[4] == 1920, 'Snapping still works')
        combinedHandle.scripts.OnDragStop(combinedHandle)

        -- A dragged bag does not snap to one that is making way for it.
        for _, pair in ipairs({{reagentHandle, ContainerFrame1}, {keyringHandle, ContainerFrame2}}) do
            LoadWith({combined = {x = 1300, y = 700}})
            local handle, bag = pair[1], pair[2]
            handle.scripts.OnDragStart(handle)
            CursorTo(handle, 870, 365)
            handle.scripts.OnUpdate(handle)
            local held = bag.point[4]
            for _ = 1, 6 do
                handle.scripts.OnUpdate(handle)
                assert(bag.point[4] == held, 'A bag held still does not shake')
            end
            handle.scripts.OnDragStop(handle)
        end

        -- Enlarging the combined bag into the screen edge takes the bag Blizzard
        -- put against it along, before it was ever moved.
        ForeverBagMoverDB.scales = {}
        LoadWith({})
        UpdateContainerFrameAnchors()
        SlashCmdList.FOREVERBAGMOVER('')
        grip.scripts.OnDragStart()
        cursorX, cursorY = cursorX + 80, cursorY - 110
        grip.scripts.OnUpdate()
        local combinedTop = ContainerFrameCombinedBags.point[5] * ContainerFrameCombinedBags.scale
        assert(math.abs(combinedTop - 660) < 0.01, 'The bottom edge pushes the enlarged bag up')
        assert(ContainerFrame1.point[5] - 200 >= combinedTop, 'The reagent bag is not covered')
        grip.scripts.OnDragStop()
        SlashCmdList.FOREVERBAGMOVER('cancel')

        -- Combat lockdown starts only after PLAYER_REGEN_DISABLED, so the
        -- controls hide a moment later and the draft survives.
        LoadWith({combined = {x = 1300, y = 700}})
        SlashCmdList.FOREVERBAGMOVER('')
        reagentHandle.scripts.OnDragStart(reagentHandle)
        CursorTo(reagentHandle, 889, 700)
        reagentHandle.scripts.OnUpdate(reagentHandle)
        local queued = {}
        C_Timer = {After = function(_, callback) table.insert(queued, callback) end}
        events.scripts.OnEvent(events, 'PLAYER_REGEN_DISABLED')
        combat = true
        for _, callback in ipairs(queued) do callback() end
        assert(not ForeverBagMoverArrangePanel:IsShown(), 'Combat hides the panel')
        assert(not combinedHandle:IsShown() and not grip:IsShown() and combinedHandle.toggle:IsShown(),
            'Combat hides drag bars and grips but keeps the padlock')
        assert(not reagentHandle.dragging, 'Combat ends a drag')
        combat = false
        events.scripts.OnEvent(events, 'PLAYER_REGEN_ENABLED')
        assert(ForeverBagMoverArrangePanel:IsShown() and combinedHandle:IsShown(), 'Both return after combat')
        SlashCmdList.FOREVERBAGMOVER('done')
        C_Timer = nil
        assert(ForeverBagMoverDB.positions['combined-bag5'].glue.h == 'left', 'The interrupted drag was kept')

        -- The preset box names the preset the bags match.
        altDown = true
        ForeverBagMoverDB.scales = {}
        local shared = ForeverBagMoverSharedDB
        local function Snapshot(source) return ForeverBagMoverPresets.Capture(source, 1920, 1080) end
        shared.presets = {Broken = {}, Here = Snapshot({combined = {x = 1300, y = 700}}),
            Separate = Snapshot({bag0 = {x = 500, y = 500}}), There = Snapshot({combined = {x = 900, y = 700}})}
        local function Shown()
            local name
            for _, entry in ipairs(presets.menuEntries) do
                if entry.isSelected and entry.isSelected() then
                    assert(not name)
                    name = entry.text
                end
            end
            return name
        end
        local function Pick(name)
            for _, entry in ipairs(presets.menuEntries) do
                if entry.text == name then entry.choose() end
            end
        end
        LoadWith({combined = {x = 1300, y = 700}})
        SlashCmdList.FOREVERBAGMOVER('')
        assert(Shown() == 'Here', 'Opening the panel shows the matching preset')
        Drag(combinedHandle, 1200, 700)
        assert(Shown() == nil, 'Moving a bag clears it')
        Drag(combinedHandle, 1300, 700)
        assert(Shown() == 'Here', 'Moving it back shows it again')
        Drag(reagentHandle, 500, 900)
        assert(Shown() == nil, 'Every open bag counts')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        SlashCmdList.FOREVERBAGMOVER('')
        Pick('There')
        Drag(combinedHandle, 1250, 700)
        assert(Shown() == 'There', 'A preset picked to load stays picked')
        ForeverBagMoverLoadPreset.scripts.OnClick()
        assert(Shown() == 'There' and ContainerFrameCombinedBags.point[4] == 900)
        ContainerFrame1:Hide()
        ContainerFrame2:Hide()
        ContainerFrameCombinedBags:Hide()
        assert(Shown() == 'There', 'Closing the bags changes nothing')
        for _, bag in ipairs({ContainerFrameCombinedBags, ContainerFrame1, ContainerFrame2}) do bag:Show() end
        SlashCmdList.FOREVERBAGMOVER('cancel')
        SlashCmdList.FOREVERBAGMOVER('')
        assert(Shown() == 'Here', 'Reopening shows the match, not the earlier pick')
        ForeverBagMoverReset.scripts.OnClick()
        assert(Shown() == nil, 'Reset clears it')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        Drag(combinedHandle, 1000, 700)
        SlashCmdList.FOREVERBAGMOVER('')
        assert(Shown() == nil, 'Bags moved with Always movable no longer match')
        Pick('There')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        SlashCmdList.FOREVERBAGMOVER('')
        assert(Shown() == nil, 'An earlier pick is dropped when nothing matches')
        ForeverBagMoverPresetName:SetText('New')
        ForeverBagMoverSavePreset.scripts.OnClick()
        assert(Shown() == 'New')
        SlashCmdList.FOREVERBAGMOVER('done')
        events.scripts.OnEvent(events, 'ADDON_LOADED', 'ForeverBagMover')
        SlashCmdList.FOREVERBAGMOVER('')
        assert(Shown() == 'New', 'A saved preset is shown after a reload')
        assert(ForeverBagMoverDB.positions.bag0 == nil, 'Comparing presets leaves the layout alone')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        -- A bag the player placed counts even if the preset does not know it.
        cvars.combinedBags = false
        ContainerFrameCombinedBags:Hide()
        shared.presets = {Reagent = Snapshot({bag5 = {x = 500, y = 500}})}
        LoadWith({bag5 = {x = 500, y = 500}})
        SlashCmdList.FOREVERBAGMOVER('')
        assert(Shown() == 'Reagent', 'Separate bags are matched too')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        LoadWith({bag5 = {x = 500, y = 500}, keyring = {x = 900, y = 300}})
        SlashCmdList.FOREVERBAGMOVER('')
        assert(Shown() == nil, 'A placed bag missing from the preset is a difference')
        SlashCmdList.FOREVERBAGMOVER('cancel')

        -- A preset saved with the other bag style is refused, with a warning.
        local function Warning()
            for _, frame in ipairs(allText) do
                if frame.text and frame.text:find('This preset is for', 1, true) then return frame.text end
            end
        end
        local said
        DEFAULT_CHAT_FRAME.AddMessage = function(_, text) said = text end
        shared.presets = {Both = Snapshot({combined = {x = 900, y = 700}, bag5 = {x = 600, y = 600}})}
        shared.presets.Both.style = 'combined'
        LoadWith({bag5 = {x = 600, y = 600}})
        SlashCmdList.FOREVERBAGMOVER('')
        assert(Shown() == nil and not Warning(), 'A preset for the other style does not match')
        Pick('Both')
        assert(Warning():find('the combined bag', 1, true), 'Picking it warns at once')
        Drag(reagentHandle, 700, 800)
        ForeverBagMoverLoadPreset.scripts.OnClick()
        assert(said:find('Both was saved with the combined bag', 1, true))
        assert(At(ContainerFrame1, 700, 800), 'Nothing is loaded')
        cvars.combinedBags = true
        ContainerFrameCombinedBags:Show()
        events.scripts.OnEvent(events, 'USE_COMBINED_BAGS_CHANGED', true)
        assert(not Warning(), 'Switching the bag style clears the warning')
        ForeverBagMoverLoadPreset.scripts.OnClick()
        assert(At(ContainerFrameCombinedBags, 900, 700) and Shown() == 'Both', 'Then it loads')
        SlashCmdList.FOREVERBAGMOVER('cancel')

        -- Saving says which bags a preset leaves out: closed and never placed.
        local slots = {[0] = 16, [1] = 8, [2] = 8, [3] = 8, [5] = 20} -- bag 4's slot is empty
        C_Container = {GetContainerNumSlots = function(id) return slots[id] or 0 end}
        local function SaveWith(saved)
            LoadWith(saved)
            SlashCmdList.FOREVERBAGMOVER('')
            ForeverBagMoverPresetName:SetText('Note')
            ForeverBagMoverSavePreset.scripts.OnClick()
            local message = said
            SlashCmdList.FOREVERBAGMOVER('cancel')
            assert(message:find('Saved account-wide preset: Note', 1, true), 'The preset is saved either way')
            return message
        end
        local spot = {x = 500, y = 500}
        cvars.combinedBags = false
        ContainerFrameCombinedBags:Hide()
        ContainerFrame2:Hide()
        assert(SaveWith({}):find('4 closed bags are not included', 1, true), 'Empty slots and the key ring do not count')
        local kept = shared.presets.Note.positions
        assert(kept.bag5 and not kept.bag0 and not kept.bag1, 'The preset itself is unchanged')
        assert(SaveWith({bag0 = spot, bag1 = spot, bag2 = spot}):find('1 closed bag is not included', 1, true))
        assert(not SaveWith({bag0 = spot, bag1 = spot, bag2 = spot, bag3 = spot}):find('included', 1, true),
            'Closed bags that were placed are in the preset')
        -- Beside the combined bag, the reagent bag follows unless placed.
        cvars.combinedBags = true
        ContainerFrame1:Hide()
        assert(SaveWith({}):find('The closed combined bag is not included', 1, true))
        ContainerFrameCombinedBags:Show()
        assert(not SaveWith({}):find('included', 1, true), 'A following reagent bag needs no note')
        cvars.combinedBags = false
        ContainerFrameCombinedBags:Hide()
        C_Container = nil
        assert(not SaveWith({}):find('included', 1, true), 'No note when bag sizes are unknown')
        altDown = false
    ''')
    runtime.execute('''
        -- Blizzard stacks bags upward with gaps its column check ignores, so the
        -- top bag can sit above the addon's limit. Pinning must not drop it
        -- onto the bag below.
        cvars.combinedBags = false
        for _, bag in ipairs({ContainerFrameCombinedBags, ContainerFrame1, ContainerFrame2}) do bag:Hide() end
        local column = {}
        for id, height in pairs({[0] = 305, [1] = 178, [2] = 219, [3] = 260, [4] = 178}) do
            local bag = CreateFrame()
            bag.bag, bag.id, bag.width, bag.height = true, id, 178, height
            -- Chained like the client: an anchored bag follows the one it hangs from.
            function bag:GetTop()
                local point = self.point
                if point[1] == 'TOPRIGHT' then return point[5] end
                if point[3] == 'TOPRIGHT' then return point[2]:GetTop() + point[5] + self.height end
                if point[3] == 'BOTTOMLEFT' then return point[2]:GetTop() - point[2].height + self.height end
                return point[5] + self.height
            end
            function bag:GetRight()
                local point = self.point
                if point[1] == 'TOPRIGHT' then return point[4] end
                if point[3] == 'TOPRIGHT' then return point[2]:GetRight() end
                if point[3] == 'BOTTOMLEFT' then return point[2]:GetRight() - point[2].width + point[4] end
                return 1920 + point[4]
            end
            bag.point = {'BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', -10, 85}
            column[id] = bag
            _G['ContainerFrame' .. (id + 3)] = bag
        end
        NUM_CONTAINER_FRAMES = 7
        function UpdateContainerFrameAnchors()
            local free, previous, first = 1080 - 85
            for id = 0, 4 do
                local bag = column[id]
                if bag:IsShown() then
                    if not previous then
                        bag:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', -10, 85)
                        first = bag
                    elseif free < bag.height then
                        free = 1080 - 85
                        bag:SetPoint('BOTTOMRIGHT', first, 'BOTTOMLEFT', -11, 0)
                        first = bag
                    else
                        bag:SetPoint('BOTTOMRIGHT', previous, 'TOPRIGHT', 0, 8)
                    end
                    previous, free = bag, free - bag.height
                end
            end
        end
        local events = frames[addonFrameStart + 1]
        ForeverBagMoverDB.positions, ForeverBagMoverDB.scales = {}, {}
        events.scripts.OnEvent(events, 'BAG_UPDATE_DELAYED')
        UpdateContainerFrameAnchors()
        local function Handle(bag)
            for _, frame in ipairs(frames) do
                if frame.toggle and frame.toggle.point and frame.toggle.point[2] == bag then return frame end
            end
        end
        -- Bags 0, 1, and 3 stay in the column once bag 2 is dragged away.
        local function CheckColumn(when)
            assert(column[1]:GetTop() - column[1].height == column[0]:GetTop() + 8, when .. ': bags 0 and 1 keep their gap')
            assert(column[3]:GetTop() - column[3].height == column[1]:GetTop() + 8 + 219 + 8, when .. ': bag 3 keeps its place')
            assert(column[3]:GetTop() == 1052, when .. ': the column is only lowered as far as needed')
        end
        assert(column[3]:GetTop() == 1071, 'Blizzard puts the top bag above the limit')
        for _, case in ipairs({'never placed', 'reset', 'reset and saved'}) do
            ForeverBagMoverDB.positions = {}
            UpdateContainerFrameAnchors()
            SlashCmdList.FOREVERBAGMOVER('')
            if case ~= 'never placed' then SlashCmdList.FOREVERBAGMOVER('reset') end
            if case == 'reset and saved' then
                SlashCmdList.FOREVERBAGMOVER('done')
                UpdateContainerFrameAnchors()
                SlashCmdList.FOREVERBAGMOVER('')
            end
            local side = column[4]:GetTop()
            altDown = true
            local middle = Handle(column[2])
            middle.scripts.OnDragStart(middle)
            assert(column[3]:GetTop() - column[3].height >= column[2]:GetTop() + 8 - 0.01,
                case .. ': the top bag must not drop onto the bag below')
            CursorTo(middle, 900, 600)
            middle.scripts.OnUpdate(middle)
            middle.scripts.OnDragStop(middle)
            altDown = false
            assert(column[2]:GetRight() == 900 and column[2]:GetTop() == 600, case .. ': the dragged bag moves')
            CheckColumn(case)
            assert(column[4]:GetTop() == side, case .. ': the other column stays put')
            SlashCmdList.FOREVERBAGMOVER('cancel')
        end
        -- Resizing a bag places the column too.
        ForeverBagMoverDB.positions = {}
        UpdateContainerFrameAnchors()
        SlashCmdList.FOREVERBAGMOVER('')
        local grip = Handle(column[2]).resize
        grip.scripts.OnDragStart()
        grip.scripts.OnUpdate()
        grip.scripts.OnDragStop()
        for id = 1, 3 do
            assert(column[id]:GetTop() - column[id].height == column[id - 1]:GetTop() + 8, 'Resizing keeps the gaps')
        end
        SlashCmdList.FOREVERBAGMOVER('cancel')
        -- A column that fits is not moved.
        column[3].height = 178
        ForeverBagMoverDB.positions = {}
        UpdateContainerFrameAnchors()
        SlashCmdList.FOREVERBAGMOVER('')
        local before = column[1]:GetTop()
        local top = Handle(column[3])
        top.scripts.OnDragStart(top)
        top.scripts.OnDragStop(top)
        assert(column[1]:GetTop() == before and column[0]:GetTop() == 390, 'A column that fits stays put')
        SlashCmdList.FOREVERBAGMOVER('cancel')

        -- Typed sizes for every bag: the default stack wraps into columns with
        -- its gaps intact, and a moved layout never overlaps or leaves the screen.
        local function Rects(size)
            local rects = {}
            for id = 0, 4 do
                local bag = column[id]
                assert(bag.scale == size / 100, 'Every bag gets the size')
                rects[id + 1] = {x = bag.point[4] * bag.scale, y = bag.point[5] * bag.scale,
                    w = bag.width * bag.scale, h = bag.height * bag.scale}
            end
            for i, a in ipairs(rects) do
                assert(a.x <= 1920.01 and a.x - a.w >= -0.01 and a.y <= 1052.01 and a.y - a.h >= -0.01, 'On screen at ' .. size)
                for j = i + 1, 5 do
                    local b = rects[j]
                    assert(a.x - a.w >= b.x - 0.01 or b.x - b.w >= a.x - 0.01
                        or a.y - a.h >= b.y - 0.01 or b.y - b.h >= a.y - 0.01, 'No overlap at ' .. size)
                end
            end
            return rects
        end
        local function Size(size)
            ForeverBagMoverSizeBox:SetText(tostring(size))
            ForeverBagMoverSetSize.scripts.OnClick()
        end
        column[3].height = 260
        for _, start in ipairs({'default', 'reset'}) do
            for _, size in ipairs({50, 80, 110, 150}) do
                ForeverBagMoverDB.positions = {}
                UpdateContainerFrameAnchors()
                SlashCmdList.FOREVERBAGMOVER('')
                if start == 'reset' then SlashCmdList.FOREVERBAGMOVER('reset') end
                Size(size)
                local rects = Rects(size)
                assert(math.abs(rects[2].y - rects[2].h - rects[1].y - 8) < 0.01, 'The gap stays 8 at ' .. size)
                SlashCmdList.FOREVERBAGMOVER('cancel')
            end
        end
        -- A layout the player made keeps its shape.
        ForeverBagMoverDB.positions = {bag0 = {x = 700, y = 900}, bag1 = {x = 900, y = 900}, bag2 = {x = 700, y = 580},
            bag3 = {x = 900, y = 580}, bag4 = {x = 1100, y = 900}}
        ForeverBagMoverDB.scales = {bag1 = 60}
        SlashCmdList.FOREVERBAGMOVER('')
        for _, size in ipairs({50, 120, 100}) do
            Size(size)
            local rects = Rects(size)
            assert(math.abs(rects[1].x - rects[3].x) < 0.01 and math.abs(rects[2].x - rects[4].x) < 0.01, 'Columns stay aligned')
        end
        SlashCmdList.FOREVERBAGMOVER('cancel')
        ForeverBagMoverDB.scales = {}
        -- A ready-made layout is laid out again, unless a bag was moved since.
        SlashCmdList.FOREVERBAGMOVER('')
        ForeverBagMoverDesign.menuEntries[2].choose()
        Size(70)
        local rects = Rects(70)
        for id = 2, 5 do
            assert(math.abs(rects[id - 1].x - rects[id - 1].w - rects[id].x - 8) < 0.01, 'Bottom Row keeps its gap')
        end
        altDown = true
        Drag(Handle(column[4]), 400, 900)
        altDown = false
        Size(75)
        rects = Rects(75)
        assert(rects[5].y > 800, 'The dragged bag is not put back in the row')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        -- A backpack the player moved is not put back in the default stack.
        for id = 1, 4 do column[id]:Hide() end
        ForeverBagMoverDB.positions = {bag0 = {x = 700, y = 900}}
        SlashCmdList.FOREVERBAGMOVER('')
        Size(80)
        assert(math.abs(column[0].point[4] * 0.8 - 700) < 200 and column[0].point[5] * 0.8 > 800, 'The backpack stays near its spot')
        SlashCmdList.FOREVERBAGMOVER('cancel')
        for id = 1, 4 do column[id]:Show() end
        -- The stack keeps its gap over several sizes, Done, and a new session.
        ForeverBagMoverDB.positions = {}
        UpdateContainerFrameAnchors()
        SlashCmdList.FOREVERBAGMOVER('')
        SlashCmdList.FOREVERBAGMOVER('reset')
        for index, size in ipairs({80, 110, 90, 60}) do
            Size(size)
            local stack = Rects(size)
            assert(math.abs(stack[2].y - stack[2].h - stack[1].y - 8) < 0.01, 'The gap is still 8 at ' .. size)
            if index > 1 then
                SlashCmdList.FOREVERBAGMOVER('done')
                SlashCmdList.FOREVERBAGMOVER('')
            end
        end
        SlashCmdList.FOREVERBAGMOVER('cancel')
        ForeverBagMoverDB.scales = {}
        -- A saved layout is still recognized with a bag in the middle closed.
        ForeverBagMoverDB.positions = {}
        UpdateContainerFrameAnchors()
        SlashCmdList.FOREVERBAGMOVER('')
        ForeverBagMoverDesign.menuEntries[2].choose()
        SlashCmdList.FOREVERBAGMOVER('done')
        SlashCmdList.FOREVERBAGMOVER('')
        column[1]:Hide()
        Size(70)
        SlashCmdList.FOREVERBAGMOVER('done')
        column[1]:Show()
        local row = Rects(70)
        for id = 2, 5 do
            assert(math.abs(row[id - 1].x - row[id - 1].w - row[id].x - 8) < 0.01, 'The row keeps its gap around a closed bag')
        end
        ForeverBagMoverDB.scales = {}
        -- A bag closed from the default stack keeps its place in it.
        ForeverBagMoverDB.positions = {}
        UpdateContainerFrameAnchors()
        C_Container = {}
        for _, slots in ipairs({16, 0}) do
            C_Container.GetContainerNumSlots = function() return slots end
            ForeverBagMoverDB.positions = {}
            UpdateContainerFrameAnchors()
            SlashCmdList.FOREVERBAGMOVER('')
            column[2]:Hide()
            Size(80)
            assert((ForeverBagMoverDB.positions.bag2 == nil))
            SlashCmdList.FOREVERBAGMOVER('done')
            assert((ForeverBagMoverDB.positions.bag2 ~= nil) == (slots > 0), 'An empty bag slot takes no room')
            column[2]:Show()
            if slots > 0 then Rects(80) end
            ForeverBagMoverDB.scales = {}
        end
        C_Container = nil
        -- A closed bag the player moved elsewhere is not pulled into the stack.
        ForeverBagMoverDB.positions = {bag4 = {x = 500, y = 900}}
        column[4]:Hide()
        UpdateContainerFrameAnchors()
        SlashCmdList.FOREVERBAGMOVER('')
        Size(80)
        SlashCmdList.FOREVERBAGMOVER('done')
        local moved = ForeverBagMoverDB.positions.bag4
        assert(moved.x < 1000 and moved.y > 600, 'The closed bag keeps its own place')
        column[4]:Show()
        Rects(80)
        ForeverBagMoverDB.scales = {}
        -- Closed bags with a saved spot move with the rest.
        ForeverBagMoverDB.positions = {bag0 = {x = 700, y = 900}, bag1 = {x = 886, y = 900}, bag2 = {x = 700, y = 580},
            bag3 = {x = 886, y = 580}, bag4 = {x = 1072, y = 900}}
        for _, size in ipairs({50, 120, 130}) do
            SlashCmdList.FOREVERBAGMOVER('')
            column[1]:Hide()
            column[3]:Hide()
            Size(size)
            SlashCmdList.FOREVERBAGMOVER('done')
            column[1]:Show()
            column[3]:Show()
            Rects(size)
        end
    ''')


if __name__ == "__main__":
    main()
