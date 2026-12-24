class_name StarSky
extends Node3D
## Star pictures and stars with a name. Which pictures somebody has found is theirs and kept
## with them; the names belong to the world: the host checks and keeps them. The stars and how
## they turn are in StarData, what the telescope looks like in StarScope and StarView.

const FIELDS := ["stars"]
const EVERY := 3                       # days until somebody may name another one
const NAME_MOST := 20
const NAMES_MOST := 240
const THROUGH := 21.0                  # degrees we see through the telescope
const SEE := 3.8                       # this close to the middle a picture is found through it
const HOLD := 0.8
const GAZE := 7.0                      # and with bare eyes, sitting still or up in a balloon
const GAZE_HOLD := 3.0
const POINT := 1.1                     # degrees from the middle that count as pointing at a star
const LOW := 11.0                      # pictures lower than this aren't up yet
const CLOUDY := 0.32                   # rain harder than this hides them
const FALLING := 41.0                  # seconds between falling stars, about

var world: World
var names := {}                        # star -> {name, by, day}, and on the host {token}
var view: StarView
var scope: Node3D                      # what we look through, or null
var scope_id := 0                      # its piece, or minus the ship it's on
var at_scopes := {}                    # peer -> scope_id, for turning the tubes of the others
var pointing := -1                     # the star in the middle of the view
var told := ""                         # what it said about the last one we found
var glint := Vector2.ZERO              # which way the next picture is, on the rim
var _in := 0.0                         # 0 with bare eyes, 1 all the way in
var _turned := Vector2.ZERO            # yaw and pitch as they were before
var _held := {}                        # picture -> seconds we've looked at it
var _next_name := 0                    # the day we may name one again
var _lines := {}                       # picture -> its lines
var _line_mat: ShaderMaterial
var _fall: MeshInstance3D
var _fall_slot := -1
var _wait := 0.0
var _look := 0.0
var _up := PackedInt32Array()          # pictures over the horizon now that we haven't found


func _init() -> void:
	name = "Stars"
	process_priority = 57


func _ready() -> void:
	if not Net.dedicated and DisplayServer.get_name() != "headless":
		_line_mat = ShaderMaterial.new()
		_line_mat.shader = preload("res://shaders/star_line.gdshader")
		var layer := CanvasLayer.new()
		layer.layer = 0
		add_child(layer)
		view = StarView.new()
		view.sky = self
		layer.add_child(view)
	Net.left.connect(func(peer: int, _who: String) -> void: at_scopes.erase(peer))
	Net.started.connect(func() -> void: _show_found.call_deferred())
	world.base.piece_changed.connect(_card_changed)


func reset() -> void:
	names.clear()
	at_scopes.clear()
	_held.clear()
	_next_name = 0
	step_back()


static func fresh() -> Dictionary:
	return {"found": [], "owed": false}


static func tidy(value: Variant) -> Dictionary:
	var out := fresh()
	if value is Dictionary:
		var found: Variant = value.get("found")
		if found is Array:
			for id: Variant in found:
				if id is String and StarData.index_of(id) >= 0 and not out.found.has(id):
					out.found.append(id)
		out.owed = value.get("owed") is bool and value.owed
	return out


static func found(i: int) -> bool:
	return Save.stars.found.has(StarData.PICTURES[i].id)


## What we've found, a bit each: for the card.
static func bits() -> int:
	var out := 0
	for i in StarData.PICTURES.size():
		out |= int(found(i)) << i
	return out


# ------------------------------------------------------------------ the sky

func night() -> bool:
	return Clock.sun() < -0.16


func clear_sky() -> bool:
	return Weather.intensity(Clock.now) < CLOUDY


## Where a picture stands now, as a direction in the world.
static func where(i: int, now := Clock.now) -> Vector3:
	var at: Vector2 = StarData.PICTURES[i].at
	return StarData.turn(now) * StarData.spot(at.x, at.y)


## Pictures over the horizon that we haven't found.
func still_up() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in StarData.PICTURES.size():
		if not found(i) and where(i).y > sin(deg_to_rad(LOW)):
			out.append(i)
	return out


## The seasons in which a picture stands well up in the evening.
static func seasons_of(i: int) -> PackedStringArray:
	var out := PackedStringArray()
	for season in 4:
		if where(i, (season * 7 + 3.0 + 0.80) * Clock.DAY).y > 0.36:
			out.append(["spring", "summer", "autumn", "winter"][season])
	return out


func _show_found() -> void:
	for i in StarData.PICTURES.size():
		if found(i):
			_draw_lines(i, false)


func _draw_lines(i: int, slowly: bool) -> void:
	if _line_mat == null:
		return
	if not _lines.has(i):
		var mi := MeshInstance3D.new()
		mi.mesh = StarData.lines(i)
		mi.material_override = _line_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16000.0
		world.mood.stars.add_child(mi)
		_lines[i] = mi
	var line: MeshInstance3D = _lines[i]
	line.set_instance_shader_parameter("drawn", 0.0 if slowly else 1.0)
	line.set_instance_shader_parameter("shine", 1.0 if slowly else 0.34)
	if slowly:
		var tween := line.create_tween()
		tween.tween_method(func(t: float) -> void: line.set_instance_shader_parameter("drawn", t), 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_interval(1.6)
		tween.tween_method(func(t: float) -> void: line.set_instance_shader_parameter("shine", t), 1.0, 0.34, 2.5)


func _process(delta: float) -> void:
	if Net.dedicated:
		return
	_wait -= delta
	var was := _in > 0.4
	_in = move_toward(_in, 1.0 if scope != null else 0.0, delta * 2.6)
	if was != (_in > 0.4):
		get_tree().set_group("clouds", "visible", was)        # so close they'd be all there is
	var me := world.me
	if me == null or not Net.active:
		return
	if view != null:
		_line_mat.set_shader_parameter("glow_strength", world.mood.star_glow)
		world.mood.star_mat.set_shader_parameter("near_", smoothstep(0.3, 1.0, _in))
		var window := get_viewport()
		var rows := window.get_visible_rect().size.y if window is SubViewport else float(window.size.y)
		for mat: ShaderMaterial in [_line_mat, world.mood.star_mat]:
			mat.set_shader_parameter("rows", rows * window.scaling_3d_scale)
		_falling()
		_turn_tubes(delta)
	_look_up(me, delta)
	if view != null:
		view.queue_redraw()


## Now and then one falls. Everybody sees the same one.
func _falling() -> void:
	var slot := floori(Clock.now / FALLING)
	var t := fposmod(Clock.now, FALLING) - 6.0 - 20.0 * Weather._roll(slot, 91)
	if _fall == null:
		_fall = MeshInstance3D.new()
		_fall.material_override = _line_mat
		_fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fall.extra_cull_margin = 16000.0
		_fall.set_instance_shader_parameter("tail", 0.45)
		_fall.set_instance_shader_parameter("shine", 2.2)
		add_child(_fall)
	_fall.visible = t > 0.0 and t < 1.1 and world.mood.stars.visible and Weather._roll(slot, 92) < 0.65
	if not _fall.visible:
		return
	if slot != _fall_slot:
		_fall_slot = slot
		var from := StarData.spot(Weather._roll(slot, 93), 26.0 + 34.0 * Weather._roll(slot, 94))
		var sheet := Basis(from.cross(Vector3.UP).normalized(), Vector3.UP, from)
		var fall := Vector2(9.0 + 9.0 * Weather._roll(slot, 95), -6.0 - 5.0 * Weather._roll(slot, 96))
		if Weather._roll(slot, 97) < 0.5:
			fall.x = -fall.x
		_fall.mesh = StarData.streak(sheet, fall)
	_fall.set_instance_shader_parameter("drawn", t * 1.45)


# ------------------------------------------------------------------ looking up

## Where we look, while we do nothing else but look.
func _gazing(me: Player) -> bool:
	if scope != null:
		return true
	if me.frozen or me.swimming or Controls.menu_open or me.pitch < 0.12:
		return false
	return me.sitting or me.deck.resting or me.boat() is Balloon and me.deck.up


func _look_up(me: Player, delta: float) -> void:
	pointing = -1
	glint = Vector2.ZERO
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_up = still_up() if night() and clear_sky() else PackedInt32Array()
		if Save.stars.owed and Save.room_for({StarCard.KIND: 1}):
			Save.stars.owed = false
			Save.give({StarCard.KIND: 1})
			Save.touch()
			world.together.noted.emit("A star card is in your pack. Hang it on a wall")
	if not night() or not clear_sky() or not _gazing(me):
		_held.clear()
		return
	var eye := me.look_basis()
	var ahead := -eye.z
	if scope != null:
		_point(eye)
	var close := 999.0
	for i in _up:
		var to := where(i)
		var off := rad_to_deg(ahead.angle_to(to))
		if off < close:
			close = off
			var flat := Vector2(to.dot(eye.x), to.dot(eye.y))
			glint = flat.normalized() * (1.0 - smoothstep(60.0, 100.0, off)) if off > SEE else Vector2.ZERO
		if off > (SEE if scope != null else GAZE) or _hidden(me, to):
			_held.erase(i)
			continue
		_held[i] = float(_held.get(i, 0.0)) + delta
		if _held[i] > (HOLD if scope != null else GAZE_HOLD):
			_find(i)
			return


## A roof, a hill or the balloon itself in the way.
func _hidden(me: Player, to: Vector3) -> bool:
	var from := me.eye()
	if me.boat() is Balloon and to.y > 0.80:
		return true
	return not me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + to * 1.2, from + to * 60.0, World.SOLID)).is_empty()


func _find(i: int) -> void:
	_held.clear()
	var it: Dictionary = StarData.PICTURES[i]
	if found(i):
		return
	var first: bool = Save.stars.found.is_empty()
	Save.stars.found.append(it.id)
	Save.tally_up("star_pictures")
	if first:
		if Save.room_for({StarCard.KIND: 1}):
			Save.give({StarCard.KIND: 1})
		else:
			Save.stars.owed = true
	Save.touch()
	_look = 0.0
	_draw_lines(i, true)
	Sfx.play("star_join", -7.0)
	told = "%d of %d%s" % [Save.stars.found.size(), StarData.PICTURES.size(), ". A star card for the wall is in your pack" if first and not Save.stars.owed else ""]
	if view != null:
		view.tell(it.name, it.line, told)
	_found_one.rpc(i)


## Friends hear about it.
@rpc("any_peer", "reliable")
func _found_one(i: int) -> void:
	var p: Player = world.players.get(multiplayer.get_remote_sender_id())
	if p == null or i < 0 or i >= StarData.PICTURES.size() or world.me == null or world.base.power.limited(p.id, "found a star", 2.0):
		return
	if p.net_position.distance_to(world.me.global_position) < 40.0:
		world.together.told.emit("%s found %s in the sky" % [Net.name_of(p.id), str(StarData.PICTURES[i].name).replace("The ", "the ")])


## The star in the middle of the round picture.
func _point(eye: Basis) -> void:
	var back := StarData.turn().inverse()
	var ahead := back * -eye.z
	var best := cos(deg_to_rad(POINT))
	var all := StarData.named()
	for i in all.size():
		var near := ahead.dot(all[i][0])
		if near > best:
			best = near
			pointing = i


# ------------------------------------------------------------------ the telescope

func looking() -> bool:
	return scope != null


## Mouse and view, 1 with bare eyes. Through the telescope every movement is as big as it looks.
func slow() -> float:
	return lerpf(1.0, THROUGH / 60.0, _in)


func look_through(at: Node3D, id: int) -> void:
	var me := world.me
	if scope != null or me == null or _wait > 0.0:
		return
	_wait = 0.4
	scope = at
	scope_id = id
	_turned = Vector2(me.yaw, me.pitch)
	if night() and me.pitch < 0.35:
		me.pitch = 0.52
	me.angler.cancel()
	Sfx.play("click", -9.0, 0.7)
	Save.tally_up("telescope")
	_at_scope.rpc(id)


func step_back() -> void:
	if scope == null:
		return
	scope = null
	var me := world.me
	if me != null:
		me.pitch = clampf(_turned.y, -0.4, 0.4)
		Sfx.play("click", -12.0, 0.6)
	if Net.active:
		_at_scope.rpc(0)


@rpc("any_peer", "reliable")
func _at_scope(id: int) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if id == 0:
		at_scopes.erase(peer)
	elif world.players.has(peer):
		at_scopes[peer] = id


## Everything our paws do while we look through it. True: nothing else gets the keys.
func hands(h: Hands, _delta: float) -> bool:
	if scope == null:
		return false
	var p := h.player
	h.keys = "Space  Step back"
	var gone := not is_instance_valid(scope) or not scope.is_inside_tree() or p.frozen or p.eye().distance_to(scope.global_position) > 3.4
	if gone or _wait <= 0.0 and (Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO):
		step_back()
		return true
	if not night():
		h.prompt = ""
	elif not clear_sky():
		h.prompt = "Clouds. Try again when the rain has gone"
	elif pointing >= 0:
		var it: Dictionary = names.get(pointing, {})
		if not it.is_empty():
			h.prompt = "%s\nNamed by %s" % [it.name, it.by]
		elif Clock.day() < _next_name:
			var left := _next_name - Clock.day()
			h.prompt = "You can name another star %s" % ("tomorrow" if left == 1 else "in %d days" % left)
		else:
			h.prompt = "E  Name this star"
			if Controls.tapped("interact") and _wait <= 0.0:
				_wait = 0.4
				h.wants_panel.emit("star", pointing)
			return true
	if Controls.tapped("interact") and _wait <= 0.0:
		step_back()
	return true


## E at a telescope, on its own feet or on the rim of a balloon.
func offer(h: Hands, at: Node3D, id: int, go: bool) -> void:
	h.prompt = "E  Look through the telescope"
	if night() and clear_sky() and not _up.is_empty():
		h.prompt += "\n%s up tonight that you haven't found" % ("One star picture is" if _up.size() == 1 else "%d star pictures are" % _up.size())
	if go and _wait <= 0.0:
		look_through(at, id)


## The last word on our own camera, each frame.
func through(p: Player) -> void:
	if _in <= 0.0:
		if p.camera.near > 0.06:
			p.camera.near = 0.05
		return
	var soft := smoothstep(0.0, 1.0, _in)
	p.camera.fov = lerpf(p.camera.fov, THROUGH, soft)
	if scope != null and is_instance_valid(scope) and scope.is_inside_tree():
		# In front of the glass, so neither the tube nor what we hold is in the picture.
		p.camera.global_position = p.camera.global_position.lerp(scope.global_position, soft)
		p.camera.near = lerpf(0.05, 3.2, soft)


## Tubes point where whoever is at them looks.
func _turn_tubes(delta: float) -> void:
	for peer: int in at_scopes.keys() + ([world.me.id] if scope != null else []):
		var id: int = scope_id if peer == world.me.id and scope != null else at_scopes.get(peer, 0)
		var who: Player = world.players.get(peer)
		var tube := StarScope.tube_of(world, id)
		if who == null or tube == null:
			continue
		var want := Basis(Vector3.UP, who.yaw) * Basis(Vector3.RIGHT, clampf(who.pitch, -0.3, 1.2))
		tube.global_basis = tube.global_basis.orthonormalized().slerp(want, 1.0 - exp(-9.0 * delta))


# ------------------------------------------------------------------ names

## The little window to write in.
static func page(panel: Panels) -> void:
	var sky: StarSky = panel.world.stars
	var star := panel.id
	var col := UiKit.card(panel, 620)
	col.add_child(UiKit.label("Name this star", 28, UiKit.INK, false))
	var write := func(words: String) -> void:
		sky.call_it(star, words)
		panel.close()
	panel._write_field(col, "", "After somebody, maybe", NAME_MOST, "Name it", write).grab_focus.call_deferred()
	PairPage._words(col, "It stays up there for everyone in this world. You can name one every %d days" % EVERY, 18)


static func tidy_name(words: String) -> String:
	return CafeData.tidy_name(LoveNotes.clean(words), NAME_MOST).strip_edges()


func call_it(star: int, words: String) -> void:
	if not tidy_name(words).is_empty():
		_ask_name.rpc_id(1, star, words)


@rpc("any_peer", "reliable", "call_local")
func _ask_name(star: int, words: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var token := Pets.owner_token(peer)
	if token.is_empty() or words.length() > 200 or world.base.power.limited(peer, "name a star", 0.6):
		return
	var text := tidy_name(words)
	var why := ""
	if star < 0 or star >= StarData.named().size() or text.is_empty():
		why = "That one can't have a name"
	elif not _at_one(peer):
		why = "You need a telescope for that"
	elif names.has(star):
		why = "It's called %s already" % names[star].name
	elif names.size() >= NAMES_MOST:
		why = "Every star that can have a name has one"
	elif Clock.day() < _free_from(token):
		why = "One star every %d days" % EVERY
	if why:
		_no_name.rpc_id(peer, why)
		return
	names[star] = {"name": text, "by": Net.name_of(peer).left(24), "day": Clock.day(), "token": token}
	_called.rpc(star, text, names[star].by, Clock.day())
	_when.rpc_id(peer, Clock.day() + EVERY)


## Host: whether somebody really is at a telescope, on its own feet or on their balloon.
func _at_one(peer: int) -> bool:
	var id: int = scope_id if peer == Net.my_id() and scope != null else at_scopes.get(peer, 0)
	if id < 0:
		var ship := world.shipyard.aboard(peer)
		return ship is Balloon and ship.id == -id
	var p: Base.Piece = world.base.pieces.get(id)
	return p != null and p.kind == StarScope.KIND and Homely.near(world.players.get(peer), p, 4.5)


## Host: the day somebody may name another.
func _free_from(token: String) -> int:
	var last := -EVERY
	for it: Dictionary in names.values():
		if it.get("token", "") == token:
			last = maxi(last, int(it.day))
	return last + EVERY


@rpc("authority", "reliable", "call_local")
func _no_name(why: String) -> void:
	world.together.noted.emit(why)


@rpc("authority", "reliable", "call_local")
func _when(day: int) -> void:
	_next_name = day


@rpc("authority", "reliable", "call_local")
func _called(star: int, text: String, by: String, day: int) -> void:
	var it: Dictionary = names.get(star, {})
	it.merge({"name": text, "by": by, "day": day}, true)
	names[star] = it
	Sfx.play("star_join", -12.0, 1.3)
	Chat.heard.emit(0, "", "%s named a star %s" % [by, text])
	if world.together != null:
		world.together.told.emit("%s named a star %s" % [by, text])


@rpc("authority", "reliable", "call_local")
func _all(rows: Dictionary, free: int) -> void:
	names = rows if multiplayer.is_server() else {}
	_next_name = free
	if multiplayer.is_server():
		return
	for star: Variant in rows:
		var it: Variant = rows[star]
		if star is int and it is Dictionary and it.get("name") is String and it.get("by") is String:
			names[star] = {"name": it.name.left(NAME_MOST), "by": it.by.left(24), "day": int(it.get("day", 0))}


func send_to(peer: int) -> void:
	var rows := {}
	for star: int in names:
		rows[star] = {"name": names[star].name, "by": names[star].by, "day": names[star].day}
	if peer == Net.my_id():
		_next_name = _free_from(Pets.owner_token(peer))
		return
	_all.rpc_id(peer, rows, _free_from(Pets.owner_token(peer)))
	for other: int in at_scopes:
		if other != peer:
			_somebody_at.rpc_id(peer, other, at_scopes[other])
	if scope != null:
		_somebody_at.rpc_id(peer, Net.my_id(), scope_id)


@rpc("authority", "reliable")
func _somebody_at(peer: int, id: int) -> void:
	at_scopes[peer] = id


func save_state() -> Dictionary:
	return {"names": names.duplicate(true)}


func load_state(data: Variant) -> void:
	names = {}
	var rows: Variant = data.get("names") if data is Dictionary else null
	if rows is not Dictionary:
		return
	for star: Variant in rows:
		var it: Variant = rows[star]
		if star is int and star >= 0 and star < StarData.named().size() and it is Dictionary and it.get("name") is String and it.get("by") is String \
				and it.get("day") is int and it.get("token") is String and names.size() < NAMES_MOST:
			var text := tidy_name(it.name)
			if not text.is_empty():
				names[star] = {"name": text, "by": it.by.left(24), "day": it.day, "token": it.token.left(64)}


# ------------------------------------------------------------------ the card on the wall

func _card_changed(id: int) -> void:
	var p: Base.Piece = world.base.pieces.get(id)
	if p != null and p.kind == StarCard.KIND:
		StarCard.dress(p)


## Everybody who has found something new draws it in.
@rpc("any_peer", "reliable", "call_local")
func _draw_in(id: int, new: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Base.Piece = world.base.pieces.get(id)
	var who: Player = world.players.get(peer)
	if p == null or p.kind != StarCard.KIND or who == null or not Homely.near(who, p, Hands.ARM + 0.7) or world.base.power.limited(peer, "star card", 0.3):
		return
	var now := StarCard.clean(p.data.get("found")) | StarCard.clean(new)
	if now != StarCard.clean(p.data.get("found")):
		p.data["found"] = now
		world.base._tell(p)
