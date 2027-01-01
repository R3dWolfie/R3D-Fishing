# The claw machine

A round glass box with a crab on top. You fill it with your own prints, and people try to get one out.

**Claw machine** ($1,500 in Ideas, in the Big plans row, after Print shop). Made from 6 planks, 6 copper, 8 glass and 2 gears. It takes 1.5 sparks a second. There's one in a world.

## Filling it

Hold a print or something [made by hand](WOOD_AND_BRASS.md) and click the machine. Fourteen things fit. The right button (R with the block keys) takes one out again. Taken down, it gives everything back.

Without sparks it stands still and says why. Nothing in it is lost, and a go that had begun is finished.

## A go of your own

Hold the left button and move the mouse: the claw follows. Let go and it comes down.

- It swings while it moves. Wait until it hangs still, or it lands beside.
- Right over the middle of a thing it grips well. At the edge it slips.
- What slips falls where it is, often nearer to the hole.
- After every miss the grip gets better. After four in a row it holds whatever it touches.

It costs you nothing, and what comes out is yours. Friends see every move. One paw at the stick at a time.

(With the block keys it's the right button.)

## Visitors

By day people come to try, while somebody is within 60 m. Leave them room in front of it. Guests of a restaurant within 32 m have a go on the way out, nearly every second one.

A go is $2 to $6, more when better things are in it. The coin goes to whoever made what they're after. They try two to four times, and what they win they carry home.

More people come when there are different things in it, and things with stars.

## What it brings in

Measured with the tests' bot, ten days of 14 minutes. It fills every gap at once with the same kind of things.

| In it | A go | A day | Goes | Won | The same things at the counter |
|---|---:|---:|---:|---:|---:|
| Ducks, stars and boats, one or two stars | $4 | $125 | 34 | 10 | $199 |
| A mix of small and middle ones, two or three stars | $6 | $204 | 37 | 12 | $548 |
| Dragons, castles and whales, three stars | $6 | $215 | 36 | 10 | $2,446 |
| The mix, beside a busy restaurant | $6 | $236 | 43 | 13 | |

So it never beats the counter. It's for the prints you have too many of, and small ones pay best for what they cost.


## How it works

Code is in `src/claw/`. `claw_data.gd` has the numbers and what's in the piece's data. The moment the claw comes down the host decides how it ends and writes the whole go into that data. `ClawRules.pose` works out from it and the shared clock where the claw is, the same on every computer, so nothing is sent while it moves. Only while a player steers does the place of the claw go round, ten times a second.

Visitors are the print shop's: they come, wait and go home like its customers (`kind` is `claw`), and don't count as its customers. `claw_machine.gd` is the host's side, `claw_hands.gd` the mouse, `claw_view.gd` the picture.

- `PART=claw_rules,claw_play,claw_people,claw_guests,claw_kept tools/test.sh brass --solo` plays it.
- `PART=claw_money LIMIT=900 tools/test.sh brass --solo` measures a day.
