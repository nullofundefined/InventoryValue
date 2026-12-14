local _, InventoryValue = ...

-- Draws a steady green border around chosen bag slots, in whichever bag windows
-- are open. It only draws; the caller decides which slots and when.
local Highlight = {}
InventoryValue.Highlight = Highlight

local COMBINED_BAGS_FRAME_NAME = "ContainerFrameCombinedBags"
local BORDER_RED = 0.2
local BORDER_GREEN = 0.9
local BORDER_BLUE = 0.2
local BORDER_ALPHA = 1
local BORDER_THICKNESS = 2

local highlightedButtons = {}
local initialized = false

-- Every bag window the client can show: the combined window, plus one window
-- per bag when the player turns combined bags off.
local function getBagFrames()
    local bagFrames = {}
    local combinedFrame = _G[COMBINED_BAGS_FRAME_NAME]
    if combinedFrame ~= nil then
        bagFrames[#bagFrames + 1] = combinedFrame
    end
    for frameIndex = 1, NUM_CONTAINER_FRAMES do
        local bagFrame = _G["ContainerFrame" .. frameIndex]
        if bagFrame ~= nil then
            bagFrames[#bagFrames + 1] = bagFrame
        end
    end
    return bagFrames
end

-- Each edge is a thin colored strip pinned to two corners of the slot.
local EDGES = {
    { firstCorner = "TOPLEFT", secondCorner = "TOPRIGHT", sizeSetter = "SetHeight" },
    { firstCorner = "BOTTOMLEFT", secondCorner = "BOTTOMRIGHT", sizeSetter = "SetHeight" },
    { firstCorner = "TOPLEFT", secondCorner = "BOTTOMLEFT", sizeSetter = "SetWidth" },
    { firstCorner = "TOPRIGHT", secondCorner = "BOTTOMRIGHT", sizeSetter = "SetWidth" },
}

local function getOrCreateBorder(itemButton)
    local border = itemButton.InventoryValueBorder
    if border ~= nil then
        return border
    end

    border = {}
    for _, edgeDefinition in ipairs(EDGES) do
        local edge = itemButton:CreateTexture(nil, "OVERLAY")
        edge:SetColorTexture(BORDER_RED, BORDER_GREEN, BORDER_BLUE, BORDER_ALPHA)
        edge:SetPoint(edgeDefinition.firstCorner, itemButton, edgeDefinition.firstCorner, 0, 0)
        edge:SetPoint(edgeDefinition.secondCorner, itemButton, edgeDefinition.secondCorner, 0, 0)
        edge[edgeDefinition.sizeSetter](edge, BORDER_THICKNESS)
        border[#border + 1] = edge
    end
    itemButton.InventoryValueBorder = border
    return border
end

local function setBorderShown(itemButton, isShown)
    for _, edge in ipairs(getOrCreateBorder(itemButton)) do
        if isShown then
            edge:Show()
        else
            edge:Hide()
        end
    end
end

function Highlight:Clear()
    for _, itemButton in ipairs(highlightedButtons) do
        setBorderShown(itemButton, false)
    end
    highlightedButtons = {}
end

local function makeSlotKey(bagId, slotIndex)
    return bagId .. ":" .. slotIndex
end

-- Borders exactly the slots of `items` (entries with `bagId` and `slotIndex`)
-- and clears every border drawn before.
function Highlight:Apply(items)
    self:Clear()

    local wantedSlots = {}
    for _, item in ipairs(items) do
        wantedSlots[makeSlotKey(item.bagId, item.slotIndex)] = true
    end

    for _, bagFrame in ipairs(getBagFrames()) do
        if bagFrame:IsShown() then
            for _, itemButton in bagFrame:EnumerateValidItems() do
                if wantedSlots[makeSlotKey(itemButton:GetBagID(), itemButton:GetID())] then
                    setBorderShown(itemButton, true)
                    highlightedButtons[#highlightedButtons + 1] = itemButton
                end
            end
        end
    end
end

-- `onBagFrameShown` is called whenever a bag window opens, because the client
-- rebuilds its item buttons then and the borders have to be drawn again.
function Highlight:Initialize(onBagFrameShown)
    if initialized then
        return
    end
    initialized = true

    for _, bagFrame in ipairs(getBagFrames()) do
        bagFrame:HookScript("OnShow", onBagFrameShown)
    end
end
