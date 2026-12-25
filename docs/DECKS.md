# Decks and piers

Everything here is in your pack under **Deck**. It's a short list. Most of it needs no idea, only wood, planks, fibre, rope and a few stones. **Bait hut and bell** and **Days on the deck** at the shop, both under Home, open the rest.

![A deck with a rug, an umbrella and flower boxes](deck/deck-day.webp)

## A whole corner in one go

The first five cards are sets: **A fishing spot**, **A shady corner**, **A lazy corner**, **A harbour corner** and **A green corner**. You put one down like a single piece and get four to six, arranged a little differently every time. What has no room is left out and costs nothing. After that each is its own piece: take one away by holding the left button, paint it, or right click on it.

A bare deck needs about two dozen presses to look lived in: four sets, flower boxes along the edge and a few flag posts.

![The same deck before and after 24 presses](deck/deck-dress.webp)

## A pier

- **Walkway** is a narrow pier on legs. It turns corners, makes crossings and hangs its own ropes. Its last piece runs all the way out and stays open, so you can fish and dive from it.
- **Low landing** goes on open water beside a floor, with steps and a ladder down.
- **Deck rail** comes with ropes, with floats or with flower boxes. **R** changes which. No two are quite alike, and bees like the flowers.
- **Flag post** flies a flag. Two of them within 6 m string little flags between them, and so on along the deck. A right click changes the flag, or the whole row to lanterns or leaves. Lanterns light at dusk.

Hold the button and look along to lay a row of floors, walkways or rails.

![A pier with a bait hut, a bell and rod holders](deck/pier-day.webp)

## For fishing

| Piece | What it does |
|---|---|
| Rod holder | Cast, look at it and right click: your rod stands in it and the line stays out while you sit, cook or swim. A bite rings its bell and waits for you much longer. A right click takes the rod back, from a seat beside it too, and sets the hook |
| Pier bell | Ring it with a right click to call everyone. It also rings when a rod in a holder within 24 m gets a bite |
| Bait hut | Right click to put in a fish under 1.5 kg. While there's bait in it, fish within 18 m bite sooner. It only uses bait while somebody fishes there |
| Pier lamp | Lights itself at dusk. At night fish within 12 m bite sooner by its light |
| Drying rack | Right click to hang up a fish, up to six, and a right click takes the dried ones. Sun and wind dry them in about half a fine day, rain makes them wait unless there's a roof over them. Dried fish keeps, fills you up and gives you steady hands for a while. Bigger fish make more |

You can fish from every seat: sit down first, then cast.

## Seats, shade and rugs

A picnic table has four places and the deck bed two: look at the one you want and right click.

The **Umbrella** is striped, straw or a flower, **R** changes it. A right click opens and closes it, the parasol from the Garden tab too. Furniture fits under the sun sail of a lazy corner.

**Deck rugs** are as big as you make them: hold the button, drag to the far corner and let go. They cost fibre by size. A right click changes the pattern.

## One colour for all of it

With the paint brush on **Trim**, keep holding the button on a cushion and every cushion, umbrella, rug, sail and flag around it takes the same colour, one flower each. New pieces that you put down beside coloured ones come in that colour already.

## Boards, tiles and weather

Floors are laid in boards of different lengths that run on from one floor to the next, with a rounded border where the deck ends. They bleach where people walk, get wet in the rain and hold a little snow in winter. Posts in the sea are green at the waterline. All of this is on decks you built before, too. Paint and floor patterns go over it as always, and there are three new patterns for outdoors: Ship deck, Basket weave and Sea stones.

![The deck at dusk](deck/deck-dusk.webp)

## For the code

`src/deck/deck_data.gd` has every piece, its price and the numbers worth tuning, `deck_sets.gd` the sets. `deck_models.gd` builds the shapes, `deck_skin.gd` and `shaders/deck_skin.gdshader` do floors, rails, walls and roofs. `deck_batches.gd` draws all small things of one kind in one batch, `deck_life.gd` keeps the rules on the host, and `deck_hands.gd` is what a right click and the buttons do.
Run `tools/test.sh deck`, add `--coop` for two players or `--weigh` for triangle counts, and `tools/shots.sh /folder deck` for pictures. `tests/deck_player.gd` is the new player who counts presses.
