# T0.5 Calc (the addon)

A World of Warcraft addon for the WoW: Forever client (interface 16001; it also loads on Classic Era). It works out the gold cost of the Tier 0 → Tier 0.5 (Dungeon Set 2) upgrade for all nine classes, and lists every quest in the chain and every item it needs. Prices are read from Auctionator (TradeSkillMaster as a fallback). Plain Lua, no libraries. Repository: `ceramicwhite/Tier-05-Helper`, branch `main`.

## Layout

The addon is the repository's root. The game's folder, and so the zip's, is `T05Calc` (the TOC's name), not the repository's name.

- `T05Calc.toc` lists the files the game loads, in order.
- `Data.lua`: the quest chain, the item list and every class's set pieces, typed in by hand. `Core.lua`: the engine (inventory, quest progress, Auctionator prices, totals) and the `/t05` commands. `UI.lua`: the window.
- `tests/` runs the real `Data.lua` and `Core.lua` in plain Lua with the few game functions they call stubbed (`test_engine.lua`), and checks the data against itself and the README (`test_data.lua`). **`UI.lua` is only checked to compile**: nothing runs it outside the game.
- `scripts/package.sh` builds `dist/T05Calc-<version>.zip`. `.pkgmeta` and `CHANGELOG.md` are for CurseForge's packager.

## Commands

- `lua tests/run.lua`: all tests. CI uses Lua 5.4. Run them before every commit.
- `scripts/package.sh`: builds the zip.
- Release: bump `## Version` in `T05Calc.toc` and `T05.version` in `Core.lua` (a test asks that they match), add a `## x.y.z` entry to `CHANGELOG.md` (a test asks for it; it is the changelog CurseForge shows), commit, then push a tag `vX.Y.Z` that equals it. `.github/workflows/release.yml` runs the tests and publishes the GitHub release. If CurseForge is wired up, its packager (fired by a webhook on the same tag push) builds its own zip from `.pkgmeta`; a tag with `beta` or `alpha` in it is filed as that.

## How we work here

- Write the test first and watch it fail.
- Commit messages: `feat:`, `fix:`, `docs:`, `ci:` or `chore:`, then what and why, ending with the co-author trailer the session was given. Do not commit or push unless asked.
- Keep the repository free of personal paths, emails, tokens and project ids: it may be made public.
- The game cannot be run from here. A change checked only by the tests, and above all any change to `UI.lua`, is not verified in the client: say so.
- The data comes from Wowhead, ConquestCapped and the 1.12 database (see the comments in `Data.lua`). Changing an id or a price source means checking it against one of them, not guessing.
