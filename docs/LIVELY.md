# Livelier evenings

Six things for a restaurant that run on sparks: a sushi train, a popcorn cart, a neon sign and a jukebox for the room, a dishwasher and a big fridge for the boring jobs. A place without them works as before.

Both ideas are in the Big plans row of Ideas. You need a restaurant first, and [sparks](POWER.md).

**Lights and music**, $3,000

| Piece | Made from | Sparks a second while it works |
|---|---|---:|
| Sushi train | 4 planks, 4 copper, 2 gears, 1 circuit board | 1.5 |
| Train rail, Train corner | 2 planks, 1 copper each | |
| Popcorn cart | 3 planks, 5 copper, 4 glass | 2 |
| Neon sign | 6 glass, 3 copper, 1 circuit board | 0.8 |
| Jukebox | 5 planks, 4 copper, 3 glass, 1 circuit board | 1.2 |

**Easy evenings**, $1,800

| Piece | Made from | Sparks a second while it works |
|---|---|---:|
| Dishwasher | 6 copper, 2 glass, 4 stone, 1 circuit board | 2 |
| Big fridge | 8 copper, 6 glass, 4 stone, 1 circuit board | 0.6 |

A wind turbine makes up to 9 in a good breeze, enough for all six. Without sparks each of them says why it stands still, and nothing in it is lost.

## Sushi train

1. Put the station down. The train stands on it.
2. Lay rails and corners from both ends. The next tile snaps to the open end you look at. **R** turns a corner left or right.
3. Close the ring, or leave it a line. On a line the train goes there and back.
4. Put stools beside it.

- Within 4 m of the pass it stops there with a small toot and takes plates along, up to three. What somebody beside the rails waits for comes first.
- Right click a wagon with a dish in your paws to put it on. Without one, right click takes one off.
- Whoever sits beside the rails takes their dish when it comes by. That works for an ordinary table too, when the rails go right past it.
- Like the [nutshell belt](RESTAURANT.md#the-nutshell-belt) it carries and doesn't smile: the tip is a quarter of what guests give you. A belt has more room for plates. The train goes where you lay it.
- People don't climb over rails. Leave them a way to their chairs.
- Right click the station with empty paws to stop the train.

## Popcorn cart

1. Hold sweetcorn and right click. Three cobs fit in.
2. It pops on sparks. Without them, right click turns the crank.
3. One cob is three bags. The glass holds twelve.

Guests who wait within 7 m, at a table or in the queue for ice cream, take a bag by themselves and pay $3 to $5. They wait more than half as long again before they yawn. You can give somebody a bag too.

Right click takes one for you. Eat it, or throw a piece in the air with **R** and press it again when it comes down.

A basket line can bring the sweetcorn.

## Neon sign

Right click opens a board to draw on, 22 by 12 dots in six colours. Dots beside each other become one tube.

It hangs on a wall, or stands on two feet where there is none. At dusk it goes on, with a flicker. With one lit near your restaurant, guests come a bit sooner in the evening, one or two more a day. A second one doesn't bring more.

**Labels** in Settings, Online, says whose drawings you see. The others are a fish. With **Blinking** off, under Comfort, it goes on without the flicker.

## Jukebox

Right click plays a song, **R** picks another one, Shift and right click stops it. It knows the five songs you can play yourself.

- Now and then a guest puts a coin in, $1 or $2.
- Some guests get up and dance beside their chair, and sit down when their plate comes. Dance near it yourself and the others join in.
- Play an instrument near it and you fall into the same song.
- It doesn't start while somebody plays, and it stops when somebody plays on the little stage. A record player or a music box near it waits.
- It follows the volume for music.

## Dishwasher

With one that has sparks, a right click clears a whole table at once, and you carry the plates. Right click the dishwasher to put them in. It starts by itself and opens when it's done.

- Each clean plate lets you take one more dish on a tray.
- Whoever clears tables for you does several on one round and has nothing to scrub.
- When nobody is there to clear, whoever serves does it on the way, and takes two dishes at a time when there's a clean plate.

## Big fridge

It holds 72 stacks, three times an icebox. Cooks, fishers, the wanted board and **Kitchen takes** use it like one. Everything in it stands on the shelves.

While it's cold, [fish caught today](RESTAURANT.md#catch-of-the-day) counts for one more day, as many as lie in it. Without sparks it's a cupboard.

## What it brings in

Measured with the tests' bots like the table in [Your own restaurant](RESTAURANT.md#what-it-brings-in): a place with five shells and twelve seats, three days of each. How many guests come differs from day to day, from 26 to 33 when you serve, so the money for each guest says more than the day.

| | A minute | Guests | Each guest | |
|---|---:|---:|---:|---|
| You serve, without | $157 | 28 | $77 | plates handed to the bot |
| You serve, lights and music | $175 | 31 | $80 | |
| You serve, dishwasher and big fridge | $170 | 29 | $82 | six fish from the day before |
| A cook and one to serve, you're near, without | $69 | 17 | $58 | |
| The same, lights and music | $71 | 16 | $61 | |
| The same, dishwasher and big fridge | $73 | 16 | $64 | |
| You're away, a cook and only the train to carry | $49 | 13 | $53 | two days, lights and music |

When you serve, lights and music bring about an eighth more a day: two or three more guests, a few bags of popcorn, a little more in tips. The fridge is worth about a twentieth more for each guest if you catch fish and don't use them up the same day.

With people who work there, the cook is the slow part, so lights and music hardly bring more. The dishwasher brings about a twentieth, because whoever serves gets round faster.

The train feeds the people beside it while you're out. While you're near, guests sit at the other tables too, and wait for somebody with paws.

## How it works

Code is in `src/lively/`. `lively.gd` is what all of it shares: sparks, clicks and the places the restaurant asks. `lively_data.gd` has the numbers. Each thing has a file for its rules and one for its looks, and keeps everything it knows in its piece's data.

`rail_track.gd` follows the tiles from a station and makes one line of them, the same on every computer. Where the train is comes from that line and the shared clock (`SushiTrain.place`), so nothing is sent while it runs. The jukebox is three or four more players in the Band (`src/play/band.gd`), all in one song. That's why everything that listens to music hears it, and why it never plays over somebody. A drawing for the neon sign is 132 bytes, and the host checks every one.

- `tools/test.sh lively` plays all of it alone, then with a guest. `PART=train` runs one part.
- `PART=econ LIMIT=1500 tools/test.sh lively --solo` measures a day with and without. `ECON="paws A" SEED=3` does one of them.
