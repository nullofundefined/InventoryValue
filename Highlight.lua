local _, InventoryValue = ...

-- Marks chosen bag slots in whichever bag windows are open: a steady green glow
-- around the slot, and a small gold coin on its top right corner. It only
-- draws; the caller decides which slots, which marks and when.
local Highlight = {}
InventoryValue.Highlight = Highlight

local COMBINED_BAGS_FRAME_NAME = "ContainerFrameCombinedBags"
local GLOW_RED = 0.1
local GLOW_GREEN = 1
local GLOW_BLUE = 0.2

local COIN_TEXTURE = "Interface\\MoneyFrame\\UI-GoldIcon"
local COIN_SIZE = 14
local COIN_INSET = 2
local COIN_DRAW_SUBLEVEL = 7

-- The glow is a stack of thin rings around the slot. Each ring runs from
-- `innerOffset` to `outerOffset` pixels away from the slot edge (negative means
-- inside the slot), and each ring outside the slot is fainter than the one
-- before, so the light seems to fade out.
local GLOW_RINGS = {
    { innerOffset = -2, outerOffset = 0, alpha = 1 },
    { innerOffset = 0, outerOffset = 2, alpha = 0.6 },
    { innerOffset = 2, outerOffset = 4, alpha = 0.35 },
    { innerOffset = 4, outerOffset = 6, alpha = 0.15 },
}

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

-- One ring is four strips. The top and bottom strips span the corners; the left
-- and right strips fit between them, so no corner is drawn twice.
local function createRingStrips(itemButton, ring)
    local inner = ring.innerOffset
    local outer = ring.outerOffset
    local anchors = {
        { "BOTTOMLEFT", "TOPLEFT", -outer, inner, "TOPRIGHT", "TOPRIGHT", outer, outer },
        { "TOPLEFT", "BOTTOMLEFT", -outer, -inner, "BOTTOMRIGHT", "BOTTOMRIGHT", outer, -outer },
        { "TOPLEFT", "TOPLEFT", -outer, inner, "BOTTOMRIGHT", "BOTTOMLEFT", -inner, -inner },
        { "TOPLEFT", "TOPRIGHT", inner, inner, "BOTTOMRIGHT", "BOTTOMRIGHT", outer, -inner },
    }

    local strips = {}
    for _, anchor in ipairs(anchors) do
        local strip = itemButton:CreateTexture(nil, "OVERLAY")
        strip:SetColorTexture(GLOW_RED, GLOW_GREEN, GLOW_BLUE, ring.alpha)
        strip:SetPoint(anchor[1], itemButton, anchor[2], anchor[3], anchor[4])
        strip:SetPoint(anchor[5], itemButton, anchor[6], anchor[7], anchor[8])
        strips[#strips + 1] = strip
    end
    return strips
end

local function getOrCreateBorder(itemButton)
    local border = itemButton.InventoryValueBorder
    if border ~= nil then
        return border
    end

    border = {}
    for _, ring in ipairs(GLOW_RINGS) do
        for _, strip in ipairs(createRingStrips(itemButton, ring)) do
            border[#border + 1] = strip
        end
    end
    itemButton.InventoryValueBorder = border
    return border
end

local function getOrCreateCoin(itemButton)
    local coin = itemButton.InventoryValueCoin
    if coin ~= nil then
        return coin
    end

    coin = itemButton:CreateTexture(nil, "OVERLAY", nil, COIN_DRAW_SUBLEVEL)
    coin:SetTexture(COIN_TEXTURE)
    coin:SetSize(COIN_SIZE, COIN_SIZE)
    coin:SetPoint("TOPRIGHT", itemButton, "TOPRIGHT", -COIN_INSET, -COIN_INSET)
    itemButton.InventoryValueCoin = coin
    return coin
end

local function showMarks(itemButton, showGlow, showCoin)
    if showGlow then
        for _, edge in ipairs(getOrCreateBorder(itemButton)) do
            edge:Show()
        end
    end
    if showCoin then
        getOrCreateCoin(itemButton):Show()
    end
end

-- Hides what was drawn, without creating anything that was never drawn.
local function hideMarks(itemButton)
    for _, edge in ipairs(itemButton.InventoryValueBorder or {}) do
        edge:Hide()
    end
    if itemButton.InventoryValueCoin ~= nil then
        itemButton.InventoryValueCoin:Hide()
    end
end

function Highlight:Clear()
    for _, itemButton in ipairs(highlightedButtons) do
        hideMarks(itemButton)
    end
    highlightedButtons = {}
end

local function makeSlotKey(bagId, slotIndex)
    return bagId .. ":" .. slotIndex
end

-- Marks exactly the slots of `items` (entries with `bagId` and `slotIndex`) and
-- clears every mark drawn before. `showGlow` and `showCoin` choose the marks.
function Highlight:Apply(items, showGlow, showCoin)
    self:Clear()

    local wantedSlots = {}
    for _, item in ipairs(items) do
        wantedSlots[makeSlotKey(item.bagId, item.slotIndex)] = true
    end

    for _, bagFrame in ipairs(getBagFrames()) do
        if bagFrame:IsShown() then
            for _, itemButton in bagFrame:EnumerateValidItems() do
                if wantedSlots[makeSlotKey(itemButton:GetBagID(), itemButton:GetID())] then
                    showMarks(itemButton, showGlow, showCoin)
                    highlightedButtons[#highlightedButtons + 1] = itemButton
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
