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
local GLOW_DRAW_SUBLEVEL = 5
local BACKING_DRAW_SUBLEVEL = 6
local ICON_DRAW_SUBLEVEL = 7

-- A soft glow inside the slot edge, in a color no item quality uses. It is a
-- stack of thin rings, and each ring further in is fainter than the one before,
-- so the light seems to fade toward the middle of the slot. `innerOffset` and
-- `outerOffset` are pixels from the slot edge.
local GLOW_RED, GLOW_GREEN, GLOW_BLUE = 0.2, 0.9, 1
local GLOW_RINGS = {
    { innerOffset = 0, outerOffset = 2, alpha = 0.9 },
    { innerOffset = 2, outerOffset = 4, alpha = 0.5 },
    { innerOffset = 4, outerOffset = 6, alpha = 0.25 },
    { innerOffset = 6, outerOffset = 8, alpha = 0.1 },
}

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

-- The four strips of one ring. The top and bottom strips run the full width
-- of the ring; the side strips fit between them, so no strip overlaps another.
local function createGlowRing(itemButton, ring)
    local inner, outer = ring.innerOffset, ring.outerOffset
    local thickness = outer - inner
    local strips = {}
    for stripIndex = 1, 4 do
        local strip = itemButton:CreateTexture(nil, "OVERLAY", nil, GLOW_DRAW_SUBLEVEL)
        strip:SetColorTexture(GLOW_RED, GLOW_GREEN, GLOW_BLUE, ring.alpha)
        strips[stripIndex] = strip
    end
    local top, bottom, left, right = strips[1], strips[2], strips[3], strips[4]

    top:SetPoint("TOPLEFT", itemButton, "TOPLEFT", inner, -inner)
    top:SetPoint("TOPRIGHT", itemButton, "TOPRIGHT", -inner, -inner)
    top:SetHeight(thickness)
    bottom:SetPoint("BOTTOMLEFT", itemButton, "BOTTOMLEFT", inner, inner)
    bottom:SetPoint("BOTTOMRIGHT", itemButton, "BOTTOMRIGHT", -inner, inner)
    bottom:SetHeight(thickness)
    left:SetPoint("TOPLEFT", itemButton, "TOPLEFT", inner, -outer)
    left:SetPoint("BOTTOMLEFT", itemButton, "BOTTOMLEFT", inner, outer)
    left:SetWidth(thickness)
    right:SetPoint("TOPRIGHT", itemButton, "TOPRIGHT", -inner, -outer)
    right:SetPoint("BOTTOMRIGHT", itemButton, "BOTTOMRIGHT", -inner, outer)
    right:SetWidth(thickness)
    return strips
end

-- The icon, the dark square under it and the glow, made once for each slot button.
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

    local glowStrips = {}
    for _, ring in ipairs(GLOW_RINGS) do
        for _, strip in ipairs(createGlowRing(itemButton, ring)) do
            glowStrips[#glowStrips + 1] = strip
        end
    end

    pictures = { backing = backing, icon = icon, glowStrips = glowStrips }
    itemButton.InventoryValueMark = pictures
    return pictures
end

local function showMark(itemButton, mark)
    local pictures = getOrCreateMarkPictures(itemButton)
    pictures.icon:SetTexture(Highlight.ICON_TEXTURES[mark.icon])
    pictures.backing:Show()
    pictures.icon:Show()
    for _, strip in ipairs(pictures.glowStrips) do
        strip:Show()
    end
end

function Highlight:Clear()
    for _, itemButton in ipairs(markedButtons) do
        local pictures = itemButton.InventoryValueMark
        pictures.backing:Hide()
        pictures.icon:Hide()
        for _, strip in ipairs(pictures.glowStrips) do
            strip:Hide()
        end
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
