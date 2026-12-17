#!/usr/bin/env python3
"""Build and publish R3D Fishing releases."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import BadZipFile, ZIP_DEFLATED, ZipFile


ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "project.godot"
OUT = ROOT / "build/release"
PUBLIC_KEY = ROOT / "assets/update_key.pub"
REPO = "R3dWolfie/R3D-Fishing"
GAME = "R3D Fishing"
PACK = f"{GAME}.pck"
PROGRAMS = {"linux": f"{GAME}.x86_64", "windows": f"{GAME}.exe"}
VERSION = re.compile(r"\d+\.\d+\.\d+", re.ASCII)
VERSION_LINE = re.compile(rb'^config/version="([^"\r\n]+)"(?=\r?$)', re.M)
ENGINE = r"[0-9]+\.[0-9]+(?:\.[0-9]+)?\.[a-z0-9]+"


class ReleaseError(Exception):
    pass


def run(*args, capture=False, env=None):
    return subprocess.run(args, cwd=ROOT, check=True, text=True,
                          capture_output=capture, env=env).stdout


def git(*args):
    return run("git", *args, capture=True).strip()


def godot_step(wrapper, env, *args):
    result = subprocess.run([wrapper, "--path", ROOT, *args], cwd=ROOT, env=env,
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if result.returncode or re.search(r"^(?:SCRIPT ERROR|ERROR):", result.stdout, re.M):
        raise ReleaseError(result.stdout.strip() or f"Godot failed (exit {result.returncode}).")


def require_clean():
    if git("status", "--porcelain", "--untracked-files=all"):
        raise ReleaseError("Git working tree is not clean.")


def project_version(new=None):
    data = PROJECT.read_bytes()
    matches = list(VERSION_LINE.finditer(data))
    if len(matches) != 1:
        raise ReleaseError("Expected one config/version in project.godot.")
    start, end = matches[0].span(1)
    if new is not None:
        PROJECT.write_bytes(data[:start] + new.encode("ascii") + data[end:])
        return new
    version = data[start:end].decode("ascii")
    if not VERSION.fullmatch(version):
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


def signature(folder, key=None):
    manifest = folder / "latest.json"
    sig = folder / "latest.json.sig"
    if key is None:
        mode = ["-verify", PUBLIC_KEY, "-signature", sig]
        failure = "latest.json signature does not match assets/update_key.pub."
    else:
        mode = ["-sign", key, "-out", sig]
        failure = "Could not sign latest.json with the release key."
    result = subprocess.run(["openssl", "dgst", "-sha256", *mode,
                             "-sigopt", "rsa_padding_mode:pkcs1", manifest],
                            stdin=subprocess.DEVNULL, capture_output=True)
    if result.returncode:
        raise ReleaseError(failure)


def build(args):
    if not args.dirty:
        require_clean()
    version = project_version()
    key = args.key.expanduser().resolve()
    pack_name, full = names(version)
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    godot = shutil.which("godot")
    if godot is None:
        raise ReleaseError("Godot is missing from PATH.")
    data_home = ROOT / ".codex_home"
    env = dict(os.environ, XDG_DATA_HOME=str(data_home),
               RELEASE_GODOT=str(Path(godot).resolve()))

    with TemporaryDirectory(prefix=".release-", dir=out) as stage_dir:
        stage = Path(stage_dir)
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
        if not windows.is_file() or not (templates / "linux_release.x86_64").is_file():
            raise ReleaseError(f"Install Godot {engine} export templates in {templates}.")

        problems = run(ROOT / "tools/check.sh", capture=True, env=env)
        if problems.strip():
            raise ReleaseError(problems.strip())
        godot_step(wrapper, env, "--import")

        linux = stage / PROGRAMS["linux"]
        godot_step(wrapper, env, "--export-release", "Linux", linux)
        pack = stage / PACK
        linux.chmod(0o755)
        # The Windows preset leaves the release template's executable unchanged.
        # Reuse the Linux pack instead of asking Godot to export it a second time.
        for system, program in (("linux", linux), ("windows", windows)):
            with ZipFile(stage / full[system], "w", ZIP_DEFLATED) as archive:
                archive.write(program, f"{GAME}/{PROGRAMS[system]}")
                archive.write(pack, f"{GAME}/{PACK}")
        pack = pack.rename(stage / pack_name)

        manifest = {"version": version, "engine": engine, "notes": args.notes,
                    "pck": describe(pack), "full": full}
        (stage / "latest.json").write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        signature(stage, key)
        signature(stage)

        files = [*full.values(), pack_name, "latest.json.sig", "latest.json"]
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
    notes = manifest.get("notes")
    engine = manifest.get("engine")
    if (not isinstance(notes, str) or not isinstance(engine, str)
            or not re.fullmatch(ENGINE, engine) or manifest.get("full") != full
            or manifest.get("pck") != describe(OUT / pack)):
        raise ReleaseError("build/release does not match latest.json.")
    for system, name in full.items():
        with ZipFile(OUT / name) as archive:
            program = f"{GAME}/{PROGRAMS[system]}"
            packed = f"{GAME}/{PACK}"
            if sorted(archive.namelist()) != sorted([program, packed]):
                raise ReleaseError(f"Unexpected files in {name}.")
            mode = archive.getinfo(program).external_attr >> 16
            if system == "linux" and (mode & 0o111) == 0:
                raise ReleaseError(f"The program in {name} is missing its executable bit.")
            with archive.open(packed) as file:
                if sha256(file) != manifest["pck"]["sha256"]:
                    raise ReleaseError(f"The pack in {name} does not match latest.json.")
            if archive.testzip() is not None:
                raise ReleaseError(f"Damaged file in {name}.")
    return notes, [OUT / name for name in (*full.values(), pack, "latest.json", "latest.json.sig")]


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

    notes, files = release_files(version)
    print(f"Release {tag} for {REPO} at {head}")
    for file in files:
        print(f"  {file.name}  ({file.stat().st_size:,} bytes)")
    if not args.yes:
        print("Dry run. Add --yes to publish.")
        return
    run("gh", "release", "create", tag, *files, "--repo", REPO, "--target", head,
        "--title", tag, "--notes", notes, "--latest")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    builder = commands.add_parser("build")
    builder.add_argument("--out", type=Path, default=OUT)
    builder.add_argument("--key", type=Path, default=Path("~/.config/r3d-fishing/update_key.pem"))
    builder.add_argument("--notes", default="")
    builder.add_argument("--dirty", action="store_true")
    version = commands.add_parser("version")
    version.add_argument("number")
    publisher = commands.add_parser("publish")
    publisher.add_argument("--yes", action="store_true")
    args = parser.parse_args()

    try:
        if args.command == "version":
            if not VERSION.fullmatch(args.number):
                parser.error("Use a version like 0.2.1.")
            print(f"Version {project_version(args.number)}")
        elif args.command == "build":
            build(args)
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
