# T0.5 Calc (WoW Forever)

Addon for **WoW Forever** (client 1.60.1, interface 16001) that calculates the gold cost of the T0 → T0.5 (Dungeon Set 2) upgrade, and lists every quest in the chain and every item you need, for all 9 classes. It also works on Classic Era.

## Installation

1. Unzip into `World of Warcraft\_forever_\Interface\AddOns\` so you end up with `AddOns\T05Calc\T05Calc.toc`.
2. Restart the game or type `/reload`.
3. Install **Auctionator** (Forever version) and run a full scan at the auction house: prices come from that scan. ([Auction House To Go](https://github.com/ceramicwhite/AuctionHouseToGo) and TradeSkillMaster are optional extra sources, see "Where prices come from".)

Running from a clone of this repository instead: the game wants the folder to be called `T05Calc`, like the TOC, so copy or link the clone there under that name.

## Usage

- `/t05`: opens the window (also from the **minimap button**, and from the minimap addon menu)
- `/t05 minimap`: hide the minimap button, or show it again. Drag it to move it round the minimap.
- `/t05 total`: total cost from scratch and amount left to pay, in chat
- `/t05 list`: what is missing, T0 pieces included, in chat
- `/t05 quests`: every quest of the chain, and whether the game says you have turned it in (a way to check what the addon reads)
- `/t05 price`: re-reads the prices and shows how many items and T0 pieces have one, and from where (scan diagnostic)
- `/t05 class druid`: view another class (warrior, paladin, hunter, rogue, priest, shaman, mage, warlock, druid)
- `/t05 faction horde`: view the other faction
- `/t05 scale 0.8`: make the window smaller or larger (0.5 to 1.5)

The window takes the color of the class it shows. Pick another class or faction at the top to plan its set; **My character** brings you back, and only your own character's quests and bags count towards progress.

### Tabs

- **Overview**: what is **left to pay** (or the total cost, when you are planning another class), where the gold goes (quests, vendors, auction house, T0 pieces), your route through the 4 stages with a price on each, the **next step** with what to bring to it, and the 8 **T0 pieces** you turn in, each with its price. A line at the bottom says what has no price yet and what your Argent Dawn reputation means for the Hallowed Brazier.
- **Quests**: the 4 stages and their 29 quests, with NPC, gold required, and required items (owned/required, AH price, crafting price, cost). The columns have headings that stay in view while you scroll. Each quest is marked as the game marks it: a gold **!** on the first quest you can pick up, a grey **?** while it is in your log, a gold **?** when it is finished and ready to hand in, and a check mark once it is turned in. Quests you've turned in are minimized to one line (a stage that is all turned in, to its header): click one to open it again. The tab opens at the stage you are on.

Where a quest's reward depends on your specialization, each specialization is a small button: hover it to see that version's pieces, click it to open the **Sets** tab at that version.

A small **way** button beside each quest points [TomTom](https://www.curseforge.com/wow/addons/tomtom) at the quest's NPC, with the same `/way` lines Wowhead gives for this chain. Falrin Treeshaper (the Dire Maul library) and Bodley (outside the Blackrock Spire entrance) stand inside dungeons, where there is no point on the map: their button says where they are instead. Without TomTom, the click shows the `/way` line in chat. What you farm has one too, where there is one place to go: Magma Core, the Scorched and Frozen Ectoplasm, the Bodley component items and the Fel Elemental Rod's vendor. Bokk's and Vi'el's points are Wowhead's; the others are a spot among the mobs' spawns on Wowhead's map. Your class's Bodley components are shown first, along with the spec-based set versions you can choose.
- **Shopping list**: everything you still have to get, grouped by where you get it: the auction house, the T0 pieces, vendors, and quest items and loot to collect, with what each costs and a Total bar at the bottom of each section that has prices. Loot that the auction house also lists says **buy/farm**, with its price (not counted: you can farm it). Two buttons at the top use Auctionator: **Search the AH for all of it** (at the auction house) searches for every item you still need to buy, all at once, in Auctionator's Shopping tab, and **Save as Auctionator list** saves the same list as "T0.5 Calc" to run later. An item that is cheaper to craft is searched for as its reagents.

- **Sets**: every Tier 0.5 piece of the class on show, one section per version the game offers (a Druid has four: Feline, Astral, Guardian and Mender; a Paladin, a Shaman three; a Priest, a Warrior two; the other classes one). Each piece shows its slot, the stage that gives it and a tick when you have it, and hovering it shows the item.

Of the AH price and the crafting price, the brighter one is the cheaper, and it is the one counted. Hover a row for details (AH buyout, crafting cost, scan age). Shift+click to link the item in chat.

The badge at the top right says where prices come from, how many of what you still need have one, and how old the scan is. Click it to read the prices again.

### The T0 pieces

Each piece shows what it costs on the auction house. A **Bind on Equip** piece is marked BoE and priced; a **Bind on Pickup** piece says where it drops (the boss and dungeon, shortened on its card and in full in its tooltip), because nobody can sell it; a piece nobody listed says so. Whether a piece binds on equip is read from the game, so it can take a moment after login, until the game has loaded the items.

### Switches

- **Count what I own**: items in your bags and bank (remembered on every bank visit) are subtracted from what is left to pay, and T0 pieces you hold count as done.
- **Buy missing T0 pieces on the AH**: adds what the Bind on Equip T0 pieces you do not own cost on the auction house. Turn it off if you will loot them yourself. On by default.
- **AH prices only**: craftable items are counted at the AH price of the finished item, without crafting. Useful if you lack the profession or it has a cooldown, like Mooncloth.
- **I summon the Duke** (Classic Era only): adds the materials for summoning the Duke of Cynders yourself.

## What's different in WoW Forever (handled)

- **Three Kings of Flame**: the 3rd king is Executor Asharell (level 62 elite, Burning Steppes), who drops the Ash of Asharell for the whole group. No more Duke of Cynders, no Twilight gear or Cenarion Circle reputation needed.
- **Rewards**: each turn-in offers a set version based on specialization. The cost is the same whichever version you pick.
- Class quests also exist for Horde paladins and Alliance shamans.

## How costs are calculated

- **Quest gold**: 20g (An Earnest Proposition) + 40g (The Ectoplasmic Distiller).
- **Vendors**: Fel Elemental Rod (40g, Vi'el) and Hallowed Brazier (estimated at 120g at Honored). Open Vi'el's and the Argent Dawn quartermaster's merchant windows once: the addon then captures the exact price shown by the vendor.
- **AH materials**: prices from the last scan. For craftable items (Delicate Arcanite Converter, Dark Iron Bar, Enchanted Leather, Mooncloth, Cured Rugged Hide, Stonescale Oil, Greater Eternal Essence, Flask of Supreme Power), the **AH price of the finished item** and its **crafting cost** are shown side by side, and the cheaper one is counted. Vials sold by vendors are not counted.
- **T0 pieces**: the AH price of each Bind on Equip piece you do not own, when "Buy missing T0 pieces on the AH" is on. A piece that is Bind on Pickup, or that nobody listed, adds nothing and is flagged.
- A stage whose price shows a **+** has an item without a price yet, so it costs at least that much.

### Where prices come from

For each item, the first of these that has a price:

1. **Auctionator**: its last scan.
2. **Auction House To Go** (optional): if you have it, the prices it saves for your realm and faction fill in what Auctionator has not seen. They are written when you log out or reload, so they can be a session old.
3. **TradeSkillMaster** (optional): its minimum buyout.

Item and quest names are shown in the game's language when cached, otherwise in English.

## License

Released under the [MIT license](LICENSE): use it, change it and share it freely.
