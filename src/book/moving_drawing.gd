class_name MovingDrawing
extends Control
## The one drawing in the book that isn't still. A click on it, and it moves, as big as the window. Any
## key ends it. Its files aren't kept with the code (assets/film): without them there's no such drawing.

const DEED := "a1"
const FILM := "res://assets/film/a1.ogv"
const STILL := "res://assets/film/a1.webp"
const WORDS := "Something big"

static var on := false            # the game's own music waits

var _film := VideoStreamPlayer.new()
var _dark := ColorRect.new()
var _since := 0.0
var _going := false


static func there() -> bool:
	return ResourceLoader.exists(FILM) and ResourceLoader.exists(STILL)


## Whoever was there finds it in the book the next morning.
static func met() -> void:
	if Save.tally.get(DEED, 0.0) < 1.0:
		Save.tally_most(DEED, 1.0)


## Is it time? Then it's taped in, and its number comes back, or 0.
static func morning() -> int:
	if float(Save.tally.get(DEED, 0.0)) != 1.0 or Clock.sun() < 0.12 or not there():
		return 0
	var paper: Texture2D = load(STILL)
	var id := Album.add(paper.get_image(), WORDS, {"deed": DEED, "named": true})
	if id > 0:
		Save.tally_most(DEED, 2.0)
	return id


static func play(over: Control) -> MovingDrawing:
	var layer := CanvasLayer.new()
	layer.layer = 60
	var it := MovingDrawing.new()
	layer.add_child(it)
	over.add_child(layer)
	return it


func _ready() -> void:
	on = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dark.color = Color.BLACK
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)
	var middle := AspectRatioContainer.new()
	middle.ratio = 16.0 / 9.0
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	_film.stream = load(FILM)
	_film.expand = true
	_film.bus = "Music"
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film.finished.connect(_end)
	middle.add_child(_film)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)
	_quiet(true)
	_film.play()


func _exit_tree() -> void:
	on = false
	_quiet(false)


## The sea and the birds outside would be heard all through it.
func _quiet(hush: bool) -> void:
	var bus := AudioServer.get_bus_index("Nature")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, hush)


func _process(delta: float) -> void:
	_since += delta


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventJoypadMotion:
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo() and _since > 0.5:
		_end()


func _end() -> void:
	if _going:
		return
	_going = true
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_property(_film, "volume_db", -50.0, 0.5)
	tween.chain().tween_callback(get_parent().queue_free)
