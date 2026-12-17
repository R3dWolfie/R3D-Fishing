# Releases and updates

The version is `config/version` in `project.godot`, like `0.2.0`. `VERSION` in `src/net.gd` is something else: it goes up when old and new copies can't play together.

## What a release has

A GitHub release with the tag `v0.2.0` and these files:

| File | What |
|---|---|
| `R3D-Fishing-0.2.0-linux.zip` | `R3D Fishing.x86_64` and `R3D Fishing.pck` in a folder `R3D Fishing` |
| `R3D-Fishing-0.2.0-windows.zip` | `R3D Fishing.exe` and `R3D Fishing.pck` in a folder `R3D Fishing` |
| `R3D-Fishing-0.2.0.pck` | the same pack by itself, what the game downloads to update |
| `latest.json` | what's newest, see below |
| `latest.json.sig` | RSA SHA-256 signature (PKCS#1 v1.5, raw bytes) over the exact bytes of `latest.json` |

    {
      "version": "0.2.0",
      "engine": "4.8.stable",
      "notes": "Settings for everything. New main menu.",
      "pck": {"name": "R3D-Fishing-0.2.0.pck", "size": 15000000, "sha256": "…"},
      "full": {"linux": "R3D-Fishing-0.2.0-linux.zip", "windows": "R3D-Fishing-0.2.0-windows.zip"}
    }

`engine` is major.minor[.patch].status of the Godot the builds were made with. The pack is the same on every system.

The game looks in `https://github.com/R3dWolfie/R3D-Fishing/releases/latest/download/`. Every name in `latest.json` is a file in that same place.

## Keys

`assets/update_key.pub` is the public half (PEM, RSA 4096). The private half is `~/.config/r3d-fishing/update_key.pem`, only on Red's computer, never in the repo. Lose it and no copy out there accepts another update.

## How the game updates itself

1. On the title screen it fetches `latest.json` and its signature. Wrong signature: it stops there.
2. A newer version with the same engine: it downloads the pack to `user://updates/`, checks size and SHA-256, and writes `user://updates/ready.json`.
3. The next start sees `ready.json`, checks the pack again and starts itself with `--main-pack`. If a new version doesn't make it past its first seconds, the next start goes back to the old one and leaves that version alone.
4. A newer version with another engine can't be patched in. The game says so and opens the download page.

It does none of this when run from source, as a server, without a window, or from Steam (Steam updates it there).
