# Wood and brass orders

People at the [print shop](PRINT_SHOP.md) also ask for things from the lathe and the CNC router: a spinning top, a bell, a box for buttons. You make each one yourself.

**Wood and brass orders** ($2,000 in Ideas, in the Big plans row, after Print shop) brings both machines. One of them is enough to begin with: people only ask for what your machines can make. Neither needs sparks.

## On the lathe

1. Look at it and press the right button (R with the block keys). Pick a thing and, for wood, a flower for its colour.
2. **Follow the dots.** Hold the left button and move the mouse up or down, or turn the wheel. The chisel goes along by itself. Above the dots the wood stays too thick, below them it gets a dent.
3. Press E to take it off. It takes nine seconds.

Let go and it waits for you. Until it's done you can take it off again and have the wood back.

## On the router

1. **Clamp it.** Hold the left button and let go when the needle stands straight up. Then the other side.
2. **It carves alone.** Like everything on the router it goes on by itself on sparks, twice as fast. Without sparks it only runs while somebody is near.
3. **Brush the dust away.** Hold the left button and move the mouse, until you see what's under it.

(With the block keys, the right button does all of that.)

The closer to the dots and the better the clamps, the more stars, one to three. What the machine was making before waits meanwhile and goes on afterwards.

## What there is

| Thing | Made at | From | One star | At home |
|---|---|---|---:|---|
| Spinning top | lathe | 1 plank | $17 | spins, and falls over in the end |
| Chess piece | lathe | 1 plank | $20 | |
| Egg cup | lathe | 1 plank | $16 | |
| Bowl | lathe | 2 planks | $27 | |
| Candle holder | lathe | 2 copper | $32 | burns when you light it |
| Bell | lathe | 3 copper | $36 | rings |
| Rocking duck | router | 2 planks | $30 | rocks when you push it |
| Fish sign | router | 2 planks | $26 | |
| Button box | router | 3 planks | $38 | opens |
| Door number | router | 2 copper | $24 | |

Stars and colours count as with prints. A flower colours wood. Brass is made from copper and stays yellow.

Put one down at home and press E: that's what the last column is about. They fit on shelves and tables, and in the [claw machine](CLAW.md).

Everything else is the print shop's: slips, tips, the shelf, big orders. Somebody who helps there takes finished things off these machines too.

## What it brings in

Measured with the tests' bot like the table in [The print shop](PRINT_SHOP.md#what-it-brings-in): ten days of 14 minutes, one pair of paws that needs 14 seconds for something off the lathe and 16 for the router. Most things have two or three stars. Planks, copper and flowers aren't in it.

| | Without | With the lathe and the router |
|---|---:|---:|
| No printer | | about $1,120 |
| One wobbly printer | $330 | about $800 |
| One good printer | $750 | about $1,080, and $990 with only the lathe |
| One rainbow printer | $1,430 | about $1,670 |

A day, about a tenth more or less from one try to the next. People come a little sooner when there's more to ask for, so about eight more things are sold a day. The first row is high because the bot does nothing else: it keeps the shelf full of boxes and bells all day. With a printer beside it, it fetches prints in between.


## How it works

Code is in `src/brass/`. What's on a machine is in its own data as `made`, beside its queue (`brass_work.gd` says what's in it), so it's saved with the world and everybody sees the same. `benches.gd` is what players ask and what the host answers. `brass_hands.gd` is the mouse, `brass_view.gd` the picture, `brass_looks.gd` every shape, and `brass_toys.gd` what the things do at home.

A thing says itself what it is, like a print: `made:top:3:poppy`. `PrintData` reads both, so the shelf, the slips and the prices are the print shop's own.

- `tools/test.sh brass` plays all of it alone, then with a guest. `PART=turn` runs one part.
- `PART=money LIMIT=900 tools/test.sh brass --solo` measures a day. `HOW="2 both" SEED=3` does one of them.
