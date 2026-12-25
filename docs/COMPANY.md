# Your own company

Jam, pickles and candles with a label you drew, and letters from people who want some.

![Hazel pushes radishes down while Moss stirs the jam](company/two.webp)

Buy **Your own company** in the Workshop row of Ideas, $45.

## A name and a label

Put the **company sign** down and look at it. Give the company a name and draw its label: a pencil, a pot of paint, three stamps, eight colours. One stamp will do. You can draw it anew whenever you like, and every jar changes with it.

Friends who sign the same sign belong to the company too, and anybody can put up a sign of their own. In Settings, Online, **Labels**, you choose whose drawings you see: everyone's, your company's or nobody's.

## Three things to make

Three go in, six come out, and nobody does it but you. The last step is always the same: one label after the other.

| | Where | Out of | What you do |
|---|---|---|---|
| **Jam** | big pot | cherries, melons, apples, lemons, tomatoes, pumpkins, carrots, coconuts, sea grapes, glowcaps | Stir. Pop the fat bubbles with your spoon |
| **Candles** | big pot | beeswax | Dip, lift it out, and wait until it has stopped dripping. Whoever can't wait gets lumps |
| **Pickles** | pickle tub | radishes, carrots, peas, tomatoes, sweetcorn, kale, potatoes, pumpkins, noodle kelp, glowcaps | One comes up, you push it down, and another one comes up |

What you did with care has three stars and pays a bit more. Two of you at one pot are twice as fast, and while one stirs the next lot somebody else can do the labels.

You can eat what's in a jar, give it away, or sell it at a [farm stand](FARMING.md). A basket line takes finished goods off the steps, but only the ones with a label on.

## Letters

![A letter with a drawing in it](company/letter.webp)

Once the sign has a label, a gull brings a letter now and then. It lies on the sign's table and in your book. Say yes, and a crate stands on the pier. Put in what they want, push the lid on, and the market boat comes for it, whatever time of day it is. Everybody who put something in is paid for it, and gets their part of the extra as well.

Later they write how it went, with a drawing.

Nothing runs out, and nobody is cross. Somebody who wishes for a day pays a bit more when it's in time.

## From a table to a harbour

![The workshop and the warehouse, seen from the beach](company/grown.webp)

The sign says what you can build next. All of it is in the Work tab.

| | After | What it's for |
|---|---:|---|
| **Workshop** | 3 orders | A roof with your label on it, for the pot and the tub. Two orders at a time, and letters come twice as fast |
| **Warehouse** | 6 orders | One crate in it for every order you've sent off. With it come the really big ones |
| **Harbour gate** | 8 orders | Goes across the pier, past the fishing notice, with your name on it. With it people write from far away |

## What it brings in

Measured with the tests' bots, which read every letter, walk to the pier and do nothing else. The fruit and the wax are handed to them. The [restaurant's table](RESTAURANT.md#what-it-brings-in) counts the same way.

| | A minute of the day | Of that, fruit and wax | Paws busy | |
|---|---:|---:|---:|---|
| Only the sign's table | $16 | $4 | 2 of 14 minutes | 4 orders, 26 jars and candles |
| With a workshop | $50 | $13 | 5 of 14 minutes | 9 orders, 82 of them |
| With all of it | $132 | $29 | 8 of 14 minutes | a day with both big orders, 40 jars and 100 candles |

Six jars of jam bring about $50. So a crate is a nice thing beside fishing or a restaurant, not instead of them: between two letters there's time for something else, and a hundred candles want fifty lumps of beeswax.

## How it works

Code is in `src/trade/`. What one jar is stands in its item name, like a dish of your own: `goods:jam:3:4f9a2c:cherry` is cherry jam with three stars and the label of company 4f9a2c. `goods.gd` has the list, the prices and the pieces.

What's in a machine stands in the piece's own data, so it's saved and sent with the base. `goods_work.gd` has the host's rules for all of them, `pickles.gd` and `candles.gd` what's special about those two. Paws send a move a few times a second (`Trade._beat`), and the host decides whether it counts. `works.gd` is the common face of all machines for basket lines and helpers: what goes in, what's ready to be taken.

A label is 24 by 24 dots in 288 bytes (`label.gd`). It's drawn as coloured patches in the jar's own mesh, so it shows on shelves, in paws and in icons without a material of its own. The host checks every label and name that's sent.

`orders.gd` keeps the letters and crates, `order_letters.gd` has every line people write, and `order_picture.gd` sets up the small scenes that the book's pencil draws. Coins for somebody who isn't there wait until they're back.
