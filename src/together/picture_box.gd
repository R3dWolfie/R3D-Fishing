class_name PictureBox
extends Node
## A round little camera on three legs. Press E and it counts to six, time enough to run in front
## of it. Everyone in the picture keeps it and can hang it in any frame, in any world. No photo
## travels: the host writes down who stood where, how they looked and what day it was, packed into
## a short text, and every computer paints that by itself (photo_booth.gd).

const KIND := "picture_box"
const PIECES := {KIND: {"name": "Picture box", "tab": "Home", "slot": "free", "size": Vector3(0.72, 1.42, 0.72), "dry": true,
	"cost": {"plank": 4, "copper": 1, "glass": 1}, "about": "Press E, then stand in front of it. Everyone in the picture can hang it in a frame"}}
const FIELDS := ["pictures"]
const LENS := Vector3(0, 1.14, 0.22)
const COUNT := 6.0
const DEEP := Vector2(0.9, 8.0)    # how near and how far you can stand
const SIDE := 0.60                 # half the width of the view, a metre away
const PEOPLE := 6
const PARTY := 14                  # a party's picture has everybody in it
const KEEP := 16                   # pictures one player carries along
const WALNUT := Color("9a5f47")
const HONEY := Color("d9a36d")
const CREAM := Color("f8dfae")
const BRASS := Color("dca85d")
const INK := Color("3a2c33")
const LONGEST := 6000              # characters one packed picture may have

static var _opened := {}           # packed -> what's in it

var together: Together
var booth := PhotoBooth.new()
var counting := {}                 # box -> the world time it goes off, the same for everyone
var _said := -1
var _card: CanvasLayer
var _card_left := 0.0


func _ready() -> void:
	booth.name = "Booth"
	add_child(booth)
	Net.ended.connect(func(_why: String) -> void:
		counting.clear()
		_drop_card())


func _drop_card() -> void:
	if _card != null:
		_card.queue_free()
		_card = null


# ------------------------------------------------------------------ the model

static func build(k: MeshKit, kind: String) -> bool:
	if kind != KIND:
		return false
	for i in 3:
		var a := PI * 0.5 + TAU * i / 3.0
		var out := Vector3(cos(a), 0, sin(a))
		k.rod(out * 0.29 + Vector3.UP * 0.05, out * 0.07 + Vector3.UP * 0.86, 0.034, 0.028, 9, HONEY)
		k.blob(out * 0.30 + Vector3.UP * 0.045, Vector3(0.056, 0.045, 0.056), WALNUT, 5, 10)
	k.blob(Vector3(0, 0.87, 0), Vector3(0.13, 0.05, 0.13), WALNUT, 5, 14)
	# A plump body, a big round eye with a brass rim, and a tuft of a flash on top.
	k.blob(Vector3(0, 1.13, -0.03), Vector3(0.30, 0.245, 0.215), WALNUT, 12, 28)
	for y: float in [-0.085, 0.085]:
		var belt: Array[Vector3] = []
		var wide := sqrt(1.0 - (y / 0.245) ** 2)
		for i in 29:
			var a := TAU * i / 28.0
			belt.append(Vector3(cos(a) * 0.30 * wide, 1.13 + y, -0.03 + sin(a) * 0.215 * wide))
		Homely._path(k, belt, 0.017, CREAM)
	k.blob(Vector3(0, 1.13, -0.235), Vector3(0.10, 0.08, 0.035), HONEY, 6, 16)
	k.rod(Vector3(0, 1.14, 0.12), Vector3(0, 1.14, 0.235), 0.155, 0.142, 20, BRASS)
	k.rod(Vector3(0, 1.14, 0.20), Vector3(0, 1.14, 0.243), 0.118, 0.112, 20, INK)
	k.blob(Vector3(0, 1.14, 0.232), Vector3(0.098, 0.098, 0.030), Color("4f7f8c"), 7, 18)
	k.blob(Vector3(-0.034, 1.178, 0.258), Vector3(0.026, 0.022, 0.008), MeshKit.glow(Color("f4fbff"), 0.3), 4, 9)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.15, 1.345, -0.03), Vector3(0.055, 0.032, 0.055), BRASS, 5, 12)
	k.blob(Vector3(-0.15, 1.378, -0.03), Vector3(0.032, 0.022, 0.032), Color("e0705c"), 5, 10)
	# The slot the picture comes out of.
	Homely._soft(k, Vector3(0, 0.955, 0.10), Vector3(0.32, 0.034, 0.07), 0.015, INK)
	return true


## The lamp on top and the picture that hangs out of it. Called whenever the piece changes.
static func dress(base: Base, p: Base.Piece) -> void:
	if Net.dedicated or p.node == null:
		return
	if not p.parts.has("bulb"):
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3(0.062, 0.056, 0.062), MeshKit.glow(Color("fff0c0"), 0.55), 6, 12)
		var bulb := base._mesh(p.node, k.commit())
		bulb.position = Vector3(0.15, 1.395, -0.03)
		p.parts["bulb"] = bulb
	var last := str(p.data.get("last", ""))
	if not unpack(last).is_empty():
		if not p.parts.has("print"):
			var card := MeshInstance3D.new()
			card.mesh = _card_mesh()
			card.material_override = Scenery.material()
			p.node.add_child(card)
			card.position = Vector3(0, 0.955, 0.135)
			card.rotation.x = -0.16
			var face := _face(Vector2(0.255, 0.165))
			face.position = Vector3(0, -0.108, 0.006)
			card.add_child(face)
			p.parts["print"] = card
			p.parts["print_face"] = face
		base.world.together.pictures.booth.show(p.parts.print_face, last, 1.545)


static func _card_mesh() -> ArrayMesh:
	var k := MeshKit.new()
	Homely._soft(k, Vector3(0, -0.115, 0), Vector3(0.295, 0.235, 0.008), 0.003, Color("fff6e4"))
	return k.commit()


static func _face(size: Vector2) -> MeshInstance3D:
	var face := MeshInstance3D.new()
	var flat := QuadMesh.new()
	flat.size = size
	face.mesh = flat
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.hide()
	return face


# ------------------------------------------------------------------ using it

static func hands(h: Hands, p: Base.Piece, go: bool) -> void:
	var pictures: PictureBox = h.player.world.together.pictures
	if pictures.counting.has(p.id):
		h.prompt = "Go and stand in front of it"
		return
	h.prompt = "E  Picture box"
	var last := unpack(str(p.data.get("last", "")))
	if not last.is_empty():
		h.prompt += "\n%s" % caption(last)
	if go:
		pictures._start.rpc_id(1, p.id)


@rpc("any_peer", "reliable", "call_local")
func _start(id: int) -> void:
	if not multiplayer.is_server() or not Net.active or counting.has(id):
		return
	var peer := Net.sender()
	var p: Base.Piece = together.world.base.pieces.get(id)
	if p == null or p.kind != KIND or not Homely.near(together.world.players.get(peer), p, Hands.ARM + 0.7) or together.world.base.power.limited(peer, "picture", 1.0):
		return
	_count.rpc(id, Clock.now + COUNT)


@rpc("authority", "reliable", "call_local")
func _count(id: int, at: float) -> void:
	counting[id] = at
	_said = -1


## Whether somebody standing at `at` is in the picture.
func sees(p: Base.Piece, at: Vector3) -> bool:
	var local := (at - p.pos).rotated(Vector3.UP, -p.yaw)
	if local.z < DEEP.x or local.z > DEEP.y or absf(local.x) > local.z * SIDE + 0.1 or absf(local.y) > 2.2:
		return false
	var from := p.pos + LENS.rotated(Vector3.UP, p.yaw) + Vector3(0, 0, 0.12).rotated(Vector3.UP, p.yaw)
	return together.world.diving.clear_between(from, at + Vector3.UP * 0.8)


func _process(delta: float) -> void:
	if _card != null:
		_card_left -= delta
		var sheet: Control = _card.get_child(0)
		sheet.modulate.a = clampf(_card_left * 2.5, 0.0, 1.0)
		sheet.visible = not Controls.clean
		if _card_left <= 0.0:
			_drop_card()
	for id: int in counting.keys():
		var p: Base.Piece = together.world.base.pieces.get(id)
		var left := float(counting[id]) - Clock.now
		if p == null or left > COUNT + 1.0:
			counting.erase(id)
			continue
		if left <= 0.0:
			counting.erase(id)
			if multiplayer.is_server():
				_take(p)
			continue
		if Net.dedicated or together.world.me == null:
			continue
		var beat := fposmod(left, 1.0)
		if p.parts.has("bulb"):
			p.parts.bulb.scale = Vector3.ONE * (1.0 + 0.55 * smoothstep(0.65, 1.0, beat))
		var second := ceili(left)
		var me := together.world.me
		if second != _said and me.global_position.distance_to(p.pos) < 14.0:
			_said = second
			Sfx.play_at("tick", p.pos + Vector3.UP * 1.2, 0.0, 1.0 if second > 2 else 1.25, 20.0)
			together.noted.emit("%d    %s" % [second, "You're in the picture" if sees(p, me.global_position) else "Stand in front of the round eye"])


# ------------------------------------------------------------------ on the host

func _take(p: Base.Piece) -> void:
	var world := together.world
	var found: Array = []
	var peers: Array[int] = []
	for who: Player in world.players.values():
		if not who.frozen and sees(p, Together.where(who)):
			found.append([Together.where(who).distance_squared_to(p.pos), _person(p, who), who.id])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var people: Array = []
	for row: Array in found.slice(0, PEOPLE):
		people.append(row[1])
		peers.append(row[2])
	# Neighbours who happen to stand there are in it too.
	if not Net.dedicated:
		for actor: Variant in world.neighbours.actors.values():
			if people.size() < PEOPLE and is_instance_valid(actor) and actor is NeighbourActor and actor.critter != null and sees(p, actor.global_position):
				people.append(_card_of(p, str(NeighbourPeople.PEOPLE[actor.who].name), actor.critter.look, actor.global_position, actor.rotation.y, {"small": true, "sit": actor.critter.sitting}))
	if people.is_empty():
		_nobody.rpc(p.id)
		return
	people.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x > b.x)      # as they stand, left to right
	var photo := pack({"who": people, "day": Clock.day(), "part": Clock.part(), "season": Seasons.of(Clock.day()), "back": _backdrop(p)})
	p.data["last"] = photo
	world.base._tell(p)
	_taken.rpc(p.id, photo, peers)


func _backdrop(p: Base.Piece) -> int:
	var world := together.world
	if world.base.wind_room(p.pos + Vector3.UP) or world.cover_at(p.pos + Vector3.UP) > 0.4:
		return PhotoBooth.INSIDE
	var ahead := p.pos + Vector3(0, 0, 3.0).rotated(Vector3.UP, p.yaw)
	return PhotoBooth.LAND if world.terrain.height(ahead.x, ahead.z) > 0.15 else PhotoBooth.DECK


func _person(p: Base.Piece, who: Player) -> Dictionary:
	var look: Dictionary = Save.look_of_me if who.local else Net.character_of(Net.roster.get(who.id, {}))
	var item := who.held_item if who.held == "item" else ("" if who.held == "hand" else who.held)
	return _card_of(p, Net.name_of(who.id), look, Together.where(who), who.yaw, {"sit": who.sitting, "act": together.gestures.kind_of(who.id), "held": item, "nod": who.pitch})


static func _card_of(p: Base.Piece, title: String, look: Dictionary, at: Vector3, yaw: float, more: Dictionary) -> Dictionary:
	var local := (at - p.pos).rotated(Vector3.UP, -p.yaw)
	var card := {"name": title, "look": look, "x": local.x, "y": local.y, "z": local.z, "turn": wrapf(yaw - p.yaw, -PI, PI)}
	card.merge(more)
	return card


# ------------------------------------------------------------------ everyone

@rpc("authority", "reliable", "call_local")
func _nobody(id: int) -> void:
	var p: Base.Piece = together.world.base.pieces.get(id)
	var me := together.world.me
	if p != null and me != null and me.global_position.distance_to(p.pos) < 14.0:
		together.noted.emit("Nobody was in front of it")


@rpc("authority", "reliable", "call_local")
func _taken(id: int, photo: String, peers: Array) -> void:
	var p: Base.Piece = together.world.base.pieces.get(id)
	var me := together.world.me
	if me == null:
		return
	if p != null and DisplayServer.get_name() != "headless":
		Sfx.play_at("shutter", p.pos + Vector3.UP * 1.2, 0.0, 1.0, 24.0)
		_flash(p)
	if me.id not in peers:
		return
	keep(photo)
	Save.tally_up("pictures")
	_show_card(photo)
	together.noted.emit("There you are")
	together.told.emit("%s at a picture frame hangs it up" % Controls.key("interact"))


## A picture somebody else took of us: src/fish/legends.gd.
func give(photo: String) -> void:
	keep(photo)
	Save.tally_up("pictures")
	_show_card(photo)
	together.told.emit("Press E at a picture frame to hang it up")


static func keep(photo: String) -> void:
	var hud: Hud = Net._world.get_parent().get("hud") if Net._world != null else null
	if hud != null:
		hud.moments.from_box(unpack(photo))          # a drawing for the book, too
	if unpack(photo).is_empty():
		return
	Save.pictures.erase(photo)
	Save.pictures.push_front(photo)
	Save.pictures = Save.pictures.slice(0, KEEP)
	Save.touch()


func _flash(p: Base.Piece) -> void:
	if not Settings.now.flashes:
		return
	var light := OmniLight3D.new()
	light.light_color = Color("fff3d6")
	light.omni_range = 9.0
	light.light_energy = 5.0
	p.node.add_child(light)
	light.position = LENS + Vector3(0, 0.3, 0.4)
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.35)
	fade.tween_callback(light.queue_free)


## The picture itself, for a moment, at the side of the screen.
func _show_card(photo: String) -> void:
	_drop_card()
	if DisplayServer.get_name() == "headless":
		return
	_card = CanvasLayer.new()
	_card.layer = 9
	add_child(_card)
	var sheet := PanelContainer.new()
	var paper := UiKit.box(Color("fff6e4"), UiKit.INK, 10)
	sheet.add_theme_stylebox_override("panel", paper)
	sheet.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sheet.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	sheet.offset_right = -24
	sheet.offset_top = 84
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(sheet)
	var col := VBoxContainer.new()
	sheet.add_child(col)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(231, 154)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	col.add_child(pic)
	var words := UiKit.label(caption(unpack(photo)), 18, UiKit.INK, false)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 231
	col.add_child(words)
	booth.hang(pic, "texture", photo)
	_card_left = 6.0


# ------------------------------------------------------------------ frames

## E on a frame goes through your pictures, and in between the ones it came with.
static func frame_hands(h: Hands, p: Base.Piece, go: bool) -> void:
	h.prompt = "E  Change picture"
	var now := str(p.data.get("photo", ""))
	if not unpack(now).is_empty():
		h.prompt += "\n%s" % caption(unpack(now))
	elif not Save.pictures.is_empty():
		h.prompt = "E  Hang up one of your pictures"
	if not go:
		return
	var at := Save.pictures.find(now) if now else -1
	var pictures: PictureBox = h.player.world.together.pictures
	var painted := int(p.data.get("picture", 0))
	if at + 1 < Save.pictures.size():
		pictures._hang.rpc_id(1, p.id, painted, Save.pictures[at + 1])
	else:
		pictures._hang.rpc_id(1, p.id, (painted + 1) % RoomFurniture.PICTURES.size(), "")


@rpc("any_peer", "reliable", "call_local")
func _hang(id: int, painted: int, photo: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Base.Piece = together.world.base.pieces.get(id)
	if p == null or p.kind not in RoomFurniture.FRAMES or painted < 0 or painted >= RoomFurniture.PICTURES.size() \
			or not Homely.near(together.world.players.get(peer), p, Hands.ARM + 0.7) or together.world.base.power.limited(peer, "hang picture", 0.16):
		return
	p.data["picture"] = painted
	var clean := unpack(photo)
	if clean.is_empty():
		p.data.erase("photo")
	else:
		p.data["photo"] = pack(clean)
	together.world.base._tell(p)


## Called when a frame is dressed: the photo covers what's painted in it.
static func dress_frame(p: Base.Piece) -> void:
	if Net.dedicated:
		return
	var photo := str(p.data.get("photo", ""))
	if unpack(photo).is_empty():
		if p.parts.has("photo"):
			p.parts.photo.hide()
			p.parts.photo.set_meta("photo", "")
		return
	var size: Vector3 = RoomFurniture.PIECES[p.kind].size
	var room := Vector2(size.x - 0.186, size.y - 0.174)
	if not p.parts.has("photo"):
		var face := _face(room)
		face.position = p.parts.picture.position + Vector3(0, 0, 0.006)
		p.parts.picture.get_parent().add_child(face)
		p.parts["photo"] = face
	var world: World = Net._world
	if world != null:
		world.together.pictures.booth.show(p.parts.photo, photo, room.x / room.y)


# ------------------------------------------------------------------ what a picture is made of

## A picture as a short text, and back. Looks repeat themselves a lot, so it packs small.
static func pack(photo: Dictionary) -> String:
	var clean := tidy(photo)
	return "" if clean.is_empty() else Marshalls.raw_to_base64(JSON.stringify(clean).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE))


static func unpack(text: String) -> Dictionary:
	if text.is_empty() or text.length() > LONGEST:
		return {}
	if not _opened.has(text):
		if _opened.size() > 80:
			_opened.clear()
		var raw := Marshalls.base64_to_raw(text)
		raw = raw.decompress_dynamic(65536, FileAccess.COMPRESSION_DEFLATE) if raw.size() > 8 and raw[0] == 0x78 else PackedByteArray()
		_opened[text] = tidy(JSON.parse_string(raw.get_string_from_utf8())) if not raw.is_empty() else {}
	return _opened[text]


static func caption(photo: Dictionary) -> String:
	if photo.has("for"):
		return "%s, day %d" % [photo["for"], int(photo.get("day", 1))]
	var names: Array = photo.get("who", []).map(func(w: Dictionary) -> String: return w.name)
	if photo.has("old"):
		names.append(Legends.title_of(Legends.ORDER[int(photo.old) - 1]))
	var line: String = names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + str(names[-1])
	return "%s, day %d" % [line, int(photo.get("day", 1))]


static func _number(value: Variant, low: float, high: float, step := 0.01) -> float:
	return snappedf(clampf(float(value), low, high), step) if (value is int or value is float) and is_finite(float(value)) else snappedf(clampf(0.0, low, high), step)


## Only what a picture may hold, whoever sent it. {} when there's nobody in it.
static func tidy(raw: Variant) -> Dictionary:
	if raw is not Dictionary or raw.get("who") is not Array:
		return {}
	var people: Array = []
	var title_ := str(raw.get("for", "")).strip_edges().replace("\n", " ").left(30)
	for row: Variant in raw.who.slice(0, PEOPLE if title_.is_empty() else PARTY):
		if row is not Dictionary:
			continue
		var held: Variant = row.get("held", "")
		var item: String = held if held is String and held.length() <= 64 and (Items.LIST.has(held) or Items.TOOLS.has(held) or held.begins_with("catch:") and Cookbook.fresh(held)) else ""
		var title := str(row.get("name", "")).strip_edges().replace("\n", " ").left(16)
		people.append({"name": title if title else "Someone", "look": Wardrobe.tidy(row.get("look")), "x": _number(row.get("x"), -6.0, 6.0), "y": _number(row.get("y"), -2.5, 2.5),
			"z": _number(row.get("z"), DEEP.x, DEEP.y + 0.5), "turn": _number(row.get("turn"), -PI, PI), "nod": _number(row.get("nod"), -1.0, 1.0),
			"sit": row.get("sit") == true, "small": row.get("small") == true, "act": int(_number(row.get("act"), 0, Gestures.CHEER, 1.0)), "held": item})
	if people.is_empty():
		return {}
	var out := {"who": people, "day": int(_number(raw.get("day"), 1, 1_000_000, 1.0)), "part": _number(raw.get("part"), 0.0, 1.0),
		"season": int(_number(raw.get("season"), 0, 3, 1.0)), "back": int(_number(raw.get("back"), 0, 2, 1.0))}
	if not title_.is_empty():
		out["for"] = title_
	if raw.get("old") is int or raw.get("old") is float:
		out["old"] = int(_number(raw.old, 1, Legends.ORDER.size(), 1.0))
	return out


static func tidy_all(raw: Variant) -> Array:
	return raw.filter(func(photo: Variant) -> bool: return photo is String and not unpack(photo).is_empty()).slice(0, KEEP) if raw is Array else []
