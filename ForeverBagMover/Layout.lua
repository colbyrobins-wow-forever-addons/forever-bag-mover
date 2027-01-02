-- Geometry is expressed in UIParent coordinates.
ForeverBagMoverLayout = {}

function ForeverBagMoverLayout.Translate(bags, dx, dy, width, height)
    local minX, maxX, minY, maxY = -math.huge, math.huge, -math.huge, math.huge
    for _, bag in ipairs(bags) do
        minX = math.max(minX, bag.w - bag.x)
        maxX = math.min(maxX, width - bag.x)
        minY = math.max(minY, bag.h - bag.y)
        maxY = math.min(maxY, height - bag.y)
    end
    if minX > maxX or minY > maxY then return nil end
    dx = math.max(minX, math.min(maxX, dx))
    dy = math.max(minY, math.min(maxY, dy))
    local result = {}
    for _, bag in ipairs(bags) do
        result[bag.key] = {x = bag.x + dx, y = bag.y + dy}
    end
    return result
end

-- How many pairs of bags line up by an edge.
local function Shared(bags, edge)
    local count = 0
    for i, bag in ipairs(bags) do
        for j = i + 1, #bags do
            if math.abs(edge(bag) - edge(bags[j])) <= 1 then count = count + 1 end
        end
    end
    return count
end

-- Positions for bags whose sizes change by their own `ratio`, or nil if they
-- cannot fit. Distances grow with the largest ratio, so bags that were apart
-- stay apart. Edges most bags share stay lined up, and the corner of the group
-- nearest the screen's own corner stays put.
function ForeverBagMoverLayout.Resize(bags, width, height)
    local result, resized, factor = {}, {}, 0
    if #bags == 0 then return result end
    local left, right, bottom, top = math.huge, -math.huge, math.huge, -math.huge
    for _, bag in ipairs(bags) do
        factor = math.max(factor, bag.ratio)
        left, right = math.min(left, bag.x - bag.w), math.max(right, bag.x)
        bottom, top = math.min(bottom, bag.y - bag.h), math.max(top, bag.y)
    end
    local function Left(bag) return bag.x - bag.w end
    local function Right(bag) return bag.x end
    local function Bottom(bag) return bag.y - bag.h end
    local function Top(bag) return bag.y end
    local byLeft, byBottom = Shared(bags, Left) > Shared(bags, Right), Shared(bags, Bottom) > Shared(bags, Top)
    local newLeft, newRight, newBottom, newTop = math.huge, -math.huge, math.huge, -math.huge
    for index, bag in ipairs(bags) do
        local w, h = bag.w * bag.ratio, bag.h * bag.ratio
        local x = byLeft and Left(bag) * factor + w or Right(bag) * factor
        local y = byBottom and Bottom(bag) * factor + h or Top(bag) * factor
        resized[index] = {key = bag.key, x = x, y = y, w = w, h = h}
        newLeft, newRight = math.min(newLeft, x - w), math.max(newRight, x)
        newBottom, newTop = math.min(newBottom, y - h), math.max(newTop, y)
    end
    local dx = left + right > width and right - newRight or left - newLeft
    local dy = bottom + top < height and bottom - newBottom or top - newTop
    -- Translate also keeps the group on screen as a whole.
    return ForeverBagMoverLayout.Translate(resized, dx, dy, width, height)
end

function ForeverBagMoverLayout.Arrange(bags, mode, gap, width, height)
    local columns = mode == "row" and #bags or (mode == "column" and 1 or math.ceil(math.sqrt(#bags)))
    local result = {}
    local left, top, rowHeight, column = 10, height - 10, 0, 0
    for _, bag in ipairs(bags) do
        if column == columns then
            left, top, rowHeight, column = 10, top - rowHeight - gap, 0, 0
        end
        if left + bag.w > width or top - bag.h < 0 then return nil end
        result[bag.key] = {x = left + bag.w, y = top}
        left = left + bag.w + gap
        rowHeight = math.max(rowHeight, bag.h)
        column = column + 1
    end
    return result
end

-- Ready-made layouts for separate bags, in menu order. Bags fill them in slot
-- order starting with the backpack, so missing bags leave no holes.
ForeverBagMoverLayout.Designs = {"Classic Stack", "Bottom Row", "Corner Block", "L-Shape",
    "Split Sides", "One Apart", "Center Grid"}

-- Room taken from the right screen edge by vertical action bars in the right
-- quarter of the screen. Bars are {left, right, w, h}.
function ForeverBagMoverLayout.RightBarWidth(bars, width)
    local left = width
    for _, bar in ipairs(bars) do
        if bar.h > bar.w and (bar.left + bar.right) / 2 >= width * 0.75 then left = math.min(left, bar.left) end
    end
    return width - left
end

-- Both take bags first..last and return how much room the line used.
local function RowLeftward(result, bags, first, last, right, bottom, gap)
    local tallest = 0
    for index = first, math.min(last, #bags) do
        local bag = bags[index]
        result[bag.key] = {x = right, y = bottom + bag.h}
        right = right - bag.w - gap
        tallest = math.max(tallest, bag.h)
    end
    return tallest
end

local function ColumnUpward(result, bags, first, last, edge, bottom, gap, fromRight)
    local widest = 0
    for index = first, math.min(last, #bags) do
        local bag = bags[index]
        result[bag.key] = {x = fromRight and edge or edge + bag.w, y = bottom + bag.h}
        bottom = bottom + bag.h + gap
        widest = math.max(widest, bag.w)
    end
    return widest
end

-- Like Blizzard: fill a column upward, then start another to its left.
local function StackColumns(result, bags, edge, bottom, gap, height)
    local y, widest = bottom, 0
    for _, bag in ipairs(bags) do
        if y > bottom and y + bag.h > height then
            edge, y, widest = edge - widest - gap, bottom, 0
        end
        result[bag.key] = {x = edge, y = y + bag.h}
        y = y + bag.h + gap
        widest = math.max(widest, bag.w)
    end
end

local function CenterGrid(result, bags, gap, width, height)
    local columns = math.ceil(math.sqrt(#bags))
    local rows, totalWidth, totalHeight = {}, 0, -gap
    for first = 1, #bags, columns do
        local row = {first = first, last = math.min(first + columns - 1, #bags), width = -gap, height = 0}
        for index = row.first, row.last do
            row.width = row.width + bags[index].w + gap
            row.height = math.max(row.height, bags[index].h)
        end
        table.insert(rows, row)
        totalWidth = math.max(totalWidth, row.width)
        totalHeight = totalHeight + row.height + gap
    end
    local top = (height + totalHeight) / 2
    for _, row in ipairs(rows) do
        local left = (width - totalWidth) / 2
        for index = row.first, row.last do
            local bag = bags[index]
            result[bag.key] = {x = left + bag.w, y = top}
            left = left + bag.w + gap
        end
        top = top - row.height - gap
    end
end

function ForeverBagMoverLayout.Overlaps(a, b)
    return a.x - a.w < b.x - 0.01 and b.x - b.w < a.x - 0.01
        and a.y - a.h < b.y - 0.01 and b.y - b.h < a.y - 0.01
end

-- True when a bag is on screen and overlaps none of the others.
local function IsFree(bag, others, width, height)
    if bag.x - bag.w < 0 or bag.x > width or bag.y - bag.h < 0 or bag.y > height then return false end
    for _, other in ipairs(others) do
        if ForeverBagMoverLayout.Overlaps(bag, other) then return false end
    end
    return true
end

local function Fits(result, bags, width, height)
    local placed = {}
    for _, bag in ipairs(bags) do
        local rect = {x = result[bag.key].x, y = result[bag.key].y, w = bag.w, h = bag.h}
        if not IsFree(rect, placed, width, height) then return false end
        table.insert(placed, rect)
    end
    return true
end

-- `right` and `bottom` are the margins that clear the action bars. Returns nil
-- when the layout does not fit.
function ForeverBagMoverLayout.Design(bags, name, gap, width, height, right, bottom)
    if #bags == 0 then return {} end
    local result, edge = {}, width - right
    -- The first half goes on the right; the key ring always goes last.
    local count = #bags
    if bags[count].key == "keyring" then count = count - 1 end
    local half = math.ceil(count / 2)
    if name == "Classic Stack" or (name == "One Apart" and count < 2) then
        StackColumns(result, bags, edge, bottom, gap, height)
    elseif name == "One Apart" then
        -- The last bag slot is the one kept apart, at the bottom left.
        local others = {}
        for index, bag in ipairs(bags) do
            if index ~= count then table.insert(others, bag) end
        end
        StackColumns(result, others, edge, bottom, gap, height)
        ColumnUpward(result, bags, count, count, 10, bottom, gap, false)
    elseif name == "Bottom Row" then
        RowLeftward(result, bags, 1, #bags, edge, bottom, gap)
    elseif name == "Corner Block" then
        for first = 1, #bags, 3 do
            bottom = bottom + RowLeftward(result, bags, first, first + 2, edge, bottom, gap) + gap
        end
    elseif name == "L-Shape" then
        local widest = ColumnUpward(result, bags, 1, half, edge, bottom, gap, true)
        RowLeftward(result, bags, half + 1, #bags, edge - widest - gap, bottom, gap)
    elseif name == "Split Sides" then
        ColumnUpward(result, bags, 1, half, edge, bottom, gap, true)
        ColumnUpward(result, bags, half + 1, #bags, 10, bottom, gap, false)
    elseif name == "Center Grid" then
        CenterGrid(result, bags, gap, width, height)
    else
        return nil
    end
    return Fits(result, bags, width, height) and result or nil
end

function ForeverBagMoverLayout.Snap(bag, others, width, height, gap)
    local xs = {{value = bag.w, guide = 0}, {value = width, guide = width}}
    local ys = {{value = bag.h, guide = 0}, {value = height, guide = height}}
    for _, other in ipairs(others) do
        if other.key ~= bag.key then
            for _, target in ipairs({
                {other.x, other.x}, {other.x - other.w + bag.w, other.x - other.w},
                {other.x + gap + bag.w, other.x}, {other.x - other.w - gap, other.x - other.w},
            }) do table.insert(xs, {value = target[1], guide = target[2]}) end
            for _, target in ipairs({
                {other.y, other.y}, {other.y - other.h + bag.h, other.y - other.h},
                {other.y + gap + bag.h, other.y}, {other.y - other.h - gap, other.y - other.h},
            }) do table.insert(ys, {value = target[1], guide = target[2]}) end
        end
    end
    local function Nearest(value, targets, minimum, maximum)
        local distance, snapped, guide = 11, value, nil
        for _, target in ipairs(targets) do
            local delta = math.abs(value - target.value)
            if delta < distance and target.value >= minimum and target.value <= maximum then
                distance, snapped, guide = delta, target.value, target.guide
            end
        end
        return math.max(minimum, math.min(maximum, snapped)), guide
    end
    local x, gx = Nearest(bag.x, xs, bag.w, width)
    local y, gy = Nearest(bag.y, ys, bag.h, height)
    return x, y, gx, gy
end

-- Glue: a bag touching the combined bag keeps its offset from the nearest
-- combined-bag edges, so it follows that bag through moves, resizes, and
-- reloads. Bags are {x = right, y = top, w, h} in UIParent coordinates.
local function Finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- True when the rectangles share an edge (gap up to `tolerance`) or overlap;
-- corner-only contact does not count.
function ForeverBagMoverLayout.Touching(a, b, tolerance)
    local gapX = math.max(a.x - a.w - b.x, b.x - b.w - a.x)
    local gapY = math.max(a.y - a.h - b.y, b.y - b.h - a.y)
    return gapX <= tolerance and gapY <= tolerance and (gapX < 0 or gapY < 0)
end

function ForeverBagMoverLayout.ValidGlue(glue)
    return type(glue) == "table" and (glue.h == "left" or glue.h == "right")
        and (glue.v == "top" or glue.v == "bottom") and Finite(glue.dx) and Finite(glue.dy)
end

local function Reference(glue, anchor)
    return glue.h == "left" and anchor.x - anchor.w or anchor.x,
        glue.v == "bottom" and anchor.y - anchor.h or anchor.y
end

function ForeverBagMoverLayout.Glue(bag, anchor, tolerance)
    if not ForeverBagMoverLayout.Touching(bag, anchor, tolerance) then return nil end
    local left, anchorLeft = bag.x - bag.w, anchor.x - anchor.w
    local bottom, anchorBottom = bag.y - bag.h, anchor.y - anchor.h
    local h, v
    if bag.x <= anchorLeft + tolerance then h = "left"
    elseif left >= anchor.x - tolerance then h = "right"
    else h = math.abs(left - anchorLeft) < math.abs(bag.x - anchor.x) and "left" or "right" end
    if bag.y <= anchorBottom + tolerance then v = "bottom"
    elseif bottom >= anchor.y - tolerance then v = "top"
    else v = math.abs(bottom - anchorBottom) < math.abs(bag.y - anchor.y) and "bottom" or "top" end
    local glue = {h = h, v = v}
    local refX, refY = Reference(glue, anchor)
    glue.dx, glue.dy = bag.x - refX, bag.y - refY
    return glue
end

function ForeverBagMoverLayout.GluedPosition(glue, anchor)
    local refX, refY = Reference(glue, anchor)
    return refX + glue.dx, refY + glue.dy
end

-- Where a w by h bag sits by default beside the combined bag, the first of the
-- `taken` bags: the first free spot to the left of them with the bottoms level,
-- like Blizzard, then to the right, above, and below.
function ForeverBagMoverLayout.Beside(w, h, taken, width, height)
    local gap = 11
    local spots = {
        function(bag) return bag.x - bag.w - gap, bag.y - bag.h + h end,
        function(bag) return bag.x + gap + w, bag.y - bag.h + h end,
        function(bag) return bag.x, bag.y + gap + h end,
        function(bag) return bag.x, bag.y - bag.h - gap end,
    }
    for _, spot in ipairs(spots) do
        for _, bag in ipairs(taken) do
            local x, y = spot(bag)
            if IsFree({x = x, y = y, w = w, h = h}, taken, width, height) then return x, y end
        end
    end
    return spots[1](taken[1])
end

-- Bags shown next to the combined bag have their own keys, so each bag style
-- keeps its own layout. Older data used one key for both; a glued bag was laid
-- out for the combined bag, so give that style its own copy.
ForeverBagMoverLayout.CombinedPrefix = "combined-"

function ForeverBagMoverLayout.SplitStyles(positions)
    local glued = {}
    for key, position in pairs(positions) do
        if type(position) == "table" and position.glue and key:sub(1, 8) ~= "combined" then
            table.insert(glued, key)
        end
    end
    for _, key in ipairs(glued) do
        local position, combinedKey = positions[key], ForeverBagMoverLayout.CombinedPrefix .. key
        positions[combinedKey] = positions[combinedKey] or {x = position.x, y = position.y, glue = position.glue}
        position.glue = nil
    end
end

-- Sizes were shared the same way. Without glue to tell the styles apart, both
-- keep the old size. Run once: a missing size later means the default one.
function ForeverBagMoverLayout.SplitScales(scales)
    local copies = {}
    for key, value in pairs(scales) do
        if key ~= "bag0" and key:sub(1, 8) ~= "combined" then
            copies[ForeverBagMoverLayout.CombinedPrefix .. key] = value
        end
    end
    for key, value in pairs(copies) do scales[key] = scales[key] or value end
end

-- Minimap launcher: angles are degrees counterclockwise from east, in [0, 360).
ForeverBagMoverLayout.DefaultMinimapAngle = 225

function ForeverBagMoverLayout.MinimapAngle(dx, dy)
    if dx == 0 and dy == 0 then return ForeverBagMoverLayout.DefaultMinimapAngle end
    return math.deg(math.atan2(dy, dx)) % 360
end

function ForeverBagMoverLayout.ValidMinimapAngle(angle)
    if type(angle) ~= "number" or angle ~= angle or angle < 0 or angle >= 360 then
        return ForeverBagMoverLayout.DefaultMinimapAngle
    end
    return angle
end

function ForeverBagMoverLayout.MinimapOffset(angle, radius)
    local radians = math.rad(angle)
    return math.cos(radians) * radius, math.sin(radians) * radius
end
