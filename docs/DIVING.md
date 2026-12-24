# Diving with friends

Open **Ideas → Gear** to learn the diving recipes. Once you make a piece of gear, find it in the tool row in your pack. Click its picture to take it in hand, or put it on your hotbar. The goggles, snorkel, head lamp, suit and watch go on when you make them. Hold one and right click to take it off or put it back on.

![An otter in brass-rimmed goggles beside a rabbit with a coral snorkel](diving/goggles.webp)

| Idea | Price | What it opens |
|---|---:|---|
| Goggles and snorkel | $35 | Make both at a workbench |
| Deep walking | $95 | Make a weight belt and home line at a workbench and a watch at the printer |
| Little lights | $70 | Make a head lamp at a workbench and a glow suit at the sewing table |
| Sea scooter | $240 | Make the scooter at a workbench and find the stand under **Power** in your pack |
| Air on the way | $130 | Make bottles at a workbench and find the bell under **Home** in your pack |

Make a **swim ring** at a workbench without buying an idea. The Gear page has flippers, and better tanks, hand lamps, suits and foraging nets.

## Who swims there

Every kind has a shape of its own, so you can tell from ten metres off who it is. Small ones dart about, big ones take their time. A shoal turns like one animal, and its silver flashes when it does. Swim up to one and it's off, and so it is when a manta or the whale comes by.

They look at your hook when it's near, at the lamp you flick, and at you. In the dark some come over to see what your lamp is.

![Sprats going by over the slope](sea/shoal.webp)

The water gets its light from above. Near the top it runs over the sand and over the backs of the fish. It's gone by 20 m, and further down there's only blue, then ink, and whatever glows. Corals shine a little at night.

How the fish are made is in `src/fish/fish_kit.gd` and `src/fish/bay_fish.gd`, how they move in `src/fish/fish_view.gd`, the big shoals that only pass by in `src/world/silver.gd`, and the colours of the water in `src/world/undersea.gd`. New pictures of all of it, always from the same places: `tools/shots.sh /folder undersea`.

## Find your way

The **dive mask** clears the haze in water. Nearby ore, kelp and other finds catch a little glint. The **snorkel** lets you breathe with your eyes just underwater as long as its tip reaches air. The cork shuts it when you dive deeper.

Hold a **home line**, look at a boat, pier, floor or pod, and right click to clip it there. The line follows your path around corners. At around half air you feel a little tug. Follow the thread back and look at the clip and right click to take it with you. It moves with a boat. The line is for one outing, so clip it in again after coming back to a world.

Look down at your left paw with the **dive watch** on. It shows metres below the sea, seconds of air and the direction to the next bend in your line. Without a line it points towards the home pier.

## Enough air for the way back

Deep water uses air faster: at 100 m a breath costs six times what it does at the top, or four times with a **rebreather**. The gauge counts in real seconds at the depth you're at, so the number grows again as you come up.

The line above it says how long an easy swim to the nearest air takes: "24 s up", "9 s to Walnut", "6 s to the bell" or "5 s to the bubbles". The gold notch in the bar is the air that swim needs. When you get close to it the bar turns gold and says "Time to turn back". Red means go now. In a cave there's no straight way up, so it leaves that line out.

[The gauge at the smokers](deep/swimmer.webp)

![A diver's watch shows depth and air beside a soft green guide line](diving/watch.webp)

## Swim, scoot or walk

- Hold the **right mouse button** with the **sea scooter** to be pulled where you look. Press **F** for the lamp in its snout. Ease off the throttle and press **R** a few times to wind the spring. At home, hold the **right mouse button** while looking at the stand with the scooter in hand. It winds by hand, and faster with sparks.
- Hold the **weight belt** and right click to fill it. You sink and can walk or run along the floor. **Space** makes a slow jump. Click again to empty it and float back up.
- Press **F** with the **head lamp** on to keep both paws free. Your **glow suit** shines in the colour of your markings, which helps friends spot you in a group.
- Tap **Shift** as you swim for a little extra kick. Leave about a second between taps to get a ring of bubbles and a stronger kick. Press **Ctrl** with left or right to roll. Hold **Space** as you swim up quickly to jump through the surface. Aim down when jumping off the pier or stepping out of a boat into water for a quieter, deeper entry.

![A wind-up wooden seahorse pulls a diver through the reef](diving/scooter.webp)

[The scooter on its stand](diving/stand.webp)
![A fox wears a weight belt while a rhino carries a line reel and a dog shows its watch](diving/deep.webp)

## Bubbles are air

Where bubbles rise in a steady column, you can breathe. Put your head in it or right beside it: a few bubbles catch at your snout, you hear a small gulp, and light runs along the air bar while the tank fills. It works over the bubble streams between the corals (there are about a hundred on the reef), over every [warm spring](POWER.md#sparks-under-water) with or without a cap, and in the warm water over the smokers. They fill six and a half seconds of the tank for every second you stay, a [bubble fish](POWER.md#sparks-under-water) sixteen. Those seconds count for less the deeper you are, like all air. On the reef wild bubbles fill the whole tank. Below 30 m they get thinner, and at 100 m they fill a third of it, so a bigger tank, a rebreather and a ship still decide how far you get. A stream somebody built on is gone until they take the piece away. Single bubbles that drift by, and the ones fish and ships leave behind, don't count.

[A snout full of bubbles](seapower/air.webp)

In code: `world.air.put("my_key", foot, height, reach, SeaAir.MAKER, "to the Hazelnut")` makes anything a place to breathe, also something that moves, and `world.air.drop("my_key")` ends it. Call `put` again when it has moved.

## Stop for air

Hold an **air bottle** underwater and click for a breath. Aim it at a friend within reach and right click to give them the breath instead. Each bottle is used once.

Build an **air bell** on a flat spot under at least two metres of water. Look at it and right click to sit on the bench. Two divers can share the air. A right click, **Space** or moving lets you leave. The bell fills slowly on its own, faster with sparks beside it. In the reef, move close to a bubble coral when it bubbles for a small breath. A bell works at any depth, also on the floor of the Well. There the [lanterns](MAP.md#the-well) carry air too.

![Two divers rest in a round brass and glass air bell](diving/bell.webp)
![A head lamp, glow suit and bottle underwater](diving/lights.webp)

## Take a float

Hold the **swim ring** near the surface and right click to put it on. Press **R** to choose duck, frog, seal or swan. Paddle a little or look up and drift. Switch to your rod to fish from it. A friend in the water can look at the ring and right click to hold on. Press **Ctrl** to slip out of the ring and dive.

![A lion fishes from a duck ring while a cat holds on at sunset](diving/ring.webp)

Fresh pictures can be taken with `flock /tmp/r3d-fishing-pics.lock tools/shots.sh docs/diving diving`.
