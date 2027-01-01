# The island cable

Your sparks go further than your own lamps. Lay a cable over the sea floor to an island, and its windows, lanterns and a string of lights come on at dusk. You see them from your own beach, and in the morning the island pays.

**Island cable** ($4000 in the Power row of Ideas, after First sparks) brings the **cable house** (10 planks, 8 copper, 4 glass, 4 rope, 2 gears).

## The trip

1. Put the cable house by your sparks, within 7.5 m of something on the grid. One is enough for a world.
2. Look at it and right click: the big drum is on your back, and the cable runs out behind you.
3. Get in a boat. The drum sits in it, turns and clicks, and the cable sinks to the sea floor behind you. Any boat will do. The Hazelnut pulls the drum along, and without a boat you can swim with it. A balloon leaves it behind.
4. The compass and the line on the screen say where the nearest island without a cable is, and how far.
5. On the jetty is a post with a socket. Look at it, from the boat or from the planks, and right click. A light comes along the cable, and the lamps show what they can do.

With a friend, one steers and the other has the drum. Both can do something else meanwhile.

The drum can't be lost. When whoever has it goes to sleep, leaves or is suddenly far away, it stands or floats where it was, with a flag, and it's on the compass. Anybody can take it from there. The cable house winds it in from anywhere. Turn round on the way and the cable comes back in, and it's always long enough.

## What you have left over

**The islands only get what nobody at home wants.** Lamps and machines come first, then everything that asks for sparks by itself, then your jars until they're full. Only what is still there after that goes out. Nothing is ever taken out of a jar.

Each island keeps its sparks in a jar on the post and lights its lamps from it at night. With half a night's sparks the lamps are on for half the night. With next to nothing it stays dark, and nobody minds.

The cable house says how things stand in one line: "Sends 4.2 sparks a second to 3 islands. Yesterday brought $212". When nothing goes out it says why. The lamps over its window are the islands, brighter the fuller their jars.

The island you connected first gets its sparks first.

| Island | Sparks a night | A full night brings |
|---|---:|---:|
| Bobbin Hill | 2600 | $69 |
| Threadwind | 3200 | $85 |
| Kettle Bank | 3600 | $97 |
| Wickwater | 4400 | $141 |
| Velvet Brim | 5200 | $173 |

A hundred sparks are $2, and a dollar more for every 250 m from the pier. Where an island lies can differ in an older world, and then so does this a little.

## The money

It waits in the tin of the cable house. It belongs to whoever put the house up, and a fifth of what an island pays is for whoever brought it the cable. Each takes their own with a right click.

The tin holds five days. Then the cable rests until the owner has been there. If they aren't around, somebody else can look after the house from then on, and what was in the tin is kept for them.

Taken down, the cable house gives back what it cost and pays out the tin. The cables stay in the sea, and the next one you put up has them again.

## Evenings over there

With light the islanders stay up later. Purl has a radio, Marm a sign, Wicket a ring of lanterns that goes round, Moth a tall lamp and the moths that come with it, and Tuck fishes under a lamp at the end of the jetty. They have a few words to say about it too.

## What it brings in

Measured over ten days of 14 minutes, with all five islands connected. The home has four lamps that come on at dusk.

| Sparks | Made a second | A day | Pays for the idea in |
|---|---:|---:|---:|
| One wind turbine and nothing else | 5.1 | $112 | 36 days |
| One wind turbine, with lamps and a spark jar | 5.1 | $88 | 45 days |
| Two turbines, two sun flowers, a granny jar, lamps | 17.2 | $370 | 11 days |
| The same with two tide wheels | 27.2 | $556 | 7 days |
| Three turbines, three wheels, two sun flowers, a granny jar, lamps | 37.4 | $565 | 7 days |

$565 a day is the most there is. In the measurement a tide wheel is anything that makes 5 sparks day and night. For comparison, a good printer brings about $750 a day and the delivery boat up to $600, and both want things to sell.

A hand crank turned for a whole minute makes about $10 worth, so that's no way to earn.

## How it works

Code is in `src/island_cable/`. `island_cable.gd` runs on the host. Everything it knows is in the cable house's own data (`cable_data.gd` says what's in it), so it's saved with the world and a late joiner has it. Only cables without a house are in the save of the world itself.

`Power.step` calls `IslandCable.sell` before it works out the next second. What's in `grid.spare` then was made in the last one and nobody took it, neither the jars nor whoever calls `Power.take`. `burn` runs the islands' lamps from the same step, so a night you sleep through is a night like any other. Nothing is made up for time in which the world stood still.

While somebody lays a cable the host sends one point every four metres. Where the drum is drawn follows from the player or the ship it's on. A cable is stored as its corners. `sea_cable.gd` lays it on the ground in thin meshes of about 40 m, and they're only drawn within 74 m. `isle_lights.gd` makes one mesh of all the lamps of an island and one batch of dots for whoever looks from far away. Which lamp is lit when is in the shader.

- `tools/test.sh island_cable [--solo|--coop]` plays all of it. `PART=trip` runs one part, `PART=econ LIMIT=560` measures the table.
- `tests/island_cable_stage.tscn` makes pictures: `--out=/folder --only=boat,isles,far`.
- The sounds come from `tools/make_cable_sounds.py`.
