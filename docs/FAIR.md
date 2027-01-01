# A ferris wheel and an arcade corner

![Eight acorns turn by the sea](fair/day.webp)

Two ideas in the Big plans row. Both run on [sparks](POWER.md).

| Idea | Costs | Brings |
|---|---:|---|
| Ferris wheel | $7,500 | the wheel: 50 planks, 24 copper, 14 glass, 8 gears, 6 rope and 2 circuit boards |
| Arcade corner | $2,000 | two cabinets: 6 or 7 planks, 3 or 4 copper, 3 glass and 2 circuit boards each |

## The ferris wheel

One for the whole world. It stands on level ground near the water, or on a deck of three by two floors. It needs open sky above it and some air on both sides, where the acorns swing out.

1. Give it sparks: 5 a second while it turns. One wind turbine does it in a good breeze.
2. Swimmers come out of the sea and queue at the ticket stand. They hang their swim rings on the striped post.
3. An acorn stands at the platform. Click it and the next ones climb in, one or two at a time. They pay $14 each.
4. Pull the **lever** and it turns. Pull it again and it stops at the next acorn worth stopping for: somebody who has had their round, or an empty one.

What they give when they get out depends on how it was, up to $16 each:

- a second round,
- a stop while they're at the top, once or twice,
- and not too long in the queue.

Left alone it lets people in and stops for them by itself. They pay for the ticket then, and nobody tips. The coins wait in the jar on the stand.

![The pier from up there](fair/top.webp)

**Get in yourself.** E at the platform, and if nobody has the lever it sets off on its own. Look round as you like. A friend fits beside you: look at them and E leans on them, paw in paw. E again and it stops for you at the bottom.

When the sparks run out it turns on slowly, by hand, until everybody is down. Hold the lever to help. Whoever sits in it when somebody takes the wheel down stands on the ground beside it.

At night it lights up, and you see it from far out at sea.

![At night](fair/night.webp)

## The arcade corner

![Somebody plays and the next one watches](fair/people.webp)

| Cabinet | For | |
|---|---|---|
| **Deep hook** | one | Hold the button and the hook goes down, let go and it comes up. Everything on it counts at the top, and more at once counts more. A jellyfish takes it all |
| **Crab castle** | two | Push the other crab into the sea. The tide eats the castle |

E starts a game. You steer with the movement keys, and the button is **Space** or the left mouse button. W jumps in Crab castle. A game takes a minute.

![Deep hook](fair/hook.webp)

- For Crab castle a friend presses E beside you, or somebody from the queue takes the other crab. If nobody does, press Space and the cabinet plays.
- Friends can watch: what's on the screen is the game as it goes on.
- The five best scores stay on the cabinet, with names. They go when you take it down.

![In the restaurant](fair/corner.webp)

Put a cabinet on the beach and swimmers play, $11 a game. Put it in your restaurant and some guests stop there after dinner. The coins are in the box: click the cabinet to empty it. When it's full, nobody can put one in.

They come more often after you've played yourself, and somebody who had you to play against leaves $20 more.

## What it brings in

Measured with the tests' bots, like [the restaurant](RESTAURANT.md#what-it-brings-in). A day is fourteen minutes, and people come from morning until late in the evening.

| | A day | A minute | People |
|---|---:|---:|---:|
| The wheel, you at the lever | $1,112 | $96 | 47 |
| The wheel, left to itself | $518 | $45 | 38 |
| Both cabinets on the beach, left to themselves | $297 | $26 | 29 |
| The same, and you play Crab castle with whoever comes | $339 | $29 | 31 |

One summer day of each, when most people come.

With a restaurant, a print counter, a claw machine and an ice cream counter on the same island, the wheel left to itself brought $410 to $490 a day and the two cabinets $320. The others brought about what their own pages say. The wheel, the cabinets and the ice cream share the same swimmers.

Fewer come in winter and in the rain. Nobody comes while you're more than 45 m away.

## How it works

Code is in `src/fair/`. `fair.gd` is the one place the world, the base and the players ask. `fair_data.gd` has the numbers.

`fair_wheel.gd` has the rules of the wheel. Where it is comes from five numbers in its piece and the shared clock (`FairWheel.total`), so nothing is sent while it turns. Each computer draws it from a smoothed copy of that, once a frame, and everybody in it and your own eyes are placed from the same copy. Who sits where is kept by `Snug`, like on a sofa.

`fair_crowd.gd`, `fair_way.gd` and `fair_view.gd` are the ice cream counter's swimmers with other things to do.

The games are in `hook_game.gd` and `crab_game.gd`. They go in thirty steps a second and only use whole numbers, so with the same seed and the same keys they go the same way everywhere. Only keys are sent. When one comes late, `arcade_run.gd` goes back to just before it and plays the rest again. The host plays along, and its score goes on the list. `pixels.gd` paints the letters and figures on a picture of 96 by 72 dots.

- `tools/test.sh fair` plays all of it alone, then with a guest. `PART=ride` runs one part.
- `PART=econ ECON=hand LIMIT=900 tools/test.sh fair --solo` measures a day. `hand`, `alone`, `arcade` or `mine`, and `SEED=3` for another one.
- `tools/test.sh resort` puts everything for visitors on one island and looks after it for half a day.
- `tools/shots.sh docs/fair fair` takes the pictures.
