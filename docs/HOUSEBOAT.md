# The Willow, a houseboat

A wide, slow wooden boat with a round belly and a flat deck. Build rooms on it, put your bed in one, and take your home out to sea.

![The Willow out at sea, friends on the porch and the captain on the stern](houseboat/sea.webp)

## Getting one

1. Buy the **Willow** idea for $420 in the Sea row. It comes after the Acorn.
2. Open your pack and make a dock, under **Sea**. The **Houseboat dock** goes on the water right beside a floor or the pier. Its jetties reach two cells out to sea and one to each side, so that water has to be open and deep enough.
3. Look at the dock and right click to build the Willow: 46 planks, 10 rope, 16 fibre and 4 copper. It takes a little while to grow in its slip.

![The houseboat dock with the Willow tied up between its jetties](houseboat/dock.webp)

The dock does the same as the other docks: rename and paint the boat (the paint goes on its trim), open its basket, fit a brighter lantern or a bigger basket, and ring the bell to bring it home.

## Sailing

There is room for six. The first one aboard sits on the captain's barrel at the stern, high enough to see over the roofs. The movement keys steer, the run key goes a little faster, **F** lights the lantern at the bow. The Willow makes about 3.5 m/s, turns slowly and never dives. The paddle wheel at the back turns as it goes.

With rooms on deck the captain sits up a little taller, and while you steer, the roofs turn see-through on your screen: you look over the walls and down into your rooms, and the sea ahead stays in view. Everybody else sees the roofs as they are. Stand up and they are solid again.

![From the wheel of a Willow with a full roof: the roofs see-through, the rooms below, the sea ahead](houseboat/helm.webp)

Near its own dock, right click and it comes in by itself, turned round and ready to leave. Drifting in slowly by hand works too. Right click at a beach or a pier to step off.

## Walking about

Press **Space** to stand up. Walk anywhere on the deck: two steps up to the stern deck, out to the porch at the bow with its bench and flower boxes. Wherever the boat goes, you go with it, and turning or waves never throw you off. Run and hop to go over the low sides into the sea. Look at a seat on the porch or at the captain's barrel and right click to sit down again.

## Building rooms

Stand on the deck with a piece in your paws and right click, as at home.

- **Walls, windows, round windows, glass walls, doors, half walls and rails** go on the lines of a little grid of the boat's own, two cells across and three along.
- **Roofs and skylights** go on top. A roof needs a wall under it, or a roof next to it that has one.
- **Furniture** from the Home and Garden tabs stands anywhere on the boards: beds, chairs, the sofa, tables, the clay stove, lamps, rugs, bookshelves, chests, flower pots and more. Small things go on tables.
- The **fish clock** and the **season wreath** hang on a wall, from either side. **Fairy lights** hang between any two of your things, the lantern at the bow, the chimney and the rails, with the same keys as [ashore](PRESENTS.md#cosy-corners).

Every piece costs what it costs at home and gives everything back when you take it away by holding the left button. The boat holds up to 48 pieces, a string of lights counts as one. A piece can't hang over the side, stand on the porch bench, or go through a wall or other furniture.

Some things stay ashore: an open fire would burn the deck, so no campfires or kilns (a clay stove is safe), and nothing that needs the ground or the sea under it, like planters, rain barrels, fish traps and trees. Point at the deck with one of those and it says why. The [Coconut](COCONUT.md) does carry planters.

![A sitting room with a sofa, a bookshelf and a round window](houseboat/inside.webp)

## Living aboard

Everything you build works as it does at home.

- **Doors** open and close with a right click. Walls and closed doors stop you, open doors let you through.
- **Lamps** light up and go out with a right click, and the stove's fire too. With wood or charcoal in it the stove cooks, as at home, and an oven bakes.
- **Chests** keep their things, wherever the boat goes.
- **Chairs, stools, sofas and benches**: look and right click to sit, and **Space** to get up.
- Lamps, signs and chimes hang straight when she leans, and the wind gets to them out on deck, less so under a roof. Clocks go, the swing and the hammock sway with whoever sits in them, the kettle steams.
- **Beds**: by day, a right click makes it the bed you wake up in. At night it sleeps the night away once everybody is asleep. If you black out at sea, you wake up aboard, beside your bed. Under a roof, with lamps, seats, rugs, plants and a window near it, the bed is cosy and you wake up well rested, as at home ([cosy rooms](walls/README.md#cosy-rooms)).
- Rain and snow stay outside: none falls inside a roofed room, however the boat turns or rocks, and you stay dry under the roof, out of the wind too.

![The bed in the back room, under its own round window](houseboat/bedroom.webp)
![A rainy night on the porch, seen from the dry front room](houseboat/rain.webp)

Put the **restaurant sign** on her deck and the restaurant goes to sea: where she lies still, guests row over, and off an island other people than at home. [A restaurant at sea](RESTAURANT.md#at-sea)

Everything on board is saved with the boat and comes back with it, at its dock or wherever you left it. Friends see what you build and can build too. The host checks every piece: it has to be in reach, paid for and in a place it can stand.

![The Willow at dusk, the lantern lit](houseboat/dusk.webp)
![At night, a lit window and the paddle wheel](houseboat/night.webp)

## How it works

Furniture is one mesh for the whole ship (`Cabin`). The parts of it that move are a second one: `CabinMoves` gives every corner its hinge and how it moves, and `shaders/aboard.gdshader` moves them all in one draw, by the shared world time. Bulbs that twinkle and steam have a mesh each. No script runs for any of it, and a new piece only needs a line in `CabinMoves.draw`.

The rain is drawn on the graphics card around the camera and stops at a height map of roofs ashore. A boat moves, so `WillowRain` (`src/ship/willow_rain.gd`) hands `shaders/rain.gdshader` the few roofed houseboats nearby each frame: each boat's own space and which cells of its grid have a roof. A drop under one of them ends at the ceiling. `WillowRain.stop()` does the same sum for tests. The roofs are their own mesh in `Cabin`, so the helmsman's copy can make just them see-through (`Cabin.helm_view`, `HELM_SEE`); `Cabin.HELM_LIFT` is how much taller the captain sits.

Pictures: `tools/shots.sh /tmp/shots willow`, or name some: `helm_dock,helm_wheel,helm_sea,helm_rain,rain_window,snow_window`. Named on its own, `rain_proof` saves eight frames of a room on a rainy night with the roofs handed to the rain and eight without, to compare.
