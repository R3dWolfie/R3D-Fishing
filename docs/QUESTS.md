# Island quests

Five small islands sit beyond the home bay. Each has a landing, someone living there and a spot to build. Sail, swim or dive out, then look at the islander and press **E**. Use **1**, **2** and **3**, or click a reply. Press **E** again or **Esc** to leave the conversation. You can come back whenever the islander is awake.

The pack's **Letters** page keeps your open quests, wishes and letters. Follow a quest there to put it under the day and mark its direction on the compass. On the map, islands appear after you visit them. A friend can mark a fishing spot on the map in a letter.

- **Bring** asks for something from your pack. A present is optional and each islander has their own favourites.
- **Talk** carries the story forward. The first conversation each world day gives a heart.
- **Build** uses your normal hammer and materials. Look for the four short stakes. What you build belongs to the world and can count for everyone.
- **Find** uses **E** at the clue. A photo uses your picture key, **F12** by default. Get close and put the fish near the middle of the picture with a clear view.

A new wish is available after a day passes. An accepted wish stays open across days, and the islander keeps your place in a story. The game cycles through four seven-day seasons for wish selection. A wish uses what you have on hand when possible, or a plant on that island.

At two, four, six, eight and ten hearts you get a letter. It brings seeds, a building plan, clothes, a fishing spot or news of a visit. Build a mailbox with your hammer and check it with **E**, or send for the letter from the pack while you're in the open air. Clothes appear on the Character page. The islander can visit near your bed or the pier during the day. If you're away, you can catch the visit another day.

## Around the islands

Islanders sleep outside, on a bedroll under a little awning beside their fire. When it rains in the day they wait under their porch. Knock on a front door with **E** to hear where the islander has gone. Sit on the free end of the log by any island fire with **E**. Kettle Bank's warm spring is deep enough to sit in. Bobbin Hill's big tree has a ladder up to the tree house deck: walk into it or hold **Space** to climb.

## Add a quest

The built-in stories are in `src/quests/isle_stories.gd`. A story has a stable ID, an islander's ID, a title, steps in order, and rewards. Give each step a unique ID within the story. Saves keep the ID of the current step. Preserve these IDs when editing lines or inserting later steps.

| Kind | Fields in addition to `id`, `kind` and `line` |
| --- | --- |
| `talk` | `answer` |
| `bring` | `item`, `count`, `answer`, `label` |
| `build` | `piece`, `answer`, `label` |
| `find` | `mark`, `label` |
| `photo` | `fish`, `label` |

`line` is what the islander says. `answer` is the action on the reply button. `label` is the short instruction for the compass and the Letters page. `rewards` accepts `hearts` and `money`. Friendship letters use the resident's entries in `IsleStories.PEOPLE` and `IsleStories.LETTERS`.

Mods can add a `quests` array in `mod.json`. The host checks the data before sending it to guests. Mod stories follow the built-in story for that resident. Put any custom item, fish or piece used by the story in the same mod or one it needs. Build steps use that resident's existing plot. A find step can reuse one of their existing clues.

| Islander ID | Island | Clue IDs |
| --- | --- | --- |
| `purl` | Threadwind | `ribbon` |
| `marm` | Kettle Bank | `cup` |
| `wicket` | Wickwater | |
| `moth` | Velvet Brim | `tag`, `hat` |
| `tuck` | Bobbin Hill | `measure` |

Add a story like this to a mod that already has an `id`. The game prefixes its quest ID with the mod ID.

```json
{
  "id": "marm_second_cup",
  "who": "marm",
  "name": "The second cup",
  "steps": [
    {
      "id": "ask",
      "kind": "talk",
      "line": "My spare cup needs a new handle. The old one ran out of cup.",
      "answer": "Can I help?"
    },
    {
      "id": "glass",
      "kind": "bring",
      "item": "glass",
      "count": 1,
      "line": "A piece of glass will do. I don't mind seeing where I mended it.",
      "answer": "Here you are",
      "label": "Bring 1 glass to Marm"
    }
  ],
  "rewards": {"hearts": 1, "money": 8}
}
```

## Host and saves

The original map loads before the island patches. A world records its chosen sites. On the first load of an old world, occupied sites and their margins are skipped, including saved boats and unknown pieces from missing mods. The next clear site gives the same island without moving a piece of anyone's base. If every reserved site for an island is already occupied, that world keeps those builds and leaves that island out. Progress for its resident can still be used in another world.

The host owns gathered plants, discovered clues, bridges and other builds, learned building plans, visits, and fish. It checks aim, reach, the current story step and the exact requested cost. Like the rest of the game, the pack owner pays out of their own inventory. On servers that keep packs, the host writes the accepted quest book to the server profile. Player-kept packs carry progress between worlds. A payment replies with a receipt so reconnecting does not spend it twice.

The residents use world time for their rounds. The rain integration reads `Weather.is_raining()` on the world child named `Weather`, which must use shared world weather.

## Tests and pictures

- `tools/test.sh isles` runs the host and guest through the real story actions and rejoins with a server-kept pack.
- `tools/test.sh isles --solo` exercises an old-world load and reports frame cost.
- `tools/shots.sh docs/isles isles` stages the island views at 900 × 600 on a hidden display. To render one set, use `isles-threadwind`, `isles-kettle-bank`, `isles-wickwater`, `isles-velvet-brim`, `isles-bobbin-hill` or `isles-talk`.
