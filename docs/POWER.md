# Electricity

Buy **First sparks** in Ideas. With the hammer out, open **Power** in the piece picker. Stand within 14 m of a workbench or printer to assemble a power piece. The hammer uses materials from your pack and nearby chests. Cables are made as you hang them.

Hold **Use** at the hand crank for 6 sparks per second. Two people can turn it together for 12. A sun flower needs open sky and makes up to 8. A sail wheel makes up to 9 in a good breeze. A tide wheel sits on the sea floor and makes up to 6.5. Deeper water and the current at the edge of the map help it turn.

Pieces on touching parts of a building share sparks up to 7.5 m apart. You can extend that reach with another piece on the grid. The older wind turbine reaches 18 m on the same building. For a gap, pick **Copper cable**, click one post or power box, then click the next. Stand within reach of both ends. A cable spans up to 16 m and a post or box takes four. Pick the same two ends again to take down the cable and get the materials back.

The small and big jars hold 180 and 720 sparks. Any extra power fills them. When power runs low, lights dim and unattended machines slow or pause with their work saved. Look at a power piece for the grid's production, demand, charge, and estimated time left at the current rates.

The switch cuts power to the grid's appliances. An enabled dusk sensor turns its electric lights on at dusk. The garden pump waters dry crops within 4.5 m using a barrel, tank, still, or filter within 9 m. The music box plays when you turn it on and give it sparks. Both styles of fish tank have a light.

| Machine | Sparks per second while working | Speed with full power |
|---|---:|---:|
| Kiln | 3 | 1.75× |
| Saw bench | 2 | 2× |
| Electronics bench | 2 | 1.5× |
| Filament winder | 2 | 2× |
| 3D printer | 4 | 2× |
| CNC router | 5 | 2× |
| Lathe | 3 | 1.75× |
| Sewing table | 2 | 1.5× |

Queue work the same way as before. The winder, printer, CNC, and lathe run at their original speed by hand while someone works nearby. With sparks they can run on their own. The other listed machines also keep their original unpowered speed. The sun furnace still uses sunlight.

## Code mods and docks

Declare a consumer in `Power.KINDS` in `src/base/power.gd`. A code-driven dock with a 4-spark demand would use this entry.

```gdscript
Power.KINDS["dock"] = {"draw": 4.0, "external": true}
```

Register before loading pieces, or call `world.base.power.invalidate()` after adding the entry to a running world. In host code, call `Power.take(piece_id, amount)` with the number of sparks the current job needs. Use the returned amount to decide how much work it can do. A code consumer can draw up to its registered rate per second, from generation left over and then from jars. The return is zero until the host has stepped that grid. A `port` entry adds a cable terminal at that many metres above the piece's base. The `on_power_use(player, piece, kind)` mod hook can return a reason to refuse a switch or crank.

The host keeps charge and cable ends in piece data. Cable topology is rebuilt when the base changes. A saved cable uses the two piece IDs, so keep IDs stable when editing saves. Wind strength comes from `Power.wind_at(pos, time)`, which asks the wind of the world.

Protocol 5 players can still join in either direction. A 0.4.1 guest can build, fish, and share the base. It sees power pieces only after updating. A 0.4.1 host runs its original workshop rules.

## Pictures

| Pieces | Day | Night |
|---|---|---|
| Generators and jars | [Day](power/power-1-day.webp) | [Night](power/power-1-night.webp) |
| Cable, lamps and pump | [Day](power/power-2-day.webp) | [Night](power/power-2-night.webp) |
| Controls, music and aquariums | [Day](power/power-3-day.webp) | [Night](power/power-3-night.webp) |

Run `tools/shots.sh /tmp/power-shots power` to make the pictures on a hidden display.
