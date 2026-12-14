local _, InventoryValue = ...

-- Tools a profession needs in the bags, keyed by item ID. The value is the
-- profession's skill line ID, so a tool is only protected for a player who has
-- that profession (blacksmithing 164, mining 186, engineering 202, enchanting
-- 333, fishing 356, skinning 393). These IDs were written from memory of
-- classic item data and have not been checked against WoW Forever; add any
-- missing tool with /iv protect.
InventoryValue.ProfessionTools = {
    SKILL_LINE_BY_ITEM_ID = {
        [5956] = 164,  -- Blacksmith Hammer
        [2901] = 186,  -- Mining Pick
        [6219] = 202,  -- Arclight Spanner
        [6339] = 333,  -- Runed Copper Rod
        [6338] = 333,  -- Runed Silver Rod
        [11130] = 333, -- Runed Golden Rod
        [11145] = 333, -- Runed Truesilver Rod
        [16207] = 333, -- Runed Arcanite Rod
        [6256] = 356,  -- Fishing Pole
        [6365] = 356,  -- Strong Fishing Pole
        [6366] = 356,  -- Darkwood Fishing Pole
        [6367] = 356,  -- Big Iron Fishing Pole
        [19022] = 356, -- Nat Pagle's Extreme Angler FC-5000
        [19970] = 356, -- Arcanite Fishing Pole
        [7005] = 393,  -- Skinning Knife
        [12709] = 393, -- Finkle's Skinner
    },
}
