# Submarine tools

The Walnut can carry three tools under its bow: a claw arm, a brass drill and a fish bowl. Buy them at the Walnut's dock, in the same window where you paint and rename it.

| Tool | Costs | Does |
|---|---|---|
| Claw arm | 6 planks, 10 copper, 2 gears, 3 rope | Picks up stones, warm stones, copper and scrap, opens dug-up chests, brings in crab pots and bottles |
| Brass drill | 12 copper, 3 gears, 2 glass, 2 crystal | Mines rocks, ore, crystal and warm stones twice as fast as a pickaxe, and digs at a chart's cross |
| Fish bowl | 6 glass, 3 copper, 2 rope | Keeps up to three small fish alive until you are home |

## How deep it goes

Inside, the gauge shows the depth and what the shell is safe to, like "96 m, safe to 120 m". A new Walnut goes to 60 m. The **thicker shell** takes it to 120 m, which reaches the Smoker Field. Eight **warm stones** from there make the **hearth lining**, and with that it goes to 200 m, down to the floor of the Well. When you push against the limit the ship says what would take it further. Both are at the dock, in one row: the lining shows up once the thicker shell is in.

[The lining, glowing round the shell](deep/lining.webp)

## Using them

Sit at the helm, out on the water. Look where you want the tool to go: it follows the mouse inside a small space in front of the bow, and a soft light shows how far it reaches. **Left mouse** uses it. The line above the hotbar says what the keys do.

With more than one tool, **right mouse** opens the basket as before, and the row under it picks the tool. The claw and the bowl also work from the other front seat, so a friend can scoop fish while you steer. The drill is for whoever steers.

- **Claw arm:** click a stone or a lump of ore and the claw slowly reaches out and takes it. Click again and it swings back and drops it in the basket. **X** puts it back on the sea floor. A chest at a chart's cross opens just as it does by hand: keep the chart in your pack. Your own crab pot comes up by its rope, and a bottle comes off the waves.
- **Brass drill:** hold **left mouse** at a rock or ore. Sand and bubbles puff up, and what it mines goes straight in the basket. With a chart in your pack, hold it at the cross on the sea floor to dig up the chest. It never cuts into anything built, or into the ground itself.
- **Fish bowl:** click when a Puddle Sprat or a small Lampion swims in front. The scoop is slow, so aim where the fish is going. Bigger fish don't fit.

When the basket is full, the drill waits and the claw holds on until you make room.

## Bringing the fish home

Ring or sail the Walnut into its dock. Fish in the bowl swim on their own into an aquarium with room, or an empty fish tank, close to the dock.

You can also take them out yourself: open the basket and press **Carry them**. Walk to any aquarium or empty tank and press **E**. Nothing in the bowl is ever sold or eaten.

## Playing together

Everybody sees the claw reach, close and carry, the drill turn, and the fish in the bowl. The host decides what the tools can reach and how fast they work, so two people can't take the same stone. The tools, the fish in the bowl and whatever the claw holds stay with the ship when the world is saved.

## Pictures

- [The claw reaching for copper](subtools/arm.webp)
- [The drill at work](subtools/drill.webp)
- [Three sprats in the bowl](subtools/bowl.webp)
- [From the pilot's seat](subtools/cabin.webp)
- [All three tools at the dock](subtools/dock.webp)

Tests: `tools/test.sh subtools` (alone, then a host and a guest). Pictures: `tools/shots.sh /folder subtools`.
