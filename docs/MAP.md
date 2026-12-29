# The map and the goal

One fixed map, 1 km across, the same for everyone. Baked by `tools/make_map.py`; picture in `map.png`.

**Goal: light the lighthouse again.** It stands dark on the island west of home, in sight from the first minute. Its lens broke into four pieces, each in a deeper zone than the last. Bring all four back and the light burns.

| Zone | Where | Depth | What it's for | State |
|---|---|---|---|---|
| Home Island | middle | 0 to 12 m | Start, shop, pier, palms, first copper | done |
| Kelp Shelf | south | 5 to 18 m | Safe shallows, fibre, sand, room for sea farms | done, could use its own fish |
| Lantern Trench | off the pier | to 60 m | Glow bait, small wreck, the big one | done |
| Coral Steps | east | 8 to 35 m | Most of the copper. **Lens 1** | done, could use its own fish |
| Lighthouse Isle | west | land | Pines (twice the wood), the goal | done |
| Ferry Flats | north west | 58 m | Ship scrap for plating. **Lens 2** | wreck and scrap are in, no danger yet |
| Smoker Field | north east | 100 m | Warm stones for the Walnut's lining and a kettle, Kettlefin, water that carries you up. **Lens 3** | done |
| The Well | far north | 190 m | Lanterns with air, wish pearls, Wishpenny. **Lens 4** | done |

**The next piece shines.** After dark its light comes out of the sea and can be seen from the pier, so there's always somewhere to sail to. By day it glitters on the water once you're close. The map rings the next piece nobody has found and says how deep it lies. Every piece that is back lights a window of the lighthouse. The lamp is lit at the lighthouse itself. Once it burns, every fish sells for a tenth more in that world and [the bay stays awake longer](BAY.md#the-lighthouse).

The home bay itself changes with what you do: boats that stay, lanterns down the pier, people in the evening. [The bay fills up](BAY.md).

After the five first steps the Lighthouse window shows **what's next**: three things, one about the restaurant or the kitchen, one about the lens and one about gear or home. On the first evening that's a restaurant, the first lens piece and a longer line. When one is done the next one of its kind takes its place. There are twenty-one, down to the balloon, the Coconut and the lamp, and the ones that fit nowhere else (an islander, the old turtle, a sea friend, a night on the sea floor, a present, a ribbon) come up once a place is free. Each is read from the save and the world, like the first steps, so nothing new is kept. A tip names one of the three now and then, each in turn, and a line at the side says when one is done. They are in `src/ui/further_steps.gd`.

A row in the Ideas window opens with its first card and the ones the next steps talk about. Once somebody has bought anything in the row, all of it shows. A click on a grey thing in your pack opens the row it belongs to.

## The way down

| Piece | Depth | What gets you there |
|---|---:|---|
| 1 | 25 m | A bigger air tank ($100) |
| 2 | 56 m | The next tank ($380), or a Walnut |
| 3 | 99 m | A Walnut with the thicker shell (120 m). It parks beside the piece, and the first air tank is enough for the swim |
| 4 | 186 m | A Walnut with the hearth lining (200 m). The lining takes eight warm stones, and those lie round the chimneys of the Smoker Field |

So the Smoker Field is what opens the Well. A diver with a big tank, a rebreather and good flippers or the scooter can reach both without a ship, and so can someone riding a manta. The lighthouse window and the map say what gets this world to the next piece, with the ship it has.

`tools/test.sh deep` swims and steers to all four with the real keys and comes home again.

## The Smoker Field

The chimneys puff warm water. Swim into one of the big plumes and it carries you up about 30 m without a stroke. Round their feet live mittens, which duck when you come close and wave from a little further off, and crabs that keep a warm pebble on their backs. Dig the heaps of **warm stones** with a pickaxe, or take them with the Walnut's drill or claw. **Kettlefin** swim here and nowhere else, 76 to 102 m down.

![Round clay chimneys with lit windows puff warm water in the dark](deep/field.webp)
[A crab with its pebble](deep/crab.webp)

## Warm springs

Eighteen small warm springs lie on flat spots of the sea floor, from the Teacup and the Footbath in the bay to Grandfather and the Oven between the smokers. They are in `src/sea_power/warm_springs.gd` with fixed places on the frozen heights, away from trees, ore, caves, reefs and every place an island may stand. A home that already stood on one hides it. The springs a player has found are kept with the player and drawn on their map. Their bubbles are air. [Electricity](POWER.md#sparks-under-water) says what else they're good for.

## Crumpet's round

[Crumpet](CRUMPET.md), the old turtle, swims round the map from one resting place to the next, a new one every other day. Its eight places and the way between them are lists in `src/crumpet/crumpet_way.gd`, made by `tools/make_crumpet_way.py` over the frozen heights: at least 5 m of water, and clear of the pier and of every place an island may have. When the heights or the island sites change, run it again.

## Night places

Six rings of pale pebbles lie on the sea floor, from 6 m deep beside the pier to the floor of the Well. Something wakes in each of them at night. They are in `src/nights/night_places.gd` with fixed places on the frozen heights, away from everything else that has a place, each with a spare for worlds where somebody had already built there. The ones a player has watched are kept with the player and drawn on their map as small moons. [Nights at the bottom of the sea](NIGHTS.md) says how to watch them.

## The Well

A pale light falls down the middle to the last piece. Round it **lanterns** drift from the floor to the rim and back, each with a bubble under its bell. Swim up close to one for a breath: 45 seconds of air at the surface, a good few even at the bottom. The bubble grows back in under a minute. On the floor lie coins, an old bucket and **wish shells**. A shell opens by itself for nine seconds out of every twenty two. Take its pearl while it's open. **Wishpenny** live in the shaft, 92 to 122 m down, and take glow bait.

![Small warm lights all the way down the Well, seen from its rim](deep/well.webp)
[A sleeping lantern](deep/lantern.webp), [the floor of the Well](deep/floor.webp), [Kettlefin and Wishpenny](deep/fish.webp)

| Made from | What | Where |
|---|---|---|
| 8 warm stones, 8 copper, 4 glass, 2 gears | Hearth lining: the Walnut goes to 200 m | workbench |
| 4 warm stones, 6 copper, 2 gears | Warm kettle: 5 sparks a second day and night, and a fire for a cosy room | pack, Work |
| 1 wish pearl, 2 glass, 1 copper | Wish lamp | pack, Home |
| 2 wish pearls, 1 copper, 1 rope | Pearl drop: a lure the glow fish take without glow bait | workbench |

[A wish lamp and a warm kettle](deep/kettle.webp)

Fresh pictures: `flock /tmp/r3d-fishing-pics.lock tools/shots.sh /folder deep`, or `deep:rim,fish` for some of them.

Rooms cost ship scrap for plating below 10 m, so the wrecks are what let a base go deep. Past 45 m they are lined with warm stones and may stand as deep as the sea goes: [a home on the sea floor](REEF_HOME.md#how-deep).

## Changing the map

Saved bases sit at real positions, and saves refer to trees and ore by number. Once there are saves worth keeping:

- don't change heights where people build
- don't add or remove things in the middle of the `scatter(...)` list, only at the end

Warm stones and wish shells aren't in the baked list. `DeepData.nodes` puts them after it when the world opens, from its own seed, so the baked numbers stay.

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
