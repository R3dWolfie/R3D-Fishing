class_name RoomHands
extends Node

const PAGES := ["Wallpaper", "Floors", "Ceilings"]
var hands: Hands
var page := "Wallpaper"
var palette_slot := -1
var brush_trim := false
var _ghost := MeshInstance3D.new()
var _wait := 0.0


func _ready() -> void:
	_ghost.material_override = RoomSurfaces.material()
	_ghost.top_level = true
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.hide()
	add_child(_ghost)


func tick(delta: float) -> void:
	_wait -= delta
	_ghost.hide()


static func chosen(list: int) -> int:
	var saved: Variant = Save.room_finishes.get(str(list))
	if saved is int or saved is float:
		var finish := int(saved)
		if RoomFinishes.valid(finish, list == 1):
			return finish
	var pattern := [0, 16, 7][list] as int
	return RoomFinishes.pack(pattern, RoomFinishes.PALETTES[pattern])


static func choose(list: int, finish: int) -> void:
	Save.room_finishes[str(list)] = finish
	Save.touch()


func roller(p: Base.Piece, hit: Dictionary) -> void:
	var player := hands.player
	var side := RoomFinishes.face(p, hit, player.eye()) if p != null else -1
	var okay := p != null and RoomFinishes.supported(p, side)
	var list := 0
	if okay and p.kind not in RoomFinishes.WALLS:
		list = 1 if side == 0 else 2
	if Controls.tapped("pick_piece"):
		if okay:
			page = PAGES[list]
		palette_slot = -1
		hands.wants_panel.emit("paper", 0)
		return
	var rolls := Save.count("paper_roll")
	hands.prompt = "Aim at a wall, floor or ceiling" if not okay else "%s   %d rolls" % [PAGES[list], rolls]
	if not okay:
		return
	var before := RoomFinishes.on_face(p, side)
	var finish := chosen(list)
	if finish != before.x:
		_preview(p, side, finish)
	var removing := Controls.tapped("take_down")
	if not removing and (not Controls.held("reel") or before.x == finish or _wait > 0.0):
		return
	if removing and (before.x == 0 or not Save.room_for(RoomFinishes.ROLL)):
		if before.x != 0:
			hands._say("Your pack is full")
		return
	if not removing and rolls == 0:
		if Controls.tapped("reel"):
			hands._say("Out of paper rolls")
		return
	_wait = 0.26
	var why := player.world.base.room_requests.send(player.world.base, p.id, "paper_finish",
		{"side": side, "finish": 0 if removing else finish, "before": before, "point": hit.position},
		{} if removing else RoomFinishes.ROLL)
	if not why.is_empty():
		hands._say(why)
	else:
		player.swing()
		Sfx.play("brush", -8.0, 0.83 if removing else 1.05)


func _preview(p: Base.Piece, side: int, finish: int) -> void:
	var base := hands.player.world.base
	_ghost.mesh = RoomSurfaces.mesh(p.kind, side, p.parts.get("paper_shape", 0))
	var pose := RoomSurfaces.pose(p)
	var axis := Vector3.BACK if p.kind in RoomFinishes.WALLS else Vector3.DOWN
	pose.origin += pose.basis * axis * (0.004 if side == 1 else -0.004)
	_ghost.global_transform = base.global_transform * pose
	_ghost.set_instance_shader_parameter("paper_preview", RoomFinishes.shader_data(finish, -1, RoomSurfaces.edges(base, p, side, finish)))
	_ghost.show()


func brush(p: Base.Piece, hit: Dictionary, color: int) -> bool:
	var trim := brush_trim
	if trim and not RoomFinishes.has_trim(p.kind):
		hands.prompt = "This piece has no trim"
		return false
	var before: int = p.data.get("paint_trim" if trim else "paint", -1)
	if before == color:
		return false
	var base := hands.player.world.base
	var cost := {Items.FLOWERS[color]: 1} if color >= 0 else {}
	var why := base.room_requests.send(base, p.id, "paint",
		{"color": color, "side": int(trim), "before": before, "point": hit.position}, cost)
	if why.is_empty():
		hands.player.swing()
		Sfx.play("brush", -8.0, 0.99)
	else:
		hands._say(why)
	return true


func use(p: Base.Piece, hit: Dictionary, action: String) -> void:
	var base := hands.player.world.base
	var why := base.room_requests.send(base, p.id, action, {"point": hit.position}, {})
	if not why.is_empty():
		hands._say(why)
