# InventoryValue: Simplify to the Bag Value Total

## Context
The addon grew past its purpose. The original goal was one thing: show the total vendor value of the sellable items in the bags, next to the player's coin. Since then it picked up a lowest-value glow, profession protection (tools, reagents, manual protect list), and a welcome popup. Those need unverified client APIs and have not run in the game yet. The user wants to simplify and focus solely on the value display.

Everything removed stays in git history. The last full-feature commit is `c15a117`; the plan tags it `full-features` so it can be restored.

## Keep (the core)
- `Core.lua`: event bus and settings (`showLabel` only).
- `Container.lua`: bag API access.
- `Money.lua`: copper formatting, `FormatWithIcons` for the label.
- `Valuation.lua`: `ScanBags` totals vendor sell prices of the backpack and four bags. Keeps `totalCopper`, `items`, `unknownLinks`, `noVendorValueCount`.
- `Scheduler.lua`: merges `BAG_UPDATE` bursts into one refresh per frame.
- `UI.lua`: the label inside the bag footer bar, tooltip, refresh on `BAG_UPDATE` and `GET_ITEM_INFO_RECEIVED`.
- `Commands.lua`: `/iv`, `/iv show`, `/iv hide`, `/iv refresh`.

## Remove
- Files: `Highlight.lua`, `Protection.lua`, `ProfessionTools.lua`, `Welcome.lua` (and their `.toc` lines).
- `Valuation.lua`: `findLowestValueItem`, `removalCandidate`, `isFull`, `emptySlotCount`, `totalSlotCount`, `protectedCount`, per-item `isProtected`, and the `Protection` calls. Per-item `bagId`/`slotIndex` can go too, since nothing uses them.
- `UI.lua`: Highlight init and apply, the "protected stacks" and "Bags full" tooltip lines, and the `TRADE_SKILL_LIST_UPDATE`, `NEW_RECIPE_LEARNED` and `SKILL_LINES_CHANGED` refresh events.
- `Commands.lua`: `highlight`, `protect`, `unprotect`, `protected`, `professions`, the argument parsing added for them, and the removal/protected lines in the `/iv` summary. Usage text goes back to `[show | hide | refresh]`.
- `Core.lua` settings: `highlightLowestValue`, `hasSeenProfessionNote`.
- Saved data: on `ADDON_LOADED`, set `InventoryValueDB.protectedItems` and `knownRecipeReagents` to nil so no dead data stays in the user's saved variables file.
- `README.md`: drop the sections for removed features.

## Tests (`tests/run.lua`)
Keep: event registration, money formatting, settings defaults, bag scan totals, no-vendor-value and unknown-item reporting, label creation and refresh, coalesced refresh, late item data, `/iv` registration, `/iv` summary, `/iv hide`.
Remove: the highlight, removal-candidate, protection, profession, reagent-recipe and welcome tests, plus the stubs only they used (`GetProfessions`, `C_TradeSkillUI`, `IsPlayerSpell`, `StaticPopup*`, `UnitName`, `GetRealmName`, `withBags` if unused, `NUM_CONTAINER_FRAMES`).

## Steps and commits
1. `git tag full-features c15a117` (keeps the removed work reachable).
2. Remove protection, profession tools and welcome (modules, settings, saved-data cleanup, tests). One commit.
3. Remove highlight and removal-candidate logic from `Valuation`, `UI`, `Commands`, `Core`, tests. One commit.
4. Update `README.md` and `PLAN.md` to describe only the value display. One commit.

## Verification
- `node <scratchpad>/run-fengari.js tests/run.lua` passes (no real Lua installed; the wrapper lives in the scratchpad).
- `grep -ri "protect\|highlight\|profession\|reagent\|welcome" InventoryValue/*.lua InventoryValue/*.toc` finds nothing outside the saved-data cleanup lines.
- In game after `/reload`: the total shows inside the bag footer bar, updates on loot and sale, `/iv` prints the total and top stacks, `/iv hide` and `/iv show` work, and no Lua errors with `/console scriptErrors 1`.
- Still unverified in game (carried over): the Interface number 16001, the bag frame names, and the label position.
