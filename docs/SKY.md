# Up in the air

A slow patchwork balloon for four, and what there is to see from it at night.

![Two friends in the basket over the home island](sky/friends.webp)

## The Dandelion

1. Buy the **Dandelion** idea for $540 in the Sea row. It comes after the Acorn.
2. Take the hammer, right click and open the **Docks** tab. The **Balloon stage** goes on a beach, a meadow or a deck, with open sky over it and no tree close by. It takes 12 planks, 4 rope and 4 fibre.
3. Look at the post with the bell and press **E** to build the Dandelion: 36 fibre, 12 planks, 12 rope and 4 copper. It fills with warm air in front of you.

The stage does what the other docks do: name it, paint it, open its basket, and ring the bell to bring it home from anywhere. Its **Looks** tab sews the balloon from your own colours: five kinds of patches from up to three colours, the basket, the cushion on the rim, and bunting round it.

### Flying

| | |
|---|---|
| **Space** | A flame, and up you go |
| **Ctrl** | Lets air out, and down |
| **W A S D** | Nudge it, with **Shift** a bit harder |
| **E** | Let go of the burner and walk about. It hangs still until somebody takes the handle again |
| **F** | The lantern, which shines down |

The wind does the rest. **Every height has its own wind**: between 10 and 70 m it turns once all the way round, so there's always a height that blows where you want to go. The numbers under the compass and on the dial in front of you say how high that is, and the red leaf shows where you're going now. The dandelion fluff in the air drifts with the wind of its height. Every morning the winds start somewhere else.

![The dial on the rim: 20 for north today](sky/dial.webp)

Near the ground there's hardly any wind. Come down while it's still a little way to go and nudge it the rest.

In the tests a bot flies from home to each island and to the lighthouse in 27 to 62 seconds with these keys, and back in 33 to 76.

### Landing

Anywhere: a beach, a meadow, a deck, the sea. It slides off trees, roofs and steep hills by itself. When something holds it up on the way, it rises until it's over it. Near its stage **E** lands on it. When everybody has got out it waits there, and when everybody has hopped off up in the air it comes down gently and waits below.

It doesn't like rain. In a shower it comes down by itself and stays low until it's over. Snow is fine.

### Up there

- **Hop over the rim** with **Space** and you float down under a dandelion, as slowly as you like. **Ctrl** goes faster.
- **Lean out** over the rim and look down. **E** drops a sandbag, and lighter by one the balloon hops up. If a friend is right below it lands on their head, softly. There are six, and landing fills them again.
- With a friend below and something in your paw, **left click** lets it down to them on a handkerchief. With **note paper** you write them a note first.
- **Fish.** The line goes all the way down. When one is on, a net comes down on a long rope.
- Play music, eat, wave and hug as on any deck.

![Hazel hopped off](sky/seed.webp)

Leave the game up in the air and you're back in the basket when you come back.

![After dark the flame lights it from inside](sky/night.webp)

## Star pictures

There are twelve of them, all our own: an acorn, a kettle, a teacup, a boot, a whale, a turtle, a snail, an umbrella, a mitten, a lantern, a duck and a key. They stand among the other stars. The sky turns a little during the night and once round in a year, so every season has four or five of them, and the turtle and the lantern take turns round the north.

![Through the telescope](sky/telescope.webp)

Build a **telescope** for 4 copper, 2 glass and 2 planks. It's in the **Garden** tab. There's one on the rim of the Dandelion too, at the back.

- **E** to look, move the mouse, **Space** steps back.
- A glint on the brass rim shows which way the next picture is. Get it into the middle, and a thin line joins its stars. From then on you see that line with bare eyes too.
- You don't need the telescope to find one. Sit down on a picnic blanket, in a hammock or on a bench, or lean on the rim of the balloon, and look at the same spot of sky for three seconds.
- With the first one you get a round **star card**. Hang it on a wall. What you've found is drawn on it, and everybody else can draw theirs in with **E**. It also says how many are left to find this season.
- By day the telescope brings the islands close. In the rain there's nothing to see.

![Two on a blanket, under the duck](sky/blanket.webp)

### A star with a name

Get a star into the middle of the telescope and press **E** to give it a name, after somebody, for instance. It stays up there for everyone in your world, and whoever finds it in a telescope reads the name and who gave it. You can name one every three days. A star that has a name keeps it.

## How it works

- `Balloon` (`src/sky/balloon.gd`) is a `Ship` with a deck, so the yard, the feet, the looks and the saves are the ones of the other ships. Whoever is at the burner flies it on their own computer and the host checks how far it got, the same as at a helm. `Winds` has the winds as sums over the shared clock.
- It's one convex shape, wide on top, that slides round what it touches. Empty it comes down by itself (`float_idle`). It rests on terrain, floors, its stage and the sea, and on nothing else.
- `BalloonModel` is the shape, `shaders/balloon_cloth.gdshader` the patches, the breathing and the light of the flame. `BalloonHands` is what the keys do, `BalloonStage` its dock.
- `Aloft` (`world.aloft`) has everything on the way down: sandbags, parcels, notes, dandelions, the net. Parcels go through `HandOver` and its tickets, so they're there exactly once.
- From up there things further off are drawn (`Settings.farther`), and the sea goes on until the haze has it (`Ocean.FAR`). Measured with a base of 621 pieces: 753 draws and 2.1 million triangles standing on the pier, 882 and 1.9 million looking down on it from 74 m, 511 and 1.5 million with the whole map in view. Physics takes about 3 ms in all three.
- `StarData` has the pictures, how the sky turns and the meshes: all stars are one of 1,500 triangles, each picture's line another. `shaders/star_glow.gdshader` makes them round and never smaller than a pixel. Where a star stands follows from the clock, so nothing is sent.
- `StarSky` (`world.stars`) is finding and naming. What somebody found is kept with them (`Save.stars`), the names with the world (`state["stars"]`). The host checks names: one per player every three days, cleaned like the names of dishes.

Tests: `tools/test.sh sky`, and `--coop` with a guest. `SKY_PART="fly stars"` before it plays only those parts, `SKY_LONG=1` flies to every island on two days. Pictures: `flock /tmp/r3d-fishing-pics.lock tools/shots.sh /folder sky`, or some of them: `sky:home,star_found`. Sounds: `tools/make_sky_sounds.py`.
