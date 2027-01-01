# Ice cream, juice and a dinner show

Two small things for when the sun is out, and for when it has gone down.

## The ice cream counter

![A queue in swim rings at the ice cream counter](scoop/queue.webp)

Buy **Ice cream and juice** in the Home row of Ideas, $40. The counter takes 6 planks, 2 glass and 4 fibre. Put it on the beach, on a pier or on a deck by the water. It needs no sign, no seats and no menu, and it works with a restaurant next to it as well as without one.

1. Look at the **press** and right click fruit into it. A right click presses it, a right click again pours a glass.
2. Look at a **tub** and right click fruit, honey or chocolate into it. The ice is there already. A right click puts a scoop on a cone, and at a tub again a second one on top.
3. People come out of the sea in swim rings and queue up. What they'd like hangs over their heads. Hold it and right click them.

One fruit makes three glasses or three scoops.

| | From |
|---|---|
| Juice | coconut, cherry, apple, lemon, tomato, carrot, sea grapes |
| Ice cream | coconut, cherry, apple, lemon, any honey, chocolate, kettle mint |

Swimmers only ask for what's in the jar and the tubs. They pay at once: $7 for a juice, $5 for a cone, $9 for one with two scoops. If several of you worked at the counter in the last minute and a half, you share it. Somebody who waits very long goes for another swim. Nobody is cross.

![Dot, the otter, asked for the cherry juice. You can serve whoever is ready, not only the first](scoop/serve.webp)

They come as long as somebody looks after the counter, from morning until evening. Most of all in summer, around noon and on the day of the Long light, not many in the rain, and few in winter. In winter there's a copper plate over a candle on the counter: hold a glass of juice at it and right click, because then they want it **warm**.

![On a pier they pop up over the edge](scoop/pier.webp)

It's for you too. After a cold juice or a cone with two scoops you get thirsty half as fast for three minutes, after one scoop for half of that. A warm juice keeps the cold out for four. Hold one and right click a neighbour or an islander, once a day, and they like you a bit more. Friends get theirs held out, like anything else.

The same swimmers ride [the ferris wheel](FAIR.md), if there is one.

Taking the counter down gives everything back, what was in it in glasses and on cones.

### What it brings in

Measured with the tests' bot, which stands there all day and needs a second for every move. The [restaurant's table](RESTAURANT.md#what-it-brings-in) counts the same way.

| | A minute of the day | Of that, fruit | |
|---|---:|---:|---|
| A summer day | $29 | $11 | 58 swimmers |
| A spring day | $19 | $7 | 36 swimmers |
| A winter day | $10 | $4 | 17 swimmers |
| The restaurant's first day | $46 | $8 | 17 guests |

So it's less than a restaurant for a day, but it's quick: somebody is served in three or four seconds, and a whole summer day is three minutes of work. In between you can fish off the pier beside it.

## The dinner show

![A fox plays the guitar, the curtain is open, and heads turn](scoop/show.webp)

With two shells your restaurant earns a **little stage**: 12 planks, 12 fibre, 2 copper and 2 glass. It fits under any roof.

Stand on it and play one of [the instruments](PLAY.md#playing-together). That's all. The curtain opens, the lamps along the edge come up, and the room gets a little darker. Guests turn round and tap a foot. When you stop, they clap.

- Whoever listened for a while puts something in the hat when they pay: once each, a seventh of what dinner cost, and never more than $10. It's in the till at once.
- Guests who have eaten stay up to a minute longer, as long as there's a chair free for the next one.
- **Friends who play along** make it better, on the stage or in front of it. With two instruments the lamps take turns on the beat, with three there are lanterns along the rail, and with four paper stars come down. Each one more makes the tips bigger.
- Pick your own notes with **Shift** if you like. Somebody will like the wrong one best.

In the tests a song of 40 seconds every other minute put $80 a day in the hat of a place with two shells, and $110 with two instruments. The dinners themselves bring about $1,200, so play because it's nice.

![What you see from up there](scoop/mine.webp)

![Four instruments: lanterns, and paper stars](scoop/band.webp)

Every third evening or so a neighbour who likes music gets up and plays something short. And when there's [a party](RESTAURANT.md#big-parties) and a stage, they ask whether anybody can play. Do, and they leave a bit more.

It stays ashore. The stage is wider than the Willow's deck.

## How it works

The counter is in `src/scoop/`. What's in it is part of its piece, so it's saved and sent with the base. `scoop.gd` (the host) decides who squeezes, who gets the last scoop, who comes and what they pay. Everything that changes hands goes through the kitchen's receipts, like plates in a restaurant, and coins through the restaurant's own totals, so nothing is lost or paid twice. `scoop_way.gd` works out where swimmers get out, where each of them stands in the queue and a lane for the way back, and only again when something was built. `scoop_view.gd` draws the counter and the swimmers, `scoop_people.gd` has who they are and every line they say, `scoop_data.gd` the flavours and the numbers.

The stage is `src/cafe/cafe_show.gd`. Who plays on it is read from the band (`src/play/band.gd`) on every computer, so nothing is sent for the curtain, and somebody who joins in the middle of a song sees it open. The host only counts who listened. The curtain is one mesh in `shaders/show_curtain.gdshader`, and opening it is one number.

- `tools/test.sh scoop` goes through both part by part, `flock /tmp/r3d-fishing-coop.lock tools/test.sh scoop --coop` with a host and a guest.
- `flock /tmp/r3d-fishing-pics.lock tools/shots.sh docs/scoop scoop` takes the pictures. `scoop:queue,show_band` takes some of them.
