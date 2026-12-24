# The Coconut, a home that travels

A big, slow, round submarine with one cosy room inside. You walk about in it while a friend steers, put your own furniture in it, and swim in and out through a pool in its floor. When it comes up, it's a tiny island with a palm on it.

![The Coconut on the water, somebody at the wheel behind its mouth](coconut/face.webp)

## Getting one

1. Buy the **Coconut** idea for $1,800 in the Under water row. It comes after the Walnut.
2. Open your pack and make a dock, under **Sea**. The **Coconut dock** goes on deep water beside a floor or the far end of the pier. It takes 4 m of water, three cells out and one to each side.
3. Look at the post with the bell and right click to build the Coconut: 60 planks, 24 copper, 20 glass, 20 fibre, 10 rope and 6 gears.

![In its sling between two palms](coconut/dock.webp)

The dock does what the others do: name it, paint it, open its basket, put fittings in, and ring the bell to bring it home.

## Living in it

At the dock, a right click sits you down at the wheel. **Space** stands you up there, out at sea a right click lets go of the wheel, and you walk about: under water, on the way, at any depth. It's dry and warm in there and there's always air.

Make your things in the pack and put them down inside, as at home: beds, sofas, tables, lamps, chests, a clay stove, up to 60 of them. The hull is wall and roof, so none are needed. Everything costs what it costs at home, comes back when you take it away by holding the left button, and travels along. Sleep in your bed and you wake up aboard, also after a black out. It counts as a [cosy room](walls/README.md#cosy-rooms).

The clay stove cooks here too, once there's wood or charcoal in it, and so do the oven, the bowl and the mill. A restaurant is something for the Willow: guests can't row down to you.

The little winter tree, the cushion nest for two, the record player, the kettle, the hanging chair and the ship in a bottle fit under its round ceiling, and [presents](PRESENTS.md#on-board) can wait in there for somebody. The fish clock and the season wreath hang on the round wall, and [fairy lights](PRESENTS.md#cosy-corners) go along it or across the room.

![A home inside](coconut/home.webp)
![In the hanging chair on the way, fairy lights along the wall](coconut/swing.webp)

## Sparks aboard

The glass drop over the big window is its store of sparks. **Park on a warm spring** and it's full in about a minute, sooner on a hotter one. At its dock it fills slowly by itself. Look at the glass to read how much is in it.

Everything that runs on sparks simply works while there are some: a shell lamp, a petal lamp, a jelly lamp, a warm basket and the lamps of a shelf garden. The lantern and the room glow warmer too. A full store lasts about a day. When it's empty those go out, and the ship sails, dives and keeps you dry as before.

![The glass drop over the window, full](coconut/sparks.webp)

## A garden inside

A **planter** and a **shelf garden** grow what they grow at home, by the light of the windows or the shelf's own lamps, with the same keys. Flowers go in pots and vases. The brass tap in the white wall gives coconut water: fill the can there, or drink. Compost, sprinklers, greenhouses and trees stay ashore.

![A planter under the windows](coconut/garden.webp)

## Fishing through the pool

Stand by the pool with a rod and right click: the line goes straight down through it, to the fish that live at the depth you're at, and the catch comes up the same way. The hook glass shows what's below. It works while the ship is parked or nearly still. When it sails off, the line comes in.

![A line in the pool, and what's below](coconut/fishing.webp)

## The Hazelnut comes along

Steer a Hazelnut close under the stern and a right click hangs it up in the ropes there. From then on it goes where the Coconut goes, also into the dock and into the save. It keeps its name, its paint, its basket and its own branch.

- At the pool **Ctrl** drops you straight into its seat, and a right click takes you back up.
- At its wheel **W** lets go, and it slips out below, clear of the hull. Deeper than its shell may go, rise first.
- One fits. When there's no room under the stern, it says so: rise a little.

![A Hazelnut in the ropes, on the way](coconut/hazelnut.webp)

## In and out

- **The pool:** look into it and right click, or walk in, and you swim under the ship. Swim up into it, or look at the ship and right click, and you're back inside. It works at any depth, and on the sea floor too. When the ship goes fast, slow down first.
- **The top:** at the surface, the ladder and its hatch lead up to the sand. Sit down there, fish, or hop over the rope into the sea. A right click climbs back up. When the captain dives, everybody on top comes inside first.

![Up on the sand](coconut/top.webp)

## Steering

| | |
|---|---|
| Seats | Six. The first one steers, behind the big window |
| Speed | 2.6 m/s, 3.4 with the run key |
| Safe to | 80 m, 130 m with a thicker shell, 200 m lined with warm stones |
| Fittings | Eight: all but the claw, the drill, the bowl and the spark jar. See [submarines and their fittings](SUBMARINE_TOOLS.md) |

Other ships slide off its husk, and rays, turtles and whales swim round it. When a small ship has a rock behind it and can't get away, the Coconut stops against it.

**Ctrl** goes down, **Space** goes up, **F** lights the lantern. Let go of the wheel and it stays where it is, at any depth. Near the bottom, hold **Ctrl** and it sets itself down on its three feet. Its windows glow at night, and the compass shows where you left it, also when you come back to the world another day.

By one of the places where something wakes at night, turn the lantern off: the room and the spark glass go dim by themselves, and you see it all through the big window.

![Slow Fireworks from inside](coconut/fireworks.webp)
![Parked on the sea floor at night](coconut/night.webp)
![The pool from below](coconut/pool.webp)

## How it works

- `CocoHull` (`src/ship/coco_hull.gd`) has the shape as sums: the husk, the windows, the pool, the sand. `Base.water_level` asks it, so air, cold, swimming, rain, wind and voices all know that it's dry in there.
- `shaders/hull_dry.gdshaderinc` tells the sea, the rain and the weeds where the two nearest hulls are, so none of them is drawn inside.
- Inside there's no haze. The windows draw the water themselves (`shaders/coco_glass.gdshader`), as thick as the way through it, so half a window can be under the waves. `Mood.aboard` sets the light.
- `CocoWalk` says where the floor is, `CocoHands` what E does. Furniture is `Cabin`, the same as on the Willow. `ShipRoom` describes the room of each ship: how high its floor is, where a thing may stand, what stays free.

- `CocoThings` looks after what lives aboard: beds, pots, lamps, the music box and the tap. Each is a `Base.Piece` with a number below zero that isn't in the base, so the rules, hands and looks of the garden and the lamps work for it as they are (`Base.piece_of`). What changes is sent by itself, not with the whole ship. `CocoSparks` has the store.
- `CocoCradle` hangs the Hazelnut up: `Ship.Berth.HUNG`, and `slung` says on which ship. Everybody works out where it hangs from where the Coconut is. While it hangs, the hull that is swept is one round both.
- `CocoPool` is fishing through the pool, `CocoAside` keeps ships and animals out of the husk, `ShipPicture` draws the ships on the idea cards.

Tests: `tools/test.sh coconut`, and `--coop` with a guest. `COCO_PART=cradle,sparks` before it plays only those parts. Pictures: `tools/shots.sh /folder coconut`, or some of them: `coconut:face,home,night`.
