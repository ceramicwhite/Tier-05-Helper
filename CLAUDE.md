# T0.5 Calc (the addon)

A World of Warcraft addon for the WoW: Forever client (interface 16001; it also loads on Classic Era). It works out the gold cost of the Tier 0 → Tier 0.5 (Dungeon Set 2) upgrade for all nine classes, and lists every quest in the chain and every item it needs. Prices are read from Auctionator, then the saved prices of Auction House To Go if it is installed (`AHTG_DB.export.market`, the contract in that addon's `docs/export-contract.md`: read only, and only this realm's and faction's), then TradeSkillMaster. Plain Lua, no libraries. Repository: `ceramicwhite/Tier-05-Helper`, branch `main`.

## Layout

The addon is the repository's root. The game's folder, and so the zip's, is `T05Calc` (the TOC's name), not the repository's name.

- `T05Calc.toc` lists the files the game loads, in order.
- `Data.lua`: the quest chain, the item list and every class's set pieces, typed in by hand. `Core.lua`: the engine (inventory, quest progress, the price chain, totals, the T0 pieces' prices) and the `/t05` commands. `UIKit.lua`: colors, fonts and the small widgets (cards, toggles, item icons, the scrolling area), all drawn from colored textures, no Blizzard templates. `UI.lua`: the window (header, Overview, Quests, Shopping list, footer switches). `Minimap.lua`: the minimap button (made from the game's own ring textures, or registered with LibDBIcon when that is loaded) and the data object for display addons.
- `Media/` holds the textures (`logo.tga` for the addon list, `minimap.tga` for the button). The game cannot load SVG, so they are uncompressed 32-bit TGAs of a power-of-two size, made by `scripts/build-media.sh` (needs `rsvg-convert`, ImageMagick and python3) from the SVGs in `branding/`, which also holds the pictures for the CurseForge page (`t05calc-logo.png`, 400 x 400, is its project logo). `branding/` is development art: it does not ship in the zip. `tests/test_media.lua` checks the textures.
- `tests/` runs the real addon files in plain Lua with the game faked. `test_engine.lua` runs `Data.lua` and `Core.lua` with prices of its own; `test_data.lua` checks the data against itself and the README. `test_ui.lua` boots everything in TOC order inside `ui_stub.lua`, a strict widget stub (only real WoW methods exist, anchors resolve to rectangles, a font object resets color and alignment as the client does) through `boot_ui.lua`, which also runs the game's start-up events. The stub's text widths are estimates and it does not tie methods to widget types, so it proves the window works and fits, not that it looks right.
- `scripts/preview.lua` draws the window from the stub's layout as HTML (`lua scripts/preview.lua`, into `dist/preview`; screenshot the files with a headless browser). Use it to look at a UI change: fonts and icons are stand-ins, but spacing, alignment, colors and clipping are real.
- `scripts/package.sh` builds `dist/T05Calc-<version>.zip`. `.pkgmeta` and `CHANGELOG.md` are for CurseForge's packager.

## Commands

- `lua tests/run.lua`: all tests. CI uses Lua 5.4. Run them before every commit.
- `scripts/package.sh`: builds the zip.
- Release: bump `## Version` in `T05Calc.toc` and `T05.version` in `Core.lua` (a test asks that they match), add a `## x.y.z` entry to `CHANGELOG.md` (a test asks for it; it is the changelog CurseForge shows), commit, then push a tag `vX.Y.Z` that equals it. `.github/workflows/release.yml` runs the tests and publishes the GitHub release. If CurseForge is wired up, its packager (fired by a webhook on the same tag push) builds its own zip from `.pkgmeta`; a tag with `beta` or `alpha` in it is filed as that.

## How we work here

- Write the test first and watch it fail.
- Commit messages: `feat:`, `fix:`, `docs:`, `ci:` or `chore:`, then what and why, ending with the co-author trailer the session was given. Do not commit or push unless asked.
- Keep the repository free of personal paths, emails, tokens and project ids: it may be made public.
- The game cannot be run from here. A change checked only by the tests and the preview, above all any change to `UIKit.lua` or `UI.lua`, is not verified in the client: say so. (Never yet checked in the client: the fonts, the class icon sheet, the scrolling bar, and whether the game's bind type for the T0 pieces arrives where `Core.lua` reads it, the 14th value of `GetItemInfo`.)
- The data comes from Wowhead, ConquestCapped and the 1.12 database (see the comments in `Data.lua`). Changing an id or a price source means checking it against one of them, not guessing. That goes for the NPCs' map points too (`D.npcWay`, from Wowhead Forever's guide to this chain): an NPC inside a dungeon has none, and none is invented for him.
