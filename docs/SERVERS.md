# Running a server

    tools/server.sh ~/fishing-servers/cove

One folder is one server. A new folder fills itself in; then edit `server.json` in it and start again.
Want three servers? Use three folders and give each its own port.

| In the folder | What it is |
|---|---|
| `server.json` | name, message, port, max players, password, rules, which mods |
| `mods/` | this server's mods, one folder each |
| `world.sav` | the world |
| `players/` | everyone's pack, filed under a key only their game knows |
| `guests.json` | the guest book: who came by, when, how often and for how long (times in UTC). No addresses |
| `admins.json`, `bans.json` | keys of admins and banned players |

**Port:** 9894, UDP for the game and TCP for the server list. Open both on the router for people outside your network.

### When the router lets nothing in

People can also come in through a website. `tools/web_door.py 3142 9894` waits on 127.0.0.1 and passes players on to the server on the same computer. Put a tunnel or proxy that does HTTPS and web sockets in front of it, for example in a Cloudflare tunnel:

    ingress:
      - hostname: fish.example.com
        path: ^/play$
        service: http://127.0.0.1:3142

Then the address to join is `wss://fish.example.com/play`. No open ports, and your home address stays yours. It's a little slower than a straight connection. To the server everybody who comes this way has the address 127.0.0.1.

## server.json

- `max_players`: 1 to 250. Tested with a handful, so go up step by step.
- `password`: empty means anyone can join. `admin_password`: type `/login thepassword` in chat to become admin. Leave it empty to switch that off.
- `keep_packs`: `"server"` gives everyone a separate pack here, `"player"` lets them bring their own.
- `pause_when_empty`: time stands still while nobody is on.
- `mods`: `["*"]` for everything in `mods/`, or a list of ids.
- `rules`: `scary`, `hunger`, `thirst`, `air`, `growth`, `day_minutes`, `prices`, `free_building`, `free_ideas`. Set `free_ideas` to `true` to open every idea for everyone. `free_building` opens them too.

## Commands

In the console without a slash, in chat with one: `help`, `list`, `say`, `kick`, `ban`, `unban`, `rule growth 5`, `time 8`, `give Hazel plank 20`, `tp Hazel Moss`, `admin Hazel`, `save`, and `stop` (console only).

Ctrl+C, `stop`, or stopping the service all save first. As a systemd user service:

    [Service]
    ExecStart=%h/R3D-Fishing/tools/server.sh %h/fishing-servers/cove
    KillMode=mixed
    TimeoutStopSec=30

## Good to know

Players' own computers decide where they stand and what's in their pack. That keeps it smooth and is fine among friends, but on a server open to strangers somebody could cheat themselves items. The world, fish, building rules and commands are checked by the server.
