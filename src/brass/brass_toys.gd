class_name BrassToys
extends Node
## What turned and carved things do at home: a press spins the top, rings the bell, rocks the duck, lights the candle
## and opens the box. The host writes down when (`play` in the piece's data, or that it's `on`), and everybody works
## out the rest from the clock.

const NEAR := 26.0
const LASTS := {"spin": 15.0, "ring": 1.6, "rock": 7.0}
const WORDS := {"spin": "Spin it", "ring": "Ring it", "rock": "Give it a push", "light": "Light it", "open": "Open it"}
const WORDS_ON := {"light": "Blow it out", "open": "Close it"}

var benches: Benches
var _live := {}                      # piece id -> {p, kind, heard}


static func does(p: Base.Piece) -> String:
	return BrassData.THINGS.get(PrintData.read(p.data.get("item")).get("model", ""), {}).get("does", "")


static func words(p: Base.Piece) -> String:
	var what := does(p)
	return WORDS_ON[what] if p.data.get("on", false) and WORDS_ON.has(what) else WORDS.get(what, "")


func reset() -> void:
	_live.clear()


## Host: somebody pressed.
func play(p: Base.Piece) -> String:
	var what := does(p)
	if what.is_empty():
		return "It only stands there"
	if LASTS.has(what):
		p.data["play"] = Clock.now
		p.data["turns"] = int(p.data.get("turns", 0)) % 1000 + 1
	else:
		p.data["on"] = not p.data.get("on", false)
	return ""


# ------------------------------------------------------------------ how it looks

## From PrintLooks.furnish, for one of ours.
static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var it := PrintData.read(p.data.item)
	var model: String = it.model
	var whole := PrintLooks.mesh(p.data.item).get_aabb()
	KitchenLooks._round_shape(body, Vector3(0, whole.size.y * 0.5, 0), maxf(0.07, minf(whole.size.x, whole.size.z) * 0.46), whole.size.y)
	var turn := Node3D.new()
	root.add_child(turn)
	p.parts["turn"] = turn
	for one: Array in BrassLooks.parts(model):
		var m := base._mesh(turn, BrassLooks.part(model, one[0], it.colors[0]))
		m.set_meta("keep_color", true)
		m.position = one[2]
		p.parts["toy_" + str(one[0])] = m
	if model == "holder":
		var flame := base._mesh(turn, BrassLooks.flame())
		flame.position = BrassLooks.WICK
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.parts["flame"] = flame
		p.parts["glow"] = base._glow(root, BrassLooks.WICK + Vector3(0, 0.06, 0), Color("ffbf70"), 3.4, 0.7)
	rest(p)


## As it stands when nobody has touched it for a while.
static func rest(p: Base.Piece) -> void:
	var turn: Node3D = p.parts.get("turn")
	if turn == null:
		return
	var on: bool = p.data.get("on", false)
	turn.transform = Transform3D.IDENTITY
	if does(p) == "spin":
		turn.transform = _lying(0.0)
	if p.parts.has("toy_lid"):
		p.parts.toy_lid.rotation.x = -1.9 if on else 0.0
	if p.parts.has("flame"):
		p.parts.flame.visible = on
		p.parts.glow.visible = on


## A top on its side, rolled on by so much.
static func _lying(roll: float) -> Transform3D:
	var tilt := Basis(Vector3.UP, roll) * Basis(Vector3.BACK, BrassLooks.LEAN)
	return Transform3D(tilt, Vector3(0, 0.0, 0))


## The piece's data changed, or it was just put down.
func changed(p: Base.Piece) -> void:
	if Net.dedicated or not p.parts.has("turn"):
		return
	var what := does(p)
	if LASTS.has(what):
		var since := Clock.now - float(p.data.get("play", -99.0)) if p.data.get("play", -99.0) is float else 99.0
		if since >= 0.0 and since < float(LASTS[what]):
			_live[p.id] = {"p": p, "kind": what, "heard": int(_live.get(p.id, {}).get("heard", -1))}
			return
		rest(p)
		return
	var on: bool = p.data.get("on", false)
	var fresh: bool = not p.parts.has("toy_on")
	if fresh or bool(p.parts.toy_on) != on:
		p.parts["toy_on"] = on
		if fresh:
			rest(p)
		elif what == "open":
			p.parts.toy_lid.create_tween().tween_property(p.parts.toy_lid, "rotation:x", -1.9 if on else 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Sfx.play_at("creak" if on else "nut_knock", p.pos, -14.0, 1.5, 12.0)
		else:
			rest(p)
			Sfx.play_at("brass_puff" if not on else "tick", p.pos, -10.0, 1.0, 12.0)


func _process(_delta: float) -> void:
	if _live.is_empty() or Net.dedicated or not Net.active or benches.world.me == null:
		return
	for id: int in _live.keys():
		var row: Dictionary = _live[id]
		var p: Base.Piece = row.p
		if benches.base.pieces.get(id) != p or not p.parts.has("turn") or not is_instance_valid(p.parts.turn):
			_live.erase(id)
			continue
		var t := Clock.now - float(p.data.get("play", -99.0))
		if t < 0.0 or t >= float(LASTS[row.kind]):
			rest(p)
			_live.erase(id)
			continue
		_act(p, row, t)


func _act(p: Base.Piece, row: Dictionary, t: float) -> void:
	var turn: Node3D = p.parts.turn
	var fresh: bool = int(row.heard) != int(p.data.get("turns", 0))
	row.heard = int(p.data.get("turns", 0))
	match String(row.kind):
		"ring":
			if fresh:
				Sfx.play_at("brass_bell", p.pos + Vector3.UP * 0.2, -4.0, 1.0, 34.0)
			var much := exp(-t * 2.6)
			turn.rotation.z = 0.42 * sin(t * 17.0) * much
			turn.position = Vector3(0, 0.05 * absf(sin(t * 17.0)) * much, 0)
		"rock":
			if fresh:
				Sfx.play_at("brass_rock", p.pos, -8.0, 1.0, 14.0)
			# On a round runner it rolls: the middle of the circle stays over where it touches.
			var a := 0.40 * sin(t * 5.2) * exp(-t * 0.42)
			turn.rotation.z = -a
			var c := Vector3(0, BrassLooks.RUNNER, 0)
			turn.position = c + Vector3(a * BrassLooks.RUNNER, 0, 0) - turn.basis * c
		"spin":
			if fresh:
				Sfx.play_at("brass_top", p.pos, -8.0, 1.0, 16.0)
			_spin(turn, t)


## Up from its side, a small round walk while it stands, and at the end it falls over and rolls.
static func _spin(turn: Node3D, t: float) -> void:
	var up := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(11.5, 13.2, t))
	var tilt := lerpf(BrassLooks.LEAN, 0.05 + 0.20 * smoothstep(7.5, 11.5, t), up)
	var nod := t * (2.2 + 2.4 * smoothstep(6.0, 12.0, t))
	var whirl := 26.0 * t - 0.95 * t * t if t < 13.0 else 26.0 * 13.0 - 0.95 * 169.0 + (1.0 - exp(-(t - 13.0) * 2.0)) * 1.2
	var still := 1.0 - smoothstep(13.0, 14.9, t)
	turn.basis = Basis(Vector3.UP, nod * still) * Basis(Vector3.BACK, tilt) * Basis(Vector3.UP, whirl * still)
	var walk := 0.030 * up * smoothstep(0.3, 2.0, t)
	turn.position = Vector3(cos(t * 0.9), 0, sin(t * 0.9)) * walk
