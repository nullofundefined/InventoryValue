local _, InventoryValue = ...

-- Marks chosen bag slots in whichever bag windows are open, with a small icon on
-- the top right corner of the slot. It only draws; the caller decides which
-- slots, which icon and when.
local Highlight = {}
InventoryValue.Highlight = Highlight

local COMBINED_BAGS_FRAME_NAME = "ContainerFrameCombinedBags"

-- The game's banker symbol for "sell to the vendor", and its auctioneer symbol
-- for "worth much more at the auction house".
Highlight.ICON_TEXTURES = {
    vendor = "Interface\\Minimap\\Tracking\\Banker",
    auction = "Interface\\Minimap\\Tracking\\Auctioneer",
}
local ICON_SIZE = 18
-- A dark square under the icon keeps it readable on any item picture.
local BACKING_PADDING = 1
local BACKING_SIZE = ICON_SIZE + 2 * BACKING_PADDING
local BACKING_ALPHA = 0.75
local SLOT_INSET = 1
local BACKING_DRAW_SUBLEVEL = 6
local ICON_DRAW_SUBLEVEL = 7

local markedButtons = {}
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

-- The icon and the dark square under it, made once for each slot button.
local function getOrCreateMarkPictures(itemButton)
    local pictures = itemButton.InventoryValueMark
    if pictures ~= nil then
        return pictures
    end

    local backing = itemButton:CreateTexture(nil, "OVERLAY", nil, BACKING_DRAW_SUBLEVEL)
    backing:SetColorTexture(0, 0, 0, BACKING_ALPHA)
    backing:SetSize(BACKING_SIZE, BACKING_SIZE)
    backing:SetPoint("TOPRIGHT", itemButton, "TOPRIGHT", -SLOT_INSET, -SLOT_INSET)

    local icon = itemButton:CreateTexture(nil, "OVERLAY", nil, ICON_DRAW_SUBLEVEL)
    icon:SetSize(ICON_SIZE, ICON_SIZE)
    icon:SetPoint("CENTER", backing, "CENTER", 0, 0)

    pictures = { backing = backing, icon = icon }
    itemButton.InventoryValueMark = pictures
    return pictures
end

local function showMark(itemButton, mark)
    local pictures = getOrCreateMarkPictures(itemButton)
    pictures.icon:SetTexture(Highlight.ICON_TEXTURES[mark.icon])
    pictures.backing:Show()
    pictures.icon:Show()
end

function Highlight:Clear()
    for _, itemButton in ipairs(markedButtons) do
        local pictures = itemButton.InventoryValueMark
        pictures.backing:Hide()
        pictures.icon:Hide()
    end
    markedButtons = {}
end

local function makeSlotKey(bagId, slotIndex)
    return bagId .. ":" .. slotIndex
end

-- Marks exactly the slots in `marks` (entries with `bagId`, `slotIndex` and
-- `icon`) and clears every mark drawn before.
function Highlight:Apply(marks)
    self:Clear()

    local wantedMarks = {}
    for _, mark in ipairs(marks) do
        wantedMarks[makeSlotKey(mark.bagId, mark.slotIndex)] = mark
    end

    for _, bagFrame in ipairs(getBagFrames()) do
        if bagFrame:IsShown() then
            for _, itemButton in bagFrame:EnumerateValidItems() do
                local mark = wantedMarks[makeSlotKey(itemButton:GetBagID(), itemButton:GetID())]
                if mark ~= nil then
                    showMark(itemButton, mark)
                    markedButtons[#markedButtons + 1] = itemButton
                end
            end
        end
    end
end

-- `onBagFrameShown` is called whenever a bag window opens, because the client
-- rebuilds its item buttons then and the marks have to be drawn again.
function Highlight:Initialize(onBagFrameShown)
    if initialized then
        return
    end
    initialized = true

    for _, bagFrame in ipairs(getBagFrames()) do
        bagFrame:HookScript("OnShow", onBagFrameShown)
    end
end
