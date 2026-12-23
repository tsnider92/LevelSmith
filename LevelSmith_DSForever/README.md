# LevelSmith: DS Forever

Shows LevelSmith's guide on the AYN Thor's bottom screen, in DS Forever's Professions room.

DS Forever draws the guide: a Guide tab with the current step (what to craft, how many, the materials, when and where to train),
a card at the top of the recipe list, and "Track guide", which puts the step on Home. It keeps LevelSmith's own panel off the top
screen.

## Install

In DS Forever: Settings > Add-ons > LevelSmith > Install. By hand: copy both `LevelSmith` and `LevelSmith_DSForever` into
`World of Warcraft\_forever_\Interface\AddOns\` on the Thor.

It needs DS Forever's companion add-on (WowCompanion). Without it, this add-on does nothing.

## What it sends

- `{"type":"lsguide"}`: the current step, through DS Forever's own channel, only when it changes, plus a quiet repeat every 30 seconds.
- `{"type":"lsshop"}`: the shopping list, only while the bottom screen has it open.
- `{"type":"lspick"}`: a recipe the player picked in LevelSmith.

In a DS Forever version with buttons in the Guide tab, presses come back through its `WC.professionKeys`: another recipe for the step,
another trainer, another profession (LevelSmith's picker, on the top screen), the shopping list and its reach, and whether the guide follows LevelSmith's advice.

It reads LevelSmith's public `LevelSmithAPI` and changes nothing in DS Forever's add-ons. Gathering professions are not sent: DS
Forever has no page for their steps yet.

## Tests

From the repository root: `lua5.1 tests/dsforever.lua`.

All rights reserved. LevelSmith is a fan-made add-on, not affiliated with or endorsed by Blizzard Entertainment.
