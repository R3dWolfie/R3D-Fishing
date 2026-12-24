# Crumpet, an island that is somebody

A very old, very big turtle with a meadow on its back. It drifts from bay to bay, rests for a while, and lets you live on it for a bit. There's one Crumpet in every world, for everybody.

![Crumpet with its old apple tree](crumpet/face.webp)

## Finding it

A new world begins with it resting in sight of the pier. After that, look for a round green hill with a tree and gulls over it. It hums a slow tune while the sun goes down, and you hear that from far away. Once you've been aboard, the compass and the map show where it is.

![From the pier, at sunset](crumpet/pier.webp)

Every other morning it swims on, slowly, and is there before evening. It rests at eight places: by the home pier, near the islands where people live, over the Ferry Flats and between the two small islands in the south.

## On its back

Look at it from the water or from a boat and press **E** to climb on. **Space** hops off over the edge. You stand, walk, fish, eat, wave and hug as on a deck, also while it swims.

- **The puddle** is warm. Sit in it for a moment and you're warm right through and well rested.
- **The apple tree** has four honey apples a day.
- **Its shade** draws fish. They bite faster round it, and two kinds live nowhere else: Dozelings and Parasoles.
- **Scone, Muffin and Bun** are the small turtles. Pet them, or hold a vegetable and they come along. Now and then one falls over, or goes for a swim.
- **The flat place** at the back gets the most sun.

![In the warm puddle](crumpet/puddle.webp)
![Scone, Muffin and Bun](crumpet/small.webp)

## Vegetables

It likes them. Hold one out at its mouth and press **E**: from the water, from a boat, or over its nose when you stand on its head. Everybody's vegetables count together.

| Vegetables | What it does |
|---|---|
| 3 | It knows you all. The map shows the way it goes |
| 8 | It lets somebody sit on its head |

It takes carrots, peas, potatoes, tomatoes, pumpkins, sweetcorn, radishes, kale and glowcaps, and kelp, noodle kelp and sea grapes from the sea.

## On its head

Walk over its neck, press **E** and steer with the keys of a ship. It goes where you like, slowly, right up to your own pier. When you get up it stays there for a day. Then it swims back to its round by itself.

![Somebody steers](crumpet/head.webp)

## Night and seasons

It sleeps at night, its head on the water, with a bubble at its nose. The little caps on its back glow, and there are fireflies. Flowers cover it in spring, the tree turns in autumn, and in winter it wears a hat of snow.

![Asleep](crumpet/night.webp)

Nobody can build where it lies. When there's a house where it wants to rest, it rests beside it, and it always swims round what you've built.

## How it works

- `CrumpetWay` (`src/crumpet/crumpet_way.gd`) is the round trip and its timetable, in days of the shared clock. Where Crumpet is follows from the time alone, so nobody has to be told. The lists come from `tools/make_crumpet_way.py`, which looks for a way over the frozen heights, clear of the pier and of every place an island may have.
- When somebody steered it, or built in its way, the host makes a plan (`Crumpet.plan`): where it stays, when it sets off, which way it goes and when it's back on its round. Everybody gets the plan and works out the rest from the clock. `CrumpetChart` finds the way.
- `CrumpetHull` has the shell as sums: how high the meadow is at a spot, the puddle, the tree. The model is made from the same sums.
- `CrumpetHead` is the head and the neck: a few rows of numbers for its shape, where the mouth runs and where the scales lie. The model and whoever walks up there use the same rows. `CrumpetFace` swings and stretches the neck, and the head sits on its end.
- `Crumpet` is a `Ship` with a deck, but it isn't in the shipyard's list. `DeckWalk` keeps your place in its own space, `CrumpetWalk` says where the ground is and how the place is told to others.
- `CrumpetHands` is what E does, `CrumpetFace` moves its face, neck and flippers, `CrumpetKids` the three small ones. The host moves those and tells whoever is near.
- The world keeps the vegetables, today's apples, the plan and who stood on it (`state["crumpet"]`). Each player keeps whether they've been aboard and what they gave (`Save.crumpet`).

Tests: `tools/test.sh crumpet`, and `--coop` with a guest. Pictures: `tools/shots.sh /folder crumpet`, or some of them: `crumpet:face,puddle,night`. Its sounds: `tools/make_crumpet_sounds.py`.
