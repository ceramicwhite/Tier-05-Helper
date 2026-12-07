**Know exactly what the Tier 0.5 upgrade costs, and what to do next, before you spend a copper.**

T0.5 Calc works out the gold cost of upgrading your Tier 0 dungeon set to **Tier 0.5 (Dungeon Set 2)**, walks you through every quest of the chain, and builds a shopping list with a price on every item. It covers all 9 classes and both factions, and it is made for **WoW Forever** (it also runs on Classic Era).

Prices come from **Auctionator**, so the numbers are the ones on your own server's auction house.

![The Overview tab: what is left to pay, where the gold goes, the four stages, the next step and the eight Tier 0 pieces.](https://raw.githubusercontent.com/ceramicwhite/Tier-05-Helper/main/docs/screenshots/overview.png)

## What you get

- **One number for what is left to pay**, and where the gold goes: quests, vendors, the auction house and the Tier 0 pieces you still have to buy.
- **All 29 quests of the 4 stages**, with the NPC who gives each one, what it asks for and what it costs. What you have turned in is checked off and tucked away, and the quest you can pick up next is marked.
- **A shopping list** grouped by where you get things, with a total for each section, and a button that **searches the auction house for all of it at once**.
- **Every Tier 0.5 piece of your class**, including each version WoW Forever offers by specialization.
- **TomTom waypoints** for the quest NPCs and for what you farm.
- **Any class, any faction.** Plan another class's set, then jump back to your own character with one click.

## Overview: the whole upgrade on one page

**Left to pay** is the headline, with a bar of where the gold goes. Under it are the four stages with a price on each, the **next step** with exactly what to bring to it, and the eight **Tier 0 pieces** you turn in.

Each piece card tells you what to do about it: you have it, it is Bind on Equip and here is its auction house price, or it is Bind on Pickup and here is **where it drops** (for example "Rivendare · Strat" for the legs, with the boss and dungeon in full when you hover).

## Quests: every step, with what it costs

![The Quests tab: each stage's quests with the NPC who gives them, way buttons, and the items each asks for with their prices.](https://raw.githubusercontent.com/ceramicwhite/Tier-05-Helper/main/docs/screenshots/quests.png)

Quests are marked the way the game marks them: a gold **!** to pick up, a grey **?** while it is in your log, a gold **?** when it is ready to hand in, and a check mark once it is turned in. Turned-in quests shrink to one line.

- A **way** button beside each quest points TomTom at its NPC. What you farm has one too, wherever there is one place to go for it.
- Under each quest, the items it needs: how many you have, the auction house price, the price to craft it yourself (the cheaper of the two is the one counted), and what it costs.
- Loot the auction house also lists says **buy/farm**, with its price.
- Column headings stay at the top as you scroll, and the tab opens at the stage you are on.

## Shopping list: everything you still need, and one click to search for it

![The Shopping list tab: everything left to buy at the auction house, with a Total bar under the section, and the two Auctionator buttons at the top.](https://raw.githubusercontent.com/ceramicwhite/Tier-05-Helper/main/docs/screenshots/shopping-list.png)

Sections for the **auction house**, the **Tier 0 pieces**, **vendors** and **what you collect yourself**, each ending in a **Total** bar.

- **Search the AH for all of it** searches for everything you still have to buy, with the amounts, in Auctionator's Shopping tab, in one go.
- **Save as Auctionator lists** keeps it in Auctionator as one list for each stage, to run whenever you like.
- Anything that is cheaper to craft is searched for as its reagents.

## Sets: every piece, every version

![The Sets tab: one section for each version of the Druid's Feralheart Raiment, with its eight pieces in order.](https://raw.githubusercontent.com/ceramicwhite/Tier-05-Helper/main/docs/screenshots/sets.png)

WoW Forever offers a different version of each piece by specialization. The Sets tab shows every one, eight pieces in order, with the slot, the stage that gives it and a tick when you have it. Hover a piece for its stats.

- **Druid:** Feline, Astral, Guardian, Mender
- **Paladin:** Merciful, Radiant, Divine Will
- **Shaman:** Relief's, Eruption's, Impact's
- **Priest:** Dawn, Twilight
- **Warrior:** Immoveable, Unstoppable
- **Hunter, Rogue, Mage, Warlock:** one version each

On the Quests tab, "Reward by specialization" shows each name as a button: hover it to see that version, click it to jump to it.

## Requirements

- **WoW Forever** (client 1.60.1). Classic Era also works.
- **[Auctionator](https://www.curseforge.com/wow/addons/auctionator)** for prices: run a full scan at the auction house once. Without it there are no prices to show.

Optional, and used when you have them:

- **TomTom** for waypoints (without it, a click shows the `/way` line in chat).
- **Auction House To Go** and **TradeSkillMaster** as extra price sources for what Auctionator has not seen.

## Installing

1. Install with the CurseForge app, or unzip into `World of Warcraft\_forever_\Interface\AddOns\` so you end up with `AddOns\T05Calc\T05Calc.toc`.
2. Restart the game, or type `/reload`.
3. Run a full scan at the auction house with Auctionator, then type `/t05`.

## Commands

- `/t05` opens the window (so does the minimap button)
- `/t05 total` the total cost and what is left to pay, in chat
- `/t05 list` what is still missing, in chat
- `/t05 quests` every quest and whether the game says it is turned in
- `/t05 price` re-reads the prices and says where they came from
- `/t05 class druid` and `/t05 faction horde` look at another class or faction
- `/t05 scale 0.8` makes the window smaller or larger (or drag its bottom right corner)
- `/t05 reset` puts the window back in the middle at its normal size
- `/t05 minimap` hides or shows the minimap button

## Questions

**Where do the prices come from?** Auctionator's last scan, then Auction House To Go's saved prices if you have it, then TradeSkillMaster. The badge at the top right of the window says which one is in use and how old it is.

**A quest I finished is not checked off.** Type `/t05 quests`: it lists every quest with what the game says about it, which is what the window reads.

**Why is there no waypoint for Falrin Treeshaper or Bodley?** They stand inside dungeons, where the map has no point to give, so their button says where they are instead.

**Are the farming waypoints exact?** Magma Lord Bokk's and Vi'el's are Wowhead's. For loot that drops from many mobs, the waypoint is a spot among their spawns on Wowhead's map, so you land in the right area, not on one mob. Loot that drops from any mob in a zone, or inside a dungeon, has none.

**Does it change my inventory or Auctionator's data?** No. It only reads, and it sends nothing anywhere.

## Links

- Source and bug reports: [github.com/ceramicwhite/Tier-05-Helper](https://github.com/ceramicwhite/Tier-05-Helper)
- Released under the MIT license.
