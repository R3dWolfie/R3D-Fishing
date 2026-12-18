class_name LauncherPrograms

const FOLDER := "r3d-fishing"
const RECEIPT := "programs.json"
const MAC_RECEIPT := "user://programs.json"
const ICON := "res://icon.svg"

static var removing := false
## Why the last add or remove failed, in words for the launcher's note.
static var error := ""


static func supported() -> bool:
	return OS.has_feature("template") and OS.get_name() in ["Linux", "Windows", "macOS"]


static func added() -> bool:
	var folder := install_folder()
	var parent := DirAccess.open(folder.get_base_dir())
	var dir := DirAccess.open(folder)
	if OS.get_name() == "macOS":
		return parent != null and not parent.is_link(folder.get_file()) and dir != null \
			and not DirAccess.open("user://").is_link(MAC_RECEIPT.get_file()) \
			and LauncherCatalog.read_json(MAC_RECEIPT).get("owner") == LauncherLibrary.LAUNCHER
	return parent != null and not parent.is_link(FOLDER) and dir != null and not dir.is_link(RECEIPT) \
		and LauncherCatalog.read_json(folder.path_join(RECEIPT)).get("owner") == LauncherLibrary.LAUNCHER


static func install_folder() -> String:
	if OS.get_name() == "macOS":
		return OS.get_environment("HOME").path_join("Applications").path_join(
			LauncherMacBundle.app_name(LauncherLibrary.LAUNCHER))
	var data := OS.get_data_dir() if OS.get_name() == "Windows" else OS.get_environment("HOME").path_join(".local/share")
	return data.path_join(FOLDER).replace("\\", "/").simplify_path()


static func shortcut_path() -> String:
	if OS.get_name() == "Linux":
		return install_folder().get_base_dir().path_join("applications/r3d-fishing.desktop")
	var output: Array = []
	if not powershell("[Console]::WriteLine([Environment]::GetFolderPath('Programs'))", output) or output.is_empty():
		error = "Could not find your Start menu folder. " + error
		return ""
	var folder := str(output[0]).strip_edges().replace("\\", "/")
	if not folder.is_absolute_path():
		error = "Could not find your Start menu folder."
		return ""
	return folder.path_join("R3D Fishing.lnk")


static func files() -> PackedStringArray:
	return [LauncherLibrary.program_name(LauncherLibrary.LAUNCHER), LauncherLibrary.LAUNCHER + ".pck",
		"r3d-fishing.ico" if OS.get_name() == "Windows" else "r3d-fishing.svg"]


static func add() -> bool:
	error = ""
	var folder := install_folder()
	if OS.get_name() == "macOS":
		return add_mac(folder) or fail("Could not copy the launcher to your Applications folder.")
	if not folder.is_absolute_path():
		return fail("Could not find your user data folder.")
	var shortcut := shortcut_path()
	if shortcut.is_empty():
		return fail(error)
	if occupied(shortcut):
		return fail("Something named %s is already in your programs." % shortcut.get_file())
	if DirAccess.make_dir_recursive_absolute(folder.get_base_dir()) != OK:
		return fail("Could not make the folder %s." % folder.get_base_dir())
	if occupied(folder) and not clear_leftover(folder, shortcut.get_file()):
		return fail("%s is already there. Remove it and try again." % folder)
	if DirAccess.make_dir_absolute(folder) != OK:
		return fail("Could not make the folder %s." % folder)
	var names := files()
	var source := OS.get_executable_path()
	var staged := folder.path_join(shortcut.get_file())
	var problem := ""
	if not install_files(folder, names, source):
		problem = "Could not copy the launcher into %s." % folder
	if problem.is_empty() and not make_shortcut(staged, folder.path_join(names[0]), folder.path_join(names[2])):
		problem = "Could not make the shortcut. " + error
	if problem.is_empty():
		var hashes := {}
		for file: String in names:
			hashes[file] = FileAccess.get_sha256(folder.path_join(file))
		if not LauncherCatalog.write_json(folder.path_join(RECEIPT), {"owner": LauncherLibrary.LAUNCHER,
				"files": hashes, "shortcut": shortcut, "hash": FileAccess.get_sha256(staged)}):
			problem = "Could not save %s." % folder.path_join(RECEIPT)
	if problem.is_empty() and (DirAccess.make_dir_recursive_absolute(shortcut.get_base_dir()) != OK
			or not publish(staged, shortcut)):
		problem = "Could not put the shortcut in %s. %s" % [shortcut.get_base_dir(), error]
	DirAccess.remove_absolute(staged)
	if not problem.is_empty():
		for file: String in names:
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder.path_join(RECEIPT))
		DirAccess.remove_absolute(folder)
		return fail(problem.strip_edges())
	return true


static func fail(message: String) -> bool:
	error = message
	push_error("Launcher programs: " + message)
	return false


## A try that stopped part way can leave the folder behind. Clear it only when it holds nothing but the launcher's
## own files, so a later try can start over.
static func clear_leftover(folder: String, staged: String) -> bool:
	var parent := DirAccess.open(folder.get_base_dir())
	var dir := DirAccess.open(folder)
	if added() or parent == null or parent.is_link(folder.get_file()) or dir == null:
		return false
	dir.include_hidden = true
	var ours := Array(files()) + [RECEIPT, staged]
	if not dir.get_directories().is_empty():
		return false
	for file: String in dir.get_files():
		if file not in ours or dir.is_link(file):
			return false
	for file: String in dir.get_files():
		if dir.remove(file) != OK:
			return false
	return DirAccess.remove_absolute(folder) == OK


static func add_mac(app: String) -> bool:
	var applications := app.get_base_dir()
	var home := DirAccess.open(applications.get_base_dir())
	if not app.is_absolute_path() or home == null or home.is_link(applications.get_file()) \
			or DirAccess.open("user://").is_link(MAC_RECEIPT.get_file()) \
			or DirAccess.make_dir_recursive_absolute(applications) != OK or occupied(app) \
			or DirAccess.make_dir_absolute(app) != OK:
		return false
	if LauncherMacBundle.copy(LauncherMacBundle.source_app().path_join(LauncherMacBundle.CONTENTS),
			app.path_join(LauncherMacBundle.CONTENTS)) \
			and LauncherCatalog.write_json(MAC_RECEIPT, {"owner": LauncherLibrary.LAUNCHER,
				"files": LauncherMacBundle.tree(app, true)}):
		return true
	LauncherMacBundle.discard(app)
	return false


static func install_files(folder: String, names: PackedStringArray, source: String) -> bool:
	if DirAccess.copy_absolute(source, folder.path_join(names[0]), 493) != OK:
		return false
	if DirAccess.copy_absolute(source.get_basename() + ".pck", folder.path_join(names[1]), 420) != OK:
		return false
	var svg := FileAccess.get_file_as_bytes(ICON)
	var icon := FileAccess.open(folder.path_join(names[2]), FileAccess.WRITE)
	if icon == null or svg.is_empty():
		return false
	if OS.get_name() == "Linux":
		return icon.store_buffer(svg)
	# A shortcut uses a PNG inside an ICO file.
	var image := Image.new()
	if image.load_svg_from_buffer(svg, 48.0 / 256.0) != OK:
		return false
	var png := image.save_png_to_buffer()
	icon.store_buffer(PackedByteArray([0, 0, 1, 0, 1, 0, 48, 48, 0, 0, 1, 0, 32, 0]))
	icon.store_32(png.size())
	icon.store_32(22)
	return icon.store_buffer(png)


static func make_shortcut(path: String, program: String, icon: String) -> bool:
	if OS.get_name() == "Windows":
		var output: Array = []
		return powershell("$shell=New-Object -ComObject WScript.Shell; $link=$shell.CreateShortcut(%s); " % ps_quote(path.replace("/", "\\"))
			+ "$link.TargetPath=%s; $link.WorkingDirectory=%s; $link.IconLocation=%s; $link.Save()" % [
				ps_quote(program.replace("/", "\\")), ps_quote(program.get_base_dir().replace("/", "\\")),
				ps_quote(icon.replace("/", "\\") + ",0")], output)
	var entry := FileAccess.open(path, FileAccess.WRITE)
	if entry == null:
		return false
	var exec_path := program.replace("\\", "\\\\").replace("\"", "\\\"").replace("$", "\\$").replace("`", "\\`").replace("%", "%%")
	return entry.store_string("[Desktop Entry]\nType=Application\nName=R3D Fishing Launcher\nExec=\"%s\"\nIcon=%s\nTerminal=false\nCategories=Game;\n" % [
		desktop_value(exec_path), desktop_value(icon)])


static func desktop_value(value: String) -> String:
	return value.replace("\\", "\\\\").replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t")


static func publish(staged: String, shortcut: String) -> bool:
	if OS.get_name() == "Linux":
		# A link creates the entry only if the name is still free.
		return OS.execute("ln", ["-T", "--", staged, shortcut]) == 0
	var output: Array = []
	return powershell("[IO.File]::Move(%s,%s)" % [ps_quote(staged), ps_quote(shortcut)], output)


static func remove() -> bool:
	error = ""
	if not added():
		return fail("The launcher is not in your programs.")
	var folder := install_folder()
	if OS.get_name() == "macOS":
		var items: Variant = LauncherCatalog.read_json(MAC_RECEIPT).get("files")
		return items is Dictionary and LauncherMacBundle.matches_tree(folder, items, true) \
			and LauncherMacBundle.erase_tree(folder, items) and DirAccess.remove_absolute(MAC_RECEIPT) == OK
	var receipt := LauncherCatalog.read_json(folder.path_join(RECEIPT))
	var shortcut := shortcut_path()
	if shortcut.is_empty():
		return fail(error)
	if shortcut != receipt.get("shortcut") or receipt.get("files") is not Dictionary:
		return fail("%s does not match this launcher's shortcut." % folder.path_join(RECEIPT))
	var paths := {shortcut: receipt.get("hash", "")}
	for file: String in files():
		paths[folder.path_join(file)] = receipt.files.get(file, "")
	for path: String in paths:
		var dir := DirAccess.open(path.get_base_dir())
		if dir != null and dir.is_link(path.get_file()):
			return fail("%s is a link, so it was left alone." % path)
		if occupied(path) and (str(paths[path]).length() != 64 or FileAccess.get_sha256(path) != paths[path]):
			return fail("%s changed since it was added, so it was left alone." % path)
	if OS.get_name() == "Windows" and LauncherLibrary.absolute(OS.get_executable_path().get_base_dir()).nocasecmp_to(folder) == 0:
		if occupied(shortcut) and DirAccess.remove_absolute(shortcut) != OK:
			return fail("Could not delete %s." % shortcut)
		paths.erase(shortcut)
		return remove_after_exit(folder, paths) or fail("Could not start PowerShell to finish removing it after the launcher closes.")
	for path: String in paths:
		if occupied(path) and DirAccess.remove_absolute(path) != OK:
			return fail("Could not delete %s." % path)
	if DirAccess.remove_absolute(folder.path_join(RECEIPT)) != OK:
		return fail("Could not delete %s." % folder.path_join(RECEIPT))
	# Leave anything someone added to the folder.
	DirAccess.remove_absolute(folder)
	return true


static func remove_after_exit(folder: String, paths: Dictionary) -> bool:
	# Windows keeps the running executable open. Remove it once the launcher closes.
	var receipt := folder.path_join(RECEIPT)
	paths[receipt] = FileAccess.get_sha256(receipt)
	var entries := PackedStringArray()
	for path: String in paths:
		entries.append("%s=%s" % [ps_quote(path), ps_quote(paths[path])])
	var code := "$files=@{%s}; Wait-Process -Id %d -ErrorAction SilentlyContinue; " % [
		";".join(entries), OS.get_process_id()]
	code += "foreach($f in $files.Keys){if(Test-Path -LiteralPath $f){"
	code += "if((Get-Item -LiteralPath $f -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){exit 1}; "
	code += "if((Get-FileHash -LiteralPath $f).Hash -ne $files[$f]){exit 1}}}; "
	code += "foreach($f in $files.Keys){[IO.File]::Delete($f)}; "
	code += "try{[IO.Directory]::Delete(%s)}catch{}" % ps_quote(folder)
	removing = OS.create_process("powershell.exe", ps_args(code)) > 0
	return removing


static func occupied(path: String) -> bool:
	var dir := DirAccess.open(path.get_base_dir())
	return dir != null and (dir.file_exists(path.get_file()) or dir.dir_exists(path.get_file()) or dir.is_link(path.get_file()))


static func ps_quote(value: String) -> String:
	return "'" + value.replace("'", "''") + "'"


static func powershell(code: String, output: Array) -> bool:
	var code_out := OS.execute("powershell.exe", ps_args(code), output, true)
	if code_out == 0:
		return true
	var said := str(output[0]).strip_edges().get_slice("\n", 0) if not output.is_empty() else ""
	if code_out < 0:
		error = "PowerShell did not start." if LauncherProcesses.can_start_programs() \
			else "This computer is not letting the launcher start other programs."
	else:
		error = "PowerShell failed" + (": " + said if not said.is_empty() else ".")
	push_error("Launcher PowerShell exit %d: %s" % [code_out, str(output[0]).strip_edges() if not output.is_empty() else ""])
	return false


static func ps_args(code: String) -> PackedStringArray:
	return ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-Command",
		"$ErrorActionPreference='Stop'; [Console]::OutputEncoding=[Text.Encoding]::UTF8; " + code]
