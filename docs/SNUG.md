# Snow, a barrel sauna and zip lines

Three things for when it's cold out, or when you're at the top of the hill and the boat is at the bottom.

## Snow

In winter there's snow from the foot of the hills up, and down to the beach after a fall. It lies on the pier and on decks too, enough for snowballs. Look down at it and press **E** for three.

- **Left mouse** throws one. It's soft: a puff, and a white dab on somebody's fur for a while. Nobody is hurt or pushed.
- **E** again puts it on the ground, and then you walk. The ball grows while you push it, and you see where it went. Let go of it on a slope and it rolls on by itself.
- Push one ball up to another and press **E**: one goes on the other, the smaller one on top, and it has a face.

![A snow rabbit, a snow cat, a snow dog and their friends on the hill](snug/animals.webp)

What it is comes from what you give it. Look at it and click:

| You hold | It gets |
|---|---|
| Snow | ears, another kind with every click: bear, cat, rabbit, dog, mouse |
| A carrot | a nose |
| 2 wood | two arms |
| 3 stones | buttons |
| Nothing | **E** lends it the hat or the scarf you wear |

Your hat stays yours. Take it back whenever you like, or wait for spring: on the first day the animal starts to lean, the carrot slips, and by the evening there's a hat in the grass. Pick it up, or it finds its way home by itself. Whoever made it can take it apart with **X** and has everything back.

Who may throw snow at you is up to you: Settings, Online, **Snowballs**. The others' snow comes apart before it gets to you. Neighbours and islanders throw one back now and then, and they have an opinion about ears.

### Down the hill

A **Snow tray** is made by hand from 3 wood and 1 rope. Hold it at the top of a slope, click, and you sit on it. A friend looks at you and presses **E** to sit behind you. **W** pushes off, **A** and **D** steer a little, **S** brakes, **E** gets you up.

![Two on a tray](snug/tray.webp)

It goes round trees and rocks as well as it can, and stops in front of what it can't get round. It never ends in the sea.

## The barrel sauna

Buy **Barrel sauna** in the Garden row of Ideas, $110. It takes 18 planks, 8 stone, 3 copper and 1 glass. Put it on the beach, on a pier or on a deck by the water.

![Four in the barrel](snug/sauna.webp)

1. Hold **wood** and click it into the stove. One log burns for a bit over a minute, charcoal for twice as long. The lamp over the door is lit while it's hot.
2. Fill your **watering can** and pour it on the stones. Sea water will do. Steam makes it go more than twice as fast.
3. **E** sits you down. There's room for four. Hats stay outside, everybody gets a towel on their head.
4. When your cheeks are red, go and jump in the sea.

Sitting there keeps you warm for up to 5 minutes, and the jump in the sea after it for 15. That's the same **Warm inside** a hot soup gives you: cold water doesn't slow you down. If the barrel stands at the edge of a deck, the way out is the jump.

Neighbours come over when it's warm, in the afternoon and in the evening, once a day each. One place always stays free for you.

![Red cheeks](snug/rosy.webp)

It would roll about on a ship, so it stays ashore.

## Zip lines

Buy **Zip lines** in the Workshop row, $75. A post takes 5 wood and 2 rope.

![Two on their way to the pier](snug/zip.webp)

Set one post, and the rope is in your paws. Walk to where you want to go, and before you click it says how long the rope is and how far it goes down. One end has to be higher, it doesn't matter which you set first. It says so when it's too flat, too steep, too far (90 m) or when something is in the way, a tree for example. Look at a post that stands with the hammer to tie another rope to it.

- **E** at the upper post and you hang there. A friend can hang on beside you, paw in paw. **W** is the push.
- **E** or **Space** lets go, wherever you are. Over the sea that's the best part.
- It slows down before the other end and sets you on your feet.

![From up there](snug/own.webp)

Neighbours take it when it's on their way. If something gets built in its way later, nobody can go until that's gone.

## How it works

`src/outings/outings.gd` is the one node the world, the paws and the base ask, and it asks the three parts. Nothing is saved for the sauna and the ropes but what stands in their pieces. The snow keeps its balls and animals in the world's save under `outings`.

- **Snow** (`src/snow/`). `Snow.lies()` does the same sums as the ground's shader, so there's snow to pick up where you see it. The host keeps the balls and lets them grow from how far they were pushed, and works out where a snowball lands before it flies. Melting is one number from the clock. `snow_figure.gd` is a `Figure` made of two balls, so the wardrobe's hats and scarves fit. A lent hat never leaves its owner's wardrobe, so nothing can get lost. `sleds.gd` is the tray: whoever sits in front works out where it goes, everybody else follows them.
- **The sauna** (`src/sauna/`). How hot it is follows from three numbers and the clock. The host keeps who sits where and how red they are.
- **Zip lines** (`src/zip/`). `zip_course.gd` has the shape of a rope, how fast you go where, and what's in the way. The host only says when somebody went. From then on every computer knows where they are.

`tools/make_snow_sounds.py`, `tools/make_sauna_sounds.py` and `tools/make_zip_sounds.py` make their sounds.

- `tools/test.sh snug` goes through all three part by part, `flock /tmp/r3d-fishing-coop.lock tools/test.sh snug --coop` with a host and a guest.
- `flock /tmp/r3d-fishing-pics.lock tools/shots.sh /folder snug` takes the pictures, `snug:animals,two` some of them.
