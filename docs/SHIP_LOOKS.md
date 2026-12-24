# Ship looks

Every Acorn and Walnut can look like your own. Bring the ship into its dock, look at the dock and press **E**, then open the **Looks** tab. The ship turns slowly on the left while you choose, and every change shows on the real ship straight away, for everyone in the world.

![Nine Acorns, each dressed its own way, on the water](shiplooks/fleet.webp)

## What you can change

**Both ships**

- **Hull** (on the Walnut, **Shell**): one of 18 warm colours. The first swatch is the wood it was built with.
- **Trim** (on the Walnut, **Rim**): a second colour for the stripe under the rail, or the top of the shell. Patterns are drawn in it too.
- **Pattern**: stripes, dots, waves, scales, stars or planks, painted from your two colours. Without a second colour the pattern is a lighter shade of the first.

**The Acorn**

- **Sail leaf**: linden, oak, maple, ginkgo, lotus pad or fern. Every leaf still hangs from the mast tip, stays full and turns a little with the wind.
- **Leaf colour**: spring, summer, autumn red, autumn gold or silver.
- **Figurehead** on the bow: a duck, a fish, a star, a sleeping cat, a frog or a lantern bird.
- **Flag** at the top: pennant, swallowtail, stripe, dot, star or fish, in two colours of your choice.
- **Flower boxes** on the rail, **bunting** from the mast to the stem, a **bell** that swings behind the helm, **cushions** in any colour, and a **lantern** of brass, paper, glass or a paper star.

**The Walnut**

- **Window frame**: the ribs round the glass, in any colour.
- **Fins** in any colour.
- **Periscope** with a hat: bobble hat, straw hat, sailor cap or a ring of flowers.
- **Nose light**: the lantern, a round bulb, a star or a fish.

**The Hazelnut**

- **Shell**, **Face** and **Leaves** in any colour, **Pattern**, and the same **Periscope** hats.

**The Coconut**

- **Husk**, **Pattern colour**, **Window rings**, **Leaves** and **Cushions** in any colour, and the same **Patterns**.

**The Dandelion**

- **Patches**: patchwork, stripes, rings, a swirl or checks, sewn from up to three colours. Without any it's all sorts of cloth.
- **Basket** and **Rim** in any colour, and **Bunting** round the basket.

![A maple leaf sail seen from the helm, between the two bent twigs](shiplooks/leaf_maple_helm.webp)

![Six Walnuts with patterned shells, coloured fins and hats on their periscopes](shiplooks/walnuts.webp)

## What it costs

Colours are always free, and going back to how the ship was built is free too.

| Choice | Each time you put it on |
|---|---|
| A pattern | 1 pot of paint |
| A sail leaf | 6 fibre |
| Other patches on the Dandelion | 6 fibre |
| A flag design | 2 fibre |
| Flower boxes | 2 planks and 1 compost |
| Bunting | 1 bunting (sewing table) |
| A bell | 3 copper |
| A lantern or nose light | 1 glass and 1 copper |
| A periscope with a hat | 3 copper, 1 glass and 2 fibre |
| A figurehead | the carved figurehead |

**Pots of paint** are made at the workbench: 1 plank, 1 poppy and 1 bluebell make two.

**Figureheads** are carved: the duck, fish and frog at the lathe, the star and sleeping cat at the CNC router. The lantern bird is only found in buried chests, and chests sometimes hold a pot of paint, a star or a cat too. When you change figureheads, the one you take off goes back in your pack.

Materials come from your pack and chests nearby, like building. With free building on, everything is free.

![Figureheads on six Acorns: a duck, a fish, a star, a sleeping cat, a frog and a lantern bird](shiplooks/bows.webp)

## With friends

Anyone at the dock can change a ship's looks while it's in. When somebody is aboard, only the crew can. The host checks every change, and if it's turned down, whatever you paid comes back.

The looks are saved with the ship. Ships from before keep the way they looked.

![The Looks tab of a boat dock](shiplooks/window_acorn.webp)

## For mods and new ships

What each kind of ship can change is one list in `ShipLooks.PARTS` (`src/ship/ship_looks.gd`): the part, its title, and either a list of names or `"colour"`. Prices are in `ShipLooks.PRICES`. A model reads the numbers with `ShipLooks.pick_of(looks, part)`, where 0 always means as built, and `ShipParts.wear_acorn` and `wear_walnut` show how the meshes are rebuilt once when the choice changes. Hull patterns are drawn by `shaders/ship_paint.gdshader`. The oak, maple and fern sails are flat outlines laid onto the same full curve as the round leaf, in `src/ship/leaf_sails.gd`.

Run `tools/test.sh shiplooks` for every choice on both ships, prices, refusals, saving and the window, alone and with a host and a guest. `tools/shots.sh docs/shiplooks shiplooks` takes the pictures here.
