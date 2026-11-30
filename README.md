# T0.5 Calc (WoW Forever)

Addon for **WoW Forever** (client 1.60.1, interface 16001) that calculates the gold cost of the T0 → T0.5 (Dungeon Set 2) upgrade, and lists every quest in the chain and every item you need, for all 9 classes. It also works on Classic Era.

## Installation

1. Unzip into `World of Warcraft\_forever_\Interface\AddOns\` so you end up with `AddOns\T05Calc\T05Calc.toc`.
2. Restart the game or type `/reload`.
3. Install **Auctionator** (Forever version) and run a full scan at the auction house: prices come from that scan.

Running from a clone of this repository instead: the game wants the folder to be called `T05Calc`, like the TOC, so copy or link the clone there under that name.

## Usage

- `/t05`: opens the window (also available from the minimap addon menu)
- `/t05 total`: total cost from scratch and amount left to pay, in chat
- `/t05 list`: missing items, in chat
- `/t05 price`: re-reads Auctionator prices and shows how many items have a price (scan diagnostic)
- `/t05 class druid`: view another class (warrior, paladin, hunter, rogue, priest, shaman, mage, warlock, druid)
- `/t05 faction horde`: view the other faction

### Tabs

- **Summary**: total cost from scratch, amount left to pay, Auctionator status, Argent Dawn reputation (Honored for the Hallowed Brazier) and T0 pieces to turn in.
- **Quests**: the 4 stages and their 29 quests, with NPC, gold required, and required items (owned/required, unit price, cost). Quests you've already turned in are checked off automatically. Your class's Bodley components are shown first, along with the spec-based set versions you can choose.
- **Items**: grouped shopping list (AH, vendor, farm), with what you're missing and what it costs.

In the Items tab, the **Missing (AH)** column shows the cost of what you're missing at AH prices (missing quantity × AH price of the finished item). The **Cost used** column is the one counted in the totals.

Hover a row for details (AH buyout, crafting cost, scan age). Shift+click to link the item in chat.

### Options

- **Deduct my inventory**: items in your bags and bank (remembered on every bank visit) are subtracted from the amount left to pay.
- **AH prices only**: craftable items are counted at the AH price of the finished item, without crafting. Useful if you lack the profession or it has a cooldown, like Mooncloth.

## What's different in WoW Forever (handled)

- **Three Kings of Flame**: the 3rd king is Executor Asharell (level 62 elite, Burning Steppes), who drops the Ash of Asharell for the whole group. No more Duke of Cynders, no Twilight gear or Cenarion Circle reputation needed.
- **Rewards**: each turn-in offers a set version based on specialization. The cost is the same whichever version you pick.
- Class quests also exist for Horde paladins and Alliance shamans.

## How costs are calculated

- **Quest gold**: 20g (An Earnest Proposition) + 40g (The Ectoplasmic Distiller).
- **Vendors**: Fel Elemental Rod (40g, Vi'el) and Hallowed Brazier (estimated at 120g at Honored). Open Vi'el's and the Argent Dawn quartermaster's merchant windows once: the addon then captures the exact price shown by the vendor.
- **AH materials**: prices from the last Auctionator scan. For craftable items (Delicate Arcanite Converter, Dark Iron Bar, Enchanted Leather, Mooncloth, Cured Rugged Hide, Stonescale Oil, Greater Eternal Essence, Flask of Supreme Power), two columns show the **AH price of the finished item** and its **crafting cost**; the cheaper one is green and is the one counted. Vials sold by vendors are not counted.
- If Auctionator is missing, the addon uses TSM if it's installed.

Item and quest names are shown in the game's language when cached, otherwise in English.

## License

Released under the [MIT license](LICENSE): use it, change it and share it freely.
