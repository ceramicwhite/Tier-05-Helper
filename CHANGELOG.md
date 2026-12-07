# Changelog

## 0.6.0

- **Resize the window by its bottom right corner.** Drag sideways to make everything larger or smaller, and up or down to show more or less of the list. The size is remembered.
- **The window can be dragged partly off the screen.** It used to stop at the screen's edges. A strip of it always stays on the screen, and `/t05 reset` puts it back in the middle at its normal size.
- **Save as Auctionator lists** now makes one shopping list for each stage, "T0.5 Calc - Stage 1 - Bracers" to "T0.5 Calc - Stage 4 - Helm and Chest", so you can buy for the stage you are on. What you already own is taken off the earliest stage that needs it, and a stage with nothing left to buy gets an empty list. The single "T0.5 Calc" list from before is no longer updated: delete it in Auctionator.

## 0.5.1

- The README that comes with the addon is new, written around the four tabs with a screenshot of each: what the Overview, Quests, Shopping list and Sets tabs show, the slash commands, where the prices come from and how the cost is worked out.
- T0.5 Calc is now on CurseForge, so the CurseForge app installs and updates it. Nothing in the game changes from 0.5.0.

## 0.5.0

- **A Sets tab.** It shows every Tier 0.5 piece of the class on show, with a section for each version the game offers, so a Druid sees Feline, Astral, Guardian and Mender, each with its eight pieces. Each piece says its slot and the stage that gives it, shows a tick when you have it, and has the game's own tooltip with its stats when you hover it. The tab opens at the version you have the most pieces of.
- On the Quests tab, "Reward by specialization" now has each specialization as a small button. Hover one to see that version's pieces (a tick on the ones you have), click it to open the Sets tab at that version.
- **WoW Forever's own Tier 0.5 pieces are recognised.** The game gives a version of each piece with an item of its own, not the Classic item the addon looked for, so "0 of 8 T0.5 pieces" stayed at zero and a stage you had already finished was not noticed. Every version's pieces now count as the piece, and a bank visit remembers them.
- The Quests tab's columns line up: the way buttons are in one column, the NPC who gives the quest in the next, and the figures after them. Their headings stay at the top while you scroll: Have, AH price, Craft, Cost.
- The Shopping list shows each priced section's total in a bar at the bottom of the section, instead of in its header.
- Loot that the auction house lists says **buy/farm**, with the AH price, instead of only farm. It is still not counted in the total, since you can farm it. Loot that binds when picked up, and quest items, still say farm.
- **Waypoints for what you farm.** Magma Core (Magma Lord Bokk), the Fel Elemental Rod (Vi'el), the Scorched and Frozen Ectoplasm, Druidical Remains, the Starbreeze Village Relic, the Brilliant Sword of Zealotry and the Soul Ashes of the Banished have a way button too. Bokk's and Vi'el's points are the ones Wowhead's guide gives; the others are a spot among the mobs' spawns on Wowhead's map. Items with no one place (the samples, Volcanic Ash, Stable Ectoplasm, anything inside a dungeon) have none.
- On the Overview, a T0 piece you do not have and cannot buy (Bind on Pickup) says where it drops on its card, for example "Rivendare · Strat", and its tooltip names the boss and the dungeon.
- The big figure on the Overview is gold and silver in text, as everywhere else. The game's coin pictures came out blurred and far larger than the digits.

## 0.4.0

- The Shopping list tab has two buttons. **Search the AH for all of it** searches the auction house, in Auctionator's Shopping tab, for everything you still have to buy, all at once, with the amounts you need (the auction house must be open). **Save as Auctionator list** saves the same list in Auctionator as "T0.5 Calc", replacing the last one, to run whenever you are at the auction house. An item that is cheaper to craft is searched for as its reagents, and the Bind on Equip T0 pieces you do not have are on the list when "Buy missing T0 pieces on the AH" is on. Both use Auctionator's own documented search and shopping list calls.

## 0.3.0

- Quests are marked as the game marks them: a gold **!** on the first quest you can pick up, a grey **?** while it is in your log, a gold **?** once it is finished and ready to hand in, and a check mark when it is turned in. The Overview's next step wears the same mark. (The first quest used to show a ? from the start, which looked like a finished one.)
- A small **way** button beside each quest and NPC name points TomTom at the NPC, with the same `/way` lines Wowhead gives (Deliana, Mokvar, Mux Manascrambler, Anthion Harmon). Falrin Treeshaper and Bodley stand inside dungeons, where there is no point on the map to give: their button says where they are. Without TomTom, the click shows the `/way` line in chat.
- `/t05 quests` also says which quests are in your log and which are ready to hand in.
- A minimap button, with the addon's new logo (a gold coin with an upgrade chevron): click it to open the window, drag it round the minimap, and `/t05 minimap` hides it or shows it again. If LibDBIcon is already loaded, the button is registered there instead, so a minimap button bar can collect it. The logo is also the addon's icon in the addon list.

## 0.2.0

- Quests you have turned in are checked off and minimized: a turned-in quest shrinks to one line, and a stage that is all turned in to its header. Click either to open it again. Another class's quests, which you are only planning, are never minimized.
- Forever's own copies of the class quests are recognised (an Alliance Shaman's and a Horde Paladin's included), so a stage is not missed when the game flags Forever's quest ids rather than the original ones.
- `/t05 quests` lists every quest of the chain with what the game says about it, so you can see for yourself which ones it reads as turned in.

## 0.1.0

- A new window. The Overview tab shows what is left to pay as one big figure, where the gold goes, your route through the four stages, the next step with what to bring to it, and every T0 piece with its price. The Quests and Shopping list tabs are redrawn to match. Pick any class and faction to plan its set: the window takes the class's color.
- T0 pieces now have prices. They were never looked up before. A Bind on Equip piece shows what it costs on the auction house, a Bind on Pickup piece says it drops, and a piece nobody listed says that. The new switch "Buy missing T0 pieces on the AH" counts them in the total.
- Auction House To Go's saved prices (when that addon is installed) fill in what Auctionator has not seen, then TradeSkillMaster.
- A stage whose items are not all priced yet shows "+" or "?" instead of a cost that looks complete. The Quests tab opens at the stage you are on. Your Argent Dawn standing is on the Overview, since it decides what the Hallowed Brazier costs.
- `/t05 scale 0.8` makes the window smaller or larger.

## 0.0.1

- First version. It works out the gold cost of the Tier 0 to Tier 0.5 (Dungeon Set 2) upgrade for all nine classes, and lists every quest in the chain and every item it needs.
- Prices come from Auctionator's last scan, or from TradeSkillMaster if that is what you have. Type `/t05` to open it.
