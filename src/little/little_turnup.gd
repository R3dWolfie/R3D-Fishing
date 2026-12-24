class_name LittleTurnup
extends Node3D
## Where one of them turns up, and what there is to see until somebody has a look: a tail out of
## a bucket on the pier, something orange in a crab pot's rope or an old net, somebody asleep in
## a kitchen sink or in the old boat on the beach.

const HOWS := ["bucket", "pot", "net", "sink", "boat"]
const PROMPTS := {
	"bucket": "Something moves in the bucket\nE  Have a look",
	"pot": "Something is caught in the rope\nE  Untangle it",
	"net": "Something is caught in the old net\nE  Untangle it",
	"sink": "Somebody is asleep in the sink\nE  Say hello",
	"boat": "Somebody is asleep in the old boat\nE  Say hello",
}
const HEARD := {
	"bucket": "%s found somebody in a bucket",
	"pot": "%s found somebody in a crab pot's rope",
	"net": "%s found somebody in an old net",
	"sink": "%s found somebody asleep in the sink",
	"boat": "%s found somebody asleep in the old boat",
}
const BUCKETS := [Vector3(1.06, Scenery.DECK, -43.4), Vector3(-1.06, Scenery.DECK, -47.4), Vector3(1.06, Scenery.DECK, -39.4), Vector3(-1.06, Scenery.DECK, -55.4), Vector3(1.06, Scenery.DECK, -51.2)]
const SINK := Vector3(-0.51, 0.885, 0.0)              # in the counter with a sink
const BOAT := Vector3(15.0, 0.0, -29.0)               # Scenery puts it there
const ROPE := Color("e6d6ae")
const NET := Color("3f8f86")
const TIN := Color("8fa9b5")

var little: Little
var body: LittleBody
var _shown := {}
var _prop: Node3D
var _calls := 4.0


static func tidy(raw: Variant, n: int) -> Dictionary:
	if raw is not Dictionary or raw.get("how") not in HOWS or raw.get("at") is not Vector3 or not raw.at.is_finite() or n >= LittleCare.ORDER.size():
		return {}
	var turn: Variant = raw.get("yaw")
	return {"n": n, "how": raw.how, "at": raw.at, "yaw": turn if turn is float and is_finite(turn) else 0.0, "piece": int(raw.get("piece", 0))}


# ------------------------------------------------------------------ the host picks a place

## Somewhere nobody stands and watches right now, or {} and it's tried again.
func choose(n: int) -> Dictionary:
	match n:
		0:
			for at: Vector3 in BUCKETS:
				if _free(at, 0.9) and _unseen(at):
					return _row(n, "bucket", at, 0.4)
		1:
			for id: int in little.world.finds.records:
				var r: Dictionary = little.world.finds.records[id]
				if r.kind == "pot" and _unseen(r.at):
					return _row(n, "pot", Vector3(r.at.x + 0.55, 0.0, r.at.z), 0.8, id)
			for i in 40:
				var at := Vector3(5.5 + (i % 10) * 0.9, 0, -25.0 - (i / 10) * 1.6)
				at.y = little.world.terrain.height(at.x, at.z)
				if at.y > 0.12 and at.y < 0.5 and _free(at, 1.2) and _unseen(at):
					return _row(n, "net", at, 2.2)
		2:
			for p: Base.Piece in little.world.base.pieces.values():
				if p.kind == "kitchen" and _unseen(p.pos) and not little.world.base.is_wet(p.pos + Vector3.UP):
					return _row(n, "sink", p.pos + SINK.rotated(Vector3.UP, p.yaw), p.yaw, p.id)
			var at := boat_seat()
			if _free(at, 0.8) and _unseen(at):
				return _row(n, "boat", at, 2.2)
	return {}


static func _row(n: int, how: String, at: Vector3, yaw: float, piece := 0) -> Dictionary:
	return {"n": n, "how": how, "at": at, "yaw": yaw, "piece": piece}


## The old boat lies on its side a little.
func _aboard() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.BACK, 0.16), Vector3(BOAT.x, little.world.terrain.height(BOAT.x, BOAT.z) - 0.1, BOAT.z))


## On the last of its benches, between the oars.
func boat_seat() -> Vector3:
	return _aboard() * Vector3(-0.06, 0.785, 1.90)


func _free(at: Vector3, wide: float) -> bool:
	for p: Base.Piece in little.world.base.pieces.values():
		if p.pos.distance_squared_to(at) < (wide + 0.5) * (wide + 0.5):
			return false
	return true


func _unseen(at: Vector3) -> bool:
	return little.nearest(at, 7.0) == null


## The counter was taken down, or the pot pulled in: it finds another place.
func still_there(row: Dictionary) -> bool:
	match row.how:
		"sink": return little.world.base.pieces.has(row.piece) and little.world.base.pieces[row.piece].kind == "kitchen"
		"pot": return little.world.finds.records.has(row.piece)
	return true


# ------------------------------------------------------------------ what there is to see

func show_it(row: Dictionary) -> void:
	if row == _shown:
		return
	_shown = row.duplicate()
	if _prop != null:
		_prop.queue_free()
		_prop = null
		body = null
	if row.is_empty() or Net.dedicated:
		return
	_prop = Node3D.new()
	add_child(_prop)
	_prop.global_transform = Transform3D(_lie_of(row), row.at)
	var how: String = row.how
	var k := MeshKit.new()
	match how:
		"bucket": _bucket(k)
		"pot": _rope(k)
		"net": _net(k)
		"sink": _suds(k)
		"boat": _sack(k)
	k.soften()
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	mi.material_override = Scenery.material()
	mi.name = "Things"
	Settings.draw_until(mi, 70.0)
	_prop.add_child(mi)
	body = LittleBody.new()
	_prop.add_child(body)
	body.setup(LittleCare.ORDER[row.n], 0.0, false, true)
	_pose(how)


## Level, or the way the beach or the boat lies there.
func _lie_of(row: Dictionary) -> Basis:
	var turn := Basis(Vector3.UP, row.yaw)
	if row.how == "boat":
		return _aboard().basis
	if row.how != "net":
		return turn
	var land := little.world.terrain
	var up := Vector3(land.height(row.at.x - 0.3, row.at.z) - land.height(row.at.x + 0.3, row.at.z), 0.6, land.height(row.at.x, row.at.z - 0.3) - land.height(row.at.x, row.at.z + 0.3)).normalized()
	return Basis(Quaternion(Vector3.UP, up)) * turn


static func _bucket(k: MeshKit) -> void:
	k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.37, 0), 0.185, 0.245, 24, TIN, false)
	k.rod(Vector3(0, 0.012, 0), Vector3(0, 0.03, 0), 0.18, 0.185, 24, TIN.darkened(0.3))
	k.rod(Vector3(0, 0.29, 0), Vector3(0, 0.30, 0), 0.222, 0.224, 24, Color("5fb3bd"))
	k.hoop(Vector3(0, 0.372, 0), 0.243, 0.016, TIN.lightened(0.2), Basis.IDENTITY, 28, 7)
	k.hoop(Vector3(0, 0.12, 0), 0.206, 0.011, TIN.lightened(0.1), Basis.IDENTITY, 28, 6)
	# The handle hangs down at one side.
	for i in 12:
		var a := PI * i / 12.0
		var b := PI * (i + 1) / 12.0
		k.rod(Vector3(cos(a) * 0.255, 0.35 - sin(a) * 0.20, 0.03 + sin(a) * 0.20), Vector3(cos(b) * 0.255, 0.35 - sin(b) * 0.20, 0.03 + sin(b) * 0.20), 0.011, 0.011, 6, TIN.darkened(0.25))
	for i in 7:
		var a := i * 2.4
		k.blob(Vector3(sin(a) * 0.36, 0.006, cos(a) * 0.36), Vector3(0.05, 0.008, 0.042) * (1.0 + 0.4 * (i % 3)), Color("6f97a6"), 4, 9)


## A rope along these points.
static func _cord(k: MeshKit, along: PackedVector3Array, thick: float, c: Color, sides := 6) -> void:
	for i in along.size() - 1:
		k.rod(along[i], along[i + 1], thick, thick, sides, c)


static func _cork(k: MeshKit, at: Vector3, dir: Vector3, c := Color("c98a55")) -> void:
	var half := dir.normalized() * 0.042
	k.rod(at - half, at + half, 0.028, 0.028, 12, c)
	k.rod(at - half * 0.35, at + half * 0.35, 0.030, 0.030, 12, Color("f3ead8"))


## The pot's rope, a few times round its middle, up to a cork and down to the pot.
static func _rope(k: MeshKit) -> void:
	var shape := LittleShape.new(0.0)
	var along := PackedVector3Array()
	for i in 8:
		along.append(Vector3(0.05 + 0.02 * i, 0.115 - 1.0 + 0.125 * i, -0.18 + 0.02 * i))
	for i in 74:
		var t := i / 73.0
		var z := lerpf(0.0, 0.24, t) + 0.018 * sin(i * 0.9)
		var r := shape.thick(maxf(z, 0.0) / shape.back) * shape.h + 0.009
		var a := -0.7 + t * TAU * 4.2
		along.append(Vector3(cos(a) * r * shape.wide, 0.115 + sin(a) * r * shape.high, z))
	var from := along[-1]
	var to := Vector3(0.36, 0.035, 0.46)
	for i in range(1, 9):
		var t := i / 8.0
		along.append(from.lerp(to, t) + Vector3(0, 0.03 * sin(PI * t), 0.05 * sin(t * TAU)))
	_cord(k, along, 0.0095, ROPE)
	_cork(k, to + Vector3(0.03, 0.0, 0.02), Vector3(1, 0.2, 0.7), Color("e2604f"))


## A piece of old net, thrown over all of it but the face.
static func _net(k: MeshKit) -> void:
	var shape := LittleShape.new(0.0)
	const GAP := 0.058
	var knots := {}
	for j in 24:
		for i in range(-7, 8):
			var at := Vector2((i + 0.5 * (j % 2)) * GAP, 0.035 + j * GAP * 0.62)
			var edge := 0.31 + 0.035 * sin(j * 1.7) + 0.02 * sin(i * 2.3)
			if absf(at.x) < edge - 0.07 * smoothstep(0.12, 0.0, at.y) and at.y < 0.70 + 0.04 * sin(i * 1.9):
				knots[Vector2i(i, j)] = at
	var tied := {}
	for key: Vector2i in knots:
		for i: int in ([key.x, key.x + 1] if key.y % 2 else [key.x - 1, key.x]):
			var next: Variant = knots.get(Vector2i(i, key.y + 1))
			if next == null:
				continue
			var along := PackedVector3Array()
			for n in 4:
				along.append(_over(shape, (knots[key] as Vector2).lerp(next, n / 3.0)))
			_cord(k, along, 0.0042, NET, 4)
			tied[along[0]] = true
			tied[along[-1]] = true
	for at: Vector3 in tied:
		k.blob(at, Vector3.ONE * 0.0075, NET.darkened(0.12), 3, 5)
	for row: Array in [[-0.31, 0.24, 1.2], [-0.33, 0.52, 1.7], [0.33, 0.36, 1.9], [0.24, 0.70, 0.5]]:
		_cork(k, Vector3(row[0], 0.029, row[1]), Vector3(sin(row[2]), 0, cos(row[2])))


## How high the net lies there: over its back like a tent, and flat on the sand beside it.
static func _over(shape: LittleShape, at: Vector2) -> Vector3:
	var y := 0.007
	for i in range(-3, 4):
		for j in range(-3, 4):
			var p := at + Vector2(i, j) * 0.022
			var r := shape.h * 1.22
			if p.y < 0.0:
				r *= sqrt(maxf(1.0 - pow(p.y / (shape.snout * shape.h), 2.0), 0.0))
			else:
				r *= shape.thick(p.y / shape.back) if p.y < shape.back else 0.0
			var x := p.x / maxf(r * shape.wide, 0.001)
			if absf(x) < 1.0:
				# Its middle comes down to the sand towards the tail.
				var middle := lerpf(shape.under(0.0), r * shape.high, smoothstep(0.0, 0.45, (p.y - shape.h * 0.62) / (shape.back + shape.fan - shape.h * 0.62)))
				y = maxf(y, middle + r * shape.high * sqrt(1.0 - x * x) + 0.010 - 2.2 * p.distance_to(at))
	return Vector3(at.x, y, at.y)


static func _suds(k: MeshKit) -> void:
	for i in 26:
		var a := i * 2.4
		var far := 0.15 + 0.0075 * i
		k.blob(Vector3(sin(a) * far, 0.004 + 0.012 * (i % 3), cos(a) * far * 0.62), Vector3.ONE * (0.022 + 0.010 * ((i * 7) % 4)), Color("eef8fb") if i % 3 else Color("d8eef6"), 6, 10)
	# And some on its head.
	for row: Array in [[0.0, 0.262, 0.05, 0.034], [0.043, 0.250, 0.075, 0.025], [-0.035, 0.254, 0.085, 0.027], [0.012, 0.302, 0.062, 0.021]]:
		k.blob(Vector3(row[0], row[1], row[2]), Vector3.ONE * float(row[3]), Color("eef8fb"), 6, 10)


static func _sack(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.012, 0.0), Vector3(0.31, 0.040, 0.22), Color("d9c492"), 6, 16)
	k.blob(Vector3(0.05, -0.05, 0.20), Vector3(0.21, 0.10, 0.035), Color("cdb682"), 6, 12)


func _pose(how: String) -> void:
	var t := Clock.now
	var fit := fposmod(t, 5.5)
	var stir := smoothstep(0.0, 0.3, fit) * (1.0 - smoothstep(1.5, 2.1, fit))
	match how:
		"bucket":
			# Head down, tail up.
			body.fins = LittleBody.Fins.TUCK
			body.flare = 0.1
			body.pace = 0.25 + 0.75 * stir
			body.transform = Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.10), Vector3(0, 0.165 + 0.02 * stir, 0))
			body.straighten()
			(_prop.get_node("Things") as Node3D).rotation = Vector3(0.05 * sin(t * 17.0), 0, 0.045 * sin(t * 21.0)) * stir
		"pot":
			_prop.position.y = Ocean.height(_prop.position.x, _prop.position.z)
			body.pace = 0.2 + 0.8 * stir
			body.transform = Transform3D(Basis(Vector3.BACK, 0.35 * sin(t * 13.0) * stir), Vector3(0, 0.115, 0))
			body.straighten()
		"net":
			body.fins = LittleBody.Fins.STAND
			body.transform = Transform3D(Basis(Vector3.BACK, 0.10 * sin(t * 14.0) * stir), Vector3(0, body.height(), 0))
			body.rest(0.4 * sin(t * 11.0) * stir, 0.0)
		_:
			body.asleep = 1.0
			body.fins = LittleBody.Fins.TUCK
			body.flare = 0.35
			# Facing whoever finds it, its chin on the edge.
			body.transform = Transform3D(Basis(Vector3.UP, PI - 0.45), Vector3(0.02, body.height() + (0.012 if how == "sink" else 0.03), 0.05))
			body.rest(-3.1, 0.0, 1.0)


func step(delta: float) -> void:
	if _prop == null or little.world.me == null:
		return
	var far := little.world.me.global_position.distance_to(_shown.at)
	_prop.visible = far < 120.0
	if not _prop.visible:
		return
	var how: String = _shown.how
	if how not in ["sink", "boat"]:
		var near := little.nearest(_shown.at, 6.0)
		body.gaze = Vector2.ZERO
		if near != null and how != "bucket":
			var dir := (body.global_transform.affine_inverse() * (near.global_position + Vector3.UP * Player.EYE)).normalized()
			body.gaze = Vector2(dir.x, dir.y) if dir.z < 0.3 else Vector2.ZERO
	_pose(how)
	# Now and then you can hear it.
	_calls -= delta
	if _calls < 0.0 and far < 14.0:
		_calls = randf_range(6.0, 10.0)
		Sfx.play_at("little_bucket" if how == "bucket" else ("little_purr" if how in ["sink", "boat"] else "little_chirp"), _shown.at, -9.0, 1.15, 16.0)
