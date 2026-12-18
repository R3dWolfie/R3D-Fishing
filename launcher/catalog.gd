class_name LauncherCatalog
extends Node

const RELEASES := "https://fishing.r3dwolfie.com/"
const KEY := "res://assets/update_key.pub"
const MAX_LIST := 2 * 1024 * 1024
const MAX_FILE := 500_000_000
const CACHE := "user://launcher_catalog.json"

var mirror := ""
var key_path := KEY
var problem := ""
var request: HTTPRequest


func _ready() -> void:
	var local := RegEx.create_from_string("\\Ahttp://127\\.0\\.0\\.1:([0-9]{1,5})/\\z")
	var test_key := KEY
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--updates="):
			var match_url := local.search(arg.trim_prefix("--updates="))
			var port := int(match_url.get_string(1)) if match_url != null else 0
			if port > 0 and port <= 65535:
				mirror = match_url.get_string()
		elif arg.begins_with("--updates-key="):
			test_key = arg.trim_prefix("--updates-key=")
	if not mirror.is_empty():
		key_path = test_key


func refresh() -> Dictionary:
	problem = ""
	var base := RELEASES if mirror.is_empty() else mirror
	var list := await fetch(base + "latest/download/versions.json", MAX_LIST)
	if list.is_empty():
		return {}
	var signature := await fetch(base + "latest/download/versions.json.sig", 1024)
	var data := verified(list, signature)
	if data.is_empty():
		problem = "Could not verify the version list"
	else:
		write_json(CACHE, {"list": Marshalls.raw_to_base64(list), "signature": Marshalls.raw_to_base64(signature)})
	return data


func cached() -> Dictionary:
	var saved := read_json(CACHE, MAX_LIST * 2)
	return verified(Marshalls.base64_to_raw(str(saved.get("list", ""))),
		Marshalls.base64_to_raw(str(saved.get("signature", ""))))


func verified(list: PackedByteArray, signature: PackedByteArray) -> Dictionary:
	var key := CryptoKey.new()
	if list.is_empty() or list.size() > MAX_LIST or signature.is_empty() or signature.size() > 1024:
		return {}
	if not FileAccess.file_exists(key_path) or key.load(key_path, true) != OK:
		return {}
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(list)
	if not Crypto.new().verify(HashingContext.HASH_SHA256, hash.finish(), signature, key):
		return {}
	var data: Variant = parse(list.get_string_from_utf8())
	if data is not Dictionary or data.get("versions") is not Array or data.versions.is_empty() 			or not valid_launcher(data.get("launcher")):
		return {}
	var previous := ""
	for entry: Variant in data.versions:
		if not valid_game(entry) or (not previous.is_empty() and not newer(previous, entry.version)):
			return {}
		previous = entry.version
	return data


func download(release: String, asset: Dictionary, path: String) -> bool:
	var base := RELEASES if mirror.is_empty() else mirror
	var answer := await fetch(base + "download/v%s/%s" % [release, asset.name], int(asset.size), path)
	return not answer.is_empty() and right_size(path, int(asset.size))


func fetch(url: String, limit: int, destination := "") -> PackedByteArray:
	var seconds := 15.0 if destination.is_empty() else 300.0
	if not mirror.is_empty():
		seconds = 6.0 if OS.get_name() != "macOS" else 12.0      # GitHub's Macs are slow
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	for _hop in 6:
		var left := float(until - Time.get_ticks_msec()) / 1000.0
		if left <= 0.0 or not url.begins_with("https://" if mirror.is_empty() else mirror):
			break
		request = HTTPRequest.new()
		request.use_threads = true
		request.accept_gzip = false
		request.max_redirects = 0
		request.body_size_limit = limit
		request.timeout = left
		request.download_file = destination
		add_child(request)
		if request.request(url) != OK:
			request.queue_free()
			request = null
			return []
		var answer: Array = await request.request_completed
		request.queue_free()
		request = null
		if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200:
			return answer[3] if destination.is_empty() else PackedByteArray([1])
		if answer[0] != HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED:
			break
		url = redirect(url, answer[2])
	return []


static func redirect(url: String, headers: PackedStringArray) -> String:
	for header in headers:
		if header.get_slice(":", 0).to_lower() != "location":
			continue
		var target := header.substr(header.find(":") + 1).strip_edges()
		if target.begins_with("//"):
			return url.get_slice(":", 0) + ":" + target
		if target.begins_with("/"):
			return url.get_slice("/", 0) + "//" + url.get_slice("/", 2) + target
		return target
	return ""


static func valid_game(data: Variant) -> bool:
	return valid_launcher(data) and data.get("engine") is String and not data.engine.is_empty() \
		and data.get("date") is String and data.get("notes") is String \
		and whole_number(data.get("net"), 0, 2147483647) and asset_ok(data.get("pck"))


static func valid_launcher(data: Variant) -> bool:
	return data is Dictionary and valid_version(data.get("version")) \
		and asset_ok(data.get("linux")) and asset_ok(data.get("windows")) \
		and (not data.has("macos") or asset_ok(data.macos))


static func asset_ok(asset: Variant) -> bool:
	return asset is Dictionary and plain_name(asset.get("name")) 		and whole_number(asset.get("size"), 1, MAX_FILE) and asset.get("sha256") is String 		and asset.sha256.length() == 64 and asset.sha256.to_lower().lstrip("0123456789abcdef").is_empty()


static func whole_number(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and floor(value) == value


static func plain_name(name: Variant) -> bool:
	return name is String and not name.contains("..") 		and RegEx.create_from_string("\\A[A-Za-z0-9][A-Za-z0-9_.-]{0,199}\\z").search(name) != null


static func valid_version(version: Variant) -> bool:
	return version is String and version.length() <= 80 		and RegEx.create_from_string("\\A(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\z").search(version) != null


static func newer(a: String, b: String) -> bool:
	var left := a.split(".")
	var right := b.split(".")
	for i in 3:
		if left[i].length() != right[i].length():
			return left[i].length() > right[i].length()
		if left[i] != right[i]:
			return left[i] > right[i]
	return false


static func right_size(path: String, size: int) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	return file != null and size > 0 and file.get_length() == size


static func matches(path: String, asset: Dictionary) -> bool:
	return right_size(path, int(asset.size)) and FileAccess.get_sha256(path) == asset.sha256.to_lower()


static func parse(body: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(body) == OK else null


static func read_json(path: String, limit := MAX_LIST) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > limit:
		return {}
	var data: Variant = parse(file.get_as_text())
	return data if data is Dictionary else {}


static func write_json(path: String, data: Dictionary) -> bool:
	var temporary := path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	var wrote := file.store_string(JSON.stringify(data) + "\n")
	file.close()
	if wrote and DirAccess.rename_absolute(temporary, path) == OK:
		return true
	DirAccess.remove_absolute(temporary)
	return false
