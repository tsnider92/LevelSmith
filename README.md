# LevelSmith

A step-by-step leveling guide for eight crafting and four gathering professions, 1 to 300, for the WoW Forever client.

LevelSmith shows what to craft next, how many to make, what you still have to buy, and where to train. It sits beside your profession window and follows the profession you open.

**Professions:** Alchemy, Blacksmithing, Cooking, Enchanting, Engineering, First Aid, Leatherworking and Tailoring, plus Mining, Herbalism, Skinning and Fishing.

## What it does

- **Choose a profession.** `/ls` shows every profession as a tile with what it makes and your skill in it. Click one and its guide opens and stays on screen. If you haven't learned it yet, the guide starts with the nearest trainer and what to bring.
- **CRAFT NOW card.** The recipe to make at your current skill (when you finish a step, the card says STEP DONE for a moment and moves on), how many to make, and its materials. The material counts already subtract what is in your bags and bank. Under them, OTHER OPTIONS lists other recipes that give you points right now, with whether you can make them from your bags or what they cost (a green + marks gear that's an upgrade for you); click one to craft it instead. The Upgrade line names the best gear you can make.
- **Gathering routes.** For Mining, Herbalism, Skinning and Fishing the card shows what to gather at your skill, in the game's difficulty colors, and the zones for your faction. Mining names the smelting that still gives points, Skinning the highest beast level you can skin, and Fishing the lure that stops fish getting away. `/ls prof mining` or "Keep on screen" keeps the panel up while you gather. Click a zone you've gathered in before to go back to your best spot.
- **Real prices only.** Costs come from the auction house and from what vendors you visit actually ask, whichever is cheaper. One click on Check prices at the auction house looks up everything professions use, and with Auctionator or TradeSkillMaster installed LevelSmith uses theirs. A card says when a material your route needs is much cheaper than usual. Materials vendors usually sell (thread, dye, vials, flux) are marked "vendor". An item with no price shows "no price" and is left out of the total. LevelSmith never guesses a price.
- **Route check.** When you open a profession, LevelSmith checks every step of its route against your game's own recipe list. The ROUTE line says "matches your game", or how many steps differ (click it for the list, or type `/ls check`). Where they differ, the craft card follows your game.
- **One menu.** Every window has a menu at its left: Professions, Best move, Next, Route, Shopping, Pair, Alts, Gear, Costs and Settings. The next page opens where the last one was.
- **Pair.** Two professions side by side (Mining with Blacksmithing or Engineering, Herbalism with Alchemy, Skinning with Leatherworking, Fishing with Cooking): what to gather for each skill range of the one you craft with, and whether your gathering skill is high enough yet.
- **Best move.** What to do now, from what you have: craft from your materials, train, sell what nobody needs, sell and make something cheaper, send materials to an alt, switch to an alt, or buy for your cheapest profession, each with the points or gold it brings.
- **Earn gold.** What to craft or gather and sell at your own auction prices, for you and your alts, and which recipes are worth learning.
- **Cheaper route.** When other recipes would save you gold at today's prices, the Route page says so and switches with one click, and back.
- **Specialize.** The paths of Blacksmithing, Leatherworking and Engineering: what each makes, what to bring and who to see.
- **Poisons.** For rogues: what to brew up to your cap, what it takes and the way to the vendor.
- **Alts.** Gear your characters can make for each other: what to craft here and which alt to send it to, and which alt can craft an upgrade for the character you are on. Each character is remembered as you last left it (log in once, and open its profession windows once).
- **Gear.** What your professions can make for you and your alts, from the recipes your characters know: gear that beats what you wear from every profession you have (judged for your spec, armor included), enchants you know for pieces that have none, what to craft and send to an alt, and what an alt can craft for you. What you have the materials for comes first. "Learn and craft" adds recipes you don't know yet (tailoring, leatherworking, blacksmithing, engineering) for you and each alt, with where to get the recipe: trainer, vendor and price, auction house, quest or drop. A click leads there. LevelSmith reads the recipes when a profession's window is open, so open each one once.
- **Looks.** Eight colors for the windows, one of them your class color (Settings).
- **Next.** A tab above the guide. It gives plain answers, from your recipes, bags, gear and prices: the recipe for your next guaranteed point (your own materials first; never green, and yellow only when your materials cover it), every other recipe that still gives points with what it earns or costs per craft (Show all lists them all), materials worth selling because only green and grey recipes still use them, Craftsman's Writs you can fill, and your Merchant's Favor with where to spend it. Let the craft card follow it with one switch.
- **TRAINING card.** The next rank to train, whether you can train it yet (skill and level needed), and the trainer's name and location for your faction. Ranks that come from a book or a quest say so. At a skill cap (75, 150, 225) without the next rank, the craft card says TRAIN FIRST, because crafting gives no points until you learn it.
- **Go there.** Plans the way to the trainer and draws it on the world map and minimap, with flights (the ones your character has discovered), boats, zeppelins, skyships and the tram when it's far. LevelSmith's own arrow leads from step to step, in one of four looks you pick by picture; Settings can use TomTom or a map pin instead. On foot the path goes around hills, walls and water and prefers roads. The walking maps come with LevelSmith and are made from the game's own terrain by `tools/walkmaps`.
- **Disenchant advice.** Hover any green, blue or purple gear: what it likely disenchants into (with chances), what that's worth at Auctionator's prices next to its auction and vendor price, and whether to sell, disenchant or vendor it. Enchanters see when their Enchanting route still needs those materials. `/ls de off` turns it off.
- **Farm instead of buying.** Next lists the materials your route needs up to your next training that you can farm yourself (by your level and your Skinning, Herbalism, Mining or Fishing skill): how, where, and what it saves at auction prices. The craft card's Farm line names the best one for the step, and the shopping list tags them "farm". What you can't farm yet says why.
- **Where to farm.** Hover a material on the card or in the shopping list to see where to get it: the places you've actually looted it first (click to walk there), then the usual spots for your faction, labeled as classic-era spots that may differ on WoW Forever.
- **Profession planner.** What leveling each profession to 300 would cost you at today's prices, cheapest first (Professions › Costs, or `/ls plan`).
- **Craft in one press.** With the materials in your bags, the first panel button becomes "Craft N" and crafts the step.
- **Material tooltips anywhere.** Hover a material your professions use, in your bags, the auction house or a link, for how many you need, how to get it, the best place and what else to farm on the same trip. Hold Shift for every spot.
- **Farm together.** Materials you can farm in the same zone are grouped into one trip on the craft card and on the Next page.
- **Your whole route on one page.** Route in the menu lists every step to 75, 150, 225 or 300: the craft, its materials and what it still costs at your prices, less what you already have. It says the skill your gold reaches, marks where to train, and shows a cheaper recipe on the step where one would save you gold today.
- **Net cost.** The Shopping tab and the planner show what selling the route's crafts brings back (vendor price, up to the auction price) and the net cost; the planner ranks professions by it.
- **Cheaper alternatives.** Where a route step has an alternative recipe, LevelSmith prices both at your prices and the craft card says when the alternative is clearly cheaper.
- **Your bags.** At a vendor, one line says what to sell at auction, disenchant or vendor; `/ls bags` lists each item.
- **Trainer recipes first.** The route uses recipes trainers teach and only sends you to a vendor when no trainer recipe covers those skill points. "Vendor recipes, even far away" in Settings brings back the vendor recipes that take fewer or cheaper crafts. Which recipes trainers teach comes from [Talents Forever](https://talentsforever.com/professions) (CC BY 4.0).
- **Something wrong?** `/ls report` shows a box with your version, step and last error to copy, without character or realm names, and the address of our CurseForge comments. `/ls quiet` hides chat lines you didn't ask for.
- **Buy at the vendor with one click.** At a vendor who sells something your route still needs, a card beside the window lists the amounts and the total, for this step or up to your next training. Nothing is bought until you click; what's cheaper at auction is left out.
- **Click a material to go and get it.** In the guide and the shopping list, a click leads to the nearest vendor who sells it, or else to the nearest auction house; right-click farms it (below). Everywhere else in the game (bags, the profession window, vendors, chat links) hold Alt as you click. When the vendor is a long trip, you choose between that and buying closer by. Vendors come from [MetaBot.GG](https://metabot.gg/en/wow-forever/vendors/trade-goods), plus every vendor you open yourself.
- **Farm now.** The Farm button beside a material, or a right-click on it, leads to a farming round and round it, stop by stop, with the whole round on both maps. Rounds go through the areas a material is known for (from [MetaBot.GG](https://metabot.gg/en/wow-forever/map/farming), counted in Classic's world data), or through your own spots once you have looted it in five places in a zone. Not every zone has one yet. `tools/loops/build_loops.py` makes them.
- **Send to Auctionator.** One button turns the shopping list into an Auctionator shopping list with the amounts, ready to buy at the auction house.
- **Learn this first.** When your route's next recipe isn't one you know, the card tells you to learn it before you craft, from whom, and shows the way. It also names the recipes the next steps need, with the skill you need them by.
- **One list for all your characters.** On the Shopping page, All characters adds up what every crafting profession on your realm and side still needs, minus what any of them holds, with who each material is for: class, level and profession.
- **Mail helper.** At the mailbox a card lists your characters with what you carry that each one needs. A click writes the name in the letter; you attach the items and press Send.
- **Shopping list.** The recipes to learn and the materials to buy for 1-75, 75-150, 150-225 or 225-300, or for the whole route, minus what you already hold. Materials you will craft yourself along the way are counted as crafted, not as things to buy.
- **Click a recipe to show it.** Click the recipe on the card, or any step in the route list, and your profession window switches to it.
- **Minimap icon.** Click it to choose a profession, right-click it for settings, drag it around the minimap, or switch it off in Settings. LevelSmith is also in the game's add-on menu by the minimap's calendar button.
- **Your layout.** Dock it beside the profession window or let it float, resize it from 70% to 150%, set the background opacity, or switch to the compact view (right-click the panel).

## Install

1. Close the game.
2. Copy the `LevelSmith` folder into `World of Warcraft\_forever_\Interface\AddOns\` so that `LevelSmith.toc` sits directly inside it.
3. Start the game and make sure LevelSmith is ticked on the AddOns list at character select.

## Getting started

1. Click the LevelSmith icon on the minimap (or type `/ls`) and click a profession, learned or not. Its guide opens and stays on screen; it also appears beside the profession window (K).
2. Follow the CRAFT NOW card. When the TRAINING card says READY NOW, press Go there.
3. Right-click the icon (or type `/ls settings`) to change the layout, navigation, size and opacity.

## Commands

| Command | What it does |
| --- | --- |
| `/ls` | Choose a profession |
| `/ls show`, `/ls hide` | Show or hide the panel |
| `/ls settings` | Layout, navigation, size and opacity |
| `/ls more` | What to do next: other recipes, farming, what to sell |
| `/ls gear` | Gear and enchants your professions can make for you and your alts |
| `/ls pair` | Two professions side by side: what to gather for the one you craft with |
| `/ls best` | The best move now: craft, sell, train or switch character, from what you have |
| `/ls earn` | What to craft or gather and sell, by what it brings you |
| `/ls specialize` | The paths of blacksmiths, leatherworkers and engineers |
| `/ls poisons` | What a rogue should brew next, and who sells the materials |
| `/ls alts` | Gear to make and send to your other characters, and what they can make for you |
| `/ls shop` | The Shopping tab (`/ls shop auc` sends it to Auctionator) |
| `/ls open` | Show the craft-now recipe in your profession window |
| `/ls help all` | Every command |
| `/ls auto [on\|off]` | Let the craft card follow the Next page's advice |
| `/ls spec [name\|auto]` | The spec upgrades are judged for (default: the talent tree with the most points) |
| `/ls plan [chat]` | Profession planner: each profession's cost to 300 at today's prices |
| `/ls de [on\|off]` | Disenchant advice in item tooltips (and the bag summary at vendors) |
| `/ls bags` | The gear in your bags: sell at auction, disenchant or vendor |
| `/ls mat [on\|off]` | Farming help in material tooltips |
| `/ls new` | What's new in this version |
| `/ls check` | Check the open profession's route against your game's recipe list |
| `/ls welcome` | The start card for new players again |
| `/ls craft [n\|all]` | Craft the craft-now recipe without clicking (good for a macro or a controller) |
| `/ls go [rank]` | Walk to a trainer: apprentice, journeyman, expert or artisan |
| `/ls next`, `/ls stop` | Other trainer, cancel navigation |
| `/ls prof <name>` | Switch the guide to another profession (the panel stays on screen until you close it) |
| `/ls status` | Every profession at a glance |
| `/ls dock`, `/ls float` | Choose the layout |
| `/ls scale <70-150>`, `/ls alpha <40-100>` | Panel size and background opacity, in percent |
| `/ls nav <auto\|tomtom\|blizzard\|arrow>` | How trainer directions are shown |
| `/ls compact`, `/ls lock`, `/ls reset` | Compact view, lock position, reset position and layout |
| `/ls help` | Every command |

`/levelsmith` and `/lsmith` work in place of `/ls`.

## Compatibility

- Built for the WoW Forever client (interface 16001). Other clients are not supported.
- Auctionator, TomTom and Shortest Path Forever are optional. Without them LevelSmith still works: prices are left out, and directions use LevelSmith's own arrow. If you'd rather have Shortest Path Forever lead the way, tick it in Settings, under Arrow.
- Languages: English, German, French, Spanish, Brazilian Portuguese, Russian, Korean, and Simplified and Traditional Chinese, following your game. Settings has a switch back to English. Other game languages show English text with your game's own recipe names. The translations are machine-made and not yet checked by native speakers: corrections are welcome, one line each in `Locales/`. In a game that isn't English, enchant advice on the Gear page leaves out the enchants in your own open Enchanting window, and `/ls` chat messages with lists stay partly English.

## Accuracy

WoW Forever has its own recipes and changes, so LevelSmith never takes the guide's word over your game's:

- Every route is cross-checked against WoW Forever's own game data (client build 1.60.1, tables from [wago.tools](https://wago.tools)): each recipe's skill colours, its exact materials, and vendor prices. Thanks to the [SkillUp Forever](https://github.com/cjber/skillup-forever) project, whose published extracts of that data made the check possible (nothing of it is bundled).

- Gathering routes follow the WoW Forever guides by [wow-professions.com](https://www.wow-professions.com/forever/mining-leveling-guide), [Icy Veins](https://www.icy-veins.com/wow-forever/herbalism-leveling-guide), [Method](https://www.method.gg/wow-forever/mining-in-wow-forever-leveling-guide-mining-items-enchants-trainers) and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/profession-trainers/), with node, herb and smelting skill levels from [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Forever_mining_techniques). A zone is listed when at least two of them name it for that skill; one that only a single guide names is marked "one guide only". The guides disagree on the character level the Journeyman and Expert Fishing ranks need, and the training card says so.

- Upgrade and enchant advice follows the WoW Forever class guides by [Method](https://www.method.gg/wow-forever), [Icy Veins](https://www.icy-veins.com/wow-forever/), [Timesaver](https://timesaver.gg/tools/wow-forever/bis/enchants), [Rankedboost](https://rankedboost.com/world-of-warcraft/forever/enchants/) and [Skycoach](https://skycoach.gg/blog/wow-forever/articles/best-enchants-in-forever), with enchant amounts from Rankedboost and [Blizzard Watch](https://blizzardwatch.com/2026/09/21/every-new-enchant-world-warcraft-forever/). At level 60, every slot pick for all 27 specs matches at least one guide's recommendation.

- Disenchant results follow the Classic disenchanting tables ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Disenchanting_tables)), which the [WoW Forever disenchanting guide](https://www.wow-professions.com/forever/disenchanting-guide) matches. Chances are averages, so a single item can still surprise you.

- Every route is checked against your game's recipe list when you open the profession (the ROUTE line, or `/ls check`).
- If your game shows the craft card's recipe grey, the card says so and names the best recipe you know that still gives points.
- Prices are only ever real ones: Auctionator, or what a vendor asked you.

If a step looks wrong, type `/ls check` (and `/ls debug` if a recipe click doesn't work) and send the lines on the project page. Routes are fixed from those reports.

## Two editions, one guide

LevelSmith comes in two editions, LevelSmith for desktop and DS LevelSmith for DS Forever, built from this repository with the same version number:

| | LevelSmith (desktop) | DS LevelSmith (DS Forever, AYN Thor) |
| --- | --- | --- |
| Shows the guide | Panel and windows beside the profession window | The bottom screen's Professions room; on the top screen a LevelSmith button that opens the guide window (step, recipes, shopping list), the profession picker, a card for a profession just chosen and the arrow to a trainer |
| Files of its own | `Main.lua`, `UI.lua`, `Settings.lua`, `Shop.lua`, `Options.lua`, `More.lua`, `Welcome.lua`, `Pages.lua`, `RouteChoices.lua`, `EnchantRoute.lua`, `SmithRoute.lua` | `DSForever/`, and `LevelSmith_DSForever/`, which feeds the bottom screen |
| File list | `LevelSmith.toc` | `DSForever/LevelSmith.toc` |
| Changelog | `CHANGELOG.md` | `CHANGELOG-DSForever.md` |
| Comes from | CurseForge and GitHub releases | DS Forever's Settings > Add-ons, from the GitHub release |

Everything else (recipes, routes, trainers, prices, advice, commands) is shared: change it once and both editions have it. A new shared file goes in both file lists; `tests/dsforever.lua` fails when one is missing. `tools/build_dsforever.sh <version>` builds the DS Forever package.

DS LevelSmith's folders, saved data and zip keep the LevelSmith names, because DS Forever's installer looks for them; `tests/test_dsforever_package.py` checks the package against its rules.

A release always has the desktop package. It has a DS Forever package when `CHANGELOG-DSForever.md` has a heading for that version.

### The virtual Thor

### Translations (desktop only)

The code writes English. `Locale.lua` translates each text on its way to the screen from `Locales/<language>.lua`, so a new or changed English text only needs a line there; without one it stays English. `Locales/Names.lua` holds the game's own names for items, recipes and zones: run `python tools/build_names.py` after adding any. DS LevelSmith loads none of this. `tests/desktop/test_locales.py` checks the lines and plays the windows in each language.

`tools/virtual_thor.sh` tests DS LevelSmith without a Thor. It fetches DS Forever, loads its game add-ons and DS LevelSmith together in a stand-in for the game, plays a level 7 character through Alchemy (choose, learn, craft to 75, train, on to 90), then draws the same run on DS Forever's own Professions room. It leaves a picture of both screens for every step. `--top` skips the bottom screen, which needs Java and the Android SDK. It runs on every pull request.

It isn't the real game: the client, its protected actions, the server, touch input and the Thor's speed can only be tested on a Thor.

## Checking the recipe data

For development, with Python 3.10 or newer:

```
pip install -r tools/requirements.txt
python tools/refresh_data.py              # pull the latest live build's recipes from wago.tools, rewrite Data.lua, then check
python tools/check_data.py                # check the routes against the saved game data, offline
python -m unittest discover -s tests      # test the route, training and shopping logic
python -m unittest discover -s tests/desktop   # play the desktop windows in a stand-in for the game (needs pillow and a Liberation font)
```

`tools/gamedata.json` is the saved copy of the game's recipes, one per line, so a refresh shows exactly what a new build changed. The offline check and the tests run on every pull request. The routes themselves are written by hand: when the check prints `OUTDATED`, correct that line in the profession's file.

## License

All rights reserved. See `LICENSE`.

LevelSmith is a fan-made addon. It is not affiliated with or endorsed by Blizzard Entertainment. World of Warcraft is a trademark of Blizzard Entertainment, Inc.
