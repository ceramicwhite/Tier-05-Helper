# Changelog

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
