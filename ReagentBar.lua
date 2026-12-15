local _, InventoryValue = ...

-- The reagent bag's own value, in a bar attached just under that bag's window.
-- The window has no money bar of its own and no room for one, so the addon
-- draws one with the same art as the money bar of the main bags.
local ReagentBar = {}
InventoryValue.ReagentBar = ReagentBar

local BAR_HEIGHT = 17
local TEXT_INSET = 8
local TOOLTIP_TITLE = "Reagent bag vendor value"

local lastScan = nil

local function createBarArt(bar)
    local leftArt = bar:CreateTexture(nil, "BACKGROUND")
    leftArt:SetAtlas("common-coinbox-left", true)
    leftArt:SetPoint("LEFT", bar, "LEFT", 0, 0)

    local rightArt = bar:CreateTexture(nil, "BACKGROUND")
    rightArt:SetAtlas("common-coinbox-right", true)
    rightArt:SetPoint("RIGHT", bar, "RIGHT", 0, 0)

    local centerArt = bar:CreateTexture(nil, "BACKGROUND")
    centerArt:SetAtlas("_common-coinbox-center", true)
    centerArt:SetPoint("TOPLEFT", leftArt, "TOPRIGHT", 0, 0)
    centerArt:SetPoint("BOTTOMRIGHT", rightArt, "BOTTOMLEFT", 0, 0)
end

local function createBar(bagWindow)
    local bar = CreateFrame("Button", nil, bagWindow)
    bar:SetHeight(BAR_HEIGHT)
    bar:SetPoint("TOPLEFT", bagWindow, "BOTTOMLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", bagWindow, "BOTTOMRIGHT", 0, 0)
    createBarArt(bar)

    local label = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("LEFT", bar, "LEFT", TEXT_INSET, 0)
    label:SetJustifyH("LEFT")
    bar.label = label

    bar:SetScript("OnEnter", function(self)
        InventoryValue.UI:ShowTooltip(self, TOOLTIP_TITLE, lastScan)
    end)
    bar:SetScript("OnClick", function()
        InventoryValue.Options:Open()
    end)
    bar:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return bar
end

-- The client decides which window shows which bag each time a bag opens, so
-- every window is checked: the bar appears on the one that shows the reagent
-- bag and is hidden on any other window that had it before.
function ReagentBar:Update(scan)
    lastScan = scan
    local labelText = InventoryValue.Money:FormatWithIcons(scan.totalCopper)

    for frameIndex = 1, NUM_CONTAINER_FRAMES do
        local bagWindow = _G["ContainerFrame" .. frameIndex]
        if bagWindow ~= nil then
            local showsReagentBag = bagWindow:GetID() == InventoryValue.Valuation.REAGENT_BAG_ID
            if showsReagentBag and bagWindow.InventoryValueReagentBar == nil then
                bagWindow.InventoryValueReagentBar = createBar(bagWindow)
            end

            local bar = bagWindow.InventoryValueReagentBar
            if bar ~= nil then
                bar.label:SetText(labelText)
                if showsReagentBag and InventoryValue.settings.showLabel then
                    bar:Show()
                else
                    bar:Hide()
                end
            end
        end
    end
end
