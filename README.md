# Inventory Value

A World of Warcraft addon for **WoW Forever** (Interface 16001). It adds up what
a vendor would pay for the items in your bags, shows the total in your bag
window, and helps you clear the junk when you visit a vendor.

## Features

- **Bag value total.** The vendor value of your sellable items shows inside the
  footer bar of your bag window, opposite your money. Hover it for a summary:
  sellable stacks, items with no vendor value, items left out, items still
  loading.
- **Reagent bag total.** The reagent bag has its own bar and its own total. It
  follows the same rules and is not part of the main total.
- **Bank total.** While the bank is open, the value of the whole bank shows left
  of the bank's money bar, with the same rules and tooltip. Auto-sell never
  touches the bank.
- **Vendor marks.** At a vendor, every item that counts gets a banker symbol and
  a soft cyan glow inside its slot, so you can see what is worth selling.
- **Auto-sell grey items.** When a vendor window opens, grey items are sold and
  one chat line tells you how many and for how much. On by default.
- **Auction prices (optional).** With TradeSkillMaster or Auctionator installed,
  each bar can show a second total. Items worth at least twice their vendor
  price at auction get the auctioneer symbol instead of the banker symbol.
  Items a vendor will not buy get no mark.
- **The math window.** `/iv table` lists the stacks behind the totals, vendor and
  auction, largest first, so you can see where a number comes from. It has a
  Bags tab (bags and reagent bag) and a Bank tab.
- **Safe by default.** Consumables, profession tools, equipment set items and
  ignored items are left out of the total and are never sold.

## Install

1. Download the latest release, or clone this repository.
2. Put the folder in your client's addon directory. The folder must be named
   `InventoryValue`, so the file `InventoryValue.toc` is directly inside it:

   ```
   World of Warcraft/_forever_/Interface/AddOns/InventoryValue/InventoryValue.toc
   ```

3. Start the game, enable **Inventory Value** in the addon list, or type
   `/reload` if the game is already running.

## Commands

| Command | What it does |
| --- | --- |
| `/iv` | Print the total, the stack counts and your five most valuable stacks |
| `/iv show` / `/iv hide` | Show or hide the bag bars |
| `/iv refresh` | Calculate again now |
| `/iv options` | Open the options window (you can also click a bar) |
| `/iv table` | Open a window that shows the math: the stacks behind each total |

## Options

Open `/iv options` to change:

- **Mark sellable items at vendors.** The banker or auctioneer symbol and the
  glow at a vendor window.
- **Sell grey items when a vendor opens.** On by default.
- **Count profession tools.** Off by default.
- **Show auction prices.** Off by default. Pick the source: TradeSkillMaster
  (minimum buyout) or Auctionator.
- **Consumable categories.** Potions, elixirs, flasks, food, scrolls and so on
  are left out of the total because they are meant to be used. Tick a category
  to count it.
- **Ignored items.** Drop an item on the box, or shift-click an item (or type its
  item ID) into the text box and press Enter. Each ignored item has a Remove
  button. The list is shared by all your characters.

## What counts

An item counts toward the total, and may be sold, when a vendor buys it
(sell price above zero) and nothing below keeps it out:

- it is in one of your equipment sets
- it is on your ignore list
- it is always ignored (the Cozy Sleeping Bag and the Carrot on a Stick)
- it is a profession tool and "Count profession tools" is off (Mining Pick,
  Skinning Knife, Blacksmith Hammer, Arclight Spanner, Gyromatic Micro-Adjustor,
  and the fishing poles). Other tools need their item ID added in
  `Exclusions.lua`.
- it is a consumable and its category is not ticked

The auction total follows the same rules, and soulbound items never count in it.
Auction values are estimates.

## Reagent bar numbers

The reagent bar is narrow. Its vendor total and its auction total show gold and
silver only. The tooltip has the full amounts.

## Development

The addon logic runs without the game, against stubbed game APIs. From this
folder:

```
lua tests/run.lua
```

With no Lua interpreter, the same tests run through [fengari](https://github.com/fengari-lua/fengari)
with Node. Install it with `npm install fengari`, then:

```
NODE_PATH=./node_modules node tests/run.js
```

The files load in the order listed in `InventoryValue.toc`; each file adds one
module to the shared `InventoryValue` table. Notes for those who work on it:

- The client has no global `GetItemInfo`; the addon uses `C_Item.GetItemInfo`.
- Bag ids 0 to 4 are the backpack and the four bag slots; 5 is the reagent bag.
- The label attaches to the bag window's money frame. If your bag window uses
  other frame names, `/iv` still works, but the bar does not appear.

## License

MIT. See `LICENSE`.
