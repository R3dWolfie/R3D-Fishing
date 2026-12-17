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
2. For a newer version with the same engine, it downloads the pack and checks its size and SHA-256. It copies the running executable next to the pack in `user://updates/<version>/`, names the pack after the executable, and writes `ready.json` last.
3. The next start picks the newest usable version newer than the installed copy. It checks the pack again and compares the executable sizes, then starts the copied executable with the original arguments. Godot loads the pack beside it. The game keeps a working version to go back to and skips a version that crashes during its first eight seconds. An updated copy can install the next update the same way. Delete `user://updates/` to return to the installed copy.
4. A newer version with another engine can't be patched in. The game says so and opens the download page.

It does none of this when run from source, as a server, without a window, or from Steam (Steam updates it there).

## Making a release

Install the Linux and Windows x86_64 export templates for your version of Godot. The build uses a separate data folder to keep the game's saves out of its checks. From the worktree, link the installed templates once.

    mkdir -p .codex_home/godot/export_templates
    ln -s ~/.local/share/godot/export_templates/4.8.stable .codex_home/godot/export_templates/4.8.stable

Run `tools/release.py version 0.2.1` and commit and push the release changes. Leave the `v0.2.1` tag free for GitHub to create.

    tools/release.py build --notes "Say what changed."
    tests/build_smoke.sh build/release
    tools/release.py publish

The build checks scripts, exports one pack for both systems, and signs the manifest with the release key. It saves the files in `build/release` and prints their sizes and SHA-256 hashes. The smoke test runs the Linux executable and checks the map with Godot. Use `--out FOLDER` for a separate build or `--dirty` to test uncommitted changes. Use `--key PATH` to select a key that matches `assets/update_key.pub`.

`publish` checks the build, the tag and the pushed commit, then shows what it would upload. Run `tools/release.py publish --yes` when those are the files you want to release. This step requires the GitHub CLI signed into an account that can publish to the repo.
