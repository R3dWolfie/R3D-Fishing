#!/bin/sh
# tools/install_server.sh VERSION [FOLDER]
# On a Linux computer that should keep a world open all the time. Gets that version from
# the site, compares it with the hash in the list there, and (re)starts the service.
#   FOLDER/game/VERSION   the program          FOLDER/server   the world and server.json
set -e
version=$1; base=${2:-/data/r3d-fishing}; site=https://fishing.r3dwolfie.com
[ -n "$version" ] || { echo "usage: $0 VERSION [FOLDER]"; exit 1; }
mkdir -p "$base/game" "$base/server"; cd "$base/game"
if [ ! -d "$version" ]; then
	new=$(mktemp -d "$base/game/.new.XXXX"); trap 'rm -rf "$new"' EXIT
	name=R3D-Fishing-$version-linux.zip
	curl -fsS -o "$new/list" "$site/latest/download/versions.json"
	curl -fsS -o "$new/$name" "$site/download/v$version/$name"
	python3 - "$new" "$version" "$name" <<-'P'
		import hashlib, json, sys, zipfile
		new, version, name = sys.argv[1:]
		entry = next(v for v in json.load(open(f"{new}/list"))["versions"] if v["version"] == version)
		data = open(f"{new}/{name}", "rb").read()
		if hashlib.sha256(data).hexdigest() != entry["linux"]["sha256"]:
		    sys.exit("The download isn't the file from the list.")
		zipfile.ZipFile(f"{new}/{name}").extractall(new)
	P
	chmod +x "$new/R3D Fishing/R3D Fishing.x86_64"
	mv "$new/R3D Fishing" "$base/game/$version"
fi
ln -sfn "$version" current
cat > "$base/run.sh" <<'R'
#!/bin/sh
# Stopping the service asks the game to save and close first.
base=$(dirname "$(realpath "$0")"); folder=$base/server
rm -f "$folder/.stop" "$folder/.closed"
(trap '' INT TERM HUP; exec "$base/game/current/R3D Fishing.x86_64" --headless --audio-driver Dummy -- --server="$folder" --save="$folder/.none.json") </dev/null &
game=$!
trap 'touch "$folder/.stop"' INT TERM HUP
while kill -0 $game 2>/dev/null; do wait $game; code=$?; done
[ -e "$folder/.closed" ] && { rm -f "$folder/.closed" "$folder/.stop"; exit 0; }
exit "$code"
R
chmod +x "$base/run.sh"
mkdir -p ~/.config/systemd/user
cat > ~/.config/systemd/user/r3d-fishing-server.service <<U
[Unit]
Description=R3D Fishing server (port 9894)
After=network-online.target
StartLimitIntervalSec=600
StartLimitBurst=4

[Service]
ExecStart=$base/run.sh
Restart=on-failure
RestartSec=20
KillMode=mixed
TimeoutStopSec=40
MemoryMax=2G
CPUQuota=150%
Nice=5

[Install]
WantedBy=default.target
U
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
systemctl --user daemon-reload
systemctl --user enable r3d-fishing-server.service 2>/dev/null
systemctl --user restart r3d-fishing-server.service
echo "Version $version is running. Settings: $base/server/server.json"
