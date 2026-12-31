# The delivery boat

**Delivery boat** ($3500, in the Big plans row of Ideas) lets you build a **delivery crate** (10 planks, 2 rope, 1 copper). Put it near the water and fill it with what you don't need. A small round boat comes in the morning, takes it along, and is back towards evening. The money waits in the tin for whoever takes it.

- It ties up at a pier, a deck, a beach, or above a home under the sea, up to 26 m from the crate. When it can't get there, the crate says so.
- It takes 160 things or $600 a day, the dearest first. The rest waits for the next morning.
- Wood, stone, fibre, sand and planks bring $1 each, copper ore $3, copper and crystal $7, scrap $6. For fruit, vegetables, flowers, honey and eggs it's half of what a farm stand gets.
- It takes no cooked food, no fish, no tools and no furniture.
- What's in the crate is for the boat. Building and kitchens leave it alone. A shell line can bring things to it.
- There's one boat, so there's one crate in a world. It can be taken down when it's empty, the tin too, and the boat is home.

## How it works

Code is in `src/delivery/`. The host runs it in `delivery.gd`. What the boat took and what that brings is kept with the crate (`trip`), so nothing is lost when the game is closed while it's out: it comes back that evening, or after a night the money is just in the tin. The boat itself is one message with times on the shared clock and is never saved. Places to tie up come from `CafeWays`, as for restaurant guests. The tin is paid like a restaurant's till, as a total that the player's pack knows too. Prices are in `delivery_data.gd`; the test checks that nothing from the shop or the market boat, or made from it, brings what it cost.

- `tools/test.sh delivery [--solo|--coop]` tests prices, a day, closing the game, where it can come, and a guest who takes the money.
