# Fields and farm boxes

Two ideas for a garden that got big: a little tractor with wide fields, and a table where you pack boxes for people. Both are in the Big plans row of Ideas.

![The tractor on a field, with a friend on the trailer](fields/farm.webp)

## Little tractor

**$2,800**, after First sparks. There is one tractor in a world. It sits in the shed when you put it up.

| Piece | Made from | |
|---|---|---|
| Tractor shed | 10 planks, 6 copper, 3 gears, 1 circuit board | Takes 3 sparks a second while it charges |
| Field | 1 plank, 2 fibre | Six places for crops |

### Fields

A field is a bed like a planter, wide and low, and it costs a quarter of the wood. It goes on open ground, on a gentle slope too. The next one snaps to its end or its side, so you get long rows. Paws work it the same way as any other bed: [Farming](FARMING.md) has the keys. Compost, weeds, scarecrows, sprinklers, bees and plants of your own are the same as well.

### Driving

1. Get on. **W** sets off, **Shift** goes faster, **Space** is the horn, **F** the lights.
2. Press the right mouse button and put seeds on the trailer.
3. **R** hooks on the next tool. It works by itself while you drive over a field.

| Tool | What it does |
|---|---|
| Plough | Pulls weeds and loosens firm earth. The weeds go on the trailer |
| Seeder | Sows what grew there before, if there's seed of it, else what there's most of. With compost on the trailer it spreads that too |
| Water barrel | Waters each field once. A full barrel is good for forty |
| Picker | Takes what's ripe onto the trailer, with the seeds |

Every tool only does its own job, so driving over a young plant hurts nothing. Plants bend under the tractor and come up again.

Two friends can ride on the trailer. It stops for friends and never pushes anybody. Islanders step aside while it goes slowly past. Nobody at the wheel, nothing happens.

### Sparks

The jar on its bonnet shows how much is left. A full one lasts about four minutes of driving. In the shed it charges and its barrel fills, overnight as well. With an empty jar it crawls home, and the tools rest.

Stop in the shed and it's parked. It goes in at one end and out at the other, so nobody has to back out with a trailer. If it stands somewhere silly, ring for it at the post of the shed.

### Selling a load

Park it with vegetables on the trailer, look at the shed and press **E**. The market boat takes 30 of each kind a day and 160 in all, for about half of what a [farm stand](FARMING.md#farm-stand) gets. So many kinds of vegetables bring more than one. The rest stays on the trailer, for the kitchen, a stand or a box.

![The shed at night](fields/shed-night.webp)

## Farm boxes

**$1,500**, for the **packing table** (8 planks, 4 fibre, 1 rope). One is enough for everybody.

![A box for Pip](fields/box.webp)

A card on the rail says who would like a box, and what should be in it. About two new ones come each day, three hang there at most.

1. Hold something you grew and look into the box. It goes where you look, **R** turns it. With free paws you take things out again.
2. Look at the lid and close it. Five things are the least, twelve fit.
3. Somebody comes for it, or the gull takes it. The coins are in the tin, for everybody who put something in.

What goes in: vegetables, fruit, eggs, honey, jam, pickles and flowers, also plants of your own. No dishes, no fish.

What brings more:

- everything they asked for
- ten things or more, and many kinds
- what was picked today. It gets a small green leaf

Whoever was happy with it orders again two days later. Four people can be regulars, and they pay a tenth more. A card nobody packs for comes down after three days. Nobody minds.

A [farm stand](FARMING.md#farm-stand) sells one thing at a time while you do something else. A [company](COMPANY.md) makes jars and candles for letters. A farm box is for a bit of everything that's ripe today.

## What it brings in

Measured with the tests' bots on nine fields. The [restaurant's table](RESTAURANT.md#what-it-brings-in) counts the same way.

| | A day | Paws busy | |
|---|---:|---:|---|
| Nine fields with the tractor | $510 | 2 of 14 minutes for the bot, think of 4 | 160 vegetables of nine kinds to the market boat, and about a hundred stay on the trailer |
| Farm boxes, packed with care | $335 | 2 boxes | $125 of it is what the things in them would bring at a stand |
| Farm boxes, half empty and in a hurry | $156 | 2 boxes | $60 of it is for the things |

The tractor is paid off after five or six days of farming, the packing table after five to seven.

## How it works

Code is in `src/field/`. `fields.gd` is what all of it shares, `field_data.gd` has the pieces and ideas.

A field is one more kind of bed for `Garden`, so everything that knows beds knows it. `field_row.gd` only says where its places are, how it lies on the slope and how it looks. Grass under it is hidden by a small picture the plant shader reads (`FieldRow.mow`).

The tractor is a `Ship`, as the balloon is: the yard gives it its seats, its helm, its way over the net, its basket and its place in the save, and its shed is a dock. `tractor.gd` answers what's different: it rolls on the ground, and its wheels may not go into the sea, over an edge or up a wall. Whoever drives moves it, the host checks each step with the same rules. The trailer is worked out on every computer from where the hook goes, so it isn't sent. It swings along a wall as far as it can, and where it doesn't fit the tractor stops until whoever drives insists. `field_work.gd` has what the tools do. Only the host does it, five times a second.

The table keeps its cards, the box, the regulars and the tin in its piece's data (`box_data.gd`). `farm_boxes.gd` has the host's rules, `box_hands.gd` what your keys do, `box_view.gd` the lid, the gull and whoever comes.

- `tools/test.sh field` plays all of it alone, then with a guest. `PART=drive` runs one part.
- `PART=econ LIMIT=900 tools/test.sh field --solo` measures a day.
- `tests/field_stage.tscn` takes the pictures.
- `tools/make_field_sounds.py` makes the sounds.
