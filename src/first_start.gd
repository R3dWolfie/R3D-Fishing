extends CanvasLayer
## Only on a Mac, and only the first time a version starts: the Mac then turns everything that gets
## drawn into code for its own graphics chip, which takes a minute or two and can't be done before. The
## window can't move meanwhile, so it says what's going on. Every other start goes right through.

const MARK := "user://pictures_ready"


func _ready() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version"))
	var known := FileAccess.get_file_as_string(MARK) == version if FileAccess.file_exists(MARK) else false
	if known or DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file.call_deferred("res://main.tscn")
		return
	layer = 120
	var back := ColorRect.new()
	back.color = Color("0b2238")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var words := Label.new()
	words.text = "Getting ready\n\nYour Mac has to prepare all the pictures once.\nThat takes a minute or two, and only the first time.\nIt may say the game isn't responding. Just leave it be."
	words.add_theme_font_override("font", load("res://assets/fonts/Jersey15.ttf"))
	words.add_theme_font_size_override("font_size", 34)
	words.add_theme_color_override("font_color", Color("e8fbff"))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(words)
	for i in 4:
		await get_tree().process_frame                  # it has to be on the screen before all stands still
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	tree.current_scene = null
	tree.change_scene_to_file("res://main.tscn")
	while tree.current_scene == null:
		await tree.process_frame
	for i in 4:
		await tree.process_frame
	var f := FileAccess.open(MARK, FileAccess.WRITE)
	if f != null:
		f.store_string(version)
	queue_free()
