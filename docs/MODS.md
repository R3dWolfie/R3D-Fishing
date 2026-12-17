# Making mods

You need the game and a text editor. A mod is a folder with a `mod.json` in it.

## Your first mod

1. In the game, choose **Mods**, then **Open mods folder**. It's `%APPDATA%\R3D Fishing\mods` on Windows, `~/.local/share/R3D Fishing/mods` on Linux, and `~/Library/Application Support/R3D Fishing/mods` on Mac.
2. Make a folder in there called `cookies`, and in that a file called `mod.json` with this inside:

       {
         "id": "cookies",
         "name": "Cookies",
         "version": "1.0",
         "author": "You",
         "about": "My first mod",
         "items": {
           "cookie": {"name": "Cookie", "food": 20,
             "model": [
               {"rod": [0, -0.06, 0], "to": [0, 0.06, 0], "r": [0.42, 0.38], "sides": 10, "color": "#d09a5b"},
               {"blob": [0.14, 0.07, 0.08], "size": [0.07, 0.05, 0.07], "color": "#4a2c1d"}
             ]}
         },
         "recipes": [
           {"at": "campfire", "gives": "cookie", "cost": {"pumpkin": 1}, "seconds": 8}
         ]
       }

3. Back in the game, on the Mods page, press **Look again**. Cookies shows up: click its **Off** button so it says **On**.
4. Play. Press T and type `/give YourName cookie 3` to look at it without growing a pumpkin first.
5. Change something in the file, leave to the title screen, press **Look again** under Mods and play again to see it.

If there's a mistake in the file, the Mods page says around which line. Mostly it's a comma or bracket too many or too few, often at the end of the line before.

**More to copy from:** [examples/mods](../examples/mods) has this one, Strawberry Bay (a crop, a cake, a fish and a picnic table) and Party Server (code, with a command of its own). To get them all: the green **Code** button on GitHub, **Download ZIP**, then copy the folders from `examples/mods` into your mods folder.

For a server, put the mod in that server's `mods/` folder.

## What a mod can do

**Data** (`mod.json`) can add or change items, recipes, building pieces, crops, seeds in the shop, fish and rules. When a server uses it, players get it automatically while they're there. Nothing to install.

**Code** is for everything else, with no limits:

- `server.gd` runs on whoever hosts. Greet people, add commands, protect areas, start events. Players need nothing.
- `client.gd` runs on one player's computer, and only after they press "Allow code" for it. Servers never send code to players.

Code in a mod can do anything a program can. Only use mods from people you trust.

## mod.json

    {
      "id": "my_mod", "name": "My mod", "version": "1.0", "author": "You", "about": "...",
      "items":   {"cookie": {"name": "Cookie", "food": 20, "model": [...]}},
      "recipes": [{"at": "campfire", "gives": "cookie", "cost": {"pumpkin": 1}, "seconds": 8}],
      "pieces":  {"swing": {"name": "Swing", "tab": "Garden", "cost": {"plank": 4}, "size": [1.5, 2, 1], "seat": 0.5, "model": [...]}},
      "crops":   {"melon": {"name": "Melons", "days": 0.45, "liking": "thirsty", "gives": {"melon": 3}, "looks": "pumpkin"}},
      "seeds":   {"melon": 25},
      "fish":    [{"id": "sunny", "name": "Sunny", "depth": [2, 12], "weight": [0.5, 2], "value": [10, 30], "body": 1, "colors": ["#f7c23a", "#fff0b8", "#ef7f32"]}],
      "rules":   {"growth": 2}
    }

- The `free_ideas` rule opens all ideas when set to `true`. The `free_building` rule opens them too.
- Use the id of something that exists to change it. A new id adds it.
- Recipe places: `hand`, `workbench`, `campfire`, `kiln`, `sunfurnace`, `sawbench`, `solder_bench`, `winder`, `printer`, `cnc`, `lathe`, `sewing`, or a piece of your own with `"station": true`.
- Pieces can have `seat`, `store` (a chest), `station`, `power`, `sun`, `small` (fits on tables), `flat`, `dry`, `wet`, `light`.
- An item with `"crop"` is a seed, with `"place"` it puts down that piece. [Farming](FARMING.md#mod-crops) describes crop time and moisture.
- Fish bodies: 0 sprat, 1 butterbelly, 2 grumpfish, 3 eel, 4 gob, 5 moonjaw, 6 loach. Or give it a `model`.

Code mods can add an appliance or dock to the [spark grid](POWER.md#code-mods-and-docks).

Models are lists of shapes: `box`, `blob`, `rod`, `flower`, each with a `color`, `turn` in degrees and `glow` from 0 to 1. See Strawberry Bay.

If a mod is switched off, its things wait in the save and come back with it.

## server.gd

    extends ModScript

    func on_join(player, who):
        say("Hi %s!" % who)

    func on_command(player, word, rest):
        if word == "dance":
            say("%s dances" % Net.name_of(player))
            return true
        return false

Also: `on_start`, `on_stop`, `on_tick`, `on_leave`, `on_chat`, `on_build`, `on_take_down` (return a reason to refuse), `on_catch`, `on_harvest`, `on_day`.
To call: `say`, `tell`, `give`, `move`, `set_rule`, `players`, `is_admin`, `remember`, `recall`. The whole game is in reach through `world`.

## Sharing

The simple way: zip the folder and send it. The other person unpacks it into their mods folder.

As a list people can browse in the game (needs Python, and this repository):

    python tools/pack_mods.py my_mods/ out/ --name "My mods"

`my_mods/` has your mod folders in it. Upload `out/` anywhere on the web (GitHub Pages is free) and give people the address of `mods.json`. They add it under Mods, Browse. Downloads are checked against the list, and only plain files inside the mod's own folder are unpacked.

## Plan: Steam Workshop

Not built yet. It needs the game to be on Steam first (a $100 app fee and an app id), then:

1. Add the GodotSteam extension and sign in through Steam.
2. Mods page gets a Workshop tab: subscribed items are folders on disk, and they're already in the right shape, so `Mods.scan()` only has to look in one more place.
3. A "Share on Workshop" button that uploads a mod folder with a picture.
4. Steam friends: invite and join without addresses or open ports, next to the normal servers.

Mod lists on the web keep working for people without Steam.
