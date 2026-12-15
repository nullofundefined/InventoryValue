local _, InventoryValue = ...

-- Makes empty space at the bottom of a bag window, or gives it back. The client
-- hangs every slot button from the window's bottom right corner, so a taller
-- window alone adds its space above the slots: the buttons have to move up too.
local BagWindowRoom = {}
InventoryValue.BagWindowRoom = BagWindowRoom

local ROOM_HEIGHT = 20
-- The client hands positions back with small rounding differences.
local TOLERANCE = 0.5

-- `shiftedValue` is what this module last set. A value that still matches it
-- already has the room; any other value was freshly set by the client.
local function getShiftedState(currentValue, shiftedValue)
    return shiftedValue ~= nil and math.abs(currentValue - shiftedValue) < TOLERANCE
end

local function setWindowRoom(bagWindow, hasRoom)
    local height = bagWindow:GetHeight()
    local isShifted = getShiftedState(height, bagWindow.InventoryValueHeight)
    if hasRoom and not isShifted then
        bagWindow.InventoryValueHeight = height + ROOM_HEIGHT
        bagWindow:SetHeight(bagWindow.InventoryValueHeight)
    elseif not hasRoom and isShifted then
        bagWindow.InventoryValueHeight = nil
        bagWindow:SetHeight(height - ROOM_HEIGHT)
    end
end

local function setButtonRoom(itemButton, hasRoom)
    local point, relativeTo, relativePoint, offsetX, offsetY = itemButton:GetPoint(1)
    local isShifted = getShiftedState(offsetY, itemButton.InventoryValueOffsetY)
    if hasRoom and not isShifted then
        itemButton.InventoryValueOffsetY = offsetY + ROOM_HEIGHT
        itemButton:SetPoint(point, relativeTo, relativePoint, offsetX, itemButton.InventoryValueOffsetY)
    elseif not hasRoom and isShifted then
        itemButton.InventoryValueOffsetY = nil
        itemButton:SetPoint(point, relativeTo, relativePoint, offsetX, offsetY - ROOM_HEIGHT)
    end
end

-- Safe to call any number of times.
function BagWindowRoom:Set(bagWindow, hasRoom)
    setWindowRoom(bagWindow, hasRoom)
    for _, itemButton in bagWindow:EnumerateValidItems() do
        setButtonRoom(itemButton, hasRoom)
    end
end
