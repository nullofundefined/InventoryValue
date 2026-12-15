local _, InventoryValue = ...

-- A small window with the addon's choices: whether counted items glow green and
-- show a coin at a vendor, whether profession tools count, whether auction
-- prices show and from which addon, which consumable categories count toward
-- the total, and which single items to ignore (IgnoreList.lua).
-- Everything not ticked in the category list is left out of the total.
local Options = {}
InventoryValue.Options = Options

local FRAME_NAME = "InventoryValueOptionsFrame"
local FRAME_WIDTH = 300
local PADDING = 16
local TITLE_HEIGHT = 30
local HINT_HEIGHT = 44
local ROW_HEIGHT = 26
local SECTION_GAP = 12
local SUB_ROW_INDENT = 22
-- Tick boxes that are always there above the hint: the vendor glow, the vendor
-- coin, the profession tools and the auction prices. The auction source rows
-- come below them.
local FIXED_TOGGLE_ROW_COUNT = 4

local optionsFrame = nil
local vendorGlowCheckButton = nil
local vendorCoinCheckButton = nil
local professionToolsCheckButton = nil
local auctionCheckButton = nil
local sourceCheckButtons = {}
local categoryCheckButtons = {}

-- A tick box with its text to the right. `rowTop` is the distance below the
-- top of the window, `rowLeft` the distance from its left edge.
local function createCheckRow(parentFrame, rowTop, rowLeft, labelText)
    local checkButton = CreateFrame("CheckButton", nil, parentFrame, "UICheckButtonTemplate")
    checkButton:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", rowLeft, -rowTop)

    local rowLabel = parentFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    rowLabel:SetPoint("LEFT", checkButton, "RIGHT", 4, 0)
    rowLabel:SetText(labelText)

    return checkButton
end

local function createVendorGlowRow(parentFrame)
    local rowTop = PADDING + TITLE_HEIGHT
    local checkButton = createCheckRow(parentFrame, rowTop, PADDING, "Highlight sellable items at vendors")
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.VendorGlow:SetEnabled(self:GetChecked())
    end)
    return checkButton
end

local function createVendorCoinRow(parentFrame)
    local rowTop = PADDING + TITLE_HEIGHT + ROW_HEIGHT
    local checkButton = createCheckRow(parentFrame, rowTop, PADDING, "Show a coin on sellable items at vendors")
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.VendorGlow:SetCoinEnabled(self:GetChecked())
    end)
    return checkButton
end

local function createProfessionToolsRow(parentFrame)
    local rowTop = PADDING + TITLE_HEIGHT + 2 * ROW_HEIGHT
    local checkButton = createCheckRow(parentFrame, rowTop, PADDING, "Count profession tools")
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.Exclusions:SetProfessionToolsCounted(self:GetChecked())
        InventoryValue.UI:Refresh()
    end)
    return checkButton
end

local function showAuctionChoices()
    auctionCheckButton:SetChecked(InventoryValue.AuctionPrices:IsEnabled())
    for _, checkButton in ipairs(sourceCheckButtons) do
        checkButton:SetChecked(InventoryValue.settings.auctionSource == checkButton.sourceId)
    end
end

local function createAuctionRow(parentFrame)
    local rowTop = PADDING + TITLE_HEIGHT + 3 * ROW_HEIGHT
    local checkButton = createCheckRow(parentFrame, rowTop, PADDING, "Show auction prices")
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.AuctionPrices:SetEnabled(self:GetChecked())
        showAuctionChoices()
        InventoryValue.UI:Refresh()
    end)
    return checkButton
end

-- One tick box per installed auction addon; one of them is ticked at a time.
local function createSourceRows(parentFrame, sources)
    local firstRowTop = PADDING + TITLE_HEIGHT + FIXED_TOGGLE_ROW_COUNT * ROW_HEIGHT
    if #sources == 0 then
        local note = parentFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        note:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", PADDING + SUB_ROW_INDENT, -(firstRowTop + 6))
        note:SetText("Needs TradeSkillMaster or Auctionator")
        return
    end
    for rowIndex, source in ipairs(sources) do
        local checkButton = createCheckRow(parentFrame, firstRowTop + (rowIndex - 1) * ROW_HEIGHT,
            PADDING + SUB_ROW_INDENT, "Prices from " .. source.name)
        checkButton.sourceId = source.id
        checkButton:SetScript("OnClick", function(self)
            InventoryValue.AuctionPrices:SelectSource(self.sourceId)
            showAuctionChoices()
            InventoryValue.UI:Refresh()
        end)
        sourceCheckButtons[#sourceCheckButtons + 1] = checkButton
    end
end

local function createCategoryRow(parentFrame, subclass, rowTop)
    local checkButton = createCheckRow(parentFrame, rowTop, PADDING, subclass.name)
    checkButton.subclassId = subclass.id
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.Exclusions:SetSubclassCounted(self.subclassId, self:GetChecked())
        InventoryValue.UI:Refresh()
    end)
    categoryCheckButtons[#categoryCheckButtons + 1] = checkButton
end

local function createOptionsFrame()
    local subclasses = InventoryValue.Exclusions:GetConsumableSubclasses()

    local sources = InventoryValue.AuctionPrices:GetInstalledSources()
    -- With no source there is still one row, for the note that says so.
    local toggleRowCount = FIXED_TOGGLE_ROW_COUNT + math.max(1, #sources)
    local togglesBottom = PADDING + TITLE_HEIGHT + toggleRowCount * ROW_HEIGHT

    local frame = CreateFrame("Frame", FRAME_NAME, UIParent, "BasicFrameTemplateWithInset")
    local categoriesBottom = togglesBottom + HINT_HEIGHT + #subclasses * ROW_HEIGHT
    local ignoreListTop = categoriesBottom + SECTION_GAP
    frame:SetSize(FRAME_WIDTH, ignoreListTop + InventoryValue.IgnoreList.HEIGHT + PADDING)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    -- Lets the Escape key close the window.
    table.insert(UISpecialFrames, FRAME_NAME)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", frame, "TOP", 0, -PADDING)
    title:SetText("Inventory Value")

    vendorGlowCheckButton = createVendorGlowRow(frame)
    vendorCoinCheckButton = createVendorCoinRow(frame)
    professionToolsCheckButton = createProfessionToolsRow(frame)
    auctionCheckButton = createAuctionRow(frame)
    createSourceRows(frame, sources)

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -(togglesBottom + PADDING))
    hint:SetWidth(FRAME_WIDTH - PADDING * 2)
    hint:SetJustifyH("LEFT")
    hint:SetText("Ticked consumables count toward the bag total. Unticked ones are left out.")

    for rowIndex, subclass in ipairs(subclasses) do
        createCategoryRow(frame, subclass, togglesBottom + HINT_HEIGHT + (rowIndex - 1) * ROW_HEIGHT)
    end

    InventoryValue.IgnoreList:Build(frame, ignoreListTop, FRAME_WIDTH)

    return frame
end

local function showCurrentChoices()
    vendorGlowCheckButton:SetChecked(InventoryValue.settings.vendorGlow)
    vendorCoinCheckButton:SetChecked(InventoryValue.settings.vendorCoin)
    professionToolsCheckButton:SetChecked(InventoryValue.Exclusions:AreProfessionToolsCounted())
    for _, checkButton in ipairs(categoryCheckButtons) do
        checkButton:SetChecked(InventoryValue.Exclusions:IsSubclassCounted(checkButton.subclassId))
    end
    showAuctionChoices()
    InventoryValue.IgnoreList:Refresh()
end

-- Built on first use, so a problem with the window can only affect this window,
-- not the bag total.
function Options:Open()
    if optionsFrame == nil then
        optionsFrame = createOptionsFrame()
    end
    showCurrentChoices()
    optionsFrame:Show()
end
