# How a new world begins

You sail there yourself. A new world starts out at sea in the evening, in a boat hardly bigger than you, and ends on the beach at home. It takes about two minutes and you play all of it: look round, steer, cast.

- One line at the bottom says which keys to use. With the line out you drift. Keep rowing and it comes in by itself.
- The first fish is a small one. Keep it or put it back.
- Hold the jump key or **Escape** to skip. You wake up on the beach either way.
- What you learned out there isn't explained again on the beach.
- To see it again: **Play**, **See the beginning again**. It runs in a world of its own that's gone afterwards.

## With friends

Up to four sit in the same boat, more of them in a second one on a rope. Everybody can fish. Whoever wants to steer looks at the stick and uses it, while nobody else is steering. A friend who joins in the middle climbs in over the side. It's skipped when everybody holds the key, or at once by whoever started the world.

Who comes later wakes up on the beach, and the others see them lie there. The same goes for new players on a server, and for whoever closed the game in the middle.

Afterwards the bow of the boat stays in the sand at home, with a name on it. There's room for one to sit.

Worlds from before 0.16.0 don't have any of this.

## For the code

`src/dawn/dawn.gd` says which part it is (`Dawn.Step`), by the world's clock and on the host's word. `DawnView` draws and plays what belongs to it, `DawnBoat` is the boat, `DawnBeach` is everything about waking up in the sand. The sounds come from `tools/make_dawn_sounds.py`.

It only starts by itself in the game's own main scene. Tests start on the pier, and so does the game with `--quick` after the `--`. A test that wants it sets `Dawn.asked = 1`.

Run `tools/test.sh dawn`, and `tools/test.sh dawn --coop` for two and four players, a host who leaves and a server. `tests/dawn_film.tscn` plays it for pictures or a film.
