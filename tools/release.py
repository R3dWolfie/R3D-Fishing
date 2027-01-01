#!/usr/bin/env python3
"""Build and publish R3D Fishing releases."""

import argparse
from datetime import date, datetime, timezone
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import plistlib
import posixpath
import re
import shutil
import stat
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory
from urllib.error import HTTPError
from urllib.request import HTTPRedirectHandler, build_opener
from zipfile import BadZipFile, ZIP_DEFLATED, ZipFile


ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "project.godot"
OUT = ROOT / "build/release"
PUBLIC_KEY = ROOT / "assets/update_key.pub"
LAUNCHER_PROJECT = ROOT / "launcher"
REPO = "R3dWolfie/R3D-Fishing"
SITE = "https://fishing.r3dwolfie.com/"
LATEST_DOWNLOAD = SITE + "latest/download/"
# Where that site's files are, as ssh knows it. Not a secret, but different for everyone.
HOST = os.environ.get("R3D_FISHING_HOST", "foofpc")
WWW = os.environ.get("R3D_FISHING_WWW", "/data/r3d-fishing/www")
GAME = "R3D Fishing"
LAUNCHER = "R3D Fishing Launcher"


def programs(title):
    return {"linux": f"{title}.x86_64", "windows": f"{title}.exe",
            "macos": f"{title}.app/Contents/MacOS/{title}"}


PROGRAMS = programs(GAME)
LAUNCHER_PROGRAMS = programs(LAUNCHER)
LAUNCHER_ZIPS = {system: f"R3D-Fishing-Launcher-{system}.zip" for system in PROGRAMS}
VERSION = re.compile(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)")
VERSION_LINE = re.compile(rb'^config/version="([^"\r\n]+)"(?=\r?$)', re.M)
ENGINE = r"[0-9]+\.[0-9]+(?:\.[0-9]+)?\.[a-z0-9]+"
MAX_CATALOG = 2 * 1024 * 1024


class ReleaseError(Exception):
    pass


def run(*args, capture=False, env=None):
    return subprocess.run(args, cwd=ROOT, check=True, text=True,
                          capture_output=capture, env=env).stdout


def git(*args):
    return run("git", *args, capture=True).strip()


def godot_step(wrapper, env, *args, project=ROOT):
    result = subprocess.run([wrapper, "--path", project, *args], cwd=ROOT, env=env,
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if result.returncode or re.search(r"^(?:SCRIPT ERROR|ERROR):", result.stdout, re.M):
        raise ReleaseError(result.stdout.strip() or f"Godot failed (exit {result.returncode}).")


def require_clean():
    if git("status", "--porcelain", "--untracked-files=all"):
        raise ReleaseError("Git working tree is not clean.")


def project_version(new=None, project=PROJECT):
    data = project.read_bytes()
    matches = list(VERSION_LINE.finditer(data))
    if len(matches) != 1:
        raise ReleaseError("Expected one config/version in project.godot.")
    start, end = matches[0].span(1)
    if new is not None:
        project.write_bytes(data[:start] + new.encode("ascii") + data[end:])
        return new
    version = data[start:end].decode("ascii")
    if len(version) > 80 or not VERSION.fullmatch(version):
        raise ReleaseError("Set config/version to a version like 0.2.1.")
    return version


def names(version):
    stem = f"R3D-Fishing-{version}"
    return f"{stem}.pck", {system: f"{stem}-{system}.zip" for system in PROGRAMS}


def sha256(file):
    digest = hashlib.sha256()
    for chunk in iter(lambda: file.read(1024 * 1024), b""):
        digest.update(chunk)
    return digest.hexdigest()


def describe(path):
    with path.open("rb") as file:
        return {"name": path.name, "size": path.stat().st_size, "sha256": sha256(file)}


def signature(folder, key=None, name="latest.json"):
    manifest = folder / name
    sig = folder / f"{name}.sig"
    if key is None:
        mode = ["-verify", PUBLIC_KEY, "-signature", sig]
        failure = f"{name} signature does not match assets/update_key.pub."
    else:
        mode = ["-sign", key, "-out", sig]
        failure = f"Could not sign {name} with the release key."
    result = subprocess.run(["openssl", "dgst", "-sha256", *mode,
                             "-sigopt", "rsa_padding_mode:pkcs1", manifest],
                            stdin=subprocess.DEVNULL, capture_output=True)
    if result.returncode:
        raise ReleaseError(failure)


class HttpsRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not newurl.startswith("https://"):
            raise ReleaseError("The previous version list redirected away from HTTPS.")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def read_catalog(path):
    with path.open("rb") as file:
        body = file.read(MAX_CATALOG + 1)
    if len(body) > MAX_CATALOG:
        raise ReleaseError("versions.json is too large.")
    catalog = json.loads(body)
    if not isinstance(catalog, dict) or not isinstance(catalog.get("versions"), list):
        raise ReleaseError("Expected a versions list in versions.json.")
    previous = None
    for entry in catalog["versions"]:
        if not isinstance(entry, dict):
            raise ReleaseError("Invalid entry in versions.json.")
        version = entry.get("version")
        if not isinstance(version, str) or len(version) > 80 or not VERSION.fullmatch(version):
            raise ReleaseError("Invalid version in versions.json.")
        order = tuple(map(int, version.split(".")))
        if previous is not None and previous <= order:
            raise ReleaseError("versions.json must list versions from newest to oldest.")
        previous = order
        if (not isinstance(entry.get("engine"), str) or not re.fullmatch(ENGINE, entry["engine"])
                or not isinstance(entry.get("notes"), str) or type(entry.get("net")) is not int
                or not 0 <= entry["net"] <= 2147483647):
            raise ReleaseError(f"Invalid release information for {version}.")
        stamp = entry.get("date")
        if not isinstance(stamp, str) or date.fromisoformat(stamp).isoformat() != stamp:
            raise ReleaseError(f"Invalid release date for {version}.")
        platforms = ("pck", "linux", "windows")
        if "macos" in entry:
            platforms += ("macos",)
        for platform in platforms:
            asset = entry.get(platform)
            if (not isinstance(asset, dict) or not isinstance(asset.get("name"), str)
                    or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,199}", asset["name"])
                    or ".." in asset["name"] or type(asset.get("size")) is not int
                    or not 1 <= asset["size"] <= 500_000_000
                    or not isinstance(asset.get("sha256"), str)
                    or not re.fullmatch(r"[0-9a-fA-F]{64}", asset["sha256"])):
                raise ReleaseError(f"Invalid {platform} download for {version}.")
    return catalog


def previous_versions(args, stage):
    if args.versions is not None:
        supplied = args.versions.resolve()
        if supplied.with_name(supplied.name + ".sig").is_file():
            signature(supplied.parent, name=supplied.name)
        return read_catalog(supplied)["versions"]
    if args.dirty:
        return []
    opener = site_opener()
    for name, limit in (("versions.json", MAX_CATALOG), ("versions.json.sig", 1024)):
        try:
            with opener.open(LATEST_DOWNLOAD + name, timeout=20) as response:
                data = response.read(limit + 1)
        except HTTPError as error:
            if error.code == 404 and name == "versions.json":
                raise ReleaseError("No previous catalog. Pass --versions with the release history.") from error
            raise
        if len(data) > limit:
            raise ReleaseError(f"Previous {name} is too large.")
        (stage / name).write_bytes(data)
    signature(stage, name="versions.json")
    return read_catalog(stage / "versions.json")["versions"]


def make_zips(stage, title, programs, zip_names, pack, linux, windows):
    linux.chmod(0o755)
    # All three templates load the same pack.
    for system, program in (("linux", linux), ("windows", windows)):
        with ZipFile(stage / zip_names[system], "w", ZIP_DEFLATED) as archive:
            archive.write(program, f"{title}/{programs[system]}")
            archive.write(pack, f"{title}/{title}.pck")


def build_archives(wrapper, env, stage, project, title, programs, zips, windows, mac=None):
    linux = stage / programs["linux"]
    godot_step(wrapper, env, "--export-release", "Linux", linux, project=project)
    mac_zip = stage / zips["macos"]
    if mac:                                          # built on a Mac, with its shaders ready
        shutil.copyfile(mac, mac_zip)
    else:
        godot_step(wrapper, env, "--export-release", "macOS", mac_zip, project=project)
    pack = stage / f"{title}.pck"
    with ZipFile(mac_zip) as archive, archive.open(mac_pack(title)) as bundled:
        if sha256(bundled) != describe(pack)["sha256"]:
            # Keep the signed bundle intact and use its shared pack in the other zips.
            bundled.seek(0)
            with pack.open("wb") as file:
                shutil.copyfileobj(bundled, file)
            print(f"Using the macOS export's pack for all systems for {title}.")
    make_zips(stage, title, programs, zips, pack, linux, windows)
    check_zips(zips, title, programs, describe(pack)["sha256"], folder=stage)
    return pack


def mac_pack(title):
    return f"{title}.app/Contents/Resources/{title}.pck"


def write_manifest(stage, name, data, key):
    (stage / name).write_text(
        json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    signature(stage, key, name)
    signature(stage, name=name)


def network_version():
    source = (ROOT / "src/net.gd").read_text(encoding="utf-8")
    match = re.search(r"^const VERSION[ \t]*:?=[ \t]*(\d+)[ \t]*$", source, re.M)
    if match is None:
        raise ReleaseError("Could not read VERSION in src/net.gd.")
    return int(match[1])


def build(args):
    if not args.dirty:
        require_clean()
    version = project_version()
    launcher_version = project_version(project=LAUNCHER_PROJECT / "project.godot")
    if (LAUNCHER_PROJECT / "assets/update_key.pub").read_bytes() != PUBLIC_KEY.read_bytes():
        raise ReleaseError("The game and launcher public keys must match.")
    net = network_version()
    key = args.key.expanduser().resolve()
    pack_name, full = names(version)
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    godot = shutil.which("godot")
    if godot is None:
        raise ReleaseError("Godot is missing from PATH.")
    data_home = ROOT / ".test_home"
    # Own data folder, so nothing here touches real saves. It borrows the templates.
    kit = data_home / "godot/export_templates"
    installed = Path.home() / ".local/share/godot/export_templates"
    if not kit.exists() and installed.is_dir():
        kit.parent.mkdir(parents=True, exist_ok=True)
        kit.symlink_to(installed)
    env = dict(os.environ, XDG_DATA_HOME=str(data_home),
               RELEASE_GODOT=str(Path(godot).resolve()))

    with TemporaryDirectory(prefix=".release-", dir=out) as stage_dir:
        stage = Path(stage_dir)
        history = [entry for entry in previous_versions(args, stage) if entry["version"] != version]
        if history and tuple(map(int, history[0]["version"].split("."))) >= tuple(map(int, version.split("."))):
            raise ReleaseError("The game version must be newer than the previous releases.")
        wrapper = stage / "godot"
        # check.sh also starts Godot, so give its runs the same limits.
        wrapper.write_text(
            '#!/bin/sh\n'
            'exec timeout 120 nice -n 19 taskset -c 16-19 "$RELEASE_GODOT" '
            '--headless --audio-driver Dummy "$@"\n'
        )
        wrapper.chmod(0o755)
        env["PATH"] = f"{stage}{os.pathsep}{env.get('PATH', os.defpath)}"
        godot_version = run(wrapper, "--version", capture=True, env=env).strip()
        match = re.match(rf"^({ENGINE})(?:\.|$)", godot_version)
        if match is None:
            raise ReleaseError("Could not read the Godot engine version.")
        engine = match[1]
        templates = data_home / "godot/export_templates" / engine
        windows = templates / "windows_release_x86_64.exe"
        if not all(path.is_file() for path in
                   (windows, templates / "linux_release.x86_64", templates / "macos.zip")):
            raise ReleaseError(f"Install Godot {engine} Linux, Windows and macOS templates in {templates}.")

        problems = run(ROOT / "tools/check.sh", capture=True, env=env)
        if problems.strip():
            raise ReleaseError(problems.strip())
        godot_step(wrapper, env, "--import")
        godot_step(wrapper, env, "--import", project=LAUNCHER_PROJECT)

        pack = build_archives(wrapper, env, stage, ROOT, GAME, PROGRAMS, full, windows, args.mac)
        pack = pack.rename(stage / pack_name)

        manifest = {"version": version, "engine": engine, "notes": args.notes,
                    "pck": describe(pack), "full": full}
        write_manifest(stage, "latest.json", manifest, key)

        build_archives(wrapper, env, stage, LAUNCHER_PROJECT, LAUNCHER,
                       LAUNCHER_PROGRAMS, LAUNCHER_ZIPS, windows)
        release = {
            "version": version, "date": datetime.now(timezone.utc).date().isoformat(),
            "engine": engine, "net": net, "notes": args.notes, "pck": manifest["pck"],
            **{system: describe(stage / name) for system, name in full.items()},
        }
        launcher = {
            "version": launcher_version,
            **{system: describe(stage / name) for system, name in LAUNCHER_ZIPS.items()},
        }
        write_manifest(stage, "versions.json", {"versions": [release, *history], "launcher": launcher}, key)
        read_catalog(stage / "versions.json")

        files = [*full.values(), pack_name, *LAUNCHER_ZIPS.values(),
                 "latest.json.sig", "latest.json", "versions.json.sig", "versions.json"]
        for name in files:
            (stage / name).replace(out / name)
        print(f"{'File':35} {'Bytes':>12}  SHA-256")
        for name in files:
            entry = describe(out / name)
            print(f"{name:35} {entry['size']:12,d}  {entry['sha256']}")


def release_files(version):
    pack, full = names(version)
    manifest = json.loads((OUT / "latest.json").read_text(encoding="utf-8"))
    if not isinstance(manifest, dict) or manifest.get("version") != version:
        raise ReleaseError(f"build/release does not match config/version {version}.")
    signature(OUT)
    signature(OUT, name="versions.json")
    catalog = read_catalog(OUT / "versions.json")
    notes = manifest.get("notes")
    engine = manifest.get("engine")
    if (not isinstance(notes, str) or not isinstance(engine, str)
            or not re.fullmatch(ENGINE, engine) or manifest.get("full") != full
            or manifest.get("pck") != describe(OUT / pack)):
        raise ReleaseError("build/release does not match latest.json.")
    expected = {"version": version, "engine": engine, "net": network_version(), "notes": notes,
                "pck": manifest["pck"],
                **{system: describe(OUT / name) for system, name in full.items()}}
    if not catalog["versions"] or any(catalog["versions"][0].get(key) != value for key, value in expected.items()):
        raise ReleaseError("build/release does not match versions.json.")
    launcher = {"version": project_version(project=LAUNCHER_PROJECT / "project.godot"),
                **{system: describe(OUT / name) for system, name in LAUNCHER_ZIPS.items()}}
    if catalog.get("launcher") != launcher:
        raise ReleaseError("The launcher files do not match versions.json.")
    check_zips(full, GAME, PROGRAMS, manifest["pck"]["sha256"])
    check_zips(LAUNCHER_ZIPS, LAUNCHER, LAUNCHER_PROGRAMS)
    return notes, [OUT / name for name in (*full.values(), pack, *LAUNCHER_ZIPS.values(),
                                           "latest.json", "latest.json.sig", "versions.json", "versions.json.sig")]


def check_zips(zips, title, programs, pack_hash=None, folder=None):
    if folder is None:
        folder = OUT
    for system, name in zips.items():
        with ZipFile(folder / name) as archive:
            if system == "macos":
                program = programs[system]
                packed = mac_pack(title)
                check_mac_zip(archive, name, title, program, packed)
            else:
                program = f"{title}/{programs[system]}"
                packed = f"{title}/{title}.pck"
            if system != "macos" and sorted(archive.namelist()) != sorted([program, packed]):
                raise ReleaseError(f"Unexpected files in {name}.")
            mode = archive.getinfo(program).external_attr >> 16
            if system != "windows" and (mode & 0o111) == 0:
                raise ReleaseError(f"The program in {name} is missing its executable bit.")
            with archive.open(packed) as file:
                digest = sha256(file)
                if pack_hash is None:
                    pack_hash = digest
                elif digest != pack_hash:
                    raise ReleaseError(f"The pack in {name} does not match the release.")
            if archive.testzip() is not None:
                raise ReleaseError(f"Damaged file in {name}.")


def check_mac_zip(archive, name, title, program, packed):
    bundle = f"{title}.app"
    contents = f"{bundle}/Contents"
    plist_path = contents + "/Info.plist"
    files = {}
    for info in archive.infolist():
        path = info.filename.rstrip("/")
        parts = PurePosixPath(path).parts
        if (not parts or parts[0] != bundle or str(PurePosixPath(path)) != path
                or ".." in parts or "\\" in path or path in files):
            raise ReleaseError(f"Unexpected path in {name}: {path}")
        files[path] = info
        if stat.S_ISLNK(info.external_attr >> 16):
            target = archive.read(info).decode("utf-8")
            resolved = posixpath.normpath(posixpath.join(posixpath.dirname(path), target))
            if not resolved.startswith(contents + "/"):
                raise ReleaseError(f"Link outside the app in {name}: {path}")
    for path in (program, packed, plist_path, contents + "/_CodeSignature/CodeResources"):
        if path not in files or not stat.S_ISREG(files[path].external_attr >> 16):
            raise ReleaseError(f"Missing {path} in {name}.")
    plist = plistlib.loads(archive.read(plist_path))
    identifier = "com.r3dwolfie.r3dfishing" + (".launcher" if title == LAUNCHER else "")
    icon = plist.get("CFBundleIconFile", "")
    if (plist.get("CFBundleExecutable") != title or plist.get("CFBundleIdentifier") != identifier
            or plist.get("NSMicrophoneUsageDescription") != "So people near you in the game can hear you"
            or f"{contents}/Resources/{icon}" not in files):
        raise ReleaseError(f"Unexpected app information in {name}.")
    with archive.open(program) as executable:
        header = executable.read(8)
        if len(header) != 8:
            raise ReleaseError(f"Missing Mach-O header in {name}.")
        magic, count = struct.unpack(">II", header)
        record_size = 32 if magic == 0xCAFEBABF else 20
        if magic not in (0xCAFEBABE, 0xCAFEBABF) or count != 2:
            raise ReleaseError(f"The program in {name} must be universal.")
        slices = executable.read(count * record_size)
        if len(slices) != count * record_size:
            raise ReleaseError(f"Incomplete Mach-O header in {name}.")
        cpus = {struct.unpack_from(">I", slices, offset)[0] for offset in range(0, len(slices), record_size)}
        if cpus != {0x01000007, 0x0100000C}:
            raise ReleaseError(f"The program in {name} must contain Intel and Apple silicon.")


def publish(args):
    require_clean()
    version = project_version()
    tag = f"v{version}"
    if git("tag", "--list", tag):
        raise ReleaseError(f"Tag {tag} already exists locally.")
    branch = git("branch", "--show-current")
    if not branch:
        raise ReleaseError("Check out the branch you pushed before publishing.")
    remote = git("remote", "get-url", "origin")
    if not re.fullmatch(r"(?:https://github\.com/|git@github\.com:|ssh://git@github\.com/)"
                        + re.escape(REPO) + r"(?:\.git)?/?", remote, re.I):
        raise ReleaseError(f"Origin must point to {REPO}.")
    tracked = git("for-each-ref", "--format=%(upstream:remotename) %(upstream:remoteref)",
                  f"refs/heads/{branch}").split()
    branch_ref = tracked[1] if len(tracked) == 2 and tracked[0] == "origin" else f"refs/heads/{branch}"
    tag_ref = f"refs/tags/{tag}"
    refs = {}
    for line in git("ls-remote", "--refs", "origin", branch_ref, tag_ref).splitlines():
        commit, ref = line.split("\t")
        refs[ref] = commit
    if tag_ref in refs:
        raise ReleaseError(f"Tag {tag} already exists on origin.")
    head = git("rev-parse", "HEAD")
    if refs.get(branch_ref) != head:
        raise ReleaseError("HEAD does not match the branch on origin. Push the release commit first.")

    _, files = release_files(version)
    print(f"Release {tag} at {head} to {SITE}")
    for file in files:
        print(f"  {file.name}  ({file.stat().st_size:,} bytes)")
    if not args.yes:
        print("Dry run. Add --yes to publish.")
        return
    upload(version, files)
    git("tag", tag)
    run("git", "push", "origin", tag)


def site_opener():
    opener = build_opener(HttpsRedirect())
    # The proxy in front of the site refuses Python's default name.
    opener.addheaders = [("User-Agent", "r3d-fishing-release")]
    return opener


def upload(version, files):
    """Everything of a version first, the lists that point to it last."""
    run("ssh", HOST, f"mkdir -p '{WWW}/download/v{version}' '{WWW}/latest/download'")
    run("scp", "-q", "-p", *files, f"{HOST}:{WWW}/download/v{version}/")
    pack = [file for file in files if file.suffix == ".pck"]
    lists = [file for file in files if ".json" in file.name]
    run("scp", "-q", "-p", *pack, f"{HOST}:{WWW}/latest/download/")
    # Signature and list change together: copied next to each other, then moved at once.
    names = " ".join(f"'{file.name}'" for file in lists)
    run("ssh", HOST, f"rm -rf '{WWW}/.new' && mkdir '{WWW}/.new'")
    run("scp", "-q", "-p", *lists, f"{HOST}:{WWW}/.new/")
    run("ssh", HOST, f"cd '{WWW}/.new' && mv -f {names} '{WWW}/latest/download/' && rmdir '{WWW}/.new'")
    opener = site_opener()
    for file in lists + pack:
        with opener.open(LATEST_DOWNLOAD + file.name, timeout=60) as response:
            if hashlib.sha256(response.read()).digest() != hashlib.sha256(file.read_bytes()).digest():
                raise ReleaseError(f"{file.name} on the site is not the one that was built.")
    print("The site has it, checked.")


def publish_launcher(args):
    """The launcher is what people download once, so only that is a GitHub release."""
    require_clean()
    version = project_version(project=LAUNCHER_PROJECT / "project.godot")
    tag = f"launcher-v{version}"
    if git("ls-remote", "--refs", "origin", f"refs/tags/{tag}"):
        raise ReleaseError(f"{tag} is already out. Raise the version in launcher/project.godot.")
    release_files(project_version())
    files = [OUT / name for name in LAUNCHER_ZIPS.values()]
    print(f"{tag} for {REPO}: " + ", ".join(file.name for file in files))
    if not args.yes:
        print("Dry run. Add --yes to publish.")
        return
    run("gh", "release", "create", tag, *files, "--repo", REPO, "--target", git("rev-parse", "HEAD"),
        "--title", f"Launcher {version}", "--latest", "--notes",
        "Unpack it and start it. It downloads the game and keeps it up to date.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    builder = commands.add_parser("build")
    builder.add_argument("--out", type=Path, default=OUT)
    builder.add_argument("--key", type=Path, default=Path("~/.config/r3d-fishing/update_key.pem"))
    builder.add_argument("--notes", default="")
    builder.add_argument("--mac", type=Path, help="the Mac zip from the Mac shaders workflow, of this very commit")
    builder.add_argument("--versions", type=Path, help="previous versions.json")
    builder.add_argument("--dirty", action="store_true")
    version = commands.add_parser("version")
    version.add_argument("number")
    publisher = commands.add_parser("publish")
    publisher.add_argument("--yes", action="store_true")
    launcher = commands.add_parser("publish-launcher")
    launcher.add_argument("--yes", action="store_true")
    args = parser.parse_args()

    try:
        if args.command == "version":
            if not VERSION.fullmatch(args.number):
                parser.error("Use a version like 0.2.1.")
            print(f"Version {project_version(args.number)}")
        elif args.command == "build":
            build(args)
        elif args.command == "publish-launcher":
            publish_launcher(args)
        else:
            publish(args)
    except subprocess.CalledProcessError as error:
        print(f"{Path(error.cmd[0]).name} failed (exit {error.returncode}).", file=sys.stderr)
        if error.stderr:
            print(error.stderr.strip(), file=sys.stderr)
        return 1
    except (ReleaseError, OSError, ValueError, BadZipFile) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
