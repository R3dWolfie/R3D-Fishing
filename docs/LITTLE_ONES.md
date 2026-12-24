# Small and orange

How to look after the three of them, once they live with you. They belong to the world, not to anybody: everyone who plays there can feed them, name them and put a hat on them.

![One behind the other on the pier](little/line.webp)

Look at one and press **E** to pet it. **Right mouse** has the choices.

- **Name** writes its name. Nobody has named it before you.
- **Come along**, and **Stay here** or **Go home**. A small one goes where you go: up the stairs, into the water, onto a ship. At night it climbs on your bed.
- **Hat** says how to put one on. **X** takes it off again. They wear the same hats as other pets.

![Three on a bed](little/bed.webp)

## A good day

One thing a day makes it a good day, and it doesn't matter who does it.

- Something it likes to eat. Look at it closely and you read what that is. One wants a fish caught today, one wants something cooked, and one has a sweet tooth. Dishes of your own count, and so does a plate off the pass.
- Something to chase. A float on the water will do, or a stone that skips past.

Hold the food and press **left mouse**. A pet treat makes half a good day. What it doesn't like stays with you.

A day without one is only a day. Nobody goes hungry or gets sad, and nothing is lost when you stay away for a week.

![A float is there to be chased](little/float.webp)

## The nap basket

Once one of them lives with you, the hammer has a **Nap basket** in its **Garden** tab, for 8 fibre, 3 wood and 1 rope. All three fit in, and each has its own bowl at the front. Look at a bowl with something nice in your hand and press **left mouse**. Three meals fit in a bowl. It eats one a day by itself, so three days are looked after.

![The basket and its bowls](little/basket.webp)

## Growing

After a good day it's a little bigger the next morning. When it has had more good days than it could grow, it catches up later, up to two days in one morning. In a real day it grows four times at most, so that a server that never sleeps doesn't run away with it.

| Good days | How long it is | Where it lives |
|---|---|---|
| 0 | half a metre | with you, ashore |
| 3 | 2.5 m | in the water by the raft |
| 13 | 6 m | there, too |
| 35 | 12 m | there, too |

With only a basket it stays small. The **Nap raft** costs 10 planks and 5 rope. It floats, and it needs open sea round it, a few steps from the pier. Swim up to it or come by boat and press **E** to make more of it:

| The raft | What it costs | Room until |
|---|---|---|
| Nap raft | | it's too big for the land |
| A big cushion | $300 | 12 good days |
| Warm bed | $900 and 8 warm stones | 34 good days |
| Harbour | $2,000 and 2 wish pearls | it's grown |

Good days without room aren't lost either. They wait for the raft. You can take the raft up and put it somewhere else, and it keeps what you made of it.

![A warm bed, and who it's for](little/warm.webp)

The big ones swim round their raft by day and sleep round it at night. Stand at the edge of a pier or a boat near them, and one comes up to have a look. That's the moment for a stroke or a snack.

![One comes up to have a look](little/peek.webp)

## Big enough to help

**H** whistles for them. The nearest one that can carry you comes over and lies down along the edge where you stand. In the water it swims up beside you.

| Good days | What it does with you |
|---|---|
| 3 | Pulls the Willow and the Coconut, half as fast again |
| 13 | Carries four on its back, up to eight as it grows. There's air under water for all of them, and for a diver beside it |
| 35 | Lies where you ask it to, like a jetty |

**Riding.** Look at its back and press **E** to climb on, and **E** to get off. Whoever sits in front steers with the keys of a ship: **W A S D**, **Space** up, **Ctrl** down, **Shift** faster. Space with some speed goes over the waves. Everybody looks round as they like. When the one in front gets off, somebody behind presses **W** and moves up. At 6 m it goes 60 m deep, grown it goes 110 m. Where you get off it waits for a while, so you find it again.

![Four on its back](little/ride.webp)

**Pulling.** At the helm of the Willow or the wheel of the Coconut, **H** whistles for one with a rope. It swims in front and you steer as always. **H** again, and it lets go. It also does when you dock.

**Lying.** Right mouse on a grown one, **Lie here**, and it lies along the pier until you send it off with **Swim about**. You can sit on it, fish from it and play music on it.

**Other things they do**

- A lamp on the water at night is something to chase, too.
- After a good day one of them may turn up with something in its mouth. **E** takes it.
- Now and then one has its head stuck in a bucket, a crab pot or a swim ring. **E** pulls it off, and that's a good day.

## How it works

- `Little` (`src/little/little.gd`) keeps them: who lives here, the basket, the raft and what became of it. The host decides everything and saves it with the world (`state["little"]`).
- `LittleCare` has the numbers and the words: what each one likes, good days, sizes, prices. `todays_fish` is the only place that says which fish count as today's.
- `LittleOne` is one of them. On the host it has a mind of its own, everybody else hears where it is.
- `LittleNest` builds the basket, the bowls and the raft. `LittleHands` is what **E** and the mouse do. Petting, feeding, names and hats go the same way as for all pets (`Pets`, `PetTarget`, `PetPayments`).
- `LittleRide` is the back of a big one. It's a `Ship` that isn't in the shipyard's list, so whatever works for people aboard works on it. Whoever sits in front moves it on their own computer, the host checks every step. `LittleTow` is the rope, `LittleSpots` looks for room in the water, `LittleHabits` is what they get stuck in and what they bring.
- `LittleShape` and `LittleModel` make the body from a few rows of numbers for any size in between, `LittleBody` bends it. The shaders are `shaders/little_*`.

Tests: `tools/test.sh little`, and `--coop` with a guest. Pictures: `tools/shots.sh /folder little`, or some of them: `little:basket,ride,tow`. Its sounds: `tools/make_little_sounds.py`.
