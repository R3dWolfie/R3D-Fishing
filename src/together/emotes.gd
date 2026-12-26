class_name Emotes
extends Control
## The wheel: hold Z, move the mouse towards one, let go. In the middle we try it on ourselves.
## A short press still waves or points, see Gestures.keys. While one lasts we see ourselves from
## outside: alone on an island there would be nothing to see otherwise.

const SEATS := ["stool", "tide_stool", "chair", "rocking_chair", "bench", "deck_chair", "sofa"]
const BESIDE := 1.1                      # so far from a free seat "Sit" means that seat
const LIST := [[Gestures.WAVE, "Wave"], [Gestures.HOORAY, "Cheer"], [Gestures.DANCE, "Dance"], [Gestures.SIT, "Sit"], [Gestures.HEART, "Heart"], [Gestures.LAUGH, "Laugh"]]
const FAR := 122.0               # from the middle of the wheel to the middle of each
const PAD := 44.0
const MIDDLE := 68.0
const ENOUGH := 24.0             # so far the mouse has to go before it means one of them
const IN := 0.45                 # seconds for the camera to go out, and back again
const AWAY := 3.1
const ANGLES := [0.5, -0.5, 1.1, -1.1, 1.8, -1.8, 2.6]      # round from our face, the first with room for a camera
const ASIDE := [1.5, -1.5, 1.2, -1.2, 1.8, -1.8, 0.6, -0.6]          # with somebody in front of us both should be seen

var world: World
var open := false
var picked := -1
var body: Critter                # us, seen from outside
var _way := Vector2.ZERO
var _grown := 0.0
var _shows := -1
var _try: SubViewport
var _me: Critter                 # us in the middle of the wheel
var _tried := 0.0
var _cam: Camera3D
var _out := 0.0                  # 0 in our own eyes, 1 outside
var _asked := false
var _turn := 0.0
var _tilt := 0.12
var _long := AWAY
var _with: Node3D                # who's in the picture with us
var _font := preload("res://assets/fonts/Jersey15.ttf")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	Net.ended.connect(func(_why: String) -> void: _drop())


## Room for a dance: on our own feet, or in a chair, with nothing on the line.
func fits(p: Player) -> bool:
	return not p.swimming and not p.asleep and not p.frozen and p.riding == null and p.angler.state == Angler.State.IDLE \
		and (p.companion == null or not p.companion.mounted) and (p.boat() == null or p.deck.up) and not Controls.menu_open


func show_wheel() -> void:
	open = true
	picked = -1
	_shows = -1
	_way = Vector2.ZERO
	_grown = 0.0


## Lets go of the wheel. What it points at is done, the middle is nothing.
func choose() -> void:
	open = false
	queue_redraw()
	var p := world.me
	if picked < 0 or p == null or not fits(p):
		return
	Sfx.play("click", -8.0)
	do(LIST[picked][0])


func do(kind: int) -> void:
	var p := world.me
	if kind == Gestures.SIT:
		if p.sitting or p.boat() != null or not p.is_on_floor():
			return
		var beside := _free_seat(p)
		if beside != null:
			p.sit(beside)
		if not p.sitting:
			var low := Vector3.UP * 0.30             # a seat is that much higher than its place
			p.sit_at(p.global_position - low, p.yaw, p.global_position)
	_asked = true
	world.together.gestures.ask(kind)


## Nobody sits down on the boards right beside a stool, or inside it.
func _free_seat(p: Player) -> Base.Piece:
	var best: Base.Piece = null
	var far := BESIDE
	for it: Base.Piece in world.base.pieces.values():
		if it.kind not in SEATS or world.together.snug.rows.get(it.id, [0, 0]) != [0, 0]:
			continue
		var d := p.global_position.distance_to(it.pos)
		if d < far:
			best = it
			far = d
	return best


func shut() -> void:
	open = false
	queue_redraw()


## Seeing ourselves: the crosshair and what we could do with our paws have a rest.
func watching() -> bool:
	return _cam != null


func _input(event: InputEvent) -> void:
	if event is not InputEventMouseMotion or Controls.menu_open or not (open or watching()):
		return
	if open:
		_way = (_way + event.relative).limit_length(90.0)
		var was := picked
		picked = posmod(roundi((_way.angle() + PI * 0.5) / (TAU / LIST.size())), LIST.size()) if _way.length() > ENOUGH else -1
		if picked != was and picked >= 0:
			Sfx.play("tick", -14.0, 1.2)
	else:
		var k: float = 0.0006 + 0.0038 * Settings.now.sensitivity
		_turn = wrapf(_turn - event.relative.x * k, -PI, PI)
		_tilt = clampf(_tilt + event.relative.y * k, -0.15, 0.9)
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if open:
		_grown = minf(1.0, _grown + delta * 7.0)
		_try_on(delta)
		queue_redraw()
	elif _try != null and _try.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		_try.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_watch(delta)


# ------------------------------------------------------------------ the wheel

func _draw() -> void:
	if not open or Controls.clean:
		return
	var mid := (size * 0.5).round()
	var big := 1.0 - pow(1.0 - _grown, 3.0)
	for i in LIST.size():
		var on := i == picked
		var at := mid + Vector2.from_angle(i * TAU / LIST.size() - PI * 0.5) * FAR * big
		var r := PAD * big * (1.12 if on else 1.0)
		draw_circle(at, r + 4.0, UiKit.INK, true, -1.0, true)
		draw_circle(at, r, UiKit.GOLD if on else UiKit.PAPER, true, -1.0, true)
		var words: String = LIST[i][1]
		var wide := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		if big > 0.7:
			draw_string(_font, at + Vector2(-wide * 0.5, 8.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiKit.INK)
	draw_circle(mid, MIDDLE * big + 4.0, UiKit.INK, true, -1.0, true)
	draw_circle(mid, MIDDLE * big, Color("8fc9c4"), true, -1.0, true)
	if _try != null and big > 0.7:
		var half := MIDDLE * 0.98
		draw_texture_rect(_try.get_texture(), Rect2(mid - Vector2(half, half), Vector2(half, half) * 2.0), false)

## A small stage with nobody on it but us.
func _try_on(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _try == null:
		_try = SubViewport.new()
		_try.size = Vector2i(200, 200)
		_try.transparent_bg = true
		_try.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_try)
		CharacterPage.light(_try)
		CharacterPage.camera(_try, 0.80, 1.95, 0.35)
	if _me == null or _me.look != Net.character_of(Net.roster.get(world.me.id, {})):
		if _me != null:
			_me.queue_free()
		_me = Critter.new()
		_me.look = Net.character_of(Net.roster.get(world.me.id, {}))
		_me.world_animation = false
		_me.rotation.y = -0.35
		_try.add_child(_me)
	_try.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if picked != _shows:
		_shows = picked
		_tried = 0.0
	_tried += delta
	var kind: int = LIST[picked][0] if picked >= 0 else Gestures.NONE
	var t := fposmod(_tried, float(Gestures.TIMES.get(kind, 2.0)) + 0.3)
	_me.sitting = kind == Gestures.SIT
	_me.position.y = -0.30 if _me.sitting else 0.0
	Gestures.apply(_me, Gestures.shape(kind, t))
	if kind == Gestures.WAVE:
		CritterMoods.of(_me).be_glad(0.12)
	CritterMoods.of(_me).perform(kind, t)


# ------------------------------------------------------------------ seeing ourselves

func _drop() -> void:
	shut()
	_asked = false
	_out = 0.0
	if _cam != null:
		_cam.queue_free()
		_cam = null
	if is_instance_valid(body):
		body.queue_free()
	body = null


func _watch(delta: float) -> void:
	var p := world.me
	if p == null or not is_instance_valid(p) or DisplayServer.get_name() == "headless":
		if _cam != null:
			_drop()
		return
	var kind := world.together.gestures.kind_of(p.id)
	if _cam == null:
		if not _asked or kind == Gestures.NONE:
			return
		if not _start(p):
			_asked = false
			return
	_asked = false
	# Somebody else took the camera, or we were taken somewhere.
	if not _cam.current or p.frozen or p.asleep:
		var ours := _cam.current
		_drop()
		if ours:
			p.camera.make_current()
		return
	var going := kind != Gestures.NONE and kind != Gestures.POINT and not Controls.menu_open
	_out = move_toward(_out, 1.0 if going else 0.0, delta / IN)
	if _out <= 0.0:
		_drop()
		p.camera.make_current()
		return
	_be_us(p)
	var head := p._shadow.global_position + Vector3.UP * (1.0 if p.sitting else 1.05)
	if is_instance_valid(_with) and _with.global_position.distance_to(p.global_position) < 6.0:
		head = head.lerp(_with.global_position + Vector3.UP * 1.05, 0.42)
	var round_ := p._facing + PI + _turn
	var there := head + (Vector3.BACK * cos(_tilt) + Vector3.UP * sin(_tilt)).rotated(Vector3.UP, round_) * _long
	var free := _reach(p, head, there)
	there = head.lerp(there, free)
	var s := smoothstep(0.0, 1.0, _out)
	var from := p.camera.global_transform
	var to := Transform3D(Basis.looking_at(head - there), there)
	_cam.global_transform = from.interpolate_with(to, s)
	_cam.fov = lerpf(p.camera.fov, 58.0, s)
	body.visible = s > 0.55                                      # or our own head fills the picture on the way
	body.eye_on = _cam.global_position


## How much of the way from the head to the camera is free, 0 to 1.
func _reach(p: Player, head: Vector3, there: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(head, there, World.SOLID, [p.get_rid()])
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	return 1.0 if hit.is_empty() else maxf(0.0, head.distance_to(hit.position) - 0.25) / head.distance_to(there)


func _start(p: Player) -> bool:
	if not p.camera.current:
		return false
	var head := p.global_position + Vector3.UP * 1.05
	# With a friend in front of us both should be in the picture, so from the side.
	_with = null
	var near := 4.5
	for c in CritterLife.everybody:                    # friends, islanders, guests
		var to := c.global_position - p.global_position
		if c.seen == Critter.Seen.WHOLE and c != _me and c.is_visible_in_tree() and to.length() > 0.5 and to.length() < near \
				and to.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP, p.yaw)) > 0.4:
			near = to.length()
			_with = c
	var best := 0.0
	for a: float in (ASIDE if _with != null else ANGLES):
		var there := head + Vector3(0, 0.12, 0.99).rotated(Vector3.UP, p.yaw + PI + a) * AWAY
		var free := _reach(p, head, there)
		if there.y - 0.3 < world.ground_at(there):
			free *= 0.7
		if free > best + 0.05:
			best = free
			_turn = a
		if best > 0.95:
			break
	if best * AWAY < 1.5:
		return false                 # a cupboard of a room: then only the others see it
	_tilt = 0.12
	_long = AWAY * (1.2 if _with != null else 1.0)
	_cam = Camera3D.new()
	_cam.top_level = true
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.near = 0.05
	_cam.far = p.camera.far
	_cam.fov = p.camera.fov
	_cam.cull_mask = p.camera.cull_mask & ~RodModel.HELD_LAYER
	_cam.environment = p.camera.environment
	_cam.attributes = p.camera.attributes
	p.add_child(_cam)
	_cam.global_transform = p.camera.global_transform
	_cam.make_current()
	body = p._myself(Critter.Seen.WHOLE)
	body.visible = false
	return true


## The one others see: where our shadow stands, sitting when we sit.
func _be_us(p: Player) -> void:
	var as_: Critter = p._shadow
	body.global_transform = as_.global_transform
	for what: String in ["sitting", "riding", "floating", "swimming", "pace", "ground", "tilt", "gripping"]:
		body.set(what, as_.get(what))
	body.recline = 0.0
	body.lean_on(p._seat_kind())
