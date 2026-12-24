# The bay fills up

On the first day there's a pier with one lamp, a shop and a gull. What you do brings the rest, and it stays. The same spot, four times:

| | By day | In the evening |
|---|---|---|
| Day one | ![An empty pier](bay/shore_0_day.webp) | ![One lamp at the far end](bay/shore_0_evening.webp) |
| A few days in | ![The first lanterns, a boat at the pier and somebody fishing off the end](bay/shore_2_day.webp) | ![Three lanterns shine on the planks](bay/shore_2_evening.webp) |
| Later | ![Lanterns all the way down, a second boat on the sand](bay/shore_4_day.webp) | ![People sit on the edge, lights of fishing boats far out](bay/shore_4_evening.webp) |
| And in the end | ![Strings of bulbs and paper lanterns, a tea stall on the beach](bay/shore_6_day.webp) | ![Every evening looks a bit like a festival](bay/shore_6_evening.webp) |

There's nothing to press and nothing to count. Cook, build, sail, dive, fish, keep ducks or make friends, whatever you like: all of it brings the bay along, and nothing you take down again sends it back. It belongs to the world, so everybody in it sees the same.

Be at the pier when it happens. Somebody rows a boat in and leaves it there. Wisp comes down the planks with a ladder and hangs up the next lanterns. If nobody is around, it waits.

![Wisp hangs up a lantern](bay/ladder.webp)

- **People** come to sit on the edge at dusk and go home when the last guests do: neighbours who live with you, guests who have eaten here, and others who pass by. Say hello with a right click. When it rains they stay at home.
- **The market boat** gets a place of its own by the pier, the one with the lemon on its board. From then on it comes in the morning even if you have no restaurant.
- **Hot tea**: later on there's a stall on the beach in the evening. A right click gets you a cup of honey lemon tea, one each.
- **What you've built comes first.** Lamp posts, boats and people keep out of your decks, walls and docks, and a ship always has room. Nothing here is solid.
- **On a festival** the pier is dressed as always, among its own lanterns. The morning after it looks as it did.

![The tea stall in the evening](bay/stall.webp)

## The lighthouse

Every piece of the lens you bring back lights a window of the lighthouse, so from the pier you can count how many are home.

![Two windows are lit](bay/windows.webp)

Once the lamp burns, the bay stays awake longer. Guests row over until late in the evening, helpers work as long, whoever comes after dark has a lamp on the boat, and there are more lights out on the water. Every fish still sells for a tenth more.

## Today's fish

Every morning there's one kind of fish everybody asks for. The shop pays half again for it, the [fishing contest](RACES.md#fishing-contests) is about it whenever it's about one kind, a dish with it gets a star on your menu by itself, and if somebody here caught it today, guests pay half again for the plate. The shop's window says which one it is and where to look, and so do the notice board, the fish log and the catch card.

It can always be caught with the line most people have by then: in the first days it's a fish near the pier. After sunset the notice board is already about tomorrow's.

## Islanders come to eat

Say hello to somebody on one of the [five islands](QUESTS.md) and they may come to your restaurant, one more of them with every shell on its sign, and never two at a time. While they're out they aren't on their island. Read the note on their door.

![A note on Marm's front door](bay/note.webp)

## For whoever changes this

`src/bay/`: `bay.gd` keeps the step and decides when it moves on, `bay_deeds.gd` adds up what counts, `bay_folk.gd` is who's there and what they do, `bay_view.gd` draws it, `bay_looks.gd` has the models and `bay_words.gd` every line. The world saves one row, `bay`: the step, how far it has got while nobody was looking, how many fish were landed, and who has had tea today. A world without it starts at the step it has earned, at once and without a word.

| What counts | Points |
|---|---|
| The best restaurant | 1 a shell, and 1 each for 30, 120, 300 and 700 guests |
| Neighbours who live here | 1 each |
| Pieces built | 1 each at 25, 80, 200, 450, 900 and 1,500 |
| Kinds of ships | 1 each |
| Lens pieces | 1 each, and 3 for the lamp |
| Ducks, bees, an otter | 1 each |
| Kinds of fish landed | 1 each at 5, 9, 13, 17 and 20 |
| Fish landed | 1 each at 10, 25, 50, 90, 150, 250 and 400 |
| Islanders met | 1 each, up to 3 |

The six steps come at 1, 5, 10, 15, 20 and 25 points. Somebody who mostly cooks, mostly builds or mostly dives gets to the last one too. Somebody who only fishes has the first lanterns after about ninety fish.

What glows does it in a shader from the shared clock, lamp posts and lanterns are one mesh each, and only people move every frame.

- `tools/test.sh bay` plays all of it alone, `--part=lamp,one_fish` some of it. `flock /tmp/r3d-fishing-coop.lock tools/test.sh bay --coop` has a host and a guest who leaves and comes back. With `--server` a guest visits an old world on a server.
- `flock /tmp/r3d-fishing-pics.lock tools/shots.sh /folder bay` takes the pictures, `bay:step4,stall` some of them.
