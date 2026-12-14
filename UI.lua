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
    button:SetWidth(170)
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
        UI:ShowTooltip(self)
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return button
end

function UI:ShowTooltip(ownerFrame)
    local scan = self.lastScan
    if scan == nil then
        return
    end

    GameTooltip:SetOwner(ownerFrame, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Bag vendor value")
    GameTooltip:AddLine(InventoryValue.Money:FormatShort(scan.totalCopper), 1, 1, 1)
    GameTooltip:AddLine(string.format("%d sellable stacks", #scan.items), 0.8, 0.8, 0.8)
    if scan.noVendorValueCount > 0 then
        GameTooltip:AddLine(string.format("%d stacks with no vendor value", scan.noVendorValueCount), 0.8, 0.8, 0.8)
    end
    if #scan.unknownLinks > 0 then
        GameTooltip:AddLine(string.format("%d items still loading", #scan.unknownLinks), 0.8, 0.8, 0.8)
    end
    if scan.protectedCount > 0 then
        GameTooltip:AddLine(string.format("%d protected stacks (never suggested)", scan.protectedCount), 0.8, 0.8, 0.8)
    end
    local removalCandidate = scan.removalCandidate
    if removalCandidate ~= nil then
        GameTooltip:AddLine(string.format("Bags full. Lowest value: %dx %s (%s)",
            removalCandidate.count, removalCandidate.name,
            InventoryValue.Money:FormatShort(removalCandidate.stackCopper)), 1, 0.4, 0.3)
    end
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
end

function UI:Refresh()
    if not initialized then
        return
    end

    local scan = InventoryValue.Valuation:ScanBags()
    self.lastScan = scan
    local labelText = InventoryValue.Money:FormatWithIcons(scan.totalCopper)
    for _, button in pairs(valueButtons) do
        button.label:SetText(labelText)
    end

    if InventoryValue.settings.highlightLowestValue then
        InventoryValue.Highlight:Apply(scan.removalCandidate)
    else
        InventoryValue.Highlight:Clear()
    end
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

    InventoryValue.Highlight:Initialize(function()
        UI:RequestRefresh()
    end)
    self:SetLabelVisible(InventoryValue.settings.showLabel)
    self:Refresh()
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
-- Protected tools and reagents depend on the player's professions and recipes.
-- Protection reads its recipe data first (it registered these events earlier),
-- and the refresh waits for the next frame.
InventoryValue:RegisterEvent("TRADE_SKILL_LIST_UPDATE", requestRefresh)
InventoryValue:RegisterEvent("NEW_RECIPE_LEARNED", requestRefresh)
InventoryValue:RegisterEvent("SKILL_LINES_CHANGED", requestRefresh)
