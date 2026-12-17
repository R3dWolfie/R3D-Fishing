# Releases and updates

The version is `config/version` in `project.godot`, like `0.2.0`. `VERSION` in `src/net.gd` is something else: it goes up when old and new copies can't play together.

## What a release has

These files on the download site. GitHub only has the launcher, as a release of its own:

| File | What |
|---|---|
| `R3D-Fishing-0.2.0-linux.zip` | `R3D Fishing.x86_64` and `R3D Fishing.pck` in a folder `R3D Fishing` |
| `R3D-Fishing-0.2.0-windows.zip` | `R3D Fishing.exe` and `R3D Fishing.pck` in a folder `R3D Fishing` |
| `R3D-Fishing-0.2.0.pck` | the same pack by itself, what the game downloads to update |
| `latest.json` | what's newest, see below |
| `latest.json.sig` | RSA SHA-256 signature (PKCS#1 v1.5, raw bytes) over the exact bytes of `latest.json` |
| `versions.json` | every game version, newest first, and the current launcher downloads |
| `versions.json.sig` | signature over the exact bytes of `versions.json`, using the same key and format |
| `R3D-Fishing-Launcher-linux.zip` | `R3D Fishing Launcher.x86_64` and `R3D Fishing Launcher.pck` in `R3D Fishing Launcher` |
| `R3D-Fishing-Launcher-windows.zip` | `R3D Fishing Launcher.exe` and `R3D Fishing Launcher.pck` in `R3D Fishing Launcher` |

    {
      "version": "0.2.0",
      "engine": "4.8.stable",
      "notes": "Settings for everything. New main menu.",
      "pck": {"name": "R3D-Fishing-0.2.0.pck", "size": 15000000, "sha256": "…"},
      "full": {"linux": "R3D-Fishing-0.2.0-linux.zip", "windows": "R3D-Fishing-0.2.0-windows.zip"}
    }

`engine` is major.minor[.patch].status of the Godot the builds were made with. The pack is the same on every system.

The game looks in `https://fishing.r3dwolfie.com/latest/download/`. Every name in `latest.json` is a file in that same place.

## The launcher's version list

The launcher reads `versions.json` and `versions.json.sig` from the latest release's download folder. The list contains these fields.

    {
      "versions": [{
        "version": "0.2.1",
        "date": "2026-12-20",
        "engine": "4.8.stable",
        "net": 4,
        "notes": "Settings for everything. New main menu.",
        "pck": {"name": "R3D-Fishing-0.2.1.pck", "size": 5112500, "sha256": "…"},
        "linux": {"name": "R3D-Fishing-0.2.1-linux.zip", "size": 29000000, "sha256": "…"},
        "windows": {"name": "R3D-Fishing-0.2.1-windows.zip", "size": 35000000, "sha256": "…"}
      }],
      "launcher": {
        "version": "1.0.0",
        "linux": {"name": "R3D-Fishing-Launcher-linux.zip", "size": 24000000, "sha256": "…"},
        "windows": {"name": "R3D-Fishing-Launcher-windows.zip", "size": 30000000, "sha256": "…"}
      }
    }

Dates use UTC and sizes are in bytes. Each game version's files live at `https://fishing.r3dwolfie.com/download/v<VERSION>/<NAME>`. Launcher files live on the same tag as the first game version in the list. `net` is `VERSION` in `src/net.gd` for that build. Versions with equal `net` values can play together.

The launcher checks the signature before reading the list. It only follows HTTPS downloads and checks each file's size and SHA-256. Its test URL and alternate key are available with `--updates=http://127.0.0.1:PORT/` and `--updates-key=PATH` after `--`.

For matching engines it downloads the pack and copies its own executable beside it under the game's name. For a different engine it downloads the game's zip. Versions live in `user://versions/<version>/`. The launcher starts the game with `--launcher=<absolute path>` so the game can open that launcher and the game updater stays off. The game also accepts the older `--launcher` flag. For older packs the launcher sets an environment flag their updater already respects. A verified copy of the list and installed game versions work offline. Removing a version removes its program and pack. Saves and servers stay in the shared game folder.

Play starts an installed Newest version while the launcher checks the signed list. If the check finds a newer version, the launcher downloads it in the background for the next start. If the list already shows a newer version that needs installing, Play installs it and then starts it. In Settings, **Start the game right away** does this when the launcher opens. Hold Shift or choose **Wait** within two seconds to stay in the launcher.

Server cards give their protocol number and the game version. When the protocols differ, **Switch and join** opens the launcher with `--play=<version> --join=<address>`. The launcher passes `--join=<address>` to the matching game. The picker keeps its saved choice and the game asks for any password after opening.

On Linux, **Add to your programs** copies the launcher under `~/.local/share/r3d-fishing/` and adds it to the programs menu. On Windows, it adds a Start menu shortcut. Launcher Settings can add or remove the shortcut and its copy of the program.

Launcher updates use their own version from `launcher/project.godot`. The launcher downloads the matching signed-list zip into a staged folder under `user://launcher_updates/`. When ready, restart from Settings or reopen the launcher to use the new copy. The original download can still start if an updated copy fails its first run.

## Keys

`assets/update_key.pub` and `launcher/assets/update_key.pub` contain the same public half (PEM, RSA 4096). The private half is `~/.config/r3d-fishing/update_key.pem`, only on Red's computer, never in the repo. Lose it and no copy out there accepts another update.

## How the game updates itself

1. On the title screen it fetches `latest.json` and its signature. Wrong signature: it stops there.
2. For a newer version with the same engine, it downloads the pack and checks its size and SHA-256. It copies the running executable next to the pack in `user://updates/<version>/`, names the pack after the executable, and writes `ready.json` last.
3. The next start picks the newest usable version newer than the installed copy. It checks the pack again and compares the executable sizes, then starts the copied executable with the original arguments. Godot loads the pack beside it. The game keeps a working version to go back to and skips a version that crashes during its first eight seconds. An updated copy can install the next update the same way. Delete `user://updates/` to return to the installed copy.
4. A newer version with another engine can't be patched in. The game says so and opens the download page.

It does none of this when run from source, as a server, without a window, from the launcher, or from Steam (Steam updates it there).

## Making a release

Install the Linux and Windows x86_64 export templates for your version of Godot. The build uses a separate data folder to keep the game's saves out of its checks.

Run `tools/release.py version 0.2.1` and commit and push the release changes. The tool makes the `v0.2.1` tag.

    tools/release.py build --notes "Say what changed."
    tests/build_smoke.sh build/release
    tools/release.py publish

The build checks scripts, exports one game pack and one launcher pack for both systems, and signs both manifests with the release key. It saves the files in `build/release` and prints their sizes and SHA-256 hashes. The smoke test runs the Linux executable and checks the map with Godot. Use `--out FOLDER` for a separate build or `--dirty` to test uncommitted changes. Use `--key PATH` to select a key that matches `assets/update_key.pub`.

For a release build, the tool fetches and verifies the previous list from the download site, then puts the current version first. Use `--versions FILE` to supply that list locally. For the first launcher release, supply the list of older published versions with their original asset names, sizes, hashes, dates, engine and network version. For a project with no earlier releases use `{"versions":[]}`. A dirty test build starts with an empty history unless given `--versions FILE`.

`publish` checks the build, the tag and the pushed commit, then shows what it would upload. Run `tools/release.py publish --yes` when those are the files you want to release. It copies the files to the site over ssh (`R3D_FISHING_HOST`, `R3D_FISHING_WWW`), the lists last, then downloads them again to compare.

When the launcher itself changed, raise the version in `launcher/project.godot` and run `tools/release.py publish-launcher --yes`. That one is a GitHub release, and needs the GitHub CLI signed in.

`tools/serve_site.py` serves the site, `tools/install_server.sh 0.2.1` puts a version on a computer that keeps a world open all the time.
