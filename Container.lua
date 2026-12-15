local _, InventoryValue = ...

-- Bag APIs live in C_Container on current clients and in the global namespace
-- on older ones. Pick the namespace that provides them once, at load time.
local Container = {}
InventoryValue.Container = Container

local containerApi = C_Container
if type(containerApi) ~= "table" or type(containerApi.GetContainerNumSlots) ~= "function" then
    containerApi = _G
end
if type(containerApi.GetContainerNumSlots) ~= "function"
    or type(containerApi.GetContainerItemLink) ~= "function"
    or type(containerApi.GetContainerItemInfo) ~= "function"
    or type(containerApi.GetContainerItemEquipmentSetInfo) ~= "function"
    or type(containerApi.UseContainerItem) ~= "function" then
    error("InventoryValue: this client does not provide the container API")
end

function Container:GetNumSlots(bagId)
    return containerApi.GetContainerNumSlots(bagId) or 0
end

-- True when the item in this occupied slot is soulbound, so it cannot be auctioned.
function Container:IsBound(bagId, slotIndex)
    return containerApi.GetContainerItemInfo(bagId, slotIndex).isBound
end

-- Sells the item in this slot when a vendor window is open.
function Container:Sell(bagId, slotIndex)
    containerApi.UseContainerItem(bagId, slotIndex)
end

-- True when the item in this slot belongs to one of the player's equipment sets.
function Container:IsInEquipmentSet(bagId, slotIndex)
    local isInSet = containerApi.GetContainerItemEquipmentSetInfo(bagId, slotIndex)
    return isInSet
end

-- Returns { link = itemLink, count = stackSize, itemId = number or nil } for an
-- occupied slot, or nil for an empty one.
function Container:GetItem(bagId, slotIndex)
    local itemInfo, legacyStackCount = containerApi.GetContainerItemInfo(bagId, slotIndex)
    if itemInfo == nil then
        return nil
    end

    local itemLink
    local stackCount
    if type(itemInfo) == "table" then
        -- Current API: a table with named fields.
        itemLink = itemInfo.hyperlink
        stackCount = itemInfo.stackCount
    else
        -- Legacy API: icon texture first, stack count second.
        itemLink = containerApi.GetContainerItemLink(bagId, slotIndex)
        stackCount = legacyStackCount
    end

    if itemLink == nil then
        return nil
    end
    if type(stackCount) ~= "number" or stackCount < 1 then
        error("InventoryValue: container item has an invalid stack count")
    end
    -- Item links hold the item ID as "item:<id>". Other links (for example
    -- caged pets) have none, so the ID is nil for them.
    local itemId = tonumber(itemLink:match("item:(%d+)"))
    return { link = itemLink, count = stackCount, itemId = itemId }
end
