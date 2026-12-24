# Seasons and festivals

The year on the islands has four seasons of seven days each: spring, summer, autumn and winter, then spring again. A new world starts on the first day of spring. The corner under the day says which season it is and when the next festival comes.

Everybody in a world sees the same season and the same weather at the same time. Old worlds keep their day number, so they simply carry on in whatever season that day falls.

Each picture below is one spot in the four seasons: spring top left, summer top right, autumn bottom left, winter bottom right.

![The home island from the pier, in spring, summer, autumn and winter](seasons/year_pier.webp)
![An island from the sea in the four seasons](seasons/year_isle.webp)
![The edge of the pine wood on Lighthouse Isle in the four seasons](seasons/year_forest.webp)
![The shallows at noon in the four seasons](seasons/year_sea.webp)

## What changes

- **Spring**: fresh light green grass and leaves, a little yellow. Some palms and bushes are dotted with pink and white blossom, thickest at the tips, and small white, yellow and lilac flowers dot the grass. The morning light is soft and pastel, with a little haze over the water that lifts by mid morning. Light showers come more often. A few petals drift about.
- **Summer**: deep full green, golden light and the sun at its highest. The sea is at its most turquoise and the shallows glitter in the sun. Grass tips bleach pale near the sand. The air is clear, evenings stay light for longer and never bring a shower, and warm evenings bring out the most fireflies.
- **Autumn**: leaves and grass turn red and gold, and a few leaves blow past. The light is low and amber and the wind is a little stronger.
- **Winter**: the grass goes pale with frost on the tips, the sun stays low and the light is cool, and snow lies on the hills and on roofs. Showers come down as snow, which settles on the beach too and melts again after a day. [Pick some up](SNUG.md#snow). On cold mornings you can see everybody's breath.

The sky, the haze in the distance and the colour of the sea change with the seasons too. Snow never gets in the way of anything. What players plant and build keeps its own colours: crops, pots, roses and saplings in a base stay as they are all year. Trees grown from a sapling follow the seasons like the wild ones.

## Weather

- **Fog** rolls in over the sea on some mornings and lifts before the middle of the day.
- **Northern lights** hang over the sea on some clear autumn and winter nights.
- **Snow** falls in winter where rain would. The Rules page decides how much: no rain means no snow either.

![Fog in the morning](seasons/fog.webp)
![Northern lights over the sea](seasons/northern_lights.webp)
![Snow on the home island](seasons/snow.webp)

## Fish and crops

Each season a few kinds of fish come to the hook a little sooner. Every fish can still be caught all year.

| Season | Fish that like it |
|---|---|
| Spring | Puddle sprat, Lampion, Nightbloom |
| Summer | Butterbelly, Twain, Prismit |
| Autumn | Grumpfish, Beadle, Noodle eel |
| Winter | Blind loach, Moonjaw, Lantern gob |

In winter, crops in the open grow more slowly: tomatoes, pumpkins, sweetcorn, sunflowers, peas, peachblooms and honey spires take a quarter longer, the rest a little longer. A roof or a skylight over the bed keeps them growing at their usual pace. In spring the wild flowers grow a little faster.

Some crops love one season and grow about a third faster in it: radishes in spring, sweetcorn in summer, pumpkins in autumn and kale in winter, even out in the cold. Fruit trees blossom in spring, carry fruit in summer and autumn and stand bare in winter, apart from lemons, which stay green. [Farming](FARMING.md#crops-for-the-seasons) has more.

## Festivals

On the fourth day of every season there is a festival, from sunrise to the next sunrise. The pier, the shop and the islands are dressed for it, and the islanders and your neighbours have something to say about it. A note on the notice board tells you a few days ahead.

### Blossom day (spring)

Flower garlands along the pier, pots of flowers by the ramp and the shop, petals in the air, and flower crowns on the islanders and neighbours. Instead of fishing, the notice board holds a flower show: hold a flower, look at the board and right click to enter it. Every different kind counts once. The flower leaves your pack only when it is in the show.

![Blossom day on the pier](seasons/blossom_day.webp)
![A flower crown](seasons/flower_crown.webp)

### Long light (summer)

At dusk, look at the basket at the end of the pier and right click to light a paper lantern and let it float out to sea. Everyone can send three. The islanders send theirs out too. A swim race is ready beside the pier all day: ring its bell with a right click from the water, like the other courses in [Contests and races](RACES.md).

![Lanterns on the sea at dusk](seasons/long_light.webp)

### Lantern night (autumn)

Paper lanterns hang in the trees and from the pier posts, and carved pumpkins sit by the doors. There is a pot of soup on the fire by the pier: look at it and right click for a bowl. Everyone gets one bowl each Lantern night.

![Soup by the fire on Lantern night](seasons/lantern_night.webp)

### Star fishing (winter)

A decorated tree stands by the pier, with little lights along the rails. Look at the tree and right click to open your gift from the islanders, one each. After dark, small ice blue **Star minnows** come into the bay. They are only here on this one night of the year.

![The tree by the pier](seasons/star_fishing.webp)

If you have a [little winter tree](PRESENTS.md#the-little-winter-tree) at home, look under it that morning: there's a present with your name on it, one for everybody who plays.

## Settings

- **Company** under Settings, Picture also hides the drifting leaves and petals and the fireflies.
- The amount of rain in the world's Rules also sets snow and fog.

## For people who make things

- `Seasons` in `src/world/seasons.gd` has the calendar: `Seasons.of(day)`, `Seasons.day_in(day)`, `Seasons.festival(day)` and `Seasons.festival_now()`. Spring is 0, summer 1, autumn 2, winter 3, the same numbers the islanders' wishes use.
- Shaders can include `shaders/season.gdshaderinc`: the global `season` holds how much of each season is showing and `season_snow` how much snow is lying. `season_leaf()` turns greens, `season_blossom()` dots blossom on leaves, `season_ground()` puts spring flowers and the dry summer edge on the ground, `season_dry_tip()` bleaches grass tips and `season_glitter()` makes the sparkles on shallow water. `Seasons.leaf()` does the same sums as `season_leaf()` so the tests can check the colours; change both together.
- The sky, haze and light come from `Seasons.sky()`, `Seasons.haze()`, `Seasons.light_tint()`, `Seasons.sun_arc()` and `Seasons.evening()`, and `SeasonSky.dress()` lays them over the time of day in `Mood`. The sea colours are `Seasons.sea()`.
- A lowpoly piece with the instance parameter `tended` set keeps its own colours through the year. `Base` sets it on every plant and piece that moves in the wind.
- `tools/test.sh seasons` runs the tests, alone and with a guest. `tools/shots.sh /folder seasons` takes the pictures on this page; `seasons:year_pier,year_isle,year_forest,year_sea` only the four-season spots.
