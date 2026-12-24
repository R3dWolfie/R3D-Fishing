class_name LittleHabits
extends RefCounted
## Two things they do without being asked. Now and then one of them has its head stuck in
## something it found, and somebody has to pull it off. And after a good day one of them comes
## with something in its mouth and looks at whoever's there until they take it.

const THINGS := ["bucket", "pot", "ring"]          # what gets stuck on whom: small, middle, big
const STUCK := {
	"bucket": "Its head is stuck in a bucket\nE  Pull it off",
	"pot": "Its nose is stuck in a crab pot\nE  Pull it off",
	"ring": "A swim ring is stuck on its nose\nE  Pull it off",
}
const FREED := {"bucket": "The bucket goes back to the pier", "pot": "The pot goes back in the shed", "ring": "The ring goes back on its hook"}
const BRINGS := [
	["driftwood", "sea_glass_foam", "sea_glass_fern", "sea_glass_honey", "coconut"],
	["driftwood", "sea_glass_foam", "sea_glass_rose", "rope", "scrap", "mermaid_purse"],
	["scrap", "copper_ore", "crystal", "mermaid_purse", "sand"],
]
const OFTEN := 0.55                                # a good day, and maybe something in its mouth the next
const GETS_STUCK := 0.22

static var luck := 1.0                             # tests that are about something else turn it off
static var _meshes := {}


static func size_of(one: LittleOne) -> int:
	return 0 if one.small() else (1 if not one.carries() else 2)


static func may_bring(item: String) -> bool:
	return item.is_empty() or Items.LIST.has(item) and BRINGS.any(func(row: Array) -> bool: return item in row)


## Host, every morning, for each of them.
static func morning(one: LittleOne) -> void:
	var r := one.record
	if r.stuck != "":
		r.stuck = ""                               # it got rid of it somehow
	elif Clock.day() - int(r.found) >= 2 and int(r.pulls) == 0 and one.doing != LittleOne.Do.CARRY and randf() < GETS_STUCK * luck \
			and not one.little.ones.any(func(other: LittleOne) -> bool: return other.record.stuck != ""):
		r.stuck = THINGS[size_of(one)]
	if r.brings == "" and r.stuck == "" and int(r.day) == Clock.day() - 1 and float(r.score) >= 1.0 and randf() < OFTEN * luck:
		var row: Array = BRINGS[size_of(one)].filter(func(id: String) -> bool: return Items.LIST.has(id))
		r.brings = row.pick_random()


## Host: somebody pulls it off, or takes what it holds.
static func help(who: Player, one: LittleOne, action: String) -> String:
	var r := one.record
	if action == "unstick":
		if r.stuck == "":
			return "Somebody was quicker"
		r.stuck = ""
		one.little.played(one, who.id)
		one.little.plop(one.n, one.head())
	else:
		var item: String = r.brings
		if item == "":
			return "Somebody was quicker"
		r.brings = ""
		one.little.world.base._give.rpc_id(who.id, {item: 1})
		one.little._glad.rpc(one.n)
		one.little.share(one.n)
	return ""


# ------------------------------------------------------------------ on screen

## What's on its head or in its mouth, as a part of its body.
static func dress(one: LittleOne) -> void:
	var body := one.body
	var want := String(one.record.get("stuck", ""))
	if want == "" and one.record.get("brings", "") != "":
		want = "brings:" + String(one.record.brings)
	var key := "%s %.3f" % [want, one.shape.grown]
	if body.get_meta("holds", " 0") == key:
		if want in THINGS:
			var thing: Node3D = body.get_node_or_null("Holds")
			if thing != null:
				# It wobbles about with it.
				thing.rotation.z = 0.10 * sin(Clock.now * 5.0 + one.n) * maxf(0.0, sin(Clock.now * 0.9 + one.n))
		return
	body.set_meta("holds", key)
	var old := body.get_node_or_null("Holds")
	if old != null:
		old.name = "Gone"
		old.queue_free()
	if want == "" or Net.dedicated:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Holds"
	var h := one.shape.h
	if want.begins_with("brings:"):
		mi.mesh = Items.mesh_of(want.trim_prefix("brings:"))
		var box := mi.mesh.get_aabb()
		var size := clampf(h * 0.95, 0.15, 0.46) / maxf(box.get_longest_axis_size(), 0.01)
		var lips := one.shape.skin(Vector2(0.0, -0.27))
		mi.transform = Transform3D(Basis(Vector3.UP, 0.5).scaled(Vector3.ONE * size), lips + Vector3(0, 0, -h * 0.10))
		mi.position -= mi.basis * box.get_center()
	else:
		mi.mesh = _mesh(want)
		mi.position = Vector3(0, -one.shape.drop * h * 0.4, -h * 0.05)
		mi.scale = Vector3.ONE * h
		if want == "ring":
			mi.position.z = -one.shape.snout * h * 0.58
	mi.material_override = Scenery.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mi)


## In half heads, its nose towards -Z.
static func _mesh(what: String) -> ArrayMesh:
	if not _meshes.has(what):
		var k := MeshKit.new()
		match what:
			"bucket":
				var tin := LittleTurnup.TIN
				k.rod(Vector3(0, 0.05, -1.75), Vector3(0, 0, -0.12), 0.92, 1.24, 24, tin, false)
				k.rod(Vector3(0, 0.05, -1.77), Vector3(0, 0.05, -1.70), 0.90, 0.92, 24, tin.darkened(0.12))
				k.hoop(Vector3(0, 0, -0.12), 1.24, 0.085, tin.lightened(0.2), Basis(Vector3.RIGHT, PI * 0.5), 28, 7)
				k.hoop(Vector3(0, 0.03, -1.18), 1.04, 0.05, tin.lightened(0.1), Basis(Vector3.RIGHT, PI * 0.5), 28, 6)
				for i in 12:
					var a := PI * i / 12.0
					var b := PI * (i + 1) / 12.0
					k.rod(Vector3(cos(a) * 1.28, -sin(a) * 1.25, -0.14 - sin(a) * 0.35), Vector3(cos(b) * 1.28, -sin(b) * 1.25, -0.14 - sin(b) * 0.35), 0.05, 0.05, 6, tin.darkened(0.25))
			"pot":
				# A wicker crab pot, its mouth just wide enough.
				var wood := LittleNest.WICKER
				for i in 5:
					var z := -0.55 - i * 0.36
					k.hoop(Vector3(0, -0.05, z), [0.96, 1.12, 1.16, 1.08, 0.80][i], 0.065, wood.darkened(0.12 * (i % 2)), Basis(Vector3.RIGHT, PI * 0.5), 26, 7)
				for i in 14:
					var a := TAU * i / 14.0
					var out := Vector3(cos(a), sin(a), 0)
					var last := out * 0.96 + Vector3(0, -0.05, -0.55)
					for row: Array in [[1.12, -0.91], [1.16, -1.27], [1.08, -1.63], [0.80, -1.99], [0.30, -2.16]]:
						var next: Vector3 = out * float(row[0]) + Vector3(0, -0.05, row[1])
						k.rod(last, next, 0.042, 0.042, 5, wood.lightened(0.08))
						last = next
				k.blob(Vector3(0, -0.05, -2.18), Vector3(0.36, 0.36, 0.09), wood.darkened(0.15), 5, 12)
			"ring":
				# One smooth ring, painted red and white in turns.
				const STEPS := 48
				const SIDES := 12
				var on := func(step: int, side: int) -> Vector3:
					var a := TAU * step / STEPS
					var b := TAU * side / SIDES
					return Vector3(cos(a), sin(a), 0) * (0.86 + 0.21 * cos(b)) + Vector3(0, 0, 0.21 * sin(b))
				for i in STEPS:
					var c := Color("e2604f") if (i / 6) % 2 else Color("fbf0dc")
					var inside := Vector3(cos(TAU * (i + 0.5) / STEPS), sin(TAU * (i + 0.5) / STEPS), 0) * 0.86
					for side in SIDES:
						k.quad_out(on.call(i, side), on.call(i + 1, side), on.call(i + 1, side + 1), on.call(i, side + 1), c, inside)
				k.hoop(Vector3.ZERO, 1.08, 0.028, LittleNest.ROPE, Basis(Vector3.RIGHT, PI * 0.5), 28, 5)
		k.soften()
		_meshes[what] = k.commit()
	return _meshes[what]
