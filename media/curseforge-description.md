![LevelSmith](https://raw.githubusercontent.com/tsnider92/LevelSmith/main/media/00-banner.png)

## Level any crafting profession 1–300 without leaving the game

LevelSmith sits beside your profession window and tells you exactly what to craft next, how many to make, what you still need to buy, and when to train. Every route is checked against WoW Forever's own game data and against your own game, and it only ever uses real prices.

**Professions:** Alchemy, Blacksmithing, Cooking, Enchanting, Engineering, First Aid, Leatherworking, Tailoring.

![Always know what to craft next](https://raw.githubusercontent.com/tsnider92/LevelSmith/main/media/01-craft-next.png)

### What you get

- **CRAFT NOW card:** the recipe for your current skill, how many crafts are left, and the materials you still need after your bags and bank. Other options right under it: more recipes that give you points, with whether you can make them now or what they cost. Click the recipe to open it, or craft with `/ls craft`.
- **Route checked against your game:** WoW Forever has its own recipes. When you open a profession, LevelSmith checks every step against your recipe list, and the ROUTE line says "matches your game" or which steps differ. If your game shows a recipe grey, the card says so and names the best one you know that still gives points.
- **Training on time:** the TRAINING card lights up when your next rank is ready, names the trainer for your faction, and walks you there (TomTom, map waypoint or built-in arrow).
- **What next:** plain answers. The recipe for your next guaranteed point using materials you already have (never green, never gold on yellow), every other recipe that still gives points with what it earns or costs, materials worth selling instead, gear, weapons and class items you can craft that beat what you wear (armor counts, so it works from level 1), WoW Forever's best enchants for your bare slots (for every class and spec), Craftsman's Writs you can fill, and your Merchant's Favor.
- **Shopping list:** everything left to buy, to your next training or to 300, minus what you own, never double-counting what you craft along the way.
- **Profession planner:** see what leveling each profession to 300 would cost you at today's prices, cheapest first, before you spend a copper.
- **Craft in one press:** with the materials in your bags, the panel's first button crafts the whole step.
- **Send to Auctionator:** one click turns the shopping list into an Auctionator shopping list with the amounts, ready to buy.
- **Sell or disenchant?** Hover any green, blue or purple gear to see what it likely disenchants into, what that's worth at Auctionator's prices, and whether selling, disenchanting or the vendor pays more. Enchanters see when their route still needs those materials.
- **Farm instead of buying:** LevelSmith checks your level and gathering skills and tells you which materials you can farm yourself, how, where, and what that saves at auction prices.
- **Where to farm:** hover any material to see where to get it. LevelSmith learns where you actually loot each one and walks you back there; before that, it shows the usual spots for your faction.
- **Real prices only:** Auctionator's auction data, plus WoW Forever's own vendor prices for thread, dye, vials and flux. Items without a price are shown as such, never guessed.
- **Your layout:** docked or floating, compact view, 70–150% size, adjustable opacity, key bindings for controller play.
- **AYN Thor / DS Forever:** the companion add-on puts the guide on the bottom screen.

### Why an in-game guide beats a website

- **It knows where you are.** Your skill, your bags and your bank: the counts and the shopping list update as you craft, so you never scroll a page to find your step.
- **It checks itself.** Every route is checked against WoW Forever's own game data, and against your recipe list in game. If a recipe turns grey early, the card tells you and names what to make instead.
- **Real prices from your realm.** Auctionator's prices and Forever's vendor prices, so the cheapest route is the cheapest for you today.
- **It does the chores.** Shopping lists to your next training or to 300, one click to Auctionator, one press to craft the step, waypoints to trainers and to where you farm.
- **Forever's quirks built in:** Working Overtime, Mooncloth, the Loom, campfire kits, Triage and more, right on the step where they matter.

![Compare recipes](https://raw.githubusercontent.com/tsnider92/LevelSmith/main/media/02-crafting-options.png)

![Know what to buy](https://raw.githubusercontent.com/tsnider92/LevelSmith/main/media/03-shopping-list.png)

![Compact view](https://raw.githubusercontent.com/tsnider92/LevelSmith/main/media/04-compact-controller.png)

### Getting started

1. Install LevelSmith (Auctionator and TomTom are optional but recommended).
2. Open a profession window (K). The guide appears beside it with a 30-second tour.
3. Follow the CRAFT NOW card. When TRAINING says READY NOW, press Go there.

### FAQ

**Does it work without Auctionator?** Yes. You still get the full route, materials and training, and vendor-sold materials are priced. Install Auctionator and scan the auction house to price the rest.

**Does the upgrade advice fit my class?** Yes, all nine classes and their 27 specs. LevelSmith reads your talents (or set it with `/ls spec`) and only suggests gear, weapons and enchants that spec wants: no healing enchants for a Mage, no weapon-damage enchants for a Feral Druid, Shadow Power for a Warlock. Its level-60 enchant picks match the WoW Forever class guides (Method, Timesaver, Rankedboost) for every spec, and use Forever's own enchant amounts.

**Why does a step say it differs from my game?** WoW Forever changes some recipes. LevelSmith always follows what your game says. Click the ROUTE line (or type `/ls check`) and post the lines in a comment so the route gets fixed for everyone.

**Is it heavy on performance?** No. With no profession window open it does no work at all, and it only redraws when something on screen changes. It was tuned on the AYN Thor handheld.

**Which game languages work?** English is fully supported. Other languages may not match every recipe yet.

**Where do I report a problem?** In the comments here or on [GitHub Issues](https://github.com/tsnider92/LevelSmith/issues). Include the output of `/ls check` or `/ls debug`.

### Commands

`/ls` show or hide · `/ls settings` · `/ls shop` · `/ls plan` · `/ls advice` · `/ls auto` · `/ls check` · `/ls craft` · `/ls go` · `/ls help` for everything.

[Changelog](https://github.com/tsnider92/LevelSmith/blob/main/CHANGELOG.md) · [Source and issues](https://github.com/tsnider92/LevelSmith)

*LevelSmith is a fan-made add-on, not affiliated with or endorsed by Blizzard Entertainment. Images show LevelSmith's own windows; prices in them are illustrative.*
