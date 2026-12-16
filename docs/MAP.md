# The map and the goal

One fixed map, 1 km across, the same for everyone. Baked by `tools/make_map.py`; picture in `map.png`.

**Goal: light the lighthouse again.** It stands dark on the island west of home, in sight from the first minute. Its lens broke into four pieces, each in a deeper zone than the last. Bring all four back and the light burns.

| Zone | Where | Depth | What it's for | State |
|---|---|---|---|---|
| Home Island | middle | 0 to 12 m | Start, shop, pier, palms, first copper | done |
| Kelp Shelf | south | 5 to 18 m | Safe shallows, fibre, sand, room for sea farms | done, could use its own fish |
| Lurker's Trench | off the pier | to 60 m | Glow bait, small wreck, the creature | done |
| Coral Steps | east | 8 to 35 m | Most of the copper. **Lens 1** | done, could use its own fish |
| Lighthouse Isle | west | land | Pines (twice the wood), the goal | done |
| Ferry Flats | north west | 58 m | Ship scrap for plating and flippers. **Lens 2** | wreck and scrap are in, no danger yet |
| Smoker Field | north east | 100 m | Hot vents. **Lens 3** | shape only |
| The Well | far north | 190 m | The bottom. **Lens 4** | shape only |

Lens 1 and 2 can be reached with what's in the game now. 3 and 4 need something new: a sub, a better suit, or a chain of deep pods.

Pods can go down to about 45 m. Below 10 m they cost ship scrap for plating, so the wrecks are what let a base go deep.

## Changing the map

Saved bases sit at real positions, and saves refer to trees and ore by number. Once there are saves worth keeping:

- don't change heights where people build
- don't add or remove things in the middle of the `scatter(...)` list, only at the end
