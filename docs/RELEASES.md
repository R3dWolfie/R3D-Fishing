# Releases and updates

The version is `config/version` in `project.godot`, like `0.2.0`. `VERSION` in `src/net.gd` is something else: it goes up when old and new copies can't play together.

## What a release has

These files on the download site. GitHub only has the launcher, as a release of its own:

| File | What |
|---|---|
| `R3D-Fishing-0.2.0-linux.zip` | `R3D Fishing.x86_64` and `R3D Fishing.pck` in a folder `R3D Fishing` |
| `R3D-Fishing-0.2.0-windows.zip` | `R3D Fishing.exe` and `R3D Fishing.pck` in a folder `R3D Fishing` |
| `R3D-Fishing-0.2.0-macos.zip` | `R3D Fishing.app` with both Apple silicon and Intel code |
| `R3D-Fishing-0.2.0.pck` | the same pack by itself, what the game downloads to update |
| `latest.json` | what's newest, see below |
| `latest.json.sig` | RSA SHA-256 signature (PKCS#1 v1.5, raw bytes) over the exact bytes of `latest.json` |
| `versions.json` | every game version, newest first, and the current launcher downloads |
| `versions.json.sig` | signature over the exact bytes of `versions.json`, using the same key and format |
| `R3D-Fishing-Launcher-linux.zip` | `R3D Fishing Launcher.x86_64` and `R3D Fishing Launcher.pck` in `R3D Fishing Launcher` |
| `R3D-Fishing-Launcher-windows.zip` | `R3D Fishing Launcher.exe` and `R3D Fishing Launcher.pck` in `R3D Fishing Launcher` |
| `R3D-Fishing-Launcher-macos.zip` | `R3D Fishing Launcher.app` with both Apple silicon and Intel code |

    {
      "version": "0.2.0",
      "engine": "4.8.stable",
      "notes": "Settings for everything. New main menu.",
      "pck": {"name": "R3D-Fishing-0.2.0.pck", "size": 15000000, "sha256": "…"},
      "full": {"linux": "R3D-Fishing-0.2.0-linux.zip", "windows": "R3D-Fishing-0.2.0-windows.zip",
               "macos": "R3D-Fishing-0.2.0-macos.zip"}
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
        "windows": {"name": "R3D-Fishing-0.2.1-windows.zip", "size": 35000000, "sha256": "…"},
        "macos": {"name": "R3D-Fishing-0.2.1-macos.zip", "size": 55000000, "sha256": "…"}
      }],
      "launcher": {
        "version": "1.0.0",
        "linux": {"name": "R3D-Fishing-Launcher-linux.zip", "size": 24000000, "sha256": "…"},
        "windows": {"name": "R3D-Fishing-Launcher-windows.zip", "size": 30000000, "sha256": "…"},
        "macos": {"name": "R3D-Fishing-Launcher-macos.zip", "size": 50000000, "sha256": "…"}
      }
    }

Dates use UTC and sizes are in bytes. Each game version's files live at `https://fishing.r3dwolfie.com/download/v<VERSION>/<NAME>`. Launcher files live on the same tag as the first game version in the list. `net` is `VERSION` in `src/net.gd` for that build. Versions with equal `net` values can play together.

Linux and Windows entries are required by game 0.4.0 and launcher 1.0.1. Both readers accept the extra Mac entry. Keep older catalog entries as published. The Mac launcher shows releases without a Mac download as **Not made for Macs**.

The launcher checks the signature before reading the list. It only follows HTTPS downloads and checks each file's size and SHA-256. Its test URL and alternate key are available with `--updates=http://127.0.0.1:PORT/` and `--updates-key=PATH` after `--`.

For matching engines it downloads the pack and copies its own executable beside it under the game's name. For a different engine it downloads the game's zip. Versions live in `user://versions/<version>/`. The launcher starts the game with `--launcher=<absolute path>` so the game can open that launcher and the game updater stays off. The game also accepts the older `--launcher` flag. For older packs the launcher sets an environment flag their updater already respects. A verified copy of the list and installed game versions work offline. Removing a version removes its program and pack. Saves and servers stay in the shared game folder.

For a matching engine on Mac, the launcher makes a game app from its own bundle. The game executable is in `Contents/MacOS` and its pack is in `Contents/Resources`, both named `R3D Fishing`. The launcher attempts to sign the new app ad hoc with `codesign`. If signing fails, it keeps the original executable signature. Full downloads retain their original signatures, symlinks and executable permissions. The template supports macOS 13 and up on Apple silicon and macOS 11 and up on Intel. The apps are ad-hoc signed without notarization, hardened runtime or sandboxing. Both bundles have a microphone usage description for proximity voice.

Play starts an installed Newest version while the launcher checks the signed list. If the check finds a newer version, the launcher downloads it in the background for the next start. If the list already shows a newer version that needs installing, Play installs it and then starts it. In Settings, **Start the game right away** does this when the launcher opens. Hold Shift or choose **Wait** within two seconds to stay in the launcher.

Server cards give their protocol number and the game version. When the protocols differ, **Switch and join** opens the launcher with `--play=<version> --join=<address>`. The launcher passes `--join=<address>` to the matching game. The picker keeps its saved choice and the game asks for any password after opening.

On Linux, **Add to your programs** copies the launcher under `~/.local/share/r3d-fishing/` and adds it to the programs menu. On Windows, it adds a Start menu shortcut. On Mac, it copies the app to `~/Applications`. Use Launcher Settings to remove it.

Launcher updates use their own version from `launcher/project.godot`. The launcher downloads the matching signed-list zip into a staged folder under `user://launcher_updates/`. When ready, restart from Settings or reopen the launcher to use the new copy. The original download can still start if an updated copy fails its first run.

Godot 4.8 can't start programs on Windows when it has no console and runs in a job that forbids breaking away, as happens when some Explorers open it. The launcher checks for this when it opens. If it can't start anything, it writes `launcher_console.cmd` and `launcher_console.js` to the user data folder and uses them to reopen itself with a hidden console.

## Keys

`assets/update_key.pub` and `launcher/assets/update_key.pub` contain the same public half (PEM, RSA 4096). The private half is `~/.config/r3d-fishing/update_key.pem`, only on Red's computer, never in the repo. Lose it and no copy out there accepts another update.

## How the game updates itself

1. On the title screen it fetches `latest.json` and its signature. Wrong signature: it stops there.
2. For a newer version with the same engine, it downloads the pack and checks its size and SHA-256. It copies the running executable next to the pack in `user://updates/<version>/`, names the pack after the executable, and writes `ready.json` last.
3. The next start picks the newest usable version newer than the installed copy. It checks the pack again and compares the executable sizes, then starts the copied executable with the original arguments. Godot loads the pack beside it. The game keeps a working version to go back to and skips a version that crashes during its first eight seconds. An updated copy can install the next update the same way. Delete `user://updates/` to return to the installed copy.
4. A newer version with another engine can't be patched in. The game says so and opens the download page.

The launcher handles updates on Mac. The in-game updater also stays off when run from source, as a server, without a window, from the launcher, or from Steam.

## Making a release

Install the Linux and Windows x86_64 export templates and the official `macos.zip` template for your version of Godot. The build uses a separate data folder to keep the game's saves out of its checks.

Run `tools/release.py version 0.2.1` and commit and push the release changes. The tool makes the `v0.2.1` tag.

    tools/release.py build --notes "Say what changed."
    tests/build_smoke.sh build/release
    tools/release.py publish

The build checks scripts, exports one game pack and one launcher pack for all three systems, and signs both manifests with the release key. If the Linux and Mac pack exports differ, it uses the Mac bundle's pack everywhere so the app signature and the common pack stay intact. It checks the packs byte for byte and verifies that both Mac binaries have both architecture slices. The files go in `build/release`, with their sizes and SHA-256 hashes printed at the end. The smoke test runs the Linux executable and checks the map with Godot. Use `--out FOLDER` for a separate build or `--dirty` to test uncommitted changes. Use `--key PATH` to select a key that matches `assets/update_key.pub`.

For a release build, the tool fetches and verifies the previous list from the download site, then puts the current version first. Use `--versions FILE` to supply that list locally. For the first launcher release, supply the list of older published versions with their original asset names, sizes, hashes, dates, engine and network version. For a project with no earlier releases use `{"versions":[]}`. A dirty test build starts with an empty history unless given `--versions FILE`.

`publish` checks the build, the tag and the pushed commit, then shows what it would upload. Run `tools/release.py publish --yes` when those are the files you want to release. It copies the files to the site over ssh (`R3D_FISHING_HOST`, `R3D_FISHING_WWW`), the lists last, then downloads them again to compare.

When the launcher itself changed, raise the version in `launcher/project.godot` and run `tools/release.py publish-launcher --yes`. That one is a GitHub release, and needs the GitHub CLI signed in.

`tools/serve_site.py` serves the site, `tools/install_server.sh 0.2.1` puts a version on a computer that keeps a world open all the time.

## Testing Mac releases

The **Mac** workflow runs on pushes to `mac` and can be started from the Actions tab. The Ubuntu job checks Godot's SHA-512 hashes and runs `tools/launcher_test.sh --mac-fixture FOLDER` in a temporary project with a throwaway key. It uploads two test releases, their signed lists and the test public key. The fixture includes an older entry without a Mac download and marks one supported version as needing the full archive. The game executables use the same Godot 4.8 export template in this fixture.

Each Mac job checks the SHA-512 of the native Godot editor. Carry the fixture to a Mac and run the same test with `tools/mac_test.sh FOLDER LOGS --editor "/path/to/Godot.app/Contents/MacOS/Godot"`. It uses a temporary home and a loopback download server.

1. The signed list is accepted and a list with a bad signature is refused. The version without a Mac build is visible with its install and play options unavailable.
2. The matching version requests only the shared pack and plays into a singleplayer world. The other version requests the full Mac zip and also opens a world. The script checks both slices, metadata and signatures. If signing the copied bundle failed, the headless launch still has to reach the world.
3. The launcher starts a server, reads its status, and stops it after saving. The close request prompts about the running server. Reopening offline adopts that server, switches its version, and removes the unused game while keeping the saves.
4. The older launcher stages and reopens the signed Mac update. Adding and removing the app in the temporary Applications folder preserves unrelated files.
5. With `--screenshots`, each app opens a window for 15 seconds with dummy audio. The runner saves the screenshots and logs as artifacts for each architecture. Leave that flag off to run without a desktop.

On a Mac keyboard, use **Settings → Picture → Window** for the F11 fullscreen action, or **Pause → Take a picture** for F12. Both actions are available from menus.

## The Mac copy

A Mac turns shaders into code for its graphics chip on the first start, which took over four minutes. Built on a Mac they come half ready, and it takes about two. Push the release commit to the branch `mac`, get `baked.zip` from the "Mac shaders" workflow and pass it on: `tools/release.py build --mac baked.zip --notes "..."`. Its pack is then used for every system. `src/first_start.gd` says what's going on meanwhile. It needs macOS 14 on Apple silicon.
