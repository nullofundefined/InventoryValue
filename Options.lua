local _, InventoryValue = ...

-- A small window with the addon's choices: whether counted items glow green and
-- show a coin at a vendor, whether profession tools count, and which consumable categories
-- count toward the total, and which single items to ignore (IgnoreList.lua).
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
-- Tick boxes above the hint: the vendor glow, the vendor coin and the
-- profession tools.
local TOGGLE_ROW_COUNT = 3

local optionsFrame = nil
local vendorGlowCheckButton = nil
local vendorCoinCheckButton = nil
local professionToolsCheckButton = nil
local categoryCheckButtons = {}

-- A tick box with its text to the right. `rowTop` is the distance below the
-- top of the window.
local function createCheckRow(parentFrame, rowTop, labelText)
    local checkButton = CreateFrame("CheckButton", nil, parentFrame, "UICheckButtonTemplate")
    checkButton:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", PADDING, -rowTop)

    local rowLabel = parentFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    rowLabel:SetPoint("LEFT", checkButton, "RIGHT", 4, 0)
    rowLabel:SetText(labelText)

    return checkButton
end

local function createVendorGlowRow(parentFrame)
    local rowTop = PADDING + TITLE_HEIGHT
    local checkButton = createCheckRow(parentFrame, rowTop, "Highlight sellable items at vendors")
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.VendorGlow:SetEnabled(self:GetChecked())
    end)
    return checkButton
end

local function createVendorCoinRow(parentFrame)
    local rowTop = PADDING + TITLE_HEIGHT + ROW_HEIGHT
    local checkButton = createCheckRow(parentFrame, rowTop, "Show a coin on sellable items at vendors")
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.VendorGlow:SetCoinEnabled(self:GetChecked())
    end)
    return checkButton
end

local function createProfessionToolsRow(parentFrame)
    local rowTop = PADDING + TITLE_HEIGHT + 2 * ROW_HEIGHT
    local checkButton = createCheckRow(parentFrame, rowTop, "Count profession tools")
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.Exclusions:SetProfessionToolsCounted(self:GetChecked())
        InventoryValue.UI:Refresh()
    end)
    return checkButton
end

local function createCategoryRow(parentFrame, subclass, rowIndex)
    local rowTop = PADDING + TITLE_HEIGHT + TOGGLE_ROW_COUNT * ROW_HEIGHT + HINT_HEIGHT + (rowIndex - 1) * ROW_HEIGHT
    local checkButton = createCheckRow(parentFrame, rowTop, subclass.name)
    checkButton.subclassId = subclass.id
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.Exclusions:SetSubclassCounted(self.subclassId, self:GetChecked())
        InventoryValue.UI:Refresh()
    end)
    categoryCheckButtons[#categoryCheckButtons + 1] = checkButton
end

local function createOptionsFrame()
    local subclasses = InventoryValue.Exclusions:GetConsumableSubclasses()

    local frame = CreateFrame("Frame", FRAME_NAME, UIParent, "BasicFrameTemplateWithInset")
    local categoriesBottom = PADDING + TITLE_HEIGHT + TOGGLE_ROW_COUNT * ROW_HEIGHT
        + HINT_HEIGHT + #subclasses * ROW_HEIGHT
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

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -(PADDING + TITLE_HEIGHT + TOGGLE_ROW_COUNT * ROW_HEIGHT + PADDING))
    hint:SetWidth(FRAME_WIDTH - PADDING * 2)
    hint:SetJustifyH("LEFT")
    hint:SetText("Ticked consumables count toward the bag total. Unticked ones are left out.")

    for rowIndex, subclass in ipairs(subclasses) do
        createCategoryRow(frame, subclass, rowIndex)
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
