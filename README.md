# R3D Fishing

Fish from the pier, dive under it, build in between. Alone or with friends.

## Download

1. Get the launcher for **[Windows](https://github.com/R3dWolfie/R3D-Fishing/releases/latest/download/R3D-Fishing-Launcher-windows.zip)**, **[Linux](https://github.com/R3dWolfie/R3D-Fishing/releases/latest/download/R3D-Fishing-Launcher-linux.zip)**, or **[Mac](https://github.com/R3dWolfie/R3D-Fishing/releases/latest/download/R3D-Fishing-Launcher-macos.zip)**.
2. Unpack the zip.
3. Start **R3D Fishing Launcher** and press **Play**. It gets the game and keeps it up to date.

Windows may say it protected your PC, because the program isn't signed. **More info**, then **Run anyway**.

If an older launcher on Windows says it could not start the game, download the launcher again. Versions before 1.1.2 can't start programs on some PCs, and that includes their own update.

The Mac version is tested on Apple silicon. It should run on Intel Macs too, but nobody has tried yet. If macOS blocks the app because it hasn't been notarized, try opening it once, then go to **System Settings → Privacy & Security → Open Anyway**. [Apple's instructions](https://support.apple.com/en-us/102445)

![Six round animals in little outfits standing on the beach](site/friends.webp)

![A manta ray gliding over the sea floor](site/manta.webp)

## Make mods

New food, fish, furniture and crops are a text file, no programming. Open **Mods** in the game, press **Open mods folder**, and follow **[Your first mod](docs/MODS.md#your-first-mod)**. With code you can do anything else. Examples to copy are in [examples/mods](examples/mods).

## Run a server

The launcher makes and runs them under **Servers**. For one without a screen: [docs/SERVERS.md](docs/SERVERS.md).

## From source

Made with Godot 4.8. All models are built in code, the sounds too.

    godot --headless --path . --import      # once, and after pulling new files
    godot --path .

**Play** has your three worlds, and under Multiplayer the servers you know, joining by address and opening your own world. **Resume** goes back to the last one. Port 9894, UDP and TCP.
The launcher in `launcher/` installs and starts any version and runs servers: `docs/RELEASES.md`.

Saves are in `~/.local/share/R3D Fishing/` (`%APPDATA%\R3D Fishing` on Windows).

## Controls

If you know block games you know these. Whoever played before 0.16 is asked once, and can have the old keys back: Settings, Controls, **Keys**, "Classic". Every key can be changed there in both sets, and prompts follow along.

**All you need**

| Key | Does |
|---|---|
| Right click | Use what you look at: doors, chests, seats, boats, people. With nothing to use there, use what you hold: cast and reel, place, eat, plant, water |
| Left click | Chop, dig, take out. Hold it on something you built and it comes down, back into your pack |
| E | Your pack, with everything you can make. E again closes it |
| Tab | Your book: three things to try, drawings of what you did, letters |
| 1 to 9, wheel | What's in your paw. With a line in the water the wheel moves the hook |
| R | Turn what you're placing, or choose: rods, colours, shapes. Where a thing has both, hold it to choose |
| Space, Shift | Up and down: jump, climb, swim, dive |
| Ctrl, or W twice | Faster: run, swim, sail |
| F, M, T | Lamp, map, chat |

When a line on the screen offers two things, Shift and a right click does the second one.

**Shortcuts.** Nobody needs these. All of it is also in the pack, the book or the settings.

| Key | Does |
|---|---|
| Middle click | Take in your paw what you look at: another wall like that one, or the tool for that tree |
| Q | Put one of what you hold on the ground, for later or for a friend |
| P | Put things away: all that has a home in a chest nearby flies there |
| H | Call your sea companion or an empty Hazelnut, or recall a hunting pet |
| Z | Wave to a friend, or point at what you look at |
| B | Glow bait on or off |
| V | Hold to talk to people nearby |
| F12, F10, F11 | Take a picture, hide everything on screen, fullscreen |

The hotbar has nine places for tools, food, seeds and pieces to build with. Drag things onto it in the pack, or point at something there and press a number. What you pick up or make goes there by itself while there's room, except wood, grass, kelp and saplings. The line above the hotbar says what the keys do right now; it can be turned off under Settings, Game.

The pack keeps the order you give it. Drag things to any place, onto the hotbar, back off it, into an open chest or out of one. **Tidy** above the pack or a chest, or the middle mouse button, sorts by kind: tools, bait, seeds, crops, food, materials, home things, finds. With a chest open a click moves one stack, shift+click all of that thing, ctrl+click everything of its kind. When the last seed packet or snack in your paws is used up, its hotbar place takes the nearest thing of the same sort from the pack.

**Put away** in the pack sends everything that has a home in a chest within 14 m there, and the side of the screen says what went where. What's on your hotbar stays with you. A thing has a home where there's some of it already, or where a sign asks for it: hold a thing, look at a chest, Shift and right click, and its picture hangs over the lid. Once more and the sign is for its whole kind, like all seeds, and once more takes it off. Hold a thing, or point at it in a window, and the chests that have it light up with how many are inside.

## Settings

On the title and pause screens. They belong to this computer, not to a world, and live in `settings.json` next to the saves.

- **Picture**: three ready-made looks, window, pixel size, view, V-Sync, frame limits, brightness, shadows, distance, grass and more
- **Sound**: music, effects, nature and voices by themselves, and which speakers
- Your own voice is under **Character**, **Voice**: animal sounds, or singing with a knob for everything. What you write in the chat gets sung, and others hear it
- **Controls**: mouse, and two keys for everything
- **Game**: relaxed or tricky fishing, when time stops, saving, what's on screen
- **Comfort**: size of menus, shaking, blinking, colour-blind colours, captions, tap instead of hold
- **Online**: microphone with a test, how loud each person is, hiding addresses
- **Rules**: what one world plays by: the big one in the trench, hunger, thirst, air, growth, days, prices, free building, free ideas

A new setting is one line in `ROWS` in `src/settings.gd`, read with `Settings.now.<key>`. `tests/settings.gd` fails if nothing reads it.

## Base building

1. Pick up wood, stones and grass. E: make an axe and a pickaxe, and a workbench.
2. Take the workbench in your paw and right click to put it down. It turns wood into planks.
   Every piece is a thing in your pack: a click makes one, Shift and a click ten. Hold the right button and walk to lay a floor. Hold the left button on anything you built and it's in your pack again, and there a right click turns it back into planks. A hammer takes things down twice as fast.
   **Plan first, if you like:** with the hammer and nothing chosen, **R** opens the blueprint, your home from above. Draw floors, rooms, walls and
   roofs, and the plan stands in the world in blue. Look at a ghost and click to build it. `docs/BLUEPRINT.md`
3. Kiln (stone): copper and glass. Buy the Saw bench idea at the shop to make one and get three planks from every log.
4. Planters grow food, and a campfire cooks it. Water crops from a rain barrel or make fresh water with a sun still, which leaves sea salt too.
   With **Kitchen craft**, [cook by hand and share a table](docs/COOKING.md). With **Baking**, [grow wheat and bake bread, cakes and pies](docs/COOKING.md#baking).
5. With the Rooms under water idea, aim it at the water and place a pod: a dry room with a round door to swim through. More pods beside it or on top grow together with it: [a home on the sea floor](docs/REEF_HOME.md).

## Boats and docks

Your pack has seven docks under **Sea**. Five go on the water right beside a floor or the pier, with open water in front:

- **Boat dock** for the Acorn, a sailing boat for four. Fast on the water, never dives, and you can fish from every seat (at the stem while it lies still). Space stands you up: walk about, fish from anywhere on board, hop over the side. Right click a bench to sit, or at the stem to steer. While the captain is up, somebody else can take over.
- **Hazel branch** for the Hazelnut, a quick little submarine for one, and a friend can hold on behind. The first one you can afford. It leaps out of the waves and comes when you press H. [Submarines and their fittings](docs/SUBMARINE_TOOLS.md)
- **Submarine dock** for the Walnut, a submarine for four. It lifts the ship out of the water. A Hazelnut fits too.
- **Houseboat dock** for the Willow, a slow houseboat for six with rooms you build on its deck. [The houseboat](docs/HOUSEBOAT.md)
- **Coconut dock** for the Coconut, a big slow submarine for six with a room inside to furnish and live in, and a palm on top. [A home that travels](docs/COCONUT.md)
- **Submarine pool** replaces the floor of a pod or a dome that has water under it, so a submarine comes up inside your base.
- **Balloon stage** for the Dandelion, a hot air balloon for four. It goes on a beach, a meadow or a deck with open sky over it. [Up in the air](docs/SKY.md)

Right click the dock to build its ship, rename, paint or upgrade it, open its basket, or ring for it when nobody is aboard. Its **Looks** tab dresses the ship: hull colours and patterns, sail leaves, figureheads, flags and more, see [Ship looks](docs/SHIP_LOOKS.md). Steering is the same for both: movement keys, run key to go faster, F for the lantern, for the Walnut also jump and dive to go up and down. Any movement key sets off. Near a free dock a right click brings the ship in by itself, turned round and ready to leave; drifting in slowly works too. Near a beach or a pier a right click steps off onto dry ground.

Now and then somebody rows over: next to your boat while you fish, or to the pier when you're at home. They bring something.

[Contests and races](docs/RACES.md) has the daily fishing board and courses you can sail, swim or build.

While your line is out a round glass at the side shows the water around your hook, and says why nothing bites. See [The hook glass](docs/FISHING.md#the-hook-glass).

A new world begins [out at sea](docs/DAWN.md), in a very small boat.

The more you do, the more [the bay fills up](docs/BAY.md): boats that stay, lanterns down the pier, people who come to sit there in the evening.

Every day has [one fish everybody asks for](docs/BAY.md#todays-fish), at the shop, on the contest board and on your menu. The fish log says where and when each kind bites, see [Fishing and gear](docs/FISHING.md#the-fish-log-and-the-wish-of-the-day).

Plant and tend six places in each bed with a hoe, seeds, water and compost. Hold the key to do a whole bed at once. [Farming](docs/FARMING.md) covers crop care, flower crosses, plants of your own, crops for each season, fruit trees, the farm stand, beds on the sea floor and mod crops. [Fields and farm boxes](docs/FIELDS.md) has the little tractor and the packing table.
Run `tools/test.sh garden` for farming and add `--coop` for two players.

Chop palms and pines for saplings. Take one in your paw and right click soil or sand to plant it.

Everything sits on one grid: 3 m cells, 2.5 m storeys, in line with the pier. Pieces need support: legs reach 9 m down, floors hang 3 cells past that, pods further. Chests within 14 m are used automatically when you build or craft, and a kettle or water filter that runs out helps itself from them.

Three [wind-up toys](docs/TOYS.md) take over what's a chore, and nothing else. The **wind-up crab** (idea **Little helpers**, $20) digs beside a rock, ore, sand, kelp or a tree and picks what's ripe beside a garden bed. The **snail** waters, the **mole** plants the same again. Wind them up in the morning and they work until evening. A home has six at most, and what they looked after gets two stars at best: three stars, new plants and everything one makes or sells are for paws.

A **basket line** carries things: click where it begins, then where it should go, up to 16 m away. From a crab to a chest, from a chest to a mole or a machine, from one chest to another. Little nutshells bring everything to whoever can use it first, then to the chest whose sign asks for it, then to one that has some already, else to the emptiest. The chest opens its lid for them. At a full one the shell hangs there and rocks until there's room. Fish traps send their fish to a **fish barrel**, and line posts take lines round corners. A machine can keep going too: press **Keep on** in its window, or click it with the thing it should make, and it works from the chests around until there are 100.

Under water, a **wood cradle** catches wood, and sometimes seeds and other things, as they sink from the waves.

The host's computer keeps the world (three slots). Each player keeps their own pack.

The map, the lighthouse and what to do next: `docs/MAP.md`, with the way down to all four lens pieces.

Put sparks beside it and it gets better: buy **First sparks** to make a hand crank, store power in jars, and light your base. Machines on sparks run faster, and the printer, CNC, lathe, winder and the kitchen's spark mill keep working when you walk away. Under water it takes one thing near your rooms, a leaf in the sun, a cap on a warm spring or a pot of scraps, and the whole home lights up. [Electricity](docs/POWER.md) covers all of it, cables, the workshop, and power for mods.

[Your own restaurant](docs/RESTAURANT.md) covers opening one with a sign, a table and something you cooked, the guests who row over, the regulars and their parties, and what every shell brings. [Stocking up](docs/RESTAURANT.md#stocking-up) is for when nobody has time to fish: a neighbour with a rod, the market boat in the morning, and a board where friends are paid for what they bring.
Fish you caught yourself today is worth more there, plates float past in nutshells, and any few things from the pack make [a dish of your own](docs/COOKING.md#a-dish-of-your-own) with a name you give it. On the Willow it all goes to sea: where she lies still, guests row over.

[Fresh water](docs/WATER.md) covers rain, scooping sea water, three ways to clean it, and hoses that water the garden.

[Decks and piers](docs/DECKS.md) covers walkways, rails, rod holders and the other things for fishing, umbrellas, rugs you drag to size, and painting a whole set at once.
[Wallpaper and floors](docs/walls/README.md) covers the paper roller, painted trim, room furniture, cosy rooms with good dreams, and the keepsake shelf.
[Presents and cosy corners](docs/PRESENTS.md) covers wrapping and giving, the winter tree, records, tea, lights on a string and soft places to sit.
[Music, kites and skipping stones](docs/PLAY.md) covers four instruments that play together, paper kites, and the best stone of the day.

[Your own company](docs/COMPANY.md) covers a label you draw, jam, pickles and candles made by paw, and letters that order them by the crate.
[Ice cream, juice and a dinner show](docs/SCOOP.md) covers a counter on the beach where swimmers queue up, and a little stage where you play for your guests.
[Snow, a barrel sauna and zip lines](docs/SNUG.md) covers snow animals, snowballs, a tray for the hill, steam for four, and ropes from the hill to the pier.
[Sea finds](docs/SEA_FINDS.md) covers bottle charts, buried treasure, crab pots, drift nets and sea glass.
[Animals at home](docs/ANIMALS.md) covers ducks, otters and bees, and [neighbours](docs/NEIGHBOURS.md) who build houses on the islands and come by for the day.
[Life with pets](docs/PETS.md) covers caring for pets, sending them hunting and making their hats.
[Small and orange](docs/LITTLE_ONES.md) covers meals, naps and room to grow for three who belong to everybody.
[A home on the sea floor](docs/REEF_HOME.md) covers rooms of glass, ways in and out, depth and what lives around them.
[Big things for the home](docs/BIG_THINGS.md) covers the aquarium tunnel, a piano you can play and your own lighthouse. [A ferris wheel and an arcade corner](docs/FAIR.md) are for guests and for you.
[Nights at the bottom of the sea](docs/NIGHTS.md) covers six places that wake up after sunset, and the picture cards you get for watching.
[Diving](docs/DIVING.md) covers the gear you can make, swimming moves and sharing air.
[Up in the air](docs/SKY.md) covers a hot air balloon for four, and the star pictures you find with a telescope.
[Crumpet](docs/CRUMPET.md) is an old turtle with a meadow on its back, who swims round the map and lets you live there for a bit.
[Seasons and festivals](docs/SEASONS.md) covers the four seasons, fog, snow, northern lights and a festival in each season.
[Submarine tools](docs/SUBMARINE_TOOLS.md) covers the Walnut's claw arm, drill and fish bowl.

## With friends

Right click a friend who stands close.

- With something in your hand you hold it out, and another right click adds one more. Hold it for all of it. They right click you to take it. **R** shows everything in your pack and tackle box you could give, planks and fish too. A left click puts it away.
- With empty paws, or a tool, you hold up a paw. They right click for a high five, or hold it for a hug.
- When they have a big fish on, hold the right button to hold on to them. You stand in a row, everybody leans back, the line bears more and the fish tires sooner. Clicking heaves together: do it while the line isn't hot. Alone, walk round a post with the line and the post holds the fish while you breathe. Everybody sees what was caught held up.

**Z** waves when you look at a friend and points when you look at anything else. The others see a drop hanging over the spot and a mark on their compass. Friends are on the compass too, with their name and how far they are when you turn to them, and the map says what each of them is doing. A little book or cloud over somebody means they're in their pack or writing.

### For two

Everything here happens only when both say yes. Who may ask you is up to you: Settings, Online, **Sweet gestures**.

- Look at each other and right click. It begins with a high five or a hug, and then a right click is for whatever fits the moment: a walk paw in paw after a hug, a kiss on the cheek while you walk, a slow dance by a record player or by a fire in the evening. The other one looks at you and right clicks, or left clicks for not now.
- Paw in paw, whoever walks goes ahead and the other comes along beside them, over stairs, through doors, on deck and in the water. A left click lets go.
- Sofas, benches, swings, hammocks and picnic blankets have room for two, and you can sit on the edge of a pier: look down over it and right click. Look at whoever sits beside you and a right click leans on them, then shares a blanket. The **Bed for two** is in your pack under Home.
- Hold a **Woven bracelet** (by hand) or a **Heart locket** (workbench), look at somebody and ask whether you belong together: sweethearts, partners or best friends, **R** picks the word. They give you one back. You wear what you were given, find each other by a heart on the compass and the map, and a **Jar of days** gets a paper heart for every day since. **/together** in the chat shows the two of you, the notes you kept, and a way to end it.
- **Note paper** sticks to beds, doors and chests. If you belong with somebody only they can read it. With an axe in hand, **R** carves your two names in a tree. Five flowers make a bouquet: hold one and press **R**. At night by the water, let **Two paper lanterns** go.

A **Gift box** (by hand) wraps anything you have. Give it with a right click, or set it down with their name on the tag: only they can open it, and it waits when they aren't playing. The **Little winter tree** takes flowers, shells and biscuits, and presents go round its foot. [Presents and cosy corners](docs/PRESENTS.md)

The **Picture box** takes a picture of everyone in front of it. Right click it, then you have six seconds to run round. You all keep the picture, in every world: right click a picture frame to hang it up. A drawing of it goes into your book.

### The book

**Tab** opens it. On the left are three things to try, the first always the next step to the lighthouse. On the right the game draws what happens to you: your first fish, your first boat, whoever was there with you, and the pictures you take with F12. Click a drawing to give it a name or to tape it on a letter. **Letters** go to anybody who has been in this world, and wait for them when they're away. Settings, Online says who may write to you.

## Ideas

Sell fish at the shop and spend the money on ideas. An idea opens pieces or recipes for everyone in that world. A row shows its first card, and the rest once you've bought something in it. The lines show which ideas come first. Farming, cooking, sparks and the others come into the lists when you get to them; Settings, Game, **Show everything** has them there from the start. Click a locked piece or recipe to see its idea. After you buy one, what it brought stands first in your pack. What's still locked stands last there. The Gear tab in the Ideas window upgrades your own tackle, diving gear and tools.

Old worlds keep the ideas for pieces already standing and gear players bring when they join. Free ideas opens the whole tree. Free building opens it too and removes building material costs.

## Rods

Press **R** with a rod in hand to see the collection and change rods. The marks on the trait bars show the starting rod's stats. Each rod has its own paint and charms. Buy rods at the shop, make them at a workbench with materials from your pack, or earn them through catches and achievements. See [Fishing and gear](docs/FISHING.md) for fighting fish, landing nets and lures.

## Character

Open **Character** on the title or pause screen to choose your animal and its colours. Point at clothes to try them on, then click to wear the ones you own. Buy clothes with fish money or earn them by doing things, their cards say how. Your outfit, clothes and achievements travel with you to other worlds and servers. Friends see changes as you make them.

## Numbers worth tuning

- Items, recipes, crops, food: `src/items.gd`
- Building pieces and what they cost: `src/base/pieces.gd`
- Support, leg length, chest range: top of `src/base/base.gd`
- What trees and rocks give, and when they grow back: top of `src/world/harvest.gd`
- Hunger: `_get_hungry()` in `src/player/player.gd`. Day length: `src/world/clock.gd`
- Fish, depths, prices, strength: `src/fish/fish_db.gd`
- Shop upgrades: `src/save.gd`
- Reeling and tension: `_fight()` in `src/player/angler.gd`
- The big one in the trench: top of `src/lurker.gd`

The host runs the fish, the big one, the base and everything that grows. Each player moves themselves and fights their own fish.

When exporting a build, include `*.bin` and `*.json`, or the map will be missing.

## Tests

A bot plays through the real inputs. Always pass `--save=` so it doesn't touch your own save.

    tools/test.sh base             # gathering, building, farming, pods, saving
    tools/test.sh ship             # the Walnut, both docks, collision, and saving
    tools/test.sh ship --coop      # host, driver, and late passenger over ENet
    tools/test.sh shiplooks        # every ship look on both ships, prices, refusals, saves, the window, and a guest
    tools/test.sh subs             # the Hazelnut, fittings, sparks aboard, who fits in (add --coop for a host and a guest)
    tools/test.sh subtools         # the Walnut's claw, drill and fish bowl, alone and over ENet
    tools/test.sh deep             # the way to all four lens pieces, the Smoker Field and the Well; --coop with a friend
    tools/test.sh cafe             # a restaurant: building it, guests, the board, the pass, staff, under the sea, saves, and two players
    tools/test.sh stock            # how a restaurant gets its food: a hired fisher, the market boat, the wanted board, alone and with a guest
    tools/test.sh afloat           # the restaurant on the Willow: in the bay, off an island, at sea, sailing with guests, the dock, saves; --coop with a guest
    tools/test.sh willow           # the houseboat: its dock, rooms on deck, beds, chests, a guest building
    tools/test.sh coconut          # the Coconut: its dock, walking inside at any depth, the pool, the sand on top, furniture, parking; --coop with a guest
    tools/test.sh sky              # the hot air balloon: its stage, flying to every island and home, landing anywhere, hopping off, fishing from up there, rain, saves; the star pictures; --coop with a guest
    tools/test.sh crumpet          # the turtle with the meadow: its way round, climbing on, vegetables, steering, saves; --coop with a guest
    tools/test.sh little           # three small orange ones: meals, naps, growing, the raft, games, saves; --coop with a guest
    tools/test.sh dawn             # how a new world begins: alone, skipped, doing nothing, everything wrong, closed in the middle, old worlds, seeing it again; --coop with one and three friends, a host who leaves, a server
    tools/test.sh solo             # fishing, diving, the big one
    tools/test.sh building         # pieces as things in the pack: making, placing, taking back, 500 things at random and nothing lost; --coop with a guest
    tools/test.sh deeds            # the book: little achievements, cards, drawings, letters, what shows up when; --coop with a guest
    R3D_KEYS=block tools/test.sh solo   # any suite on the new keys; without it the bots press the classic ones
    tools/test.sh evening          # what a new player reads and finds on the first evening: windows, notes, the hammer, the hotbar
    tools/test.sh workshop         # machines, flowers, paint, aquariums, sand castles, menus
    tools/test.sh deck             # decks and piers, rods in holders, drying fish, rugs, paint sets; --coop with a friend
    tools/test.sh power            # spark grids, cables, jars, and co-op cranking
    tools/test.sh seapower         # sparks under water: sun leaves, warm springs, the scrap pot, jars to carry, the dial, air in bubbles, a new player's first light, and a guest
    tools/test.sh nights           # the six night places: where, when, the cards, shy of lamps, and a guest
    tools/test.sh character        # outfits, achievements, and the Character page
    tools/test.sh hookcam          # the hook glass: opening, words, where its camera stands, a server without one; --coop with a guest
    tools/test.sh rods             # rod unlocks, fishing traits, saves, and picker
    tools/rods.sh /tmp/rods        # the rod display and picker on a hidden screen
    tools/test.sh ideas            # buying ideas, older saves, menus, sprinklers
    tools/test.sh settings         # every setting, keys, menu sizes, world rules
    tools/test.sh together         # handing things over, gestures, landing a fish together, pictures: alone, then three players
    tools/test.sh gifts            # presents, the winter tree, records, tea, lights on a string; --coop with a guest who leaves and comes back
    tools/test.sh play             # music together, kites, skipping stones; --coop with a guest who tries tricks, leaves and comes back
    tools/test.sh surprises        # what's different on some mornings, each kind alone, left alone and opened again; --coop with a guest who leaves and comes back, --server a guest on a server
    tools/test.sh snug             # snow, the barrel sauna and zip lines, part by part; --coop with a guest who leaves and comes back
    tools/test.sh talk             # animal voices, typing, and chat between two players
    tools/test.sh sing             # singing voices: reading, every knob, the Voice tab, and a friend hearing yours
    tools/test.sh caves            # caves and building underground
    tools/test.sh sealife          # the shapes of the fish, a shoal that turns, the water's colours, rays and pets of the sea
    tools/test.sh reef             # reef passages and building on the sea floor
    tools/test.sh reefhome         # rooms under water: a new player, doors, chutes, towers, depth, the bell; --coop with a guest, --big measures a huge home
    tools/test.sh all_parts        # the parts of a sea home together, alone and with a guest who leaves and comes back; --speed measures a big one, --cosy two players at the same tree, chair, night place and Coconut at once, --evening two in a restaurant with its stage, the counter and the pier
    tools/test.sh from_012         # a world written by 0.12.0 opens, stands and saves the same
    tools/test.sh from_013         # the same for 0.13.0, with one of everything
    tools/test.sh from_015         # a full pack, pieces on the hotbar and moved keys from 0.15.0
    tools/test.sh join             # an old world and an old pack after 0.15.0: money back, pieces that left the menus, sparks beside a sprinkler
    tools/test.sh seasons          # seasons, weather and festivals, alone and with a guest
    tools/test.sh openings         # basket lines: lids and drawers that open for what comes, where the poles stand, lines from before
    tools/test.sh words            # looks at every piece there is with seven things in the paw: two lines at most, one for what it is and one for keys. R3D_READ=/tmp/long.txt writes down longer ones from any other test
    tools/test.sh own_plants       # plants people grow themselves: crossing, naming, the plant book, selling
    tools/test.sh resort           # a restaurant, the print counter, a claw machine, the ferris wheel, the arcade and the ice cream counter on one island: do people get stuck or stand in each other, and what does each earn. DAYS=2.7 for longer
    tools/test.sh farming          # holding to work a bed, fruit trees, seasonal crops, the farm stand
    tools/coop_test.sh             # two copies over the network, including rod swaps
    tools/server_test.py           # a real server with several players, bans, voice, mods
    tools/mods_test.sh             # mod lists, including ones that misbehave
    tools/shots.sh /tmp/shots      # pictures of set scenes, on a hidden display
    tools/gpu.sh /tmp/gpu looks    # frame rates and window modes on the real graphics card, on a hidden screen
    tools/check.sh                 # script errors only

All models are built in code. `tools/make_sounds.py` makes the game sounds, `tools/make_talk.py` the animal voices and `tools/make_play_sounds.py` the songs. The singing voices are made while you play (`src/sing`). They read English with the help of the CMU Pronouncing Dictionary, its terms are in `assets/sing/CMUDICT.txt`. The font is Jersey 15 (OFL).
