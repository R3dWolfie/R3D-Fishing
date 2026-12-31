class_name Blueprint
extends Node3D
## A home drawn before it's built. Everybody in the world draws on the same plan (BlueprintPage), it's kept
## with the world, and whoever holds a hammer sees it standing there in blue: a click builds the piece they
## look at, if they have what it takes.

const KIND := "blueprint"
const TOOLS := ["floor", "pod", "big_dome", "glass_tunnel", "wall", "window", "door", "stairs", "roof", "hatch"]
const MOST := 900                    # pieces in one plan
const AT_ONCE := 240                 # and in one message
const SEEN := 52.0                   # how far the ghosts can be seen
const REACH := 8.0
const AGAIN := 0.2                   # seconds between two pieces while the button is held
const BLUE := Color(0.24, 0.70, 1.0)
const PICKED := Color(0.46, 0.88, 1.0)

signal changed

var world: World
var marks := {}                      # slot key -> [kind, way it faces]
var busy := false                    # the hammer looks at one of them
var _drawn := {}                     # kind -> MultiMeshInstance3D
var _pick := MeshInstance3D.new()
var _picked := Vector4i.ZERO
var _stale := true
var _from := Vector3.INF
var _look := 0.0
var _wait := 0.0


func _ready() -> void:
	_pick.material_override = _paint(PICKED, 0.66)
	_pick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pick)
	_pick.hide()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func _paint(tone: Color, strength: float) -> ShaderMaterial:
	var front := ShaderMaterial.new()
	front.shader = preload("res://shaders/ghost_depth.gdshader")
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/ghost.gdshader")
	paint.set_shader_parameter("tone", tone)
	paint.set_shader_parameter("strength", strength)
	paint.render_priority = 1
	front.next_pass = paint
	return front


# ------------------------------------------------------------------ the plan

static func slot_of(kind: String) -> int:
	return {"plane": 0, "volume": 1}.get(Pieces.LIST[kind].slot, 2)


static func cell_of(key: Vector4i) -> Vector3i:
	return Vector3i(key.x, key.y, key.z)


## Which way it faces: an edge by its place, stairs and hatches as they were drawn.
static func way(key: Vector4i, row: Array) -> int:
	return key.w - 2 if key.w >= 2 else int(row[1])


## More pieces and fewer. It's there at once for whoever draws, and for everybody once the host has it.
func ask(add: Dictionary, gone: Array) -> void:
	if add.is_empty() and gone.is_empty():
		return
	_change(add, gone)
	_ask.rpc_id(1, add, gone)


@rpc("any_peer", "reliable", "call_local")
func _ask(add: Dictionary, gone: Array) -> void:
	if not multiplayer.is_server() or not Net.active or add.size() > AT_ONCE or gone.size() > AT_ONCE or not world.players.has(Net.sender()):
		return
	var good := {}
	var bad: Array = []
	for key: Variant in add:
		var why := "no"
		if key is Vector4i and add[key] is Array and add[key].size() == 2 and add[key][0] is String and add[key][1] is int:
			why = why_not(add[key][0], key)
		if why.is_empty() and (marks.size() < MOST or marks.has(key)):
			good[key] = [add[key][0], posmod(add[key][1], 4)]
		elif key is Vector4i:
			bad.append(key)
	_tell.rpc(good, gone.filter(func(k: Variant) -> bool: return k is Vector4i))
	if not bad.is_empty():
		_tell.rpc_id(Net.sender(), {}, bad)


@rpc("authority", "reliable", "call_local")
func _tell(add: Dictionary, gone: Array) -> void:
	_change(add, gone)


@rpc("authority", "reliable")
func _all(rows: Dictionary) -> void:
	marks = rows
	_stale = true
	changed.emit()


func _change(add: Dictionary, gone: Array) -> void:
	for key: Vector4i in gone:
		marks.erase(key)
	for key: Vector4i in add:
		marks[key] = add[key]
	_stale = true
	changed.emit()


func send_to(peer: int) -> void:
	_all.rpc_id(peer, marks)


func save_state() -> Dictionary:
	return marks.duplicate(true)


func load_state(rows: Variant) -> void:
	marks = {}
	if rows is Dictionary:
		for key: Variant in rows:
			if key is Vector4i and rows[key] is Array and rows[key].size() == 2 and rows[key][0] in TOOLS:
				marks[key] = [rows[key][0], int(rows[key][1])]
	_stale = true
	changed.emit()


## Why this can't be drawn here, or "". What it needs to stand on is a matter for the hammer.
func why_not(kind: String, key: Vector4i) -> String:
	if not kind in TOOLS or slot_of(kind) != mini(key.w, 2) or key.w > 3:
		return "That can't be planned"
	if ReefHome.is_room(kind) and key.y > -1:
		return "Glass rooms go under water. Floor down"
	if kind == "floor" and key.y < 0:
		return "Under water it takes rooms. Floor up"
	if world.base.slots.has(key):
		return "Something stands there already"
	return ""


## Host: somebody built it, with the plan or without.
func built(p: Base.Piece) -> void:
	if marks.is_empty() or Pieces.LIST[p.kind].slot == "free":
		return
	var gone: Array = Base.slot_keys(p.kind, p.cell, p.dir).filter(func(k: Vector4i) -> bool: return marks.has(k))
	if not gone.is_empty():
		_tell.rpc({}, gone)


## Everything the rest of the plan takes: item -> how many.
func cost() -> Dictionary:
	var out := {}
	for key: Vector4i in marks:
		var price := Base.price(marks[key][0], key.y)
		for item: String in price:
			out[item] = int(out.get(item, 0)) + int(price[item])
	return out


# ------------------------------------------------------------------ the ghosts

func _process(delta: float) -> void:
	_wait -= delta
	var me := world.me
	var on := not Net.dedicated and Net.active and me != null and me.building() and not me.frozen and not me.asleep and not marks.is_empty() and not Controls.clean
	visible = on
	if not on:
		busy = false
		_pick.hide()
		return
	if not (me.held == "hammer" and me.hands.builder.kind.is_empty()):
		busy = false
		_pick.hide()
	if _stale or _from.distance_to(me.global_position) > 6.0:
		_stale = false
		_from = me.global_position
		_draw_all()


func _draw_all() -> void:
	var by := {}
	for key: Vector4i in marks:
		var kind: String = marks[key][0]
		if Pieces.center(cell_of(key)).distance_to(_from) < SEEN:
			by.get_or_add(kind, []).append(Builder.stand(kind, cell_of(key), way(key, marks[key]), Vector3.ZERO, 0.0))
	for kind: String in _drawn:
		if not by.has(kind):
			(_drawn[kind] as MultiMeshInstance3D).multimesh.instance_count = 0
	for kind: String in by:
		if not _drawn.has(kind):
			var node := MultiMeshInstance3D.new()
			node.multimesh = MultiMesh.new()
			node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			node.multimesh.mesh = Pieces.sample(kind)
			node.material_override = _paint(BLUE, 0.50)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			_drawn[kind] = node
		var many: MultiMesh = _drawn[kind].multimesh
		many.instance_count = by[kind].size()
		for i in by[kind].size():
			many.set_instance_transform(i, by[kind][i])


# ------------------------------------------------------------------ the hammer

## The middle of a planned piece, to look at.
static func middle(key: Vector4i) -> Vector3:
	var c := cell_of(key)
	match key.w:
		0: return Pieces.center(c)
		1: return Pieces.center(c) + Vector3.UP * 1.2
	return Base._edge_mid(key) + Vector3.UP * 1.2


## A hammer with nothing chosen: R opens the plan, a click builds the ghost we look at. True when it took the keys.
func hands(b: Builder, aimed: Base.Piece) -> bool:
	var me := b.player
	if Controls.tapped("turn"):
		me.hands.wants_panel.emit(KIND, 0)
		return true
	_look -= get_physics_process_delta_time()
	if _look <= 0.0 or not marks.has(_picked):
		_look = 0.08
		busy = _aim(me)
	if not busy:
		_pick.hide()
		return false
	var row: Array = marks[_picked]
	var kind: String = row[0]
	var c := cell_of(_picked)
	var dir := way(_picked, row)
	_pick.mesh = Pieces.sample(kind)
	_pick.global_transform = Builder.stand(kind, c, dir, Vector3.ZERO, 0.0)
	_pick.show()
	var why := world.base.why_not(kind, c, dir)
	var name_ := str(Pieces.LIST[kind].name)
	me.hands.prompt = "%s\n%s" % [name_, why] if why else "LMB  Build the %s\n%s" % [name_.to_lower(), words(Base.price(kind, c.y))]
	if Controls.tapped("take_down") and (aimed == null or aimed.at().distance_to(me.eye()) > middle(_picked).distance_to(me.eye())):
		ask({}, [_picked])
		return true
	if Controls.tapped("reel") or Controls.held("reel") and _wait <= 0.0:
		_wait = AGAIN
		if why and not Controls.tapped("reel"):
			return true                   # holding the button builds whatever can be built, without a word
		me.swing()
		if why.is_empty():
			why = world.base.build(kind, c, dir, Vector3.ZERO, 0.0)
		if why:
			me.hands._say(why)
			Sfx.play("tick", -4.0, 0.6)
			_wait = 1.0
		_look = 0.0
	return true


## The planned piece closest to where we look, one that can be built before one that can't yet.
func _aim(me: Player) -> bool:
	var eye := me.eye()
	var look := me.look_basis() * Vector3.FORWARD
	var rows: Array = []
	for key: Vector4i in marks:
		var to := middle(key) - eye
		var far := to.length()
		if far > REACH or far < 0.2:
			continue
		var off := look.angle_to(to)
		if off < 0.62:
			rows.append([off + far * 0.035, key])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in rows.slice(0, 6):
		if world.base.why_not(marks[row[1]][0], cell_of(row[1]), way(row[1], marks[row[1]])).is_empty():
			_picked = row[1]
			return true
	if rows.is_empty():
		return false
	_picked = rows[0][1]
	return true


## "2 copper, 3 glass", red-free: what's missing is said when you try.
static func words(price: Dictionary) -> String:
	var parts := PackedStringArray()
	for item: String in price:
		parts.append("%d %s" % [price[item], Items.name_of(item).to_lower()])
	return ", ".join(parts) if not parts.is_empty() else "Costs nothing"
