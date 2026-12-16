local _, InventoryValue = ...

-- A window that shows the math behind the Inventory Value totals.
-- Two panels, BAG and REAGENT; each has a VENDOR table and an AUCTION table that
-- list the stacks which make up that total, with the total at the bottom, so a
-- wrong number can be traced to the item that causes it. Opened with /iv table.
local MathWindow = {}
InventoryValue.MathWindow = MathWindow
-- The widgets of the open window, for the tests.
MathWindow.tables = {}

local FRAME_NAME = "InventoryValueMathFrame"
local PADDING = 16
local TITLE_HEIGHT = 30
local ITEM_COLUMN_WIDTH = 150
local VALUE_COLUMN_WIDTH = 80
local TABLE_WIDTH = ITEM_COLUMN_WIDTH + VALUE_COLUMN_WIDTH
local TABLE_GAP = 10
local PANEL_WIDTH = TABLE_WIDTH * 2 + TABLE_GAP
local PANEL_GAP = 20
local PANEL_TITLE_HEIGHT = 24
local TABLE_HEADER_HEIGHT = 18
local COLUMN_HEADER_HEIGHT = 16
local ROWS_PER_PAGE = 15
local ROW_HEIGHT = 16
local TOTAL_HEIGHT = 22
local PAGING_HEIGHT = 26
local PAGING_BUTTON_WIDTH = 90
local MAX_NAME_LENGTH = 16
local OMISSION = "..."

local mathFrame = nil
local previousButton = nil
local nextButton = nil
local currentPage = 1
local listings = {}

local function cutName(name)
    if #name <= MAX_NAME_LENGTH then
        return name
    end
    return name:sub(1, MAX_NAME_LENGTH - #OMISSION) .. OMISSION
end

-- The stacks that count toward one total, largest value first, and their sum.
-- `statusKey` names the status that counts ("vendorStatus" or "auctionStatus")
-- and `unitKey` the price of one item ("vendorUnitCopper" or "auctionUnitCopper").
-- Returns { entries = { { itemText, valueText, valueCopper }, ... }, totalCopper = number }.
function MathWindow.ListCountedRows(rows, statusKey, unitKey)
    local money = InventoryValue.Money
    local entries = {}
    local totalCopper = 0
    for _, row in ipairs(rows) do
        if row[statusKey] == "counted" then
            local valueCopper = row[unitKey] * row.count
            totalCopper = totalCopper + valueCopper
            entries[#entries + 1] = {
                itemText = string.format("%s x%d", cutName(row.name), row.count),
                valueText = money:FormatShort(valueCopper),
                valueCopper = valueCopper,
                bagId = row.bagId,
                slotIndex = row.slotIndex,
            }
        end
    end
    table.sort(entries, function(firstEntry, secondEntry)
        if firstEntry.valueCopper ~= secondEntry.valueCopper then
            return firstEntry.valueCopper > secondEntry.valueCopper
        end
        if firstEntry.bagId ~= secondEntry.bagId then
            return firstEntry.bagId < secondEntry.bagId
        end
        return firstEntry.slotIndex < secondEntry.slotIndex
    end)
    return { entries = entries, totalCopper = totalCopper }
end

-- The total line. If the listed rows do not add up to what the bag bar shows,
-- both numbers are given.
function MathWindow.FormatTotal(listedCopper, scanCopper)
    local money = InventoryValue.Money
    local text = "Total: " .. money:FormatShort(listedCopper)
    if listedCopper ~= scanCopper then
        text = text .. " (the bag bar shows " .. money:FormatShort(scanCopper) .. ")"
    end
    return text
end

local function buildVendorListing(scan)
    local listing = MathWindow.ListCountedRows(scan.rows, "vendorStatus", "vendorUnitCopper")
    listing.totalText = MathWindow.FormatTotal(listing.totalCopper, scan.totalCopper)
    return listing
end

local function buildAuctionListing(scan)
    if not InventoryValue.AuctionPrices:IsEnabled() then
        return { entries = {}, noteText = "Auction prices are off", totalText = "Total: -" }
    end
    if scan.auctionCopper == nil then
        return { entries = {}, noteText = "The chosen addon is not installed", totalText = "Total: -" }
    end
    local listing = MathWindow.ListCountedRows(scan.rows, "auctionStatus", "auctionUnitCopper")
    listing.totalText = MathWindow.FormatTotal(listing.totalCopper, scan.auctionCopper)
    return listing
end

local function getPageCount()
    local longestListLength = 0
    for _, listing in ipairs(listings) do
        longestListLength = math.max(longestListLength, #listing.entries)
    end
    return math.max(1, math.ceil(longestListLength / ROWS_PER_PAGE))
end

local function fillTable(tableWidgets, listing)
    for lineIndex = 1, ROWS_PER_PAGE do
        local entry = listing.entries[(currentPage - 1) * ROWS_PER_PAGE + lineIndex]
        local itemLine = tableWidgets.itemLines[lineIndex]
        local valueLine = tableWidgets.valueLines[lineIndex]
        if entry ~= nil then
            itemLine:SetText(entry.itemText)
            valueLine:SetText(entry.valueText)
        elseif lineIndex == 1 and listing.noteText ~= nil then
            itemLine:SetText(listing.noteText)
            valueLine:SetText("")
        else
            itemLine:SetText("")
            valueLine:SetText("")
        end
    end
    tableWidgets.totalLine:SetText(listing.totalText)
end

local function showPage()
    currentPage = math.min(currentPage, getPageCount())
    local tables = MathWindow.tables
    fillTable(tables.bag.vendor, listings[1])
    fillTable(tables.bag.auction, listings[2])
    fillTable(tables.reagent.vendor, listings[3])
    fillTable(tables.reagent.auction, listings[4])

    tables.pageText:SetText(string.format("Page %d of %d", currentPage, getPageCount()))
    if currentPage > 1 then
        previousButton:Enable()
    else
        previousButton:Disable()
    end
    if currentPage < getPageCount() then
        nextButton:Enable()
    else
        nextButton:Disable()
    end
end

-- Scans the bags again and redraws the window.
function MathWindow:Refresh()
    local mainScan = InventoryValue.Valuation:ScanBags()
    local reagentScan = InventoryValue.Valuation:ScanReagentBag()
    listings = {
        buildVendorListing(mainScan), buildAuctionListing(mainScan),
        buildVendorListing(reagentScan), buildAuctionListing(reagentScan),
    }
    showPage()
end

local function createText(parentFrame, fontName, left, top, width, justify)
    local text = parentFrame:CreateFontString(nil, "OVERLAY", fontName)
    text:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", left, -top)
    text:SetWidth(width)
    text:SetJustifyH(justify)
    return text
end

-- One table: a header, the two column names, the rows and the total.
local function createTable(parentFrame, left, top, headerText)
    local widgets = { itemLines = {}, valueLines = {} }
    local header = createText(parentFrame, "GameFontNormal", left, top, TABLE_WIDTH, "LEFT")
    header:SetText(headerText)

    local columnTop = top + TABLE_HEADER_HEIGHT
    createText(parentFrame, "GameFontDisableSmall", left, columnTop, ITEM_COLUMN_WIDTH, "LEFT"):SetText("Item")
    createText(parentFrame, "GameFontDisableSmall", left + ITEM_COLUMN_WIDTH, columnTop,
        VALUE_COLUMN_WIDTH, "RIGHT"):SetText("Value")

    local rowsTop = columnTop + COLUMN_HEADER_HEIGHT
    for lineIndex = 1, ROWS_PER_PAGE do
        local lineTop = rowsTop + (lineIndex - 1) * ROW_HEIGHT
        widgets.itemLines[lineIndex] = createText(parentFrame, "GameFontHighlightSmall",
            left, lineTop, ITEM_COLUMN_WIDTH, "LEFT")
        widgets.valueLines[lineIndex] = createText(parentFrame, "GameFontHighlightSmall",
            left + ITEM_COLUMN_WIDTH, lineTop, VALUE_COLUMN_WIDTH, "RIGHT")
    end

    local totalTop = rowsTop + ROWS_PER_PAGE * ROW_HEIGHT + 4
    widgets.totalLine = createText(parentFrame, "GameFontNormalSmall", left, totalTop, TABLE_WIDTH, "RIGHT")
    return widgets
end

-- A panel: its title, then the vendor table and the auction table side by side.
local function createPanel(parentFrame, left, top, titleText)
    local panel = {}
    panel.title = createText(parentFrame, "GameFontNormalLarge", left, top, PANEL_WIDTH, "LEFT")
    panel.title:SetText(titleText)
    local tableTop = top + PANEL_TITLE_HEIGHT
    panel.vendor = createTable(parentFrame, left, tableTop, "VENDOR")
    panel.auction = createTable(parentFrame, left + TABLE_WIDTH + TABLE_GAP, tableTop, "AUCTION")
    return panel
end

local function createButton(parentFrame, labelText, anchorPoint, offsetX, top)
    local button = CreateFrame("Button", nil, parentFrame, "UIPanelButtonTemplate")
    button:SetSize(PAGING_BUTTON_WIDTH, PAGING_HEIGHT - 4)
    button:SetPoint(anchorPoint, parentFrame, anchorPoint, offsetX, -top)
    button:SetText(labelText)
    return button
end

-- Fills the window; returns the height it needs.
local function createFrameContents(frame)
    local tables = MathWindow.tables
    frame.TitleText:SetText("Inventory Value - the math")

    local panelsTop = PADDING + TITLE_HEIGHT
    tables.bag = createPanel(frame, PADDING, panelsTop, "BAG")
    tables.reagent = createPanel(frame, PADDING + PANEL_WIDTH + PANEL_GAP, panelsTop, "REAGENT")

    local pagingTop = panelsTop + PANEL_TITLE_HEIGHT + TABLE_HEADER_HEIGHT + COLUMN_HEADER_HEIGHT
        + ROWS_PER_PAGE * ROW_HEIGHT + TOTAL_HEIGHT + PADDING
    previousButton = createButton(frame, "Previous", "TOPLEFT", PADDING, pagingTop)
    previousButton:SetScript("OnClick", function()
        currentPage = currentPage - 1
        showPage()
    end)
    nextButton = createButton(frame, "Next", "TOPRIGHT", -PADDING, pagingTop)
    nextButton:SetScript("OnClick", function()
        currentPage = currentPage + 1
        showPage()
    end)
    local refreshButton = createButton(frame, "Refresh", "TOP", 0, pagingTop)
    refreshButton:SetScript("OnClick", function()
        MathWindow:Refresh()
    end)
    tables.pageText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tables.pageText:SetPoint("TOP", frame, "TOP", PAGING_BUTTON_WIDTH, -(pagingTop + 6))

    return pagingTop + PAGING_HEIGHT + PADDING
end

local function createFrame()
    local frameWidth = PADDING * 2 + PANEL_WIDTH * 2 + PANEL_GAP
    local frame = CreateFrame("Frame", FRAME_NAME, UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(frameWidth, createFrameContents(frame))
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    -- Lets the Escape key close the window.
    table.insert(UISpecialFrames, FRAME_NAME)
    return frame
end

-- Built on first use.
function MathWindow:Open()
    if mathFrame == nil then
        mathFrame = createFrame()
    end
    currentPage = 1
    self:Refresh()
    mathFrame:Show()
end
