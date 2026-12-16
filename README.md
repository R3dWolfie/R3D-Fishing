# Fishing Game

Co-op fishing on top, diving underneath. One ocean: every fish you can hook is really swimming down there.

## Play

    godot --path ~/Projects/fishing-game

One player picks **Host co-op**, the others type the host's address and **Join** (UDP port 24565, up to 4 players).
Each player keeps their own money, upgrades and fish log in `~/.local/share/godot/app_userdata/Fishing Game/save.json`.

On a fresh copy of this folder, run `godot --headless --path . --import` once first.

## Controls

| Key | Does |
|---|---|
| Left mouse | Use what you're holding: cast and reel, chop, dig, build, water |
| Mouse wheel | Rod: how deep the hook hangs. Hammer: turn the piece |
| Right mouse | Hammer: pick a piece |
| X | Hammer: take a piece down (gives everything back) |
| 1 to 5, Q | Rod, axe, pickaxe, hammer, watering can. Q is the last one |
| E | Pick up, open, use |
| Tab | Pack, hand crafting, fish log, the goal |
| B | Glow bait on or off |
| F | Lamp |
| Space / Ctrl | Jump, climb, swim up / swim down |
| F11 | Fullscreen |

## Base building

1. Pick up driftwood, stones and grass. Tab: make a hammer, axe and pickaxe.
2. Hammer, right click: place a workbench. It turns wood into planks.
3. Kiln (stone): copper and glass. Copper makes a saw bench, three planks from every log.
4. Planters and a rain barrel for food, a campfire to cook it. Good meals give bonuses.
5. A hatch in a deck and pods below it: dry rooms under water. A hatch in a pod's floor is a moon pool you can dive and fish through.

Everything sits on one grid: 3 m cells, 2.5 m storeys, in line with the pier. Pieces need support: legs reach 9 m down, floors hang 3 cells past that, pods further. Chests within 14 m are used automatically when you build or craft.

The host's computer keeps the world (three slots). Each player keeps their own pack.

The map and the goal: `docs/MAP.md`.

## Numbers worth tuning

- Items, recipes, crops, food: `src/items.gd`
- Building pieces and what they cost: `src/base/pieces.gd`
- Support, leg length, chest range: top of `src/base/base.gd`
- What trees and rocks give, and when they grow back: top of `src/world/harvest.gd`
- Hunger: `_get_hungry()` in `src/player/player.gd`. Day length: `src/world/clock.gd`
- Fish, depths, prices, strength: `src/fish/fish_db.gd`
- Shop upgrades: `src/save.gd`
- Reeling and tension: `_fight()` in `src/player/angler.gd`
- The thing in the trench: top of `src/lurker.gd`

The host runs the fish, the creature, the base and everything that grows. Each player moves themselves and fights their own fish.

When exporting a build, include `*.bin` and `*.json`, or the map will be missing.

## Tests

A bot plays through the real inputs. Always pass `--save=` so it doesn't touch your own save.

    tools/test.sh base             # gathering, building, farming, pods, saving
    tools/test.sh solo             # fishing, diving, the creature
    tools/coop_test.sh             # two copies over the network
    tools/shots.sh /tmp/shots      # pictures of set scenes, on a hidden display
    tools/check.sh                 # script errors only

All models are built in code, and `tools/make_sounds.py` makes all the sounds. The font is Jersey 15 (OFL).
