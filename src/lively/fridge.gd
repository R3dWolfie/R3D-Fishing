class_name BigFridge
extends Node3D
## A tall fridge with a glass door. It's an icebox with three times the room, and everything in it can
## be seen. While it's cold, fish somebody caught today still counts as today's tomorrow. Without
## sparks it's a cupboard: nothing in it is lost.
##   data.items, data.slots   as in any chest.  data.chill  it has its sparks

const SHELVES := [0.36, 0.76, 1.13, 1.47]     # what stands on them stands here
const ACROSS := 6
const OPENS := 1.5

var lively: Lively
var cafe: Cafe


static func is_one(kind: String) -> bool:
	return kind == LivelyData.FRIDGE


## The icebox or a fridge: where a kitchen's food is at home.
static func is_icebox(kind: String) -> bool:
	return kind == CafeData.ICEBOX or kind == LivelyData.FRIDGE


# ------------------------------------------------------------------ on the host

func advance(p: Base.Piece) -> bool:
	var on := lively.sparks(p, true)
	if on == bool(p.data.get("chill", false)):
		return lively.changed(p)
	p.data["chill"] = on
	return true


## How many fish of a kind lie cold, whole or cleaned.
func keeps(kind: String) -> int:
	var n := 0
	var item := "catch:" + kind
	for p: Base.Piece in lively.pieces(LivelyData.FRIDGE):
		if p.data.get("chill", false):
			var items: Dictionary = p.data.get("items", {})
			n += int(items.get(item, 0)) + int(items.get(Cookbook.chopped(item), 0))
	return n


# ------------------------------------------------------------------ paws

func hands(h: Hands, p: Base.Piece) -> void:
	cafe.hands._icebox(h, p)
	if not p.data.get("chill", false):
		h.prompt = h.prompt.get_slice("  ·  ", 0).get_slice("\n", 0) + "  ·  only a cupboard without sparks"


# ------------------------------------------------------------------ how it looks

func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var base := cafe.world.base
	base._mesh(root, LivelyLooks.cached("fridge_body", FridgeLooks.body))
	var lamp := base._mesh(root, LivelyLooks.cached("fridge_lamp", FridgeLooks.lamp), LivelyLooks.lamps())
	var food := Node3D.new()
	root.add_child(food)
	var door := Node3D.new()
	door.position = FridgeLooks.HINGE
	root.add_child(door)
	var frame := base._mesh(door, LivelyLooks.cached("fridge_door", FridgeLooks.door))
	frame.position = -FridgeLooks.HINGE
	var pane := base._mesh(door, LivelyLooks.cached("fridge_glass", FridgeLooks.glass), LivelyLooks.glass())
	pane.position = -FridgeLooks.HINGE
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var snail := base._mesh(door, LivelyLooks.cached("fridge_snail", FridgeLooks.snail))
	p.parts.merge({"lamp": lamp, "food": food, "door": door, "snail": snail, "light": base._glow(root, Vector3(0, 1.10, 0.48), Color("e9f7ff"), 1.7, 0.0), "opened": -9.0, "open": 0.0}, true)
	base._block(body, Vector3(0, 1.03, 0), Vector3(1.20, 2.04, 0.80))


func dress(p: Base.Piece, was: Dictionary) -> void:
	if not p.parts.has("food") or Net.dedicated:
		return
	var items: Dictionary = p.data.get("items", {})
	if not was.is_empty() and was.get("items", {}) != items:
		if Clock.now - float(p.parts.opened) > OPENS:
			Sfx.play_at("fit_click", p.pos + Vector3.UP * 1.2, -15.0, 0.8, 12.0)
		p.parts["opened"] = Clock.now
	var list := show_list(items)
	if p.parts.get("shown") == list:
		return
	p.parts["shown"] = list
	var root: Node3D = p.parts.food
	for old: Node in root.get_children():
		root.remove_child(old)
		old.queue_free()
	for i in list.size():
		var mesh := Items.mesh_of(list[i])
		if mesh == null:
			continue
		var holder := Node3D.new()
		holder.position = Vector3(-0.425 + 0.17 * (i % ACROSS), SHELVES[SHELVES.size() - 1 - i / ACROSS], 0.02 + 0.05 * (i % 2))
		holder.rotation.y = 0.35 * sin(i * 2.7)
		root.add_child(holder)
		var m := cafe.view._drawn(holder, mesh)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		CafeView._fit_mesh(m, 0.158)
		m.position.y = -mesh.get_aabb().position.y * m.scale.y
		Settings.draw_until(m, 18.0)


## What stands on the shelves: one of everything, then more of what there's most of.
static func show_list(items: Dictionary) -> Array:
	var most := SHELVES.size() * ACROSS
	var ids := PackOrder.tidy_order(items).slice(0, most)
	var n := {}
	for id: String in ids:
		n[id] = 1
	var left := most - ids.size()
	while left > 0:
		var best := ""
		for id: String in ids:
			if n[id] < mini(5, int(items[id])) and (best.is_empty() or float(items[id]) / n[id] > float(items[best]) / n[best]):
				best = id
		if best.is_empty():
			break
		n[best] += 1
		left -= 1
	var out: Array = []
	for id: String in ids:
		for i in n[id]:
			out.append(id)
	return out


func view(eye: Vector3, delta: float) -> void:
	for p: Base.Piece in lively.pieces(LivelyData.FRIDGE):
		if p.node == null or not p.parts.has("door") or p.pos.distance_squared_to(eye) > 30.0 ** 2:
			continue
		var ago := Clock.now - float(p.parts.opened)
		var want := 1.0 if ago >= 0.0 and ago < OPENS else 0.0
		var open: float = lerpf(p.parts.open, want, 1.0 - exp(-delta * (7.0 if want > 0.0 else 4.5)))
		if open < 0.02 and p.parts.open >= 0.02 and want == 0.0:
			Sfx.play_at("knock", p.pos + Vector3.UP, -20.0, 0.9, 10.0)
		p.parts["open"] = open
		(p.parts.door as Node3D).rotation.y = -open * 1.45
		var lit: float = move_toward(float(p.parts.get("lit", 0.0)), 1.0 if p.data.get("chill", false) else 0.0, delta * 3.0)
		p.parts["lit"] = lit
		var now := lit * (0.97 + 0.03 * sin(Clock.now * 1.3 + p.id))
		(p.parts.lamp as MeshInstance3D).set_instance_shader_parameter("lit", now * 0.55)
		var light: OmniLight3D = p.parts.light
		light.visible = lit > 0.01
		light.light_energy = 0.22 * now + 0.25 * open * lit
		# A snail lives on the frame. It gets all the way round in a day.
		var spot := FridgeLooks.round_the_frame(Clock.part())
		(p.parts.snail as Node3D).transform = Transform3D(Basis(Vector3.BACK, spot.z), Vector3(spot.x, spot.y, FridgeLooks.DOOR_Z + 0.054) - FridgeLooks.HINGE)
