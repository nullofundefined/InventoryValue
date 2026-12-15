local _, InventoryValue = ...

-- The "Ignored items" part of the options window: a box to drop an item on, a
-- text box for an item link or ID, and the list of ignored items with a Remove
-- button for each. It draws into a window that Options.lua owns.
local IgnoreList = {}
InventoryValue.IgnoreList = IgnoreList

local ROWS_PER_PAGE = 6
local HEADER_HEIGHT = 24
local DROP_BOX_HEIGHT = 36
local EDIT_ROW_HEIGHT = 26
local LIST_ROW_HEIGHT = 24
local PAGING_HEIGHT = 26
local GAP = 8
local EDIT_BOX_WIDTH = 170
local ADD_BUTTON_WIDTH = 60
local REMOVE_BUTTON_WIDTH = 64
local PAGING_BUTTON_WIDTH = 80
local SIDE_PADDING = 16

-- Height the section needs, so the window can be sized to fit it.
IgnoreList.HEIGHT = HEADER_HEIGHT
    + DROP_BOX_HEIGHT + GAP
    + EDIT_ROW_HEIGHT + GAP
    + ROWS_PER_PAGE * LIST_ROW_HEIGHT
    + PAGING_HEIGHT

local listRows = {}
local previousButton = nil
local nextButton = nil
local pageText = nil
local currentPage = 1
local isBuilt = false

local function printLine(message)
    print("|cffffd700InventoryValue:|r " .. message)
end

local function getPageCount(ignoredItemCount)
    return math.max(1, math.ceil(ignoredItemCount / ROWS_PER_PAGE))
end

local function getItemLabel(itemId)
    local itemName = C_Item.GetItemInfo(itemId)
    if itemName == nil then
        -- The client has not loaded this item yet; the list redraws when it has.
        return "Item " .. itemId
    end
    return itemName
end

-- Redraws the rows and the paging buttons from the saved list.
function IgnoreList:Refresh()
    if not isBuilt then
        return
    end

    local ignoredItemIds = InventoryValue.Exclusions:GetIgnoredItemIds()
    local pageCount = getPageCount(#ignoredItemIds)
    currentPage = math.min(currentPage, pageCount)

    for rowIndex, row in ipairs(listRows) do
        local itemId = ignoredItemIds[(currentPage - 1) * ROWS_PER_PAGE + rowIndex]
        if itemId == nil then
            row.nameText:Hide()
            row.removeButton:Hide()
        else
            row.itemId = itemId
            row.removeButton.itemId = itemId
            row.nameText:SetText(getItemLabel(itemId))
            row.nameText:Show()
            row.removeButton:Show()
        end
    end

    pageText:SetText(string.format("Page %d of %d", currentPage, pageCount))
    if currentPage > 1 then
        previousButton:Enable()
    else
        previousButton:Disable()
    end
    if currentPage < pageCount then
        nextButton:Enable()
    else
        nextButton:Disable()
    end
end

local function ignoreItem(itemId)
    InventoryValue.Exclusions:AddIgnoredItem(itemId)
    IgnoreList:Refresh()
    InventoryValue.UI:Refresh()
end

-- Called when the player drops an item on the box, or clicks it while holding
-- an item. The item goes back to its slot.
local function handleDrop()
    local cursorType, itemId = GetCursorInfo()
    if cursorType ~= "item" then
        return
    end
    ignoreItem(itemId)
    ClearCursor()
end

local function submitText(editBox)
    local itemId = InventoryValue.Exclusions:ParseItemId(editBox:GetText())
    if itemId == nil then
        printLine("could not read an item from that text. Shift-click an item, or type its item ID.")
        return
    end
    ignoreItem(itemId)
    editBox:SetText("")
    editBox:ClearFocus()
end

local function createDropBox(parentFrame, top, width)
    local dropBox = CreateFrame("Button", nil, parentFrame, "UIPanelButtonTemplate")
    dropBox:SetSize(width, DROP_BOX_HEIGHT)
    dropBox:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", SIDE_PADDING, -top)
    dropBox:SetText("Drop an item here to ignore it")
    dropBox:SetScript("OnReceiveDrag", handleDrop)
    dropBox:SetScript("OnClick", handleDrop)
    return dropBox
end

local function createTextEntry(parentFrame, top)
    local editBox = CreateFrame("EditBox", nil, parentFrame, "InputBoxTemplate")
    editBox:SetSize(EDIT_BOX_WIDTH, EDIT_ROW_HEIGHT - 6)
    editBox:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", SIDE_PADDING + 6, -top)
    editBox:SetAutoFocus(false)
    editBox:SetScript("OnEnterPressed", submitText)
    editBox:SetScript("OnEscapePressed", editBox.ClearFocus)

    -- A shift-clicked item link goes into this box while it has focus.
    hooksecurefunc("ChatEdit_InsertLink", function(itemLink)
        if editBox:HasFocus() then
            editBox:Insert(itemLink)
        end
    end)

    local addButton = CreateFrame("Button", nil, parentFrame, "UIPanelButtonTemplate")
    addButton:SetSize(ADD_BUTTON_WIDTH, EDIT_ROW_HEIGHT - 4)
    addButton:SetPoint("LEFT", editBox, "RIGHT", 8, 0)
    addButton:SetText("Add")
    addButton:SetScript("OnClick", function()
        submitText(editBox)
    end)
    return editBox
end

local function createListRow(parentFrame, top, rowIndex, width)
    local rowTop = top + (rowIndex - 1) * LIST_ROW_HEIGHT

    local nameText = parentFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    nameText:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", SIDE_PADDING, -(rowTop + 4))
    nameText:SetWidth(width - REMOVE_BUTTON_WIDTH - 8)
    nameText:SetJustifyH("LEFT")

    local removeButton = CreateFrame("Button", nil, parentFrame, "UIPanelButtonTemplate")
    removeButton:SetSize(REMOVE_BUTTON_WIDTH, LIST_ROW_HEIGHT - 4)
    removeButton:SetPoint("TOPRIGHT", parentFrame, "TOPRIGHT", -SIDE_PADDING, -rowTop)
    removeButton:SetText("Remove")
    removeButton:SetScript("OnClick", function(self)
        InventoryValue.Exclusions:RemoveIgnoredItem(self.itemId)
        IgnoreList:Refresh()
        InventoryValue.UI:Refresh()
    end)

    return { nameText = nameText, removeButton = removeButton }
end

local function createPagingRow(parentFrame, top, width)
    previousButton = CreateFrame("Button", nil, parentFrame, "UIPanelButtonTemplate")
    previousButton:SetSize(PAGING_BUTTON_WIDTH, PAGING_HEIGHT - 4)
    previousButton:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", SIDE_PADDING, -top)
    previousButton:SetText("Previous")
    previousButton:SetScript("OnClick", function()
        currentPage = currentPage - 1
        IgnoreList:Refresh()
    end)

    nextButton = CreateFrame("Button", nil, parentFrame, "UIPanelButtonTemplate")
    nextButton:SetSize(PAGING_BUTTON_WIDTH, PAGING_HEIGHT - 4)
    nextButton:SetPoint("TOPRIGHT", parentFrame, "TOPRIGHT", -SIDE_PADDING, -top)
    nextButton:SetText("Next")
    nextButton:SetScript("OnClick", function()
        currentPage = currentPage + 1
        IgnoreList:Refresh()
    end)

    pageText = parentFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pageText:SetPoint("TOP", parentFrame, "TOPLEFT", width / 2 + SIDE_PADDING, -(top + 6))
end

-- Draws the section into `parentFrame`, starting `top` pixels below its top
-- edge, across `width` pixels.
function IgnoreList:Build(parentFrame, top, width)
    local contentWidth = width - SIDE_PADDING * 2

    local header = parentFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", SIDE_PADDING, -top)
    header:SetText("Ignored items")

    local cursorTop = top + HEADER_HEIGHT
    createDropBox(parentFrame, cursorTop, contentWidth)
    cursorTop = cursorTop + DROP_BOX_HEIGHT + GAP

    createTextEntry(parentFrame, cursorTop)
    cursorTop = cursorTop + EDIT_ROW_HEIGHT + GAP

    for rowIndex = 1, ROWS_PER_PAGE do
        listRows[rowIndex] = createListRow(parentFrame, cursorTop, rowIndex, contentWidth)
    end
    cursorTop = cursorTop + ROWS_PER_PAGE * LIST_ROW_HEIGHT

    createPagingRow(parentFrame, cursorTop, contentWidth)

    isBuilt = true
    self:Refresh()
end

-- An item's name arrives some time after the list was drawn.
InventoryValue:RegisterEvent("GET_ITEM_INFO_RECEIVED", function()
    IgnoreList:Refresh()
end)
