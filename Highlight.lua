local _, InventoryValue = ...

local Highlight = {}
InventoryValue.Highlight = Highlight

local COMBINED_BAGS_FRAME_NAME = "ContainerFrameCombinedBags"
local GLOW_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border"
local GLOW_SIZE_RATIO = 1.8
local PULSE_SECONDS = 0.7
local PULSE_LOW_ALPHA = 0.3

local glowedButtons = {}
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

local function getOrCreateGlow(itemButton)
    local glow = itemButton.InventoryValueGlow
    if glow ~= nil then
        return glow
    end

    glow = itemButton:CreateTexture(nil, "OVERLAY")
    glow:SetTexture(GLOW_TEXTURE)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.25, 0.1)
    glow:SetPoint("CENTER", itemButton, "CENTER", 0, 0)
    glow:SetSize(itemButton:GetWidth() * GLOW_SIZE_RATIO, itemButton:GetHeight() * GLOW_SIZE_RATIO)

    local pulse = glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(PULSE_LOW_ALPHA)
    fade:SetDuration(PULSE_SECONDS)
    glow.pulse = pulse

    itemButton.InventoryValueGlow = glow
    return glow
end

local function showGlow(itemButton)
    local glow = getOrCreateGlow(itemButton)
    glow:Show()
    glow.pulse:Play()
    glowedButtons[#glowedButtons + 1] = itemButton
end

function Highlight:Clear()
    for _, itemButton in ipairs(glowedButtons) do
        local glow = itemButton.InventoryValueGlow
        glow.pulse:Stop()
        glow:Hide()
    end
    glowedButtons = {}
end

-- Glows the item slot holding `item` (an entry of a bag scan with `bagId` and
-- `slotIndex`) in whichever open bag window shows it. Pass nil to clear.
function Highlight:Apply(item)
    self:Clear()
    if item == nil then
        return
    end

    for _, bagFrame in ipairs(getBagFrames()) do
        if bagFrame:IsShown() and type(bagFrame.EnumerateValidItems) == "function" then
            for _, itemButton in bagFrame:EnumerateValidItems() do
                if itemButton:GetBagID() == item.bagId and itemButton:GetID() == item.slotIndex then
                    showGlow(itemButton)
                end
            end
        end
    end
end

-- `onBagFramesShown` is called whenever a bag window opens, because the client
-- rebuilds its item buttons then and the glow has to be applied again.
function Highlight:Initialize(onBagFramesShown)
    if initialized then
        return
    end
    initialized = true

    local combinedFrame = _G[COMBINED_BAGS_FRAME_NAME]
    if combinedFrame == nil or type(combinedFrame.EnumerateValidItems) ~= "function" then
        print("InventoryValue: this client's bag windows cannot list their item buttons; "
            .. "the lowest-value highlight is disabled.")
        return
    end

    for _, bagFrame in ipairs(getBagFrames()) do
        bagFrame:HookScript("OnShow", onBagFramesShown)
    end
end
