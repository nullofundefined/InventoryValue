# Inventory Value

A World of Warcraft addon for **WoW Forever** that adds up what the vendor
would pay for the items in your bags and shows the total next to the money
display in your bag window.

## Install

Copy this folder to your client's addon directory:

```
Interface/AddOns/InventoryValue/InventoryValue.toc
Interface/AddOns/InventoryValue/Core.lua
...
```

Enable **Inventory Value** on the addon list, then reload the UI.

## Use

- Open your bags: the total vendor value appears inside the footer bar at the
  bottom of the bag window, opposite your money.
- While a vendor window is open, every bag item that counts toward the total
  gets a small banker symbol on its top right corner and a soft cyan glow
  inside its slot. Consumables you left out, and items with no vendor price,
  get none. The marks go away when you close the vendor. `/iv options` turns them on or off.
- When a vendor window opens, grey items are sold for you, in the main bags
  and the reagent bag, and one chat line says how many and for how much. The
  same items that stay out of the total stay in your bags: equipment set items,
  ignored items, the always-ignored items and profession tools, and grey items
  a vendor does not buy. It is on by default; `/iv options` turns it off.
- Hover the total for a short summary (sellable stacks, items without vendor
  value, consumables left out, items still loading).
- Consumables (potions, elixirs, flasks, food, scrolls, ...) are left out of the
  total by default, since they are meant to be used, not sold. Click the total
  (or run `/iv options`) to tick the consumable categories you do want counted.
- Profession tools (Mining Pick, Skinning Knife, Blacksmith Hammer, Arclight
  Spanner, Gyromatic Micro-Adjustor, Fishing Pole, Strong Fishing Pole, Big
  Iron Fishing Pole) are also left out. Tick "Count profession tools" in
  `/iv options` to count them. The list is by item ID, so other tools need
  their ID added in `Exclusions.lua`.
- Items in an equipment set are always left out. They get no mark at a vendor.
- Auction prices are off by default. Tick "Show auction prices" in
  `/iv options` if you have TradeSkillMaster or Auctionator. Each bar then shows
  a second total (TSM uses the minimum buyout). Soulbound items never count, and
  items you leave out stay out. At a vendor, an item worth at least twice its
  vendor price at auction shows the auctioneer symbol in place of the banker symbol.
- The reagent bag has its own total, in a bar at the bottom of its window. It follows
  the same rules, and its items get the same vendor marks. The bar shows gold and
  silver only, and its auction total shows only its largest unit, so the
  numbers fit. The tooltip has the full amounts. It is not part of the total in
  your main bags.
- Auction values are estimates. The tooltips say so.
- The Cozy Sleeping Bag and the Carrot on a Stick are always left out.
- To ignore any other item, open `/iv options` and use the "Ignored items"
  section: drop an item on the box, or shift-click an item (or type its item
  ID) into the text box and press Enter. Each ignored item has a Remove button.
  The list is shared by all your characters.
- Commands:
  - `/iv` - print the total, stack counts and your five most valuable stacks
  - `/iv show` / `/iv hide` - show or hide the label
  - `/iv refresh` - recompute now
  - `/iv options` - choose which consumable categories count, whether
    profession tools count, which items to ignore, whether sellable items are
    marked at vendors, and whether auction prices show

The total updates on every bag change (`BAG_UPDATE`), and only counts items a
vendor would actually buy (sell price above zero), multiplied by stack count.

## Tests

The addon logic runs without the game against stubbed APIs:

```
lua tests/run.lua
```

(Run from this folder.) Without a Lua interpreter, the same tests run through
fengari with Node:

```
NODE_PATH=../ClassBuff/node_modules node tests/run.js
```

## Client details

- `## Interface: 16001` is confirmed on WoW Forever
  (`/dump select(4, GetBuildInfo())` prints `16001`).
- The label attaches to `ContainerFrameCombinedBagsMoneyFrame` /
  `ContainerFrame1MoneyFrame` (or a `MoneyFrame` child of those bag frames).
  If your bag window uses different frame names, `/iv` will still work, but the
  label will not appear and a message will say so.
- Bag ids 0-4 are the backpack and the four equipped bag slots.
