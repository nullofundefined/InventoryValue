# InventoryValue: Hardening and Verification Plan

## Context
The goal is a WoW Forever addon that totals the vendor sell value of bag items and shows it next to the player's coin in the bag UI. `/mnt/d/wow_forever/InventoryValue/` already holds a v0.1.0 implementation (Core, Container, Money, Valuation, UI, Commands). It has never been run in the client, and the user hasn't tried it. The work is to make it reliable, not to rewrite it. On approval, this plan is also saved as `InventoryValue/PLAN.md` (the user asked for a markdown file in that directory).

## Confirmed defects and gaps
1. **`/iv` is broken.** `Commands.lua` sets `SlashCmdList["INVENTORYVALUE"]` but never defines `SLASH_INVENTORYVALUE1`, so the command is never registered.
2. **Late item data is missed.** `UI.lua` only listens to `PLAYER_LOGIN` and `BAG_UPDATE`. Uncached items (`unknownLinks`) never trigger a refresh when their data arrives, because `GET_ITEM_INFO_RECEIVED` isn't handled.
3. **Refresh bursts.** `BAG_UPDATE` fires once per bag. Each event runs a full scan. Coalesce them into one refresh per frame or short delay.
4. **Unverified client assumptions.** The Interface number 16001, the frame names `ContainerFrameCombinedBags` and `ContainerFrame1`, and the money frame lookup are all untested on WoW Forever.
5. **No tests.** The repo has no test harness. The sibling Journal addon uses a plain Lua runner (`journal/tests/run.lua`) and the ClassBuff plan uses fengari.
6. **Not under version control.** The repo has no commits yet.

## Steps
1. **In-game verification (user runs these; results decide the next steps):**
   - `/dump select(4, GetBuildInfo())` to confirm the Interface number, then fix the `.toc` if it differs.
   - `/dump ContainerFrameCombinedBags` and `/dump ContainerFrame1MoneyFrame` to confirm the frame names.
   - `/dump GetItemInfo(2589)` to confirm the sell price is the 11th return.
2. **Fix `/iv`:** add `SLASH_INVENTORYVALUE1 = "/iv"` in `Commands.lua`.
3. **Late item data:** register `GET_ITEM_INFO_RECEIVED` in `UI.lua` so a refresh happens when uncached items load.
4. **Coalesce refreshes:** add a small scheduler in its own module (e.g. `Scheduler.lua`, loaded before `UI.lua`). `BAG_UPDATE` and `GET_ITEM_INFO_RECEIVED` request a refresh, and it runs once. Use `C_Timer.After(0, ...)` with a pending flag.
5. **Frame attachment:** adjust `findMoneyFrame` and `CONTAINER_FRAME_NAMES` to the names step 1 confirms. Remove lookup paths the client does not use. Keep failing loudly if no money frame is found (no silent fallbacks, per the user's rule).
6. **Tests:** pure-Lua tests for `Money.lua` (`ToParts`, `FormatPlain`, `FormatShort`) and `Valuation.lua` (with a stubbed `Container` and `GetItemInfo`). Cover empty bags, unknown items, no-vendor-value items and stack counts. Run them with plain `lua tests/run.lua`, modeled on `journal/tests/run.lua`. The existing `Container.lua` and `Valuation.lua` modules are reused unchanged where possible.
7. **Commits:** commit in chunks of related work: (a) existing addon baseline, (b) slash command fix, (c) late-load and refresh coalescing, (d) tests, (e) `.toc` and frame-name corrections from step 1.

## Critical files
- `InventoryValue/Commands.lua`: slash registration.
- `InventoryValue/UI.lua`: events, frame lookup, refresh.
- `InventoryValue/Valuation.lua`, `Money.lua`, `Container.lua`: tested, mostly unchanged.
- `InventoryValue/InventoryValue.toc`: Interface number and load order (add the scheduler).
- New: `InventoryValue/Scheduler.lua`, `InventoryValue/tests/run.lua`.

## Non-goals
- Bank, reagent bag, and per-item breakdown UI.
- Price databases or auction values (vendor value only).
- Third-party libraries.

## Verification
- `lua tests/run.lua` passes.
- In game: the total appears left of the coin display in the combined bag window and in the backpack frame when combined bags are off.
- `/iv`, `/iv hide`, `/iv show`, and `/iv refresh` work.
- Sell an item or loot one: the total updates once.
- After a fresh login, items that were uncached update the total without opening bags again.
- No Lua errors (check with `/console scriptErrors 1`).
