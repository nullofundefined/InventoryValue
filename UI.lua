local _, InventoryValue = ...

local UI = {}
InventoryValue.UI = UI

-- Frames that show the player's money at the bottom of a bag window. The
-- combined window is the default; the backpack frame is used when the player
-- turns combined bags off.
local CONTAINER_FRAME_NAMES = {
    "ContainerFrameCombinedBags",
    "ContainerFrame1",
}

local valueButtons = {}
local initialized = false

-- The money display is a child of the bag frame. Its global name differs
-- between client builds, so look it up by name, then by field, then by child.
local function findMoneyFrame(containerFrame)
    local frameName = containerFrame:GetName()
    if frameName then
        local globalMoneyFrame = _G[frameName .. "MoneyFrame"]
        if globalMoneyFrame then
            return globalMoneyFrame
        end
    end
    if containerFrame.MoneyFrame then
        return containerFrame.MoneyFrame
    end
    for _, childFrame in ipairs({ containerFrame:GetChildren() }) do
        local childName = childFrame:GetName()
        if childName and childName:find("MoneyFrame", 1, true) then
            return childFrame
        end
    end
    return nil
end

local function createValueButton(containerFrame, moneyFrame)
    local button = CreateFrame("Button", nil, containerFrame)
    button:SetWidth(330)
    button:SetHeight(14)
    -- The money frame spans the whole footer bar, with the coins drawn at its
    -- right end. Sit inside the bar's empty left side, above the bar itself.
    button:SetPoint("LEFT", moneyFrame, "LEFT", 8, 0)
    button:SetFrameLevel(moneyFrame:GetFrameLevel() + 1)

    local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("LEFT", button, "LEFT", 0, 0)
    label:SetJustifyH("LEFT")
    button.label = label

    button:SetScript("OnEnter", function(self)
        UI:ShowTooltip(self, "Bag vendor value", UI.lastScan)
    end)
    button:SetScript("OnClick", function()
        InventoryValue.Options:Open()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return button
end

-- The auction symbol, with a space after it, to put in front of an auction total.
function UI:GetAuctionSymbol()
    return "|T" .. InventoryValue.Highlight.ICON_TEXTURES.auction .. ":12:12:0:0|t "
end

-- The auction total with the auction symbol in front of it.
function UI:FormatAuctionTotal(copper)
    return self:GetAuctionSymbol() .. InventoryValue.Money:FormatWithIcons(copper)
end

-- `auctionNote` is an extra gray line for a bar that shortens its auction total.
local function addAuctionLines(scan, auctionNote)
    if not InventoryValue.AuctionPrices:IsEnabled() then
        return
    end
    if scan.auctionCopper == nil then
        GameTooltip:AddLine("No auction prices: the chosen addon is not installed", 1, 0.4, 0.4)
        return
    end
    GameTooltip:AddLine(string.format("Auction house (%s), estimate", scan.auctionSourceName))
    GameTooltip:AddLine(UI:GetAuctionSymbol() .. InventoryValue.Money:FormatShort(scan.auctionCopper), 1, 1, 1)
    if auctionNote ~= nil then
        GameTooltip:AddLine(auctionNote, 0.8, 0.8, 0.8)
    end
    if scan.auctionUnpricedCount > 0 then
        GameTooltip:AddLine(string.format("%d stacks with no auction price", scan.auctionUnpricedCount), 0.8, 0.8, 0.8)
    end
end

-- `scan` is the result for the bags the hovered bar stands for. `auctionNote`
-- (optional) is added under the auction amount.
function UI:ShowTooltip(ownerFrame, title, scan, auctionNote)
    if scan == nil then
        return
    end

    GameTooltip:SetOwner(ownerFrame, "ANCHOR_RIGHT")
    GameTooltip:AddLine(title)
    GameTooltip:AddLine(InventoryValue.Money:FormatShort(scan.totalCopper), 1, 1, 1)
    GameTooltip:AddLine(string.format("%d sellable stacks", #scan.items), 0.8, 0.8, 0.8)
    if scan.noVendorValueCount > 0 then
        GameTooltip:AddLine(string.format("%d stacks with no vendor value", scan.noVendorValueCount), 0.8, 0.8, 0.8)
    end
    if #scan.unknownLinks > 0 then
        GameTooltip:AddLine(string.format("%d items still loading", #scan.unknownLinks), 0.8, 0.8, 0.8)
    end
    if scan.excludedCount > 0 then
        GameTooltip:AddLine(string.format("%d stacks left out of the total", scan.excludedCount), 0.8, 0.8, 0.8)
    end
    addAuctionLines(scan, auctionNote)
    GameTooltip:AddLine("Click to choose what counts", 0.5, 0.8, 1)
    GameTooltip:Show()
end

function UI:SetLabelVisible(isVisible)
    for _, button in pairs(valueButtons) do
        if isVisible then
            button:Show()
        else
            button:Hide()
        end
    end
    -- The reagent bar reads the same setting when it is redrawn.
    self:Refresh()
end

function UI:Refresh()
    if not initialized then
        return
    end

    local scan = InventoryValue.Valuation:ScanBags()
    self.lastScan = scan
    local labelText = InventoryValue.Money:FormatWithIcons(scan.totalCopper)
    if scan.auctionCopper ~= nil then
        labelText = labelText .. "   " .. self:FormatAuctionTotal(scan.auctionCopper)
    end
    for _, button in pairs(valueButtons) do
        button.label:SetText(labelText)
    end

    local reagentScan = InventoryValue.Valuation:ScanReagentBag()
    InventoryValue.ReagentBar:Update(reagentScan)

    local marks = {}
    for _, bagScan in ipairs({ scan, reagentScan }) do
        for _, mark in ipairs(bagScan.marks) do
            marks[#marks + 1] = mark
        end
    end
    InventoryValue.VendorMarks:Update(marks)
end

function UI:Initialize()
    if initialized then
        return
    end
    initialized = true

    for _, frameName in ipairs(CONTAINER_FRAME_NAMES) do
        local containerFrame = _G[frameName]
        if containerFrame ~= nil then
            local moneyFrame = findMoneyFrame(containerFrame)
            if moneyFrame ~= nil then
                valueButtons[frameName] = createValueButton(containerFrame, moneyFrame)
            end
        end
    end

    if next(valueButtons) == nil then
        print("InventoryValue: could not find a bag money display to attach to.")
        return
    end

    InventoryValue.VendorMarks:Initialize(function()
        UI:RequestRefresh()
    end)
    self:SetLabelVisible(InventoryValue.settings.showLabel)
end

InventoryValue:RegisterEvent("PLAYER_LOGIN", function()
    UI:Initialize()
end)

local requestRefresh = InventoryValue.Scheduler:CreateCoalescedTask(function()
    UI:Refresh()
end)

UI.RequestRefresh = requestRefresh

-- BAG_UPDATE fires once per bag, and GET_ITEM_INFO_RECEIVED fires once per item
-- whose data finished loading. Both only ask for a refresh; they are merged.
InventoryValue:RegisterEvent("BAG_UPDATE", requestRefresh)
InventoryValue:RegisterEvent("GET_ITEM_INFO_RECEIVED", requestRefresh)
-- Changing an equipment set moves no items, so no bag event follows it.
InventoryValue:RegisterEvent("EQUIPMENT_SETS_CHANGED", requestRefresh)
