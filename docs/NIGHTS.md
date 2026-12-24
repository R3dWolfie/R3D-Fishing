# Nights at the bottom of the sea

**Something wakes here at night.** Six places on the sea floor look like nothing much by day: a ring of pale round pebbles, a flat stone, somebody asleep in the sand. After sunset they wake up, and what they do then is worth the swim.

![A ring of pale pebbles on the sea floor by day](nights/day.webp)

## Watching

- Go there after sunset. You can swim, hang still in a submarine, or watch from a glass room beside the pebbles.
- **Turn your lamp off.** They're shy of it, dim and wait until it's dark again. Lit rooms and windows don't bother them.
- Sit still, on the stone or in a ship, and after a few seconds the words on the screen make room too. Move the mouse and they're back.
- Look at the flat stone and right click to sit down. There's room for two, and the little coral beside it blows bubbles, so you never run out of air there. With a friend beside you a right click leans on them, and then there's a blanket.
- It begins small and takes about a minute to get to the best part. Then it starts again, all night long, at the same moment for everybody. Come at midnight and you still see all of it.
- As long as one of you is up watching, the night goes on for everybody else in bed too.

![From the pier, on a dark evening](nights/pier.webp)

## The cards

Whoever stays through the best part gets a picture card of it, in the pack. If the pack is full it waits until there's room.

- With a card in your paw, right click a wall to hang it up. In a glass room it hangs from the rail on two cords. It stands on a table or a shelf too.
- **G** turns the card over. The back says where people have heard the next one is. On a card that hangs, a right click does the same.
- Give one to a friend like anything else. When you have none left you get another on another night.
- If the one you belong with watched it with you, the card you hang up says so.

When you've seen all six you find one more thing in your pack. It's only for you.

![In the glass, the nights turn one after another](nights/globe.webp)

## Finding them

The first one lies west of the home pier in about 6 m of water. On a dark evening you can see it from the pier. The others are deeper, and the last one lies at the bottom of the Well:

| | Depth | What gets you there |
|---|---:|---|
| 1 | 6 m | Swimming |
| 2 | 14 m | Swimming, better with flippers |
| 3 | 27 m | A Hazelnut, or a bigger air tank |
| 4 | 46 m | A Walnut, or a Hazelnut with a thicker shell |
| 5 | 80 m | A Walnut with the thicker shell |
| 6 | 186 m | A Walnut with the hearth lining |

The ones you've seen are small moons on your map. The islanders have heard about them too.

![Watching from a glass room](nights/window.webp)

## Building beside one

The pebbles are the border: nothing can be built inside them, and a room fits right outside. By each of them there's space for a big submarine to hang still 15 to 25 m away. In an old world where somebody had already built on the spot, that home stays, and the place is at its second spot, some way off in the same waters.

## For whoever works on it

Everything is worked out from the shared world clock (`NightPlaces.phase()`), so nothing is sent and the host keeps nothing. What a player has seen is `Save.nights`. The places, their words and their spare spots are in `src/nights/night_places.gd`, how each one looks is in `night_scene.gd` and the `night_` shaders, the pictures on the cards in `night_paint.gd`.

- `tools/test.sh nights` plays them alone and with a guest (use the co-op lock), `--solo` alone.
- `flock /tmp/r3d-fishing-pics.lock tools/shots.sh /folder nights` takes the pictures, or `nights:day_1,night_4,window_1` for some of them. `at_4@0.31` is any moment of a round.
