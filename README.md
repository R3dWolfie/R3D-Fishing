# R3D Fishing

Fish from the pier, dive under it, build in between. Alone or with friends.

## Download

1. Get the launcher for **[Windows](https://github.com/R3dWolfie/R3D-Fishing/releases/latest/download/R3D-Fishing-Launcher-windows.zip)**, **[Linux](https://github.com/R3dWolfie/R3D-Fishing/releases/latest/download/R3D-Fishing-Launcher-linux.zip)**, or **[Mac](https://github.com/R3dWolfie/R3D-Fishing/releases/latest/download/R3D-Fishing-Launcher-macos.zip)**.
2. Unpack the zip.
3. Start **R3D Fishing Launcher** and press **Play**. It gets the game and keeps it up to date.

Windows may say it protected your PC, because the program isn't signed. **More info**, then **Run anyway**.

The Mac version is tested on Apple silicon. It should run on Intel Macs too, but nobody has tried yet. If macOS blocks the app because it hasn't been notarized, try opening it once, then go to **System Settings → Privacy & Security → Open Anyway**. [Apple's instructions](https://support.apple.com/en-us/102445)

![Six round animals in little outfits standing on the beach](site/friends.webp)

![A manta ray gliding over the sea floor](site/manta.webp)

## Make mods

New food, fish, furniture and crops are a text file, no programming. Open **Mods** in the game, press **Open mods folder**, and follow **[Your first mod](docs/MODS.md#your-first-mod)**. With code you can do anything else. Examples to copy are in [examples/mods](examples/mods).

## Run a server

The launcher makes and runs them under **Servers**. For one without a screen: [docs/SERVERS.md](docs/SERVERS.md).

## From source

Made with Godot 4.8. All models are built in code, the sounds too.

    godot --headless --path . --import      # once, and after pulling new files
    godot --path .

**Play** has your three worlds, and under Multiplayer the servers you know, joining by address and opening your own world. **Resume** goes back to the last one. Port 9894, UDP and TCP.
The launcher in `launcher/` installs and starts any version and runs servers: `docs/RELEASES.md`.

Saves are in `~/.local/share/R3D Fishing/` (`%APPDATA%\R3D Fishing` on Windows).

## Controls

| Key | Does |
|---|---|
| Left mouse | Use what you're holding: cast and reel, chop, dig, build, water |
| Mouse wheel | Rod: how deep the hook hangs. Hammer: turn the piece |
| Right mouse | Pick a rod or hammer piece |
| X | Hammer: take a piece down (gives everything back) |
| 1 to 7, Q | Rod, axe, pickaxe, hammer, watering can, paint brush, bucket. Q is the last one |
| E | Pick up, open, use |
| Tab | Pack, hand crafting, fish log, the goal |
| M | Map |
| T or Enter | Chat, `/help` for commands |
| V | Hold to talk to people nearby |
| B | Glow bait on or off, or give a fish to a nearby manta or turtle |
| H | Call your sea companion |
| F | Lamp |
| Space / Ctrl | Jump, climb, swim up / swim down |
| F12 | Take a picture |
| F10 | Hide everything on screen |
| F11 | Fullscreen |

Every key can be changed under Settings, Controls, and prompts follow along.

## Settings

On the title and pause screens. They belong to this computer, not to a world, and live in `settings.json` next to the saves.

- **Picture**: three ready-made looks, window, pixel size, view, V-Sync, frame limits, brightness, shadows, distance, grass and more
- **Sound**: music, effects, nature and voices by themselves, and which speakers
- **Controls**: mouse, and two keys for everything
- **Game**: relaxed or tricky fishing, when time stops, saving, what's on screen
- **Comfort**: size of menus, shaking, blinking, colour-blind colours, captions, tap instead of hold
- **Online**: microphone with a test, how loud each person is, hiding addresses
- **Rules**: what one world plays by: the creature, hunger, air, growth, days, prices, free building, free ideas

A new setting is one line in `ROWS` in `src/settings.gd`, read with `Settings.now.<key>`. `tests/settings.gd` fails if nothing reads it.

## Base building

1. Pick up driftwood, stones and grass. Tab: make a hammer, axe and pickaxe.
2. Hammer, right click: place a workbench. It turns wood into planks.
3. Kiln (stone): copper and glass. Buy the Saw bench idea at the shop to make one and get three planks from every log.
4. Planters and a rain barrel for food, a campfire to cook it. Good meals give bonuses.
5. With the Rooms under water idea, a hatch in a deck and pods below it make dry rooms under water. A hatch in a pod's floor is a moon pool you can dive and fish through.

The Walnut idea opens the boathouse. Place it over water with the walkway facing a pier or floor, then build the ship at the dock. Use the movement keys to pedal and steer, Space and Ctrl to rise and dive, and F for the lantern. Use Ctrl to lower the cradle and back out. Ease into the boathouse bow first to dock again. The Round pool idea opens a cradle in a pod floor. Approach from below and rise into the opening. Use the dock to rename, paint, or upgrade the Walnut, open its basket, or ring for it when nobody is aboard.

Plant and tend six places in each bed with a hoe, seeds, water and compost. [Farming](docs/FARMING.md) covers crop care, flower crosses and mod crops.
Run `tools/test.sh garden` for farming and add `--coop` for two players.

Chop palms and pines for saplings. Click one in your pack to plant it in soil or sand.

Everything sits on one grid: 3 m cells, 2.5 m storeys, in line with the pier. Pieces need support: legs reach 9 m down, floors hang 3 cells past that, pods further. Chests within 14 m are used automatically when you build or craft.

The host's computer keeps the world (three slots). Each player keeps their own pack.

The map and the goal: `docs/MAP.md`.

Buy **First sparks** to make a hand crank, store power in jars, and light your base. [Electricity](docs/POWER.md) covers cables, the workshop, and power for mods.

## Ideas

Sell fish at the shop and spend the money on ideas. An idea opens pieces or recipes for everyone in that world. The lines show which ideas come first. Click a locked piece or recipe to see its idea. Line and air tank upgrades in the Ideas window belong to your own pack.

Old worlds keep the ideas for pieces already standing and gear players bring when they join. Free ideas opens the whole tree. Free building opens it too and removes building material costs.

## Rods

Right click with a rod in hand to see the collection and change rods. The marks on the trait bars show the starting rod's stats. Each rod has its own paint and charms. Buy rods at the shop, make them at a workbench with materials from your pack, or earn them through catches and achievements.

## Character

Open **Character** on the title or pause screen to choose your animal and its colours. Point at clothes to try them on, then click to wear the ones you own. Buy clothes with fish money or earn them through **Achievements**. Your outfit, clothes and achievements travel with you to other worlds and servers. Friends see changes as you make them.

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
    tools/test.sh ship             # the Walnut, both docks, collision, and saving
    tools/test.sh ship --coop      # host, driver, and late passenger over ENet
    tools/test.sh solo             # fishing, diving, the creature
    tools/test.sh workshop         # machines, flowers, paint, aquariums, sand castles, menus
    tools/test.sh power            # spark grids, cables, jars, and co-op cranking
    tools/test.sh character        # outfits, achievements, and the Character page
    tools/test.sh rods             # rod unlocks, fishing traits, saves, and picker
    tools/rods.sh /tmp/rods        # the rod display and picker on a hidden screen
    tools/test.sh ideas            # buying ideas, older saves, menus, sprinklers
    tools/test.sh settings         # every setting, keys, menu sizes, world rules
    tools/test.sh talk             # animal voices, typing, and chat between two players
    tools/test.sh caves            # caves and building underground
    tools/test.sh reef             # reef passages and building on the sea floor
    tools/coop_test.sh             # two copies over the network, including rod swaps
    tools/server_test.py           # a real server with several players, bans, voice, mods
    tools/mods_test.sh             # mod lists, including ones that misbehave
    tools/shots.sh /tmp/shots      # pictures of set scenes, on a hidden display
    tools/gpu.sh /tmp/gpu looks    # frame rates and window modes on the real graphics card, on a hidden screen
    tools/check.sh                 # script errors only

All models are built in code. `tools/make_sounds.py` makes the game sounds and `tools/make_talk.py` makes the animal voices. The font is Jersey 15 (OFL).
