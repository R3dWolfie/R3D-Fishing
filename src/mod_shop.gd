class_name ModShop
extends Node
## Finds and fetches mods from lists on the web. A list is one JSON file:
##   {"name": "...", "mods": [{"id", "name", "version", "author", "about",
##     "url", "sha256", "size", "scripts"}]}
## Anyone can put one up. tools/pack_mods.py makes it from a folder of mods.

const MOST_LIST := 3_000_000
const MOST_ZIP := 40_000_000
const MOST_OPEN := 120_000_000
const MOST_FILES := 400
const KINDS := ["json", "gd", "md", "txt", "png"]


func _fetch(url: String, most: int, to := "") -> Dictionary:
	if not (url.begins_with("https://") or url.begins_with("http://")):
		return {"error": "That isn't a web address"}
	var http := HTTPRequest.new()
	http.body_size_limit = most
	http.timeout = 30.0
	http.max_redirects = 5
	http.download_file = to
	add_child(http)
	var err := http.request(url, ["User-Agent: FishingGame"])
	if err != OK:
		http.queue_free()
		return {"error": "Could not ask for it"}
	var answer: Array = await http.request_completed
	http.queue_free()
	if answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200:
		return {"error": "No answer (%s)" % (answer[1] if answer[1] else "offline")}
	return {"body": answer[3]}


## Reads a list. Returns {name, mods} or {error}.
func browse(url: String) -> Dictionary:
	var got := await _fetch(url, MOST_LIST)
	if got.has("error"):
		return got
	var raw: Variant = JSON.parse_string(got.body.get_string_from_utf8())
	if raw is not Dictionary or raw.get("mods") is not Array:
		return {"error": "That isn't a mod list"}
	var mods: Array = []
	for m: Variant in raw.mods.slice(0, 2000):
		if m is Dictionary and Mods.good_id(m.get("id")) and m.get("url") is String and m.get("sha256") is String and m.sha256.length() == 64:
			var at: String = m.url
			if not at.contains("://"):
				at = url.get_base_dir().path_join(at)
			mods.append({"id": m.id, "name": Mods.text(m.get("name"), m.id, 40), "version": Mods.text(m.get("version"), "1", 20), "author": Mods.text(m.get("author"), "", 40), "about": Mods.text(m.get("about"), "", 300),
				"url": at, "sha256": m.sha256.to_lower(), "size": int(ModModel.num(m.get("size"), 0, 0, 1e9)), "scripts": m.get("scripts") == true})
	return {"name": Mods.text(raw.get("name"), url, 60), "mods": mods}


## Downloads, checks and unpacks one. Returns what went wrong, or "".
func fetch(mod: Dictionary) -> String:
	var zip := Mods.folder.path_join(".%s.zip" % mod.id)
	var got := await _fetch(mod.url, MOST_ZIP, zip)
	if got.has("error"):
		DirAccess.remove_absolute(zip)
		return got.error
	var why := "The file doesn't match its checksum" if FileAccess.get_sha256(zip) != mod.sha256 else install(zip, mod.id)
	DirAccess.remove_absolute(zip)
	Mods.scan()
	return why


## Unpacks a mod zip into the mods folder. Only plain files of known kinds, and
## only inside the mod's own folder.
static func install(zip: String, id: String) -> String:
	var reader := ZIPReader.new()
	if reader.open(zip) != OK:
		return "That isn't a zip"
	var files := reader.get_files()
	if files.size() > MOST_FILES:
		return "Too many files"
	# Mods are often zipped together with the folder they're in.
	var base := ""
	for f in files:
		if f.get_file() == Mods.FILE and f.count("/") <= 1:
			base = f.trim_suffix(Mods.FILE)
	if not files.has(base + Mods.FILE):
		return "There's no mod.json in it"
	var raw: Variant = JSON.parse_string(reader.read_file(base + Mods.FILE).get_string_from_utf8())
	if raw is not Dictionary or Mods.clean(raw).get("id", "") != id:
		return "It says it's a different mod"
	var fresh := Mods.folder.path_join("." + id + ".new")
	_wipe(fresh)
	DirAccess.make_dir_recursive_absolute(fresh)
	var total := 0
	for f in files:
		if not f.begins_with(base) or f.ends_with("/"):
			continue
		var inner := f.trim_prefix(base)
		if inner.contains("..") or inner.contains("\\") or inner.contains(":") or inner.begins_with("/") or inner.begins_with(".") or inner.contains("/."):
			_wipe(fresh)
			return "It has files that try to get out of their folder"
		if not inner.get_extension().to_lower() in KINDS:
			continue
		var bytes := reader.read_file(f)
		total += bytes.size()
		if total > MOST_OPEN:
			_wipe(fresh)
			return "It's far too big"
		DirAccess.make_dir_recursive_absolute(fresh.path_join(inner).get_base_dir())
		var out := FileAccess.open(fresh.path_join(inner), FileAccess.WRITE)
		if out == null:
			_wipe(fresh)
			return "Could not write it"
		out.store_buffer(bytes)
		out.close()
	var home := Mods.folder.path_join(id)
	_wipe(home)
	if DirAccess.rename_absolute(fresh, home) != OK:
		return "Could not put it in place"
	# New code has to be allowed again.
	Save.mod_scripts.erase(id)
	return ""


static func remove(id: String) -> void:
	if Mods.good_id(id):
		_wipe(Mods.folder.path_join(id))
		Save.mods_on.erase(id)
		Save.mod_scripts.erase(id)
		Save.store()
		Mods.scan()


## Empties and removes one folder under the mods folder, nothing else.
static func _wipe(path: String) -> void:
	if not path.begins_with(Mods.folder + "/") or path.contains("..") or not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d in DirAccess.get_directories_at(path):
		_wipe(path.path_join(d))
	DirAccess.remove_absolute(path)
