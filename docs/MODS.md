# Making mods

A mod is a folder with a `mod.json`. Put it in the mods folder (menu: Mods, Open mods folder) or in a server's `mods/`.
Two complete examples are in `examples/mods/`.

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
      "crops":   {"melon": {"name": "Melons", "seconds": 300, "gives": {"melon": 3}, "looks": "pumpkin"}},
      "seeds":   {"melon": 25},
      "fish":    [{"id": "sunny", "name": "Sunny", "depth": [2, 12], "weight": [0.5, 2], "value": [10, 30], "body": 1, "colors": ["#f7c23a", "#fff0b8", "#ef7f32"]}],
      "rules":   {"growth": 2}
    }

- The `free_ideas` rule opens all ideas when set to `true`. The `free_building` rule opens them too.
- Use the id of something that exists to change it. A new id adds it.
- Recipe places: `hand`, `workbench`, `campfire`, `kiln`, `sunfurnace`, `sawbench`, `solder_bench`, `winder`, `printer`, `cnc`, `lathe`, `sewing`, or a piece of your own with `"station": true`.
- Pieces can have `seat`, `store` (a chest), `station`, `power`, `sun`, `small` (fits on tables), `flat`, `dry`, `wet`, `light`.
- An item with `"crop"` is a seed, with `"place"` it puts down that piece.
- Fish bodies: 0 sprat, 1 butterbelly, 2 grumpfish, 3 eel, 4 gob, 5 moonjaw, 6 loach. Or give it a `model`.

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

    tools/pack_mods.py my_mods/ out/ --name "My mods"

Upload `out/` anywhere on the web and give people the address of `mods.json`. They add it under Mods, Browse. Downloads are checked against the list, and only plain files inside the mod's own folder are unpacked.

## Plan: Steam Workshop

Not built yet. It needs the game to be on Steam first (a $100 app fee and an app id), then:

1. Add the GodotSteam extension and sign in through Steam.
2. Mods page gets a Workshop tab: subscribed items are folders on disk, and they're already in the right shape, so `Mods.scan()` only has to look in one more place.
3. A "Share on Workshop" button that uploads a mod folder with a picture.
4. Steam friends: invite and join without addresses or open ports, next to the normal servers.

Mod lists on the web keep working for people without Steam.
