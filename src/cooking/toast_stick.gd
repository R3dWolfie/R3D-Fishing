class_name ToastStick
extends Node3D
## A stick with a marshmallow on the end, from a paw to over the flames. It lives in world space.

var _shaft := MeshInstance3D.new()
var _handle := MeshInstance3D.new()
var _mallow := MeshInstance3D.new()
var _flame := MeshInstance3D.new()
var _sizzle := 0.0
var _food := Smores.RAW


func _ready() -> void:
	top_level = true
	var paint := Scenery.material()
	for part: MeshInstance3D in [_shaft, _handle, _mallow, _flame]:
		part.material_override = paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	_shaft.mesh = SmoresLooks.shaft()
	_handle.mesh = SmoresLooks.handle()
	_mallow.mesh = SmoresLooks.stuck()
	_flame.mesh = SmoresLooks.flame()
	_flame.hide()
	hide()


## What's on the end of it.
func hang(item: String) -> void:
	if item == _food or not Toasting.raw(item):
		return
	_food = item
	_mallow.mesh = SmoresLooks.stuck() if item == Smores.RAW else SeaFarmLooks.on_stick()
	_mallow.set_instance_shader_parameter("paint", Color(1, 1, 1, 0))


## From the paw at `from` to the marshmallow at `to`. `size` shrinks it as it's eaten.
func aim(from: Vector3, to: Vector3, seconds: float, size := 1.0, sound := false, delta := 0.0) -> void:
	var along := to - from
	if along.length_squared() < 0.0004:
		along = Vector3.FORWARD * 0.02
	show()
	var up := Vector3.UP if absf(along.normalized().y) < 0.97 else Vector3.BACK
	global_transform = Transform3D(Basis.looking_at(along, up), from)
	_shaft.scale = Vector3(1, 1, along.length() + 0.05)
	_mallow.position = Vector3(0, 0, -along.length())
	_mallow.scale = Vector3.ONE * maxf(size, 0.001)
	_mallow.visible = size > 0.02
	if _food == Smores.RAW:
		var c := Smores.tint(seconds)
		_mallow.set_instance_shader_parameter("paint", Color(c.r, c.g, c.b, 1.0))
	var burning := _food == Smores.RAW and seconds >= Smores.BLACK and size > 0.6
	_flame.visible = burning
	if burning:
		# The flame stands up whichever way the stick points, and flickers.
		var flicker := 0.8 + 0.25 * sin(Clock.now * 23.0) + 0.12 * sin(Clock.now * 37.0)
		_flame.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, flicker, 1.0)), to + Vector3.UP * 0.04)
	if sound and size > 0.6:
		_sizzle -= delta
		if _sizzle <= 0.0:
			_sizzle = 1.1 + randf() * 0.4
			Sfx.play_at("kitchen_sizzle", to, -19.0 + minf(seconds, 6.0), 1.35 if seconds < Smores.BLACK else 0.95, 9.0)
