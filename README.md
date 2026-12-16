# Fishing Game

Co-op fishing on top, diving underneath. One ocean: every fish you can hook is really swimming down there.

## Play

    godot --path ~/Projects/fishing-game

One player picks **Host co-op**, the others type the host's address and **Join** (UDP port 24565, up to 4 players).
Each player keeps their own money, upgrades and fish log in `~/.local/share/godot/app_userdata/Fishing Game/save.json`.

On a fresh copy of this folder, run `godot --headless --path . --import` once first.

## Controls

| Key | Does |
|---|---|
| Hold left mouse | Charge a cast, let go to throw. Click on a bite, hold to reel |
| Mouse wheel | How deep the hook hangs |
| B | Glow bait on or off |
| E | Shop, pick up bait |
| F | Lamp |
| Tab | Fish log |
| Space / Ctrl | Jump, swim up / swim down |
| F11 | Fullscreen |

## Numbers worth tuning

- Fish, depths, prices, strength: `src/fish/fish_db.gd`
- Upgrades and what they cost: `src/save.gd`
- Reeling and tension: `_fight()` in `src/player/angler.gd`
- Swim speed and air: `src/player/player.gd`
- The thing in the trench: top of `src/lurker.gd`
- Shape of the sea floor: `_shape()` in `src/world/terrain.gd`

The host runs the fish, the bait and the creature. Each player moves themselves and fights their own fish.

## Tests

A bot plays through the real inputs. Always pass `--save=` so it doesn't touch your own save.

    godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/solo.tscn -- --save=/tmp/t.json
    tools/coop_test.sh          # two copies over the network
    tools/shots.sh /tmp/shots   # pictures of set scenes, on a hidden display

All models are built in code, and `tools/make_sounds.py` makes all the sounds. The font is Jersey 15 (OFL).
