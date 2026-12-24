# Fishing and gear

Hold right mouse button to set cast power, then release. With the float in the water, roll the wheel to set the hook depth. Click when the float dips. Deeper fish need more line, and some still need glow bait from the seabed.

While a fish is on, the wheel gives seven drag settings. A loose drag lets line out with a fast click. Tighten it to tire the fish faster and watch the warm end of the tension bar. Look across the run to pull the fish the other way. Hold the left button to lift the rod, then reel while lowering it. Lift against a dive, give a jumping fish slack, and give the rod a quick lift if the fish sits on the bottom.

The ring beside the bar empties as the fish tires. After a last run it passes close to you. Right click to scoop it. A nearby friend can look at it and right click for you. Miss and the fish makes another pass. A clean first scoop adds a little to the sale price, or counts twice towards Bloomwood’s growth.

What you land you hold up for a moment before it goes in the box. It wriggles and drips and has a look at you. The first of its kind, your heaviest so far and the dear ones get a few stars.

**Settings → Game → Fishing** has Relaxed, Normal and Tricky. In Relaxed, right mouse button can reel and scoop on its own. **Tap instead of hold** under Comfort lets a click start winding and a second click stop it.

## The hook glass

A glass float hangs at the right side of the screen while your line is in the water. It shows what is around your hook: the bait turning, the light from above, the sea floor, and the fish. It opens by itself when the hook goes under and closes when the line is in. Everybody has it from the first cast.

![A nibble, a bite, a sandy shallow, a cave pool, a Nightbloom at night and a Lantern Gob](hookglass/glass.webp)

The picture says most of it. One short line under it says what you can't see, like why nothing bites:

| It says | What to do |
|---|---|
| 3 fish about | They can find this hook. Give it a moment |
| More fish further down, More fish higher up | Roll the wheel that way. A gold arrow in the glass points there too |
| That's the bottom | The hook lies just over the sea floor and goes no deeper here |
| They live deeper than this line | The shop has longer lines under Gear |
| Lantern Gob wants glow bait | Press **B** before you cast |
| Bread bead works down to 9 m | Your lure is at the wrong depth, or out at the wrong time of day |
| Nobody about just now | Cast somewhere else |
| Butterbelly is curious | One is on its way. It goes round the hook first, then nibbles, then bites. Three soft drops tell you when you're looking elsewhere |

Fish you have caught before go by their name. When a fish takes the bait the brass rim shines, and through the fight the glass follows the fish. The only words then are a warning when the line runs close to the rocks.

**Settings → Game → Hook glass** makes it small or big, or turns it off.

The camera is `src/fish/hook_view.gd`, what the fish are up to is `src/fish/hook_sense.gd`, and the float on the screen is `src/ui/hook_glass.gd`. The second picture is small, has no shadows, sees 24 m, and is drawn 15 to 24 times a second only while the line is out.

In the water it's a small glass bead on the line, over the hook, and friends who dive past can see it. [More pictures](hookglass/)

## From your own pier

A rod holder keeps your line in the water while you sit down, a bait hut and a lamp at night bring the fish sooner, and a drying rack turns small ones into food that steadies your hands. [Decks and piers](DECKS.md) has all of it.

A **fish trap** ($35, in the Garden row of Ideas) catches small fish by itself: a fish every four minutes or so, never one that grows past 5 kg, never one that belongs to a festival, down to 36 m. It feeds the kitchen, the compost and the bait hut. This season's fish come twice as often.

## The fish log and the wish of the day

**Fish** in your pack lists every kind. It says where each one lives, in words for the ones that only live in caves, by an island or on the star festival night, which ones bite more in their season, and what a kind you've caught cooks into. With friends in the world it also shows the bay record for each kind: the heaviest anyone has landed there. Beat someone else's record and everybody hears about it.

[Today's fish](BAY.md#todays-fish) is the one kind everybody asks for: the shop pays half again for it, the contest board wants it, and it gets a star on your menu. The shop window shows which, with what it pays and where to look, and the catch card and the fish log mark it. In the first days it's one from near the pier, later it follows the seasons, with an island's fish now and then. It takes a hook a little sooner than others, and it's the same for everyone in a world.

While the lighthouse burns, ships find the bay again and every fish sells for a tenth more, for everyone in that world.

## Gear and bait

Open **Ideas → Gear** at the shop for Tackle, Diving and Life upgrades. Flippers, bigger packs, axes and pickaxes are sold here and nowhere else. Later steps need materials as well as money. The line has four steps after the first 15 m: 35 m for $80, 65 m for $320, 83 m for $900 and 95 m for $1,800, which reaches every fish there is. The tackle box sets how many fish you can bring back. The foraging net holds glow bait until you surface. A dive suit keeps the cold from slowing you down in deep water. Tanks and gear you made before keep what they could do. Whoever paid more for a line or a first tool in an older version gets the difference back once.

Make reusable lures at a workbench, lathe or printer. With the rod in hand and the line in, open **Bait** with **R**. The cards show the fish, depths or times each lure favours. Lures can be used with glow bait.

Fish mods can supply a `stamina` multiplier and a `habits` list. The moves are `rest`, `run`, `left`, `right`, `dive`, `sulk`, `circle`, `shake` and `jump`. Repeating a move in the list makes it more likely. Fish also use their existing strength, speed and weight.

[Pictures from the pier and shop](tackle/)
