# Big things for the home

Three ideas in the **Big plans** row, for when the restaurant has filled the purse.

| Idea | Costs | Comes after | Brings |
|---|---:|---|---|
| Aquarium tunnel | $2500 | Rooms under water | the tunnel |
| Grand furniture | $2200 | | grand piano, corner sofa, chandelier, grandfather clock, big round rug |
| Lighthouse | $9000 | | the lighthouse |

## The aquarium tunnel

A round hallway of glass, 3 m at a time, for 5 glass, 2 copper and 2 sand each (and plates or warm stones deeper down, like a pod). Put one beside a pod, a dome or another bit of tunnel and they open to each other. It makes bends, crossings and round ends by itself. Fish like to swim round over it.

- Sand with shells lies along both sides, and small lights show the way. Put furniture down and the shells make room.
- Sea doors, chutes and bubble windows fit in its sides.
- It's round on top: nothing stands on it, and its floor has no hatch.

## Grand furniture

- **Grand piano.** Sit down, hold the right button and you play. **R** takes the next song, Shift picks the notes yourself, as with [every instrument](PLAY.md). Friends with a guitar or a flute fall into the same song. Two fit on the bench.
- **Corner sofa.** Four places. A table fits in its corner.
- **Chandelier.** Hangs under a floor, in the middle of a roof, in a dome or in a tunnel, on a chain where the ceiling is high. Look at it to put it out.
- **Grandfather clock.** Shows the time and strikes at six, noon, six and midnight.
- **Big round rug.** Things stand on it.

## The lighthouse

One for the whole world: 120 stone, 60 planks, 16 glass, 14 copper and 2 crystals. It wants level ground, or a floor three by three with nothing over it. Walk in at the door and up the stairs to the lamp and the balcony round it.

- At night its light goes round, and you see it from far out at sea.
- It's on the compass and the map as **Your light**.
- A restaurant within 90 m gets its next boat of guests about a fifth sooner in the afternoon and evening.

A ferris wheel for the beach has [a page of its own](FAIR.md).

## How it works

Code is in `src/grand/`. `grand_data.gd` has names, prices and sizes. A bit of tunnel (`tunnel.gd`, `tunnel_looks.gd`) is a glass room like a pod: `ReefRooms.join` opens it to its neighbours, and its shape is made of four quarters that each ask whether their two sides are open. `grand_looks.gd` has the furniture. A piece with more than two places has a list in `SEATS`, and `Snug` keeps who sits on which. The piano is an instrument like the others (`PlayThings.PIANO`), played by whoever sits at it. Its parts in the songs come from `tools/make_grand_sounds.py`. `tower.gd` and `tower_looks.gd` are the lighthouse. Its light turns by the world's clock, so everybody sees it in the same place.

`tools/test.sh grand` goes through all of it alone, walks up and down the lighthouse, and then plays with a guest. `--solo` leaves out the pair.
