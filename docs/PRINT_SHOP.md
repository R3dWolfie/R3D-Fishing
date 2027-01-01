# The print shop

People come to your counter and say what they'd like: a tugboat, please, yellow. You print it, put it on the shelf or hand it over, and they pay.

**Print shop** ($400 in Ideas, in the Workshop row, after First sparks) brings the counter, the printer and the filament winder.

## A first order

1. Put the **counter** up (8 planks, 2 copper, 4 fibre). Leave room in front of it, and a way there from the pier, a deck or a beach.
2. Put a **printer** up and give it sparks.
3. Somebody comes and says what they'd like. It hangs on the counter as a slip, with a picture in the right colour and their name.
4. Print it. Cream is filament as it is, a flower beside the spool dyes it.
5. Hold the print and click the counter, and it stands on the shelf. Or click whoever asked for it: that brings a tip.

They wait near by for a while. Then they go, and come back later that day or the next. Nobody is cross. A slip nobody could fill is gone after two nights, and **Not this one** in the counter's window takes it down at once.

## Good to know

- People come by day, while somebody is within 60 m or works there.
- They ask for what your best printer can make, in colours that grow on the islands or that you've grown. The first dozen orders are small, and at least half of them cream.
- Stars make a print dearer: a third more for each. A wrong colour or a wrong model comes back to you.
- Now and then somebody only passes by and buys what nobody ordered, for a fifth less.
- Eight prints fit on the shelf. Look at one to take it off again.
- With friends, the money for a print goes to whoever made it, the tip to whoever handed it over.
- One counter in a world, and two printers. Taken down, the counter gives back every print.

## Big orders

With a good printer a letter comes every day or two: six ducks, any colours, or a castle in pink and white. A box stands on the counter for it. Hold a print that fits and press the key for the box. When it's full, somebody comes for it and pays about a third more for each print. There's no hurry, and you can say no.

## Somebody to help

A neighbour who comes by every day can work here for $60 a day. Open the counter's window and press **Somebody to help here**. They take finished prints off the printers, put them on the shelf or in the box, hand them over, and hold a loose print down when they're near. They don't start prints and don't mind the first layer. That's yours.

## The printer wall

**Printer wall** ($3000, in the Big plans row) allows six printers instead of two, five slips instead of three, and more people come.

## Wood, brass and a claw

People also order things from the lathe and the CNC router with [Wood and brass orders](WOOD_AND_BRASS.md). And a [claw machine](CLAW.md) full of your prints brings visitors who only want to play.

## What it brings in

Measured with the tests' bot over ten days of 14 minutes, night and all. The bot makes prints at the pace of the printers and needs 12 seconds of its own for each. Most prints have two or three stars. It fills the slips first, and with nothing to do it makes something for the shelf. Filament, flowers, sparks and prints that come loose aren't in these numbers.

| | A day | A minute | Sold a day |
|---|---:|---:|---:|
| One wobbly printer | about $300 | $22 | 13 |
| One good printer | about $750 | $53 | 14 |
| One rainbow printer | about $1,330 | $95 | 15 |
| Printer wall: one rainbow, five good | about $1,970 | $141 | 22 |
| Printer wall: six rainbow | about $2,360 | $169 | 25 |

From one try to the next it's up to a tenth more or less. Printing only the dearest things for people who pass by, whatever the slips say, brings less: $1,550 with six rainbow printers. A restaurant next door had as many guests with the shop as without it.

For comparison: a restaurant with a balcony brings $231 to $247 a minute when you serve.

## How it works

Code is in `src/printing/`. The slips, the shelf, the box and today's money are in the counter's own data (`print_shop_data.gd` says what's in it), so they're saved with the world and a late joiner has them. `print_shop.gd` runs on the host: who comes, what they'd like, what they pay. People on their way aren't saved, their slips are. They walk and row with the restaurant's own ways (`CafeWays`, `NeighbourPose`), and take places to tie up that an open restaurant near by doesn't use. Prints change hands through the kitchen's receipts, and money is paid as a total like a restaurant's till, so nothing is lost or paid twice.

`print_helper.gd` is what somebody hired does; asking, paying and bedtime are those of `src/hired`. `print_link.gd` is the only place that knows the printer's data. `print_counter.gd` draws the counter, `print_shop_view.gd` the people, `print_words.gd` has every line they say.

- `tools/test.sh print_shop [--solo|--coop]` goes through all of it. `tools/test.sh print_shop --part=money1,money2` measures a day.
