# T0.5 Calc

**Know exactly what the Tier 0.5 upgrade costs, and what to do next, before you spend a copper.**

T0.5 Calc is a World of Warcraft addon for **WoW Forever** (it also runs on Classic Era). It works out the gold cost of upgrading your Tier 0 dungeon set (Dungeon Set 1) to Tier 0.5 (Dungeon Set 2), walks you through every quest of the chain, and lists every item you still have to get, with a price on all of it, for all 9 classes and both factions.

Prices come from [Auctionator](https://www.curseforge.com/wow/addons/auctionator), so the numbers are the ones on your own server's auction house.

![The Overview tab: what is left to pay, where the gold goes, the four stages, the next step and the eight Tier 0 pieces.](docs/screenshots/overview.png)

## What it does

- **Tells you what is left to pay**, as one number, and where that gold goes: quests, vendors, the auction house and the Tier 0 pieces you still have to buy.
- **Walks you through the whole chain**: the 4 stages and their 29 quests, each with the NPC who gives it, what it asks for, and what that costs. It reads your quest log, so what you have turned in is checked off and tucked away, and the quest you can pick up next is marked.
- **Builds your shopping list**, grouped by where you get things, and can search the auction house for all of it at once.
- **Shows every Tier 0.5 piece of your class**, including each version WoW Forever offers by specialization.
- **Points the way** with [TomTom](https://www.curseforge.com/wow/addons/tomtom) waypoints, like the `/way` lines on Wowhead.
- **Plans for any class.** Look up another class or faction to see what its set would cost, then go back to your own character with one click.

## The four tabs

### Overview

The page the window opens on. At the top is the number that matters, **Left to pay**, and a bar showing where the gold goes. Under it are the four stages with a price on each (the one you are on is lit), the **next step** with what to bring to it, and the eight **Tier 0 pieces** you turn in.

Each Tier 0 piece card says what you need to know about it:

- **You have it**, with a tick.
- **BoE** (Bind on Equip) with its price on the auction house, since you can simply buy it.
- **Where it drops**, when it is Bind on Pickup and nobody can sell it: for example "Rivendare · Strat" for the legs. Hover the card for the boss and the dungeon in full.
- **Not on the AH**, when a piece that can be bought was not listed at your last scan.

A line at the bottom shows your Argent Dawn reputation, which decides what the Hallowed Brazier costs, and says once what still has no price.

### Quests

![The Quests tab: each stage's quests with the NPC who gives them, way buttons, and the items each asks for with their prices.](docs/screenshots/quests.png)

Every quest of the four stages, as the game shows quests:

- a gold **!** on the first quest you can pick up, a grey **?** while it is in your log, a gold **?** when it is finished and ready to hand in, and a check mark once it is turned in;
- turned-in quests shrink to one line (a stage that is all done, to its header); click one to open it again;
- a column for the NPC who gives the quest, and a small **way** button that points TomTom at that NPC;
- under each quest, the items it asks for: how many you have, the AH price, the price to craft it yourself, and what it costs. The brighter of the AH and craft prices is the cheaper one, and it is the one counted;
- items you farm say **farm**, and **buy/farm** when the auction house also lists them (with its price, which is not counted, since you can farm it). Where there is one place to go for an item, it has a **way** button too.

The column headings stay at the top as you scroll, and the tab opens at the stage you are on.

Where a reward depends on your specialization, each specialization is a button. Hover one to see that version's pieces, click it to open the Sets tab at that version.

### Shopping list

![The Shopping list tab: everything left to buy at the auction house, with a Total bar under the section, and the two Auctionator buttons at the top.](docs/screenshots/shopping-list.png)

Everything you still have to get, in sections: **the auction house**, **the Tier 0 pieces**, **vendors**, and **quest items and loot to collect**. Each section that has prices ends in a **Total** bar, and the last line is what you still have to pay overall.

Two buttons at the top use Auctionator:

- **Search the AH for all of it** (at the auction house) searches for everything you still have to buy, with the amounts, all at once in Auctionator's Shopping tab.
- **Save as Auctionator lists** saves it in Auctionator as one list for each stage, "T0.5 Calc - Stage 1 - Bracers" and so on, to run whenever you like. They replace the last ones. What you already own is taken off the earliest stage that needs it.

An item that is cheaper to craft than to buy is searched for as its reagents, and the Bind on Equip Tier 0 pieces you do not have are on the list when the switch below is on.

### Sets

![The Sets tab: one section for each version of the Druid's Feralheart Raiment, with its eight pieces in order.](docs/screenshots/sets.png)

Every Tier 0.5 piece of the class on show, one section per version the game offers. WoW Forever gives you a choice at each turn-in, and each version is a different item with different stats:

| Class | Versions |
| --- | --- |
| Druid | Feline, Astral, Guardian, Mender |
| Paladin | Merciful, Radiant, Divine Will |
| Shaman | Relief's, Eruption's, Impact's |
| Priest | Dawn, Twilight |
| Warrior | Immoveable, Unstoppable |
| Hunter, Rogue, Mage, Warlock | one version each |

Each piece shows its slot, the stage that gives it, and a tick when you have it. Hover a piece for the game's own tooltip with its stats. The cost is the same whichever version you pick. The tab opens at the version you have the most pieces of.

## Choosing a class and faction

The class icons under the title pick the class to plan for, and Alliance and Horde switch the quests and NPCs (the prices are the same). The whole window takes the color of the class on show. **My character** brings you back to your own class and faction. Only your own character's quests, bags and bank count towards progress; another class's quests are never marked done.

## Switches

At the bottom of the window:

- **Count what I own**: items in your bags and bank (the bank is remembered from your last visit) are taken off what is left to buy, and Tier 0 pieces you hold count as done.
- **Buy missing T0 pieces on the AH**: adds what the Bind on Equip Tier 0 pieces you do not own cost on the auction house. Turn it off if you will loot them yourself. On by default.
- **AH prices only**: craftable items are counted at the price of the finished item, without crafting. Useful if you lack the profession or it has a cooldown, like Mooncloth.
- **I summon the Duke** (Classic Era only): adds the materials for summoning the Duke of Cynders yourself.

## Waypoints

With [TomTom](https://www.curseforge.com/wow/addons/tomtom) installed, a **way** button sets a waypoint; without it, the click shows the `/way` line in chat so you can use it anywhere.

- **Quest NPCs** use the same lines Wowhead gives for this chain: Deliana and Mokvar, Mux Manascrambler, Anthion Harmon. Falrin Treeshaper (the Dire Maul library) and Bodley (outside the Blackrock Spire entrance) stand inside dungeons, where the map has no point to give, so their button says where they are.
- **What you farm** has one where there is one place to go: Magma Core (Magma Lord Bokk), the Scorched and Frozen Ectoplasm, the component Bodley sends you for, and the vendor for the Fel Elemental Rod (Vi'el). Bokk's and Vi'el's points are Wowhead's; the others are a spot among the mobs' spawns on Wowhead's map, so you land in the right area, not on one mob. Loot that drops from any mob of a zone, from lava pools, or inside a dungeon has none.

## Where prices come from

For each item, the first of these that has a price:

1. **Auctionator**: its last scan. Run a full scan at the auction house once, and keep it fresh.
2. **Auction House To Go** (optional): if you have [it](https://github.com/ceramicwhite/AuctionHouseToGo), the prices it saves for your realm and faction fill in what Auctionator has not seen. They are written when you log out or reload, so they can be a session old.
3. **TradeSkillMaster** (optional): its minimum buyout.

The badge at the top right of the window says which source is in use, how many of what you still need have a price, and how old the scan is. Click it to read the prices again. A stage whose cost shows a **+** has an item without a price yet, so it costs at least that much.

Item and quest names are shown in your game's language when the game has them cached, and in English otherwise.

## How the cost is worked out

- **Quest gold**: 20g (An Earnest Proposition) and 40g (The Ectoplasmic Distiller).
- **Vendors**: the Fel Elemental Rod (40g, Vi'el) and the Hallowed Brazier (Argent Dawn Honored; estimated at 120g until you open the quartermaster's merchant window once, and then it is the exact price the vendor shows).
- **Auction house materials**: the last scan's price. For items that can be crafted (Delicate Arcanite Converter, Dark Iron Bar, Enchanted Leather, Mooncloth, Cured Rugged Hide, Stonescale Oil, Greater Eternal Essence, Flask of Supreme Power), the AH price of the finished item and the cost of its reagents are shown side by side, and the cheaper one is counted. Vials a vendor sells are not counted.
- **Tier 0 pieces**: the AH price of each Bind on Equip piece you do not own, when "Buy missing T0 pieces on the AH" is on. A piece that binds when picked up, or that nobody listed, adds nothing and says so.
- **What you farm** is free, so it adds nothing, even when the AH lists it.

## What is different in WoW Forever

T0.5 Calc knows these, so the numbers match your game:

- **Three Kings of Flame**: the third king is Executor Asharell (a level 62 elite in Burning Steppes, who drops the Ash of Asharell for the whole group). There is no Duke of Cynders, and no Twilight gear or Cenarion Circle reputation to get.
- **Versions by specialization**: each turn-in offers a version of the piece per specialization, each its own item (see the Sets tab). Having any of them counts as having the piece.
- **Class quests** also exist for Horde paladins and Alliance shamans.

## Installing

1. Install it with the CurseForge app, or unzip the release into `World of Warcraft\_forever_\Interface\AddOns\` so you end up with `AddOns\T05Calc\T05Calc.toc`. (On Classic Era, use the `_classic_era_` folder instead.)
2. Restart the game, or type `/reload`.
3. Install **Auctionator** (the version for your client) and run a full scan at the auction house. The prices come from that scan.

Running from a clone of this repository instead: the game wants the folder to be called `T05Calc`, like the TOC, so copy or link the clone there under that name.

## Commands

- `/t05`: opens the window. The **minimap button** and the minimap addon menu open it too.
- `/t05 total`: the total cost from scratch, and the amount left to pay, in chat.
- `/t05 list`: what is missing, Tier 0 pieces included, in chat.
- `/t05 quests`: every quest of the chain, and whether the game says you have turned it in or have it in your log.
- `/t05 price`: reads the prices again, and shows how many items and Tier 0 pieces have one, and from where.
- `/t05 class druid`: view another class (warrior, paladin, hunter, rogue, priest, shaman, mage, warlock, druid).
- `/t05 faction horde`: view the other faction.
- `/t05 scale 0.8`: make the window smaller or larger (0.5 to 1.5).
- `/t05 reset`: put the window back in the middle of the screen at its normal size.
- `/t05 minimap`: hide the minimap button, or show it again. Drag it to move it round the minimap.

## If something looks wrong

- **A price is missing or old**: open the auction house and run a full scan in Auctionator. The window updates when it ends. `/t05 price` says what has a price and where it came from.
- **A quest is not checked off**: `/t05 quests` lists each quest with what the game says about it, which is what the window reads.
- **A Tier 0 piece says "Not on the AH"**: nobody had it listed at your last scan. It may be Bind on Equip and just rare; try again after a new scan.
- **The window is too big or small**: drag its bottom right corner (sideways to scale it, up or down to show more or less), or type `/t05 scale 0.8`. It can be dragged partly off the screen; `/t05 reset` brings it back.

## Good to know

- It only reads. It does not touch Auctionator's data or your inventory, and it sends nothing anywhere.
- Prices are the auction house's last scan, not the live market.
- It remembers its settings and window position, and per character, what is in your bank and the vendor prices it has seen.

## Where the data comes from

The quest chain, items, set pieces and Forever's changes are typed in from [Wowhead](https://www.wowhead.com/forever), ForeverDB, ForG's and Method's guides to this chain, and the Classic database. Waypoints for quest NPCs are Wowhead's own `/way` lines; the farm spots come from Wowhead's NPC maps. Which specialization each version is for is read from its stats on ForeverDB and ForG's guide. If something in the data is wrong, an issue is welcome.

## For developers

Plain Lua 5.1, no libraries. The addon is the root of the repository: `T05Calc.toc` lists the files the game loads (`Data.lua`, `Core.lua`, `UIKit.lua`, `UI.lua`, `Minimap.lua`).

- `lua tests/run.lua` runs the tests: the real addon files in plain Lua, with the game faked and a strict widget stub for the window.
- `lua scripts/preview.lua` draws the window as HTML, to look at a layout change without the game.
- `scripts/package.sh` builds `dist/T05Calc-<version>.zip`. Pushing a tag such as `v0.5.0` runs the tests and publishes the release on GitHub.

See `CLAUDE.md` for how the project is laid out and worked on.

## License

Released under the [MIT license](LICENSE): use it, change it and share it freely. T0.5 Calc is not made by or affiliated with Blizzard Entertainment, WoW Forever, Auctionator or Wowhead.
