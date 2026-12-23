# Living under water

A plan for a home on the sea floor that starts as one little glass room and ends as a place you never have to leave. Everything is a part you add when you want it. Nothing here is needed on land, and nothing on land is needed once you're settled down there.

## The ladder

| Step | Where | You travel in | You live in | Sparks come from | You eat |
|---|---|---|---|---|---|
| 1. First dips | 0 to 12 m | flippers, then the **Hazelnut**, a quick little submarine for one | one pod with a hatch | a hand crank, sun through the shallows | what you catch |
| 2. A reef home | to 25 m | Hazelnut with its first fittings | pods joined by glass tunnels, a round window with fish behind it, a bed | sun flowers near the surface, a pot that burps sparks from scraps | first sea beds |
| 3. It runs itself | to 45 m | **Walnut**, or a Hazelnut with a thicker shell | a dome, an indoor pool for the submarine, workshop and kitchen | tide wheels, the scrap pot, jars that fill for the night | sea crops, mussels, a fish pen, seaweed kitchen |
| 4. The warm deep | to 100 m and more | Walnut lined with warm stones | rooms lined with warm stones | caps on hot springs | things that only grow in the dark |
| 5. A home that travels | anywhere | the **Coconut**, a big slow submarine with rooms inside and a berth for the Hazelnut | in it | its own glass of sparks, filled on a warm spring | a planter under the window |

Each step pays for the next one: what the first home makes goes into the second submarine, and what the second submarine brings home goes into the deep rooms.

## Rules everybody building this keeps

- **Simple.** One short sentence says what a thing does. Look, press a key, done.
- **Parts, not levels.** Rooms, fittings, generators and beds are single things that click together in any order. A fitting taken out of one submarine goes into another.
- **Bonus, never punishment.** Rooms stay dry and full of air, also without sparks, in old worlds too. Sparks add light, warmth, quick air, glowing gardens and working machines. Nobody drowns at home, nothing floods, nothing attacks.
- **Our own look.** Nuts, shells, glass, copper, clay and warm stones; round and chubby.
- **It says what it does.** Depth, sparks and growth are told in the short look-at words the game already has.
- **Two can live there.** A second player always has something to do.
- **Old worlds keep everything.** Pods, ships, tools and upgrades people already have stay and keep working, and turn into the new parts where that fits.

## Who builds what

| Part | Ideas go in | Code goes in |
|---|---|---|
| Submarines: the Hazelnut and the fittings | branch Sea, cards (2,1) (3,1) (1,2) (2,2) (3,2) | `src/ship/`, new files start with `sub_` |
| The home: rooms, domes, towers, pools, depth | branch Under water, rows 0 and 1 | `src/reef_home/` |
| Sparks under water | branch Power, cards (2,2) (3,0) (3,1) (3,2) (0,2) | `src/sea_power/` |
| Food under water | branch Under water, rows 2 and 3 | `src/sea_farm/` |
| The Coconut | branch Under water, row 4 | `src/ship/`, files start with `coco_`. [A home that travels](COCONUT.md) |

What the parts promise each other:

- `Power.KINDS` stays the one list of what makes, stores and uses sparks.
- A room is dry when `world.base.is_room(cell)` says so. Domes and tunnels answer it like pods do.
- A bed, lamp, generator or fitting works in any dry room and says so when it can't.
- A submarine takes sparks from a jar aboard; docks and indoor pools fill it from the grid they stand on.
