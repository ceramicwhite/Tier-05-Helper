# Changelog

## 0.1.0

- A new window. The Overview tab shows what is left to pay as one big figure, where the gold goes, your route through the four stages, the next step with what to bring to it, and every T0 piece with its price. The Quests and Shopping list tabs are redrawn to match. Pick any class and faction to plan its set: the window takes the class's color.
- T0 pieces now have prices. They were never looked up before. A Bind on Equip piece shows what it costs on the auction house, a Bind on Pickup piece says it drops, and a piece nobody listed says that. The new switch "Buy missing T0 pieces on the AH" counts them in the total.
- Auction House To Go's saved prices (when that addon is installed) fill in what Auctionator has not seen, then TradeSkillMaster.
- A stage whose items are not all priced yet shows "+" or "?" instead of a cost that looks complete. The Quests tab opens at the stage you are on. Your Argent Dawn standing is on the Overview, since it decides what the Hallowed Brazier costs.
- `/t05 scale 0.8` makes the window smaller or larger.

## 0.0.1

- First version. It works out the gold cost of the Tier 0 to Tier 0.5 (Dungeon Set 2) upgrade for all nine classes, and lists every quest in the chain and every item it needs.
- Prices come from Auctionator's last scan, or from TradeSkillMaster if that is what you have. Type `/t05` to open it.
