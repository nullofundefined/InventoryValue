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
- Hover the total for a short summary (sellable stacks, items without vendor
  value, consumables left out, items still loading).
- Consumables (potions, elixirs, flasks, food, scrolls, ...) are left out of the
  total by default, since they are meant to be used, not sold. Click the total
  (or run `/iv options`) to tick the consumable categories you do want counted.
- Commands:
  - `/iv` - print the total, stack counts and your five most valuable stacks
  - `/iv show` / `/iv hide` - show or hide the label
  - `/iv refresh` - recompute now
  - `/iv options` - choose which consumable categories count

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

## Unverified assumptions

- `## Interface: 16001` matches the Journal addon's TOC but is **unverified** on
  WoW Forever. Confirm in game with `/dump select(4, GetBuildInfo())`.
- The label attaches to `ContainerFrameCombinedBagsMoneyFrame` /
  `ContainerFrame1MoneyFrame` (or a `MoneyFrame` child of those bag frames).
  If your bag window uses different frame names, `/iv` will still work, but the
  label will not appear and a message will say so.
- Bag ids 0-4 are the backpack and the four equipped bag slots.
