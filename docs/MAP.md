# The map and the goal

One fixed map, 1 km across, the same for everyone. Baked by `tools/make_map.py`; picture in `map.png`.

**Goal: light the lighthouse again.** It stands dark on the island west of home, in sight from the first minute. Its lens broke into four pieces, each in a deeper zone than the last. Bring all four back and the light burns.

| Zone | Where | Depth | What it's for | State |
|---|---|---|---|---|
| Home Island | middle | 0 to 12 m | Start, shop, pier, palms, first copper | done |
| Kelp Shelf | south | 5 to 18 m | Safe shallows, fibre, sand, room for sea farms | done, could use its own fish |
| Lantern Trench | off the pier | to 60 m | Glow bait, small wreck, the creature | done |
| Coral Steps | east | 8 to 35 m | Most of the copper. **Lens 1** | done, could use its own fish |
| Lighthouse Isle | west | land | Pines (twice the wood), the goal | done |
| Ferry Flats | north west | 58 m | Ship scrap for plating and flippers. **Lens 2** | wreck and scrap are in, no danger yet |
| Smoker Field | north east | 100 m | Hot vents. **Lens 3** | shape only |
| The Well | far north | 190 m | The bottom. **Lens 4** | shape only |

The map rings the next piece nobody has found and says how deep it lies. The lamp is lit at the lighthouse itself. Once it burns, every fish sells for a tenth more in that world.

After the six first steps the Lighthouse window lists ten **further steps** for the first weeks: a longer line, a boat, an islander, a machine on sparks, a sea friend, eight kinds of fish, a ribbon, two lens pieces, the Walnut and the lamp. They can be done in any order. Each is read from the save and the world, like the first steps, so nothing new is kept. A tip names the first one still open now and then, and a line at the side says when one is done.

Lens 1 and 2 can be reached with what's in the game now. 3 and 4 need something new: a sub, a better suit, or a chain of deep pods.

Pods can go down to about 45 m. Below 10 m they cost ship scrap for plating, so the wrecks are what let a base go deep.

## Changing the map

Saved bases sit at real positions, and saves refer to trees and ore by number. Once there are saves worth keeping:

- don't change heights where people build
- don't add or remove things in the middle of the `scatter(...)` list, only at the end

## The inhabited islands

Five islands have their own small height patches. The original `heights.bin`, `tint.bin`, caves, chart and numbered resources are kept intact. The original scenery uses those original heights to place every rock and plant before the chosen patches go on. The pack map names the islands as you find them.

| Island | Default X, Z | Across the beach | Resident |
|---|---|---|---|
| Threadwind | −150, 40 | 39 m | Purl |
| Kettle Bank | −65, 130 | 42 m | Marm |
| Wickwater | 30, 268 | 48 m | Wicket |
| Velvet Brim | 330, −60 | 40 m | Moth |
| Bobbin Hill | 140, −125 | 40 m | Tuck |

`tools/make_isles.py` bakes the patches separately. Every changed vertex is far enough inside a disc that all triangles using it stay in the disc. Spare sites keep older builds usable in place. Saves keep the site index, so keep existing entries in order when adding new ones. [Island quests](QUESTS.md) covers the residents, rewards and the save rules.
