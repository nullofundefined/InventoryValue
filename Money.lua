local _, InventoryValue = ...

local Money = {}
InventoryValue.Money = Money

local COPPER_PER_SILVER = 100
local COPPER_PER_GOLD = 100 * COPPER_PER_SILVER

local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:0:0|t"
local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:0:0|t"
local COPPER_ICON = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t"

local function requireCopperAmount(copperAmount)
    if type(copperAmount) ~= "number" or copperAmount < 0 then
        error("InventoryValue: money amount must be a non-negative number", 3)
    end
end

-- Splits an amount in copper into gold, silver and copper.
function Money:ToParts(copperAmount)
    requireCopperAmount(copperAmount)
    local gold = math.floor(copperAmount / COPPER_PER_GOLD)
    local remainder = copperAmount % COPPER_PER_GOLD
    local silver = math.floor(remainder / COPPER_PER_SILVER)
    local copper = remainder % COPPER_PER_SILVER
    return gold, silver, copper
end

-- 1234567 -> "1,234,567"
function Money:FormatNumber(amount)
    local digits = tostring(math.floor(amount))
    local reversedWithSeparators = digits:reverse():gsub("(%d%d%d)", "%1,")
    return (reversedWithSeparators:reverse():gsub("^,", ""))
end

-- Always shows every denomination: 12345 -> "1g 23s 45c".
function Money:FormatPlain(copperAmount)
    local gold, silver, copper = self:ToParts(copperAmount)
    return string.format("%dg %ds %dc", gold, silver, copper)
end

-- Drops zero denominations: 12345 -> "1g 23s 45c", 500 -> "5s", 7 -> "7c".
function Money:FormatShort(copperAmount)
    local gold, silver, copper = self:ToParts(copperAmount)
    local parts = {}
    if gold > 0 then
        parts[#parts + 1] = self:FormatNumber(gold) .. "g"
    end
    if silver > 0 then
        parts[#parts + 1] = silver .. "s"
    end
    if copper > 0 or #parts == 0 then
        parts[#parts + 1] = copper .. "c"
    end
    return table.concat(parts, " ")
end

-- Compact form with coin icons, for the bag label: 12345 -> "1g 23s 45c"
-- where each denomination is followed by its coin texture.
function Money:FormatWithIcons(copperAmount)
    local gold, silver, copper = self:ToParts(copperAmount)
    local parts = {}
    if gold > 0 then
        parts[#parts + 1] = self:FormatNumber(gold) .. GOLD_ICON
    end
    if silver > 0 then
        parts[#parts + 1] = silver .. SILVER_ICON
    end
    if copper > 0 or #parts == 0 then
        parts[#parts + 1] = copper .. COPPER_ICON
    end
    return table.concat(parts, " ")
end

-- For tight places: gold and silver only, with the copper cut off (not
-- rounded). Silver always shows, so the result is never empty:
-- 15460 -> "1g 54s", 7 -> "0s".
function Money:FormatWithIconsNoCopper(copperAmount)
    local gold, silver = self:ToParts(copperAmount)
    local parts = {}
    if gold > 0 then
        parts[#parts + 1] = self:FormatNumber(gold) .. GOLD_ICON
    end
    parts[#parts + 1] = silver .. SILVER_ICON
    return table.concat(parts, " ")
end

-- For the tightest places: only the largest unit that is not zero, with the rest
-- cut off (not rounded): 15460 -> "1g", 5460 -> "54s", 40 -> "40c".
function Money:FormatLargestUnitWithIcons(copperAmount)
    local gold, silver, copper = self:ToParts(copperAmount)
    if gold > 0 then
        return self:FormatNumber(gold) .. GOLD_ICON
    end
    if silver > 0 then
        return silver .. SILVER_ICON
    end
    return copper .. COPPER_ICON
end
