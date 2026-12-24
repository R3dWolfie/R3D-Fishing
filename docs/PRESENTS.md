# Presents and cosy corners

Put something in a box, tie a bow, and give it to somebody.

![A fox hands a rabbit a present](presents/hand_over.webp)

## Wrapping

Make a **Gift box** by hand from 3 fibre and a piece of wood, and hold it.

- **Right click** asks what goes in. Click something from your pack or tackle box and it's wrapped, a whole stack of it. Right click puts in just one. A fish keeps its weight.
- **R** changes the pattern: dots, stripes, little fish or stars.
- **R** picks the paper. It's plain, or the colour of a flower you have with you, and one of that flower goes into it.

![Ten papers, one for each flower and a plain one](presents/papers.webp)

A present takes one place in the pack or in a chest, and two of them never stack.

## Giving

- Hold it, look at a friend and right click, like with anything else.
- Or set it down with a right click: on a floor, a table, a deck or under a tree, also on board the Willow and in the Coconut. The tag says who it's for and from whom. **R** changes the name before you set it down and afterwards. Your other half comes first, then the friend you looked at last, then everybody who has been in this world, and "anyone".

Only the one on the tag can open it, and only you can take it back. It waits there as long as it has to, also when they aren't playing or the world is closed.

Look at one and press **R** to shake it. It says a little, but not much.

![A present for you and one for somebody else](presents/tag_yours.webp)

## Opening

Hold the **right mouse button** on a present that stands there, or the right mouse button with it in your paw. Everyone near sees it. What was in it goes to your paws and you get some of the paper back. With a full pack it stays wrapped until there's room.

![Opening a present, from the first shake to the biscuits](presents/unwrap.webp)

Neighbours and islanders like presents too. Hold one, look at them and right click. They open it right there. Something they like is worth a heart more with a bow on it than without. One a day each, wrapped or not.

![An islander opens a present with kettle mint in it](presents/islander.webp)

## The little winter tree

A round pine in a pot from **Home** in your pack, for 3 wood, 6 fibre and 2 stones. It stands anywhere dry: in a room, on a deck, in a room under water and on the Willow.

Hold a flower, a shell, a biscuit or another small thing and right click to hang it up. It has room for twelve. A right click takes off the one you look at. Its lights wake up in the evening by themselves.

![The tree with twelve things on it and presents round its foot](presents/tree.webp)
![The same tree at night](presents/tree_night.webp)

On the morning of [Star fishing](SEASONS.md#star-fishing-winter) everybody finds a small present from the islanders under the nearest tree they built, or under the nearest one there is. A tree on the Willow or in the Coconut counts like any other.

## On board

On the Willow and in the Coconut it all works as it does ashore: the **right mouse button** sets a present down, a right click takes your own back, hold the **right mouse button** to open one for you, **R** shakes it or writes another name on it. It stays where you put it when the ship sails, dives, is called to its dock or loses it. The hammer leaves presents alone, and so does everybody who isn't on the tag. Presents go inside the Coconut, not up on the sand, and the open boats have no floor for them.

![A tree in the Coconut at night, presents round it and two friends in the cushions](presents/coconut.webp)
![Opening a present on board](presents/aboard_open.webp)

## Cosy corners

The idea **Cosy corners** in Home costs $90 and opens eight things for rooms. None of them needs sparks.

| Piece | What it does |
|---|---|
| Record player | Four quiet records. A right click for the next one, and off after the last. Everyone near hears the same bar, and two of you can have a slow dance to it |
| Tea corner | Right click to put kettle mint, lavender, a lemon or daisies in the kettle, and a right click pours a cup. It helps against thirst and keeps you warm inside for 4 minutes, so cold water doesn't slow you |
| Fairy lights | Right click one end, then the other, up to 9 m apart: a wall, a post, a ceiling, a tree. **R** picks round bulbs, stars or little fish |
| Hanging chair | Half a nutshell on a rope. Sit and sway |
| Cushion nest | A soft heap for two |
| Fish clock | The fish points at the hour. Look at it for the time in words |
| Ship in a bottle | Your own ship in small, painted as it is now. A right click for another one |
| Season wreath | Blossom in spring, shells in summer, red leaves in autumn, berries in winter |

![A room in the evening with all of them](presents/room_evening.webp)
![The same room by day](presents/room_day.webp)
![Lights over a deck at dusk](presents/deck_dusk.webp)
![The record player](presents/record_player.webp)
![A kettle, two cups and a jar of mint](presents/tea.webp)
![A ship in a bottle](presents/bottles.webp)
![A fox in a hanging chair](presents/chair.webp)
![A fox and a rabbit under one blanket in the cushion nest](presents/nest.webp)

When a wall or post is taken down, the lights that hung from it come down with it, into the same pack. The clock and the wreath hang on walls.

All of it goes on board too. The record turns, the kettle steams and the clocks go there as they do ashore, and what hangs keeps hanging straight when the ship leans.

- **Fairy lights** hang with the same keys. On the Willow from walls, roofs, furniture, the lantern at the bow, the chimney, the rails, and the poles and edges of a restaurant's awning. In the Coconut from the round wall: between two places on the same side they follow the wall, to the other side they go straight across.
- The **fish clock** and the **wreath** go on a wall you built on the Willow, and on the round wall of the Coconut beside the windows.
- The **hanging chair** only fits in the Coconut.
- A record fills the whole room of the Coconut. Out in the water you only hear it right beside the husk.

![Fairy lights along the round wall of the Coconut](presents/coconut_lights.webp)
![Fairy lights over the tables on the Willow](presents/willow_lights.webp)

![The tree, records, tea and cushions on the Willow](presents/willow.webp)

They count for [cosy rooms](walls/README.md#cosy-rooms): the kettle as a fire, the cushions as something soft and a seat, the clock and the wreath as something on the walls, the tree as a light and a plant, the lights as a light, the records and the bottle as something you love.

## For people who make things

- `src/gifts/present.gd`: a wrapped present is one item, and its id is what's in it. `Present.pack()` makes one, `Present.read()` says what's inside, `Present.learn()` tells the game about one it hasn't seen.
- `src/gifts/gifts.gd`: the host's side of setting down, opening and taking back, with tickets so nothing is lost or doubled.
- `src/gifts/gifts_aboard.gd`: the same in the room of a ship. Places are in the ship's own space, and each present is a `Cabin.Room`.
- `src/gifts/ship_lights.gd` hangs fairy lights on a ship, `src/ship/ship_walls.gd` the clock and the wreath, and `src/ship/cabin_moves.gd` moves what moves there.
- `src/gifts/gift_things.gd` lists every piece of this page for `Base`, `Pieces` and `Hands`.
- The records are made in `records()` in `tools/make_sounds.py`.
- `tools/test.sh gifts` runs the tests alone and `flock /tmp/r3d-fishing-coop.lock tools/test.sh gifts --coop` with a guest. `flock /tmp/r3d-fishing-pics.lock tools/shots.sh /folder gifts` takes the pictures, `gifts:tree,room` only some.
