# The electric kitchen

Four machines that run on sparks: a stove, a fryer, a coffee machine and a waffle iron. The clay stove, the oven and the long stove work as before and need none of this.

Buy **Electric kitchen** in the Big plans row of Ideas, $2,500. You need a restaurant first, and [sparks](POWER.md). The stove comes along, the others are in your pack to be made.

| Piece | Made from | Sparks a second while it works | Stands on |
|---|---|---:|---|
| Electric stove | 8 copper, 4 glass, 6 stone, 2 circuit boards | 4 | the floor |
| Fryer | 7 copper, 2 glass, 1 circuit board | 3 | the floor |
| Coffee machine | 6 copper, 4 glass, 1 circuit board | 2 | a table or counter |
| Waffle iron | 7 copper, 1 circuit board | 2 | a table or counter |

A wind turbine makes up to 9 in a good breeze. That is the stove and one or two others. With nothing in them they use nothing. A spark jar helps when the wind drops.

Without sparks a machine is cold and says why. What's in it waits and goes on when the sparks are back. Nothing burns, not even while you sleep.

## Electric stove

It cooks what the clay stove and the oven cook, with the same pan, pot and tins, 1.4 times as fast. It needs no wood. Put food in and it heats by itself. Right click the knobs to turn it off and on. With it off you can fill the pan and the pot first.

## Fryer

1. Hold a potato, fish, shrimps, crab or vegetables and right click. Two things fit in.
2. Right click with empty paws and the basket goes down.
3. Watch it. It goes from pale to golden to dark. The hiss gets light and high, and there's a small clink when it turns golden.
4. Right click pulls it up. Then take it.

Pale is two stars, golden three, dark one. You can lower a pale basket again.

| Dish | In the basket |
|---|---|
| Fries | potato |
| Fish and chips | any fish, potato |
| Crispy shrimps | shrimps |
| Crab bites | crab |
| Tempura | carrot, pumpkin, kale, sweetcorn, peas, tomato, radish or glowcap, one or two |

## Coffee machine

**Beans.** The shop sells coffee beans with the seeds, $16. Plant them like any seed. They grow in a bit more than half a day, slower outside in winter. When the cherries are red you pick six beans, to use or to plant.

1. Put beans in. One makes a cup.
2. Put a cup under it.
3. Hold the right mouse button to pour and let go when the cup is full. Too much runs into the saucer.
4. Hold the right mouse button again and move the mouse. You have two seconds to draw. The picture stays on that cup, in your pack, on a table and in front of a guest.

- **Coconut coffee.** Put a coconut in the little jug, that's foam for three cups. **R** puts foam on a full cup.
- **Iced coffee.** With an icebox, a pass or an ice cream counter within 9 m, **R** puts ice in the empty cup.

A cup gives you quick legs for 3 to 5 minutes.

## Waffle iron

1. Put in flour and an egg. That's batter for two waffles.
2. Pour, then close it.
3. When the steam stops, turn it over.
4. When it stops again, open it.

Too early is pale, with two stars. Much too late is dark, with one. Up to two things go on top while it lies there: cherries, apple, lemon, honey, coconut cream, chocolate, or one scoop from an ice cream cone.

## In a restaurant

Everything from the fryer and the iron can go on the menu. Guests order waffles more before noon, and pay $3 more for each thing on top.

With a coffee machine that has sparks and beans, more than half of the guests would like a drink beside their dish. You see a small cup next to the plate they think of. Hold any cup and right click them, before or after the food. They pay $8 to $14: more for foam or ice, a full cup and a picture. Nobody minds when there's none.

People who work for you use it too. A cook takes the electric stove first and fries and bakes waffles for orders. Whoever serves makes coffee, with beans and coconuts from the chests close by. Fries, waffles and coffee they make have two stars. Yours can have three.

### What it brings in

Measured with the tests' bots like the table in [Your own restaurant](RESTAURANT.md#what-it-brings-in), a place with five shells and the same menu, three days of each. How many guests come differs a lot from day to day, from 26 to 32 here, so the money for each guest says more than the day.

| | A minute | Each guest | |
|---|---:|---:|---|
| You serve, without | $168 | $75 | plates handed to the bot |
| You serve, with drinks | $182 | $87 | 21 drinks a day, three stars, no pictures |
| One cook and one to serve, you're near, without | $73 | $60 | clay stove |
| The same with an electric stove and drinks | $81 | $71 | 13 drinks a day, two stars |

That is about a sixth more for each guest when you serve, and a fifth more with people who work there. Cooking faster is not in the first two rows. In the last two it didn't bring more guests, because whoever serves is the slow part there.

## How it works

Code is in `src/electric/`. `electric_data.gd` has the numbers, `electric.gd` the rules on the host. Everything a machine knows is in its piece's data. Heat is counted by the clay stove's clock with a pace of its own (`fire_rate`), and sparks take the place of wood: twice a second the host takes them from the grid, and when they don't come the clock stops. `electric_hands.gd` is what you press, `electric_looks.gd` the models and how they move, `electric_view.gd` what is heard and the cups on tables. `electric_cafe.gd` and `electric_staff.gd` are the guests' drinks and the people who work there.

A drawn cup carries its picture in its item name, up to 16 points of two letters (`drinks.gd`). The host and every game that meets one check it.

- `tools/test.sh electric` plays all of it alone, then with a guest. `PART=fryer` runs one part.
- `PART=econ LIMIT=900 tools/test.sh electric --solo` measures a day with and without it.
