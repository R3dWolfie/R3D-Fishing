# The Coconut, a home that travels

A big, slow, round submarine with one cosy room inside. You walk about in it while a friend steers, put your own furniture in it, and swim in and out through a pool in its floor. When it comes up, it's a tiny island with a palm on it.

![The Coconut on the water, somebody at the wheel behind its mouth](coconut/face.webp)

## Getting one

1. Buy the **Coconut** idea for $900 in the Under water row. It comes after the Submarine.
2. Take the hammer, right click and open the **Docks** tab. The **Coconut dock** goes on deep water beside a floor or the far end of the pier. It takes 4 m of water, three cells out and one to each side.
3. Look at the post with the bell and press **E** to build the Coconut: 60 planks, 24 copper, 20 glass, 20 fibre, 10 rope and 6 gears.

![In its sling between two palms](coconut/dock.webp)

The dock does what the others do: name it, paint it, open its basket, put fittings in, and ring the bell to bring it home.

## Living in it

At the dock, **E** sits you down at the wheel. **E** again lets go of it, and you walk about: under water, on the way, at any depth. It's dry and warm in there and there's always air.

Take the hammer to put your things in, as at home: beds, sofas, tables, lamps, chests, a clay stove, up to 60 of them. The hull is wall and roof, so none are needed. Everything costs what it costs at home, comes back when you take it away with **X**, and travels along. Sleep in your bed and you wake up aboard, also after a black out. It counts as a [cosy room](walls/README.md#cosy-rooms).

The little winter tree, the cushion nest for two, the record player, the kettle, the hanging chair and the ship in a bottle fit under its round ceiling, and [presents](PRESENTS.md#on-board) can wait in there for somebody.

![A home inside](coconut/home.webp)

## In and out

- **The pool:** look into it and press **E**, or walk in, and you swim under the ship. Swim up into it, or look at the ship and press **E**, and you're back inside. It works at any depth, and on the sea floor too. When the ship goes fast, slow down first.
- **The top:** at the surface, the ladder and its hatch lead up to the sand. Sit down there, fish, or hop over the rope into the sea. **E** climbs back up. When the captain dives, everybody on top comes inside first.

![Up on the sand](coconut/top.webp)

## Steering

| | |
|---|---|
| Seats | Six. The first one steers, behind the big window |
| Speed | 2.6 m/s, 3.4 with the run key |
| Safe to | 80 m, 130 m with a thicker shell, 200 m lined with warm stones |
| Fittings | Nine: all but the claw, the drill and the bowl. See [submarines and their fittings](SUBMARINE_TOOLS.md) |

**Ctrl** goes down, **Space** goes up, **F** lights the lantern. Let go of the wheel and it stays where it is, at any depth. Near the bottom, hold **Ctrl** and it sets itself down on its three feet. Its windows glow at night, and the compass shows where you left it.

![Parked on the sea floor at night](coconut/night.webp)
![The pool from below](coconut/pool.webp)

## How it works

- `CocoHull` (`src/ship/coco_hull.gd`) has the shape as sums: the husk, the windows, the pool, the sand. `Base.water_level` asks it, so air, cold, swimming, rain, wind and voices all know that it's dry in there.
- `shaders/hull_dry.gdshaderinc` tells the sea, the rain and the weeds where the two nearest hulls are, so none of them is drawn inside.
- Inside there's no haze. The windows draw the water themselves (`shaders/coco_glass.gdshader`), as thick as the way through it, so half a window can be under the waves. `Mood.aboard` sets the light.
- `CocoWalk` says where the floor is, `CocoHands` what E does. Furniture is `Cabin`, the same as on the Willow. `ShipRoom` describes the room of each ship: how high its floor is, where a thing may stand, what stays free.

Tests: `tools/test.sh coconut`, and `--coop` with a guest. Pictures: `tools/shots.sh /folder coconut`, or some of them: `coconut:face,home,night`.
