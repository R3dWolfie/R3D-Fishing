# Farming

Build a planter and look at one of its six places. Each place can grow something different. Hold seeds or a flower and click to plant. Press E on loose earth to choose seeds from your pack. After a harvest, make a stone hoe by hand, put it in your hotbar, and click to loosen the soil.

Fill the watering can at a rain barrel with E, then click to water the whole bed. Potatoes and most flowers like soil that's a little damp. Tomatoes and pumpkins like more water. Flax, lavender and sunflowers like it on the drier side. Sad, drooping leaves perk up after watering. A sprinkler or garden pump keeps a growing bed in the middle range.

Press E to pull a weed or pick a ripe crop. Click a weed, fibre or compost in the pack to hold it. Right click an edible crop to hold it for compost, or use **Hold a small fish** in the pack. Click the compost bin with scraps in hand. When it's ready, take the compost with E and click a bed while holding it. Rich earth lasts for a few harvests.

Crops grow while you do other things and while you sleep. Light, good moisture, rich soil and clear beds make better harvests. Tomatoes fruit three times. Give flowering neighbours a free patch of loose soil. Different flowers can set a new colour there. Two well-tended pumpkins can grow into one giant pumpkin for your axe. A scarecrow keeps gulls away within 12 metres.

Glow bait grows under water. Glowcaps grow in the dark. Switch off a crop's mod and its plants sleep at their current age until you put it back.

[See the garden and the five stages of each crop](garden).

## Greenhouse

Buy the **Greenhouse** idea in the Garden branch, after the flower garden, for $120. Build it from the Garden tab of the hammer with 6 planks and 10 glass, on open ground or a floor. It is a little glasshouse with a round door. Look at the door and press E to open or close it, then walk in down the path.

Inside are two warm beds, three places down each side. They work like a planter: the same seeds, hoe, watering can, compost, weeds and harvest. Everything in them grows at full pace in every season, winter too, and gulls can't get in.

No rain falls inside, so water the beds with the can or put a sprinkler or garden pump nearby, as for any dry bed.

Cocoa wants the warmth of glass. In a greenhouse, or in a bed under a skylight, it grows at its normal pace. Out in the open it creeps along at about a quarter of that, and looking at it says so. Cocoa already growing outside keeps growing, just slowly.

Taking a greenhouse down with X gives back all its materials. Ripe plants in its beds come back as a harvest and young ones as their seeds, so nothing planted is lost.

![The greenhouse on a sunny day](garden/greenhouse-sunny.webp)
![Inside, cocoa pods ripening in the warm beds](garden/greenhouse-inside.webp)
![In winter snow, green plants inside](garden/greenhouse-winter.webp)
![At dusk with a lamp](garden/greenhouse-dusk.webp)

Run `tools/test.sh greenhouse` for the greenhouse alone and with a host and a guest. `tools/shots.sh docs/garden greenhouse` takes the pictures.

## Mod crops

Use `"liking": "dry"`, `"middle"` or `"thirsty"` in a crop entry. The default is `"middle"`. Give the time in game days with `"days": 0.4`, or use `"seconds"` for a fixed base duration as in older mods. Use `"looks"` to choose an existing crop model. `"wet": true` and `"dark": true` keep the simpler underwater and dark growing rules. See [Strawberry Bay](../examples/mods/strawberry_bay/mod.json).
