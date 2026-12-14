local _, InventoryValue = ...

-- A small window where the player picks which consumable categories count
-- toward the bag total. Everything not ticked is left out.
local Options = {}
InventoryValue.Options = Options

local FRAME_NAME = "InventoryValueOptionsFrame"
local FRAME_WIDTH = 280
local PADDING = 16
local TITLE_HEIGHT = 30
local HINT_HEIGHT = 44
local ROW_HEIGHT = 26

local optionsFrame = nil
local categoryCheckButtons = {}

local function createCategoryRow(parentFrame, subclass, rowIndex)
    local rowTop = -(PADDING + TITLE_HEIGHT + HINT_HEIGHT + (rowIndex - 1) * ROW_HEIGHT)

    local checkButton = CreateFrame("CheckButton", nil, parentFrame, "UICheckButtonTemplate")
    checkButton:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", PADDING, rowTop)
    checkButton.subclassId = subclass.id
    checkButton:SetScript("OnClick", function(self)
        InventoryValue.Exclusions:SetSubclassCounted(self.subclassId, self:GetChecked())
        InventoryValue.UI:Refresh()
    end)

    local rowLabel = parentFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    rowLabel:SetPoint("LEFT", checkButton, "RIGHT", 4, 0)
    rowLabel:SetText(subclass.name)

    categoryCheckButtons[#categoryCheckButtons + 1] = checkButton
end

local function createOptionsFrame()
    local subclasses = InventoryValue.Exclusions:GetConsumableSubclasses()

    local frame = CreateFrame("Frame", FRAME_NAME, UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(FRAME_WIDTH, PADDING * 2 + TITLE_HEIGHT + HINT_HEIGHT + #subclasses * ROW_HEIGHT)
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

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -(PADDING + TITLE_HEIGHT))
    hint:SetWidth(FRAME_WIDTH - PADDING * 2)
    hint:SetJustifyH("LEFT")
    hint:SetText("Ticked consumables count toward the bag total. Unticked ones are left out.")

    for rowIndex, subclass in ipairs(subclasses) do
        createCategoryRow(frame, subclass, rowIndex)
    end

    return frame
end

local function showCurrentChoices()
    for _, checkButton in ipairs(categoryCheckButtons) do
        checkButton:SetChecked(InventoryValue.Exclusions:IsSubclassCounted(checkButton.subclassId))
    end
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
