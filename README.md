# LevelSmith

A step-by-step leveling guide for eight crafting professions, 1 to 300, for the WoW Forever client.

LevelSmith shows what to craft next, how many to make, what you still have to buy, and where to train. It sits beside your profession window and follows the profession you open.

**Professions:** Alchemy, Blacksmithing, Cooking, Enchanting, Engineering, First Aid, Leatherworking and Tailoring.

## What it does

- **CRAFT NOW card.** The recipe to make at your current skill, how many to make, and its materials. The material counts already subtract what is in your bags and bank.
- **Real prices only.** With Auctionator installed, costs come from its auction data. An item with no price shows "no price" and is left out of the total. LevelSmith never guesses a price.
- **TRAINING card.** The next rank to train, whether you can train it yet (skill and level needed), and the trainer's name and location for your faction. Ranks that come from a book or a quest say so.
- **Go there.** Sends you to the trainer with TomTom, a map waypoint, or LevelSmith's own on-screen arrow. Auto picks the best one you have.
- **Shopping list.** Everything the route still needs, minus what you already hold. Materials you will craft yourself along the way are counted as crafted, not as things to buy.
- **Click a recipe to show it.** Click the recipe on the card, or any step in the route list, and your profession window switches to it.
- **Your layout.** Dock it beside the profession window or let it float, resize it from 70% to 150%, set the background opacity, or switch to the compact view (right-click the panel).

## Install

1. Close the game.
2. Copy the `LevelSmith` folder into `World of Warcraft\_forever_\Interface\AddOns\` so that `LevelSmith.toc` sits directly inside it.
3. Start the game and make sure LevelSmith is ticked on the AddOns list at character select.

## Getting started

1. Open a profession window (K). The guide appears beside it.
2. Follow the CRAFT NOW card. When the TRAINING card says READY NOW, press Go there.
3. Type `/ls settings` to change the layout, navigation, size and opacity.

## Commands

| Command | What it does |
| --- | --- |
| `/ls` | Show or hide the panel |
| `/ls settings` | Layout, navigation, size and opacity |
| `/ls shop` | Shopping list window (`/ls shop chat` prints it in chat) |
| `/ls open` | Show the craft-now recipe in your profession window |
| `/ls options [chat]` | Crafting options: every recipe that still gives points, with cost, profit and the cost of a skill point |
| `/ls craft [n\|all]` | Craft the craft-now recipe without clicking (good for a macro or a controller) |
| `/ls go [rank]` | Walk to a trainer: journeyman, expert or artisan |
| `/ls next`, `/ls stop` | Other trainer, cancel navigation |
| `/ls prof <name>` | Switch the guide to another profession |
| `/ls status` | Every profession at a glance |
| `/ls dock`, `/ls float` | Choose the layout |
| `/ls scale <70-150>`, `/ls alpha <40-100>` | Panel size and background opacity, in percent |
| `/ls nav <auto\|tomtom\|blizzard\|arrow>` | How trainer directions are shown |
| `/ls compact`, `/ls lock`, `/ls reset` | Compact view, lock position, reset position and layout |
| `/ls help` | Every command |

`/levelsmith` and `/lsmith` work in place of `/ls`.

## Compatibility

- Built for the WoW Forever client (interface 16001). Other clients are not supported.
- Auctionator and TomTom are optional. Without them LevelSmith still works: prices are left out, and directions use the map waypoint or the built-in arrow.
- Recipe names are matched in English, so other game languages may not work well.

## Early release

This is the first public version. Enchanting has had the most testing in the game. The other seven routes are newer, so a step may need fixing. If a step looks wrong, or clicking a recipe does not switch your window, type `/ls debug` and send the lines it prints.

## License

All rights reserved. See `LICENSE`.

LevelSmith is a fan-made addon. It is not affiliated with or endorsed by Blizzard Entertainment. World of Warcraft is a trademark of Blizzard Entertainment, Inc.

## Releasing (maintainers)

Releases are built by GitHub Actions (`.github/workflows/release.yml`, the BigWigs packager):

1. Add the new version's notes to the top of `CHANGELOG.md` (a `## 0.9.5` heading) and commit.
2. Push to the `release` branch (`git push origin main:release`); the workflow tags the commit with that version. Or push a tag
   yourself (`git tag 0.9.5 && git push origin 0.9.5`), or publish a release with a new tag on the website.
3. The workflow uploads `LevelSmith-0.9.5.zip` to CurseForge and to a GitHub release, and adds `LevelSmith-DSForever-0.9.5.zip`
   (LevelSmith plus LevelSmith_DSForever) to the same release for DS Forever.

One-time setup: the repository secret `CF_API_KEY` (a CurseForge API token), `## X-Curse-Project-ID: <id>` in `LevelSmith.toc`,
and Settings > Actions > General > Workflow permissions set to read and write.
