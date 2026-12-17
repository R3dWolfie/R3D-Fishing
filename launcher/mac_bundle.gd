class_name LauncherMacBundle

const CONTENTS := "Contents"
const EXECUTABLES := "Contents/MacOS"
const RESOURCES := "Contents/Resources"
const GAME_ID := "com.r3dwolfie.r3dfishing"


static func app_name(title: String) -> String:
	return title + ".app"


static func program_name(title: String) -> String:
	return app_name(title).path_join(EXECUTABLES).path_join(title)


static func pack_name(title: String) -> String:
	return app_name(title).path_join(RESOURCES).path_join(title + ".pck")


static func source_app() -> String:
	return OS.get_executable_path().get_base_dir().get_base_dir().get_base_dir()


static func copy(source: String, destination: String) -> bool:
	var output: Array = []
	return OS.execute("/usr/bin/ditto", ["--noqtn", source, destination], output, true) == 0


static func make_game(download: String, folder: String, title: String, version: String) -> bool:
	var app := folder.path_join(app_name(title))
	var executable := OS.get_executable_path()
	var original := executable.get_file()
	var contents := app.path_join(CONTENTS)
	if DirAccess.make_dir_absolute(app) != OK or not copy(source_app().path_join(CONTENTS), contents):
		return false
	var signature := contents.path_join("_CodeSignature")
	if not discard(signature):
		return false
	var resources := app.path_join(RESOURCES)
	var program := folder.path_join(program_name(title))
	if DirAccess.remove_absolute(resources.path_join(original + ".pck")) != OK \
			or DirAccess.rename_absolute(app.path_join(EXECUTABLES).path_join(original), program) != OK \
			or FileAccess.set_unix_permissions(program, 493) != OK \
			or DirAccess.rename_absolute(download, folder.path_join(pack_name(title))) != OK:
		return false
	# The game and launcher use the same icon artwork.
	var icon := "game.icns"
	if DirAccess.rename_absolute(resources.path_join("icon.icns"), resources.path_join(icon)) != OK:
		return false
	var fields := {
		"CFBundleExecutable": title, "CFBundleName": title, "CFBundleDisplayName": title,
		"CFBundleIdentifier": GAME_ID, "CFBundleVersion": version,
		"CFBundleShortVersionString": version, "CFBundleIconFile": icon
	}
	if not edit_plist(contents.path_join("Info.plist"), fields):
		return false
	var output: Array = []
	if OS.execute("/usr/bin/codesign", ["--force", "--sign", "-", app], output, true) != 0:
		print("Could not sign the game app again. Keeping the original executable.")
		return discard(signature) and DirAccess.copy_absolute(executable, program, 493) == OK
	return true


static func edit_plist(path: String, fields: Dictionary) -> bool:
	var plist := FileAccess.get_file_as_string(path)
	if plist.rfind("</dict>") < 0:
		return false
	for key: String in fields:
		var marker := "<key>%s</key>" % key
		var replacement := marker + "\n\t<string>%s</string>" % str(fields[key]).xml_escape()
		var at := plist.find(marker)
		if at < 0:
			plist = plist.insert(plist.rfind("</dict>"), "\t" + replacement + "\n")
			continue
		var value := plist.find("<string>", at + marker.length())
		var close := plist.find("</string>", value)
		if value < 0 or close < 0 or not plist.substr(at + marker.length(), value - at - marker.length()).strip_edges().is_empty():
			return false
		plist = plist.substr(0, at) + replacement + plist.substr(close + "</string>".length())
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_string(plist)


static func unpack(download: String, folder: String, title: String) -> bool:
	var zip := ZIPReader.new()
	if zip.open(download) != OK:
		return false
	var names := zip.get_files()
	zip.close()
	for path: String in names:
		if not path.begins_with(app_name(title) + "/") \
				or path.contains("\\") or path.contains("//") \
				or "." in path.split("/") or ".." in path.split("/"):
			return false
	if program_name(title) not in names or pack_name(title) not in names:
		return false
	# The signed catalog authenticates the archive. ditto retains links and modes.
	var output: Array = []
	return OS.execute("/usr/bin/ditto", ["-x", "-k", download, LauncherLibrary.absolute(folder)], output, true) == 0


static func plain_path(folder: String, path: String) -> bool:
	var dir := DirAccess.open(folder)
	if dir == null:
		return false
	var parts := path.get_base_dir().split("/", false)
	for part: String in parts:
		if dir.is_link(part) or dir.change_dir(part) != OK:
			return false
	return not dir.is_link(path.get_file())


static func tree(folder: String, hashes := false) -> Dictionary:
	var items := {}
	var dir := DirAccess.open(folder)
	if dir == null:
		return items
	dir.include_hidden = true
	for name: String in dir.get_files() + dir.get_directories():
		var path := folder.path_join(name)
		if dir.is_link(name):
			items[name] = "link:" + dir.read_link(name)
		elif dir.dir_exists(name):
			items[name] = tree(path, hashes)
		else:
			items[name] = FileAccess.get_sha256(path) if hashes else "file"
	return items


static func matches_tree(folder: String, items: Dictionary, hashes := false) -> bool:
	var dir := DirAccess.open(folder)
	if dir == null:
		return false
	for name: String in items:
		if name.is_empty() or name in [".", ".."] or name.contains("/") or name.contains("\\") or name.contains(":"):
			return false
		var path := folder.path_join(name)
		var entry: Variant = items[name]
		if dir.is_link(name):
			if entry is not String or entry != "link:" + dir.read_link(name):
				return false
		elif dir.dir_exists(name):
			if entry is not Dictionary or not matches_tree(path, entry, hashes):
				return false
		elif dir.file_exists(name):
			var expected := FileAccess.get_sha256(path) if hashes else "file"
			if entry is not String or expected.is_empty() or entry != expected:
				return false
	return true


static func erase_tree(folder: String, items: Dictionary) -> bool:
	var dir := DirAccess.open(folder)
	if dir == null:
		return false
	for name: String in items:
		if dir.is_link(name) or dir.file_exists(name):
			if dir.remove(name) != OK:
				return false
		elif dir.dir_exists(name) and not erase_tree(folder.path_join(name), items[name]):
			return false
	# Extra files keep their containing folders.
	DirAccess.remove_absolute(folder)
	return true


static func discard(folder: String) -> bool:
	var parent := DirAccess.open(folder.get_base_dir())
	if parent != null and parent.is_link(folder.get_file()):
		return parent.remove(folder.get_file()) == OK
	if not DirAccess.dir_exists_absolute(folder):
		return true
	return erase_tree(folder, tree(folder)) and not DirAccess.dir_exists_absolute(folder)
