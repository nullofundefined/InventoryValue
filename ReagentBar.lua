local _, InventoryValue = ...

-- The reagent bag's own value, in a bar at the bottom of that bag's window.
-- The window has no money bar of its own, so the addon draws one with the same
-- art as the money bar of the main bags, in room made by BagWindowRoom.
local ReagentBar = {}
InventoryValue.ReagentBar = ReagentBar

-- Sizes as measured on the money bar of the main bags. The middle piece
-- stretches between the two ends, so it takes its height from them.
local BAR_HEIGHT = 17
local END_WIDTH = 8
local TEXT_INSET = 8
-- Distances from the window edges, matching where the client puts the slots.
local LEFT_INSET = 8
local RIGHT_INSET = 7
local BOTTOM_INSET = 8
local TOOLTIP_TITLE = "Reagent bag vendor value"
local TOOLTIP_AUCTION_NOTE = "The bar shows the largest unit only."

local lastScan = nil

local function createBarArt(bar)
    local leftArt = bar:CreateTexture(nil, "BACKGROUND")
    leftArt:SetAtlas("common-coinbox-left")
    leftArt:SetSize(END_WIDTH, BAR_HEIGHT)
    leftArt:SetPoint("LEFT", bar, "LEFT", 0, 0)

    local rightArt = bar:CreateTexture(nil, "BACKGROUND")
    rightArt:SetAtlas("common-coinbox-right")
    rightArt:SetSize(END_WIDTH, BAR_HEIGHT)
    rightArt:SetPoint("RIGHT", bar, "RIGHT", 0, 0)

    local centerArt = bar:CreateTexture(nil, "BACKGROUND")
    centerArt:SetAtlas("_common-coinbox-center")
    centerArt:SetPoint("TOPLEFT", leftArt, "TOPRIGHT", 0, 0)
    centerArt:SetPoint("BOTTOMRIGHT", rightArt, "BOTTOMLEFT", 0, 0)
end

local function createBar(bagWindow)
    local bar = CreateFrame("Button", nil, bagWindow)
    bar:SetHeight(BAR_HEIGHT)
    bar:SetPoint("BOTTOMLEFT", bagWindow, "BOTTOMLEFT", LEFT_INSET, BOTTOM_INSET)
    bar:SetPoint("BOTTOMRIGHT", bagWindow, "BOTTOMRIGHT", -RIGHT_INSET, BOTTOM_INSET)
    createBarArt(bar)

    local label = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("LEFT", bar, "LEFT", TEXT_INSET, 0)
    label:SetJustifyH("LEFT")
    bar.label = label

    local auctionLabel = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    auctionLabel:SetPoint("RIGHT", bar, "RIGHT", -TEXT_INSET, 0)
    auctionLabel:SetJustifyH("RIGHT")
    bar.auctionLabel = auctionLabel

    bar:SetScript("OnEnter", function(self)
        InventoryValue.UI:ShowTooltip(self, TOOLTIP_TITLE, lastScan, TOOLTIP_AUCTION_NOTE)
    end)
    bar:SetScript("OnClick", function()
        InventoryValue.Options:Open()
    end)
    bar:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return bar
end

local function showsReagentBag(bagWindow)
    return bagWindow:GetID() == InventoryValue.Valuation.REAGENT_BAG_ID
end

local function needsRoom(bagWindow)
    return showsReagentBag(bagWindow) and InventoryValue.settings.showLabel
end

local function updateWindowRoom(bagWindow)
    InventoryValue.BagWindowRoom:SetWindow(bagWindow, needsRoom(bagWindow))
end

local function updateSlotRoom(bagWindow)
    InventoryValue.BagWindowRoom:SetSlots(bagWindow, needsRoom(bagWindow))
end

local function createBarOnWindow(bagWindow)
    bagWindow.InventoryValueReagentBar = createBar(bagWindow)
    -- The client lays the window out again at times of its own choosing, which
    -- undoes the room; put it back straight after.
    hooksecurefunc(bagWindow, "UpdateFrameSize", updateWindowRoom)
    hooksecurefunc(bagWindow, "UpdateItemLayout", updateSlotRoom)
end

-- The client decides which window shows which bag each time a bag opens, so
-- every window is checked: the bar appears on the one that shows the reagent
-- bag and is hidden on any other window that had it before.
function ReagentBar:Update(scan)
    lastScan = scan
    -- The bar is narrow: the vendor total leaves out the copper, and the
    -- auction total shows its largest unit only.
    local labelText = InventoryValue.Money:FormatWithIconsNoCopper(scan.totalCopper)
    local auctionText = ""
    if scan.auctionCopper ~= nil then
        auctionText = InventoryValue.UI:GetAuctionSymbol()
            .. InventoryValue.Money:FormatLargestUnitWithIcons(scan.auctionCopper)
    end

    for frameIndex = 1, NUM_CONTAINER_FRAMES do
        local bagWindow = _G["ContainerFrame" .. frameIndex]
        if bagWindow ~= nil then
            if showsReagentBag(bagWindow) and bagWindow.InventoryValueReagentBar == nil then
                createBarOnWindow(bagWindow)
            end

            local bar = bagWindow.InventoryValueReagentBar
            if bar ~= nil then
                bar.label:SetText(labelText)
                bar.auctionLabel:SetText(auctionText)
                if showsReagentBag(bagWindow) and InventoryValue.settings.showLabel then
                    bar:Show()
                else
                    bar:Hide()
                end
                -- A closed window is laid out again when it opens, and the
                -- hooks above make the room then.
                if bagWindow:IsShown() then
                    updateWindowRoom(bagWindow)
                    updateSlotRoom(bagWindow)
                end
            end
        end
    end
end
