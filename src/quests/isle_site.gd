class_name IsleSite
extends Node3D
## Grounded places used by both the scenery and the host's checks.

const HOUSE := [Vector2(-6, -7), Vector2(7, -5), Vector2(13, -8), Vector2(-6, -5), Vector2(-4, -8)]
const WORK := [Vector2(-3, 1), Vector2(0, 3), Vector2(13, 0), Vector2(-4, 3), Vector2(-5, 0)]
const FISH := [Vector2(2, 16), Vector2(5, 18), Vector2(0, 8), Vector2(4, 16), Vector2(3, 17)]
const FIRE := [Vector2(-6, 9), Vector2(5, 9), Vector2(7, 11), Vector2(-5, 9), Vector2(-7, 6)]
const PLOT := [Vector2(6, 5), Vector2(10, 5), Vector2(13, 7), Vector2(4, 6), Vector2(5, 7)]
## Where each islander rolls out a bed, from their fire: close enough to feel it, off the paths.
const BED := [Vector2(-2.4, 0.6), Vector2(1.8, -2.0), Vector2(-2.2, -0.4), Vector2(-1.0, -2.2), Vector2(-2.4, 0.6)]
## A second log for visitors, across the fire from the islander's, from the middle of the fire ring.
const GUEST_LOG := [Vector2(1.15, 0.05), Vector2(1.15, 0.05), Vector2(0.0, -1.15), Vector2(1.15, 0.05), Vector2(1.15, 0.05)]
const FISHING := [Vector2(10, -25), Vector2(-11, -24), Vector2(-25, -8), Vector2(4, -24), Vector2(13, -23)]
const CLUES := [{"ribbon": Vector2(6, -10)}, {"cup": Vector2(-10, -7)}, {},
	{"tag": Vector2(7, -8), "hat": Vector2(-22.0, 12.3)}, {"measure": Vector2(-9.8, -11.0)}]
const RESOURCE := [
	[Vector2(-11, 5), Vector2(9, 11), Vector2(9, -4), Vector2(-10, 11)],
	[Vector2(-3, 4), Vector2(-8, 6), Vector2(-4, -6), Vector2(-11, -3)],
	[Vector2(-6, 6), Vector2(7, 3), Vector2(4, -13), Vector2(-8, -13)],
	[Vector2(8, 3), Vector2(11, 8), Vector2(-9, 4), Vector2(-5, -13)],
	[Vector2(1, -4), Vector2(-13, 1), Vector2(9, 2), Vector2(-8, 10)],
]

var world: World
var index := 0
var center := Vector2.ZERO
var home: Vector3
var cover: Vector3
var work: Vector3
var fish: Vector3
var fire: Vector3
var plot: Vector3
var secret: Vector3
var bed: Vector3
var bed_face := Vector3.BACK
var seat: Vector3                  # the visitors' log, across the fire from the islander
var seat_face := Vector3.FORWARD
var spring := Vector3.INF          # warm water to sit in, on Kettle Bank
var ladders: Array = []            # [foot, top, inward]
var marks: Dictionary = {}
var lost_hat: MeshInstance3D
var hat_tie: MeshInstance3D
var resources: Array[Vector3] = []
var resource_meshes: Array[MeshInstance3D] = []
var plot_mark: MeshInstance3D
var actor: IsleResident
var note: IsleNote                 # on the front door while they're out for a meal
var blockers: Array[Vector4] = []


func setup() -> void:
	home = ground(HOUSE[index])
	cover = home + Vector3(0.82, 0.0, 3.7)
	cover.y = world.terrain.height(cover.x, cover.z)
	work = ground(WORK[index])
	fish = ground(FISH[index])
	fire = ground(FIRE[index])
	plot = ground(PLOT[index])
	var ring := fire + Vector3(0.85, 0.0, 0.15)
	bed = ground(FIRE[index] + BED[index])
	bed_face = Vector3(ring.x - bed.x, 0.0, ring.z - bed.z).normalized()
	seat = ground(FIRE[index] + Vector2(0.85, 0.15) + GUEST_LOG[index])
	seat_face = Vector3(ring.x - seat.x, 0.0, ring.z - seat.z).normalized()
	if index == 1:
		# The pool only shows where the ground dips under its surface: soak in the deepest part.
		var surface := ground(Vector2(-7, 1)).y + 0.09
		var deepest := ground(Vector2(-7, 1))
		for x in range(-6, 7):
			for z in range(-6, 7):
				var at := Vector2(-7, 1) + Vector2(x, z) * 0.4
				if at.distance_to(Vector2(-7, 1)) < 2.6 and ground(at).y < deepest.y:
					deepest = ground(at)
		spring = Vector3(deepest.x, surface, deepest.z)
	secret = ground(FISHING[index])
	secret.y = clampf(secret.y + 1.4, -6.5, -1.6)
	for key: String in CLUES[index]:
		var at := ground(CLUES[index][key])
		marks[key] = at + Vector3.UP * (0.35 if key in ["hat", "cup"] else 1.05)
	for at: Vector2 in RESOURCE[index]:
		resources.append(ground(at))
	actor = IsleResident.new()
	actor.site = self
	add_child(actor)
	IsleModels.dress(self)
	if not Net.dedicated:
		note = IsleNote.on_door(self)
		add_child(note)


func ground(by: Vector2) -> Vector3:
	var p := center + by
	return Vector3(p.x, world.terrain.height(p.x, p.y), p.y)


func blocks(at: Vector3, reach: float) -> bool:
	for b in blockers:
		if absf(at.y - b.y) < 3.1 and Vector2(at.x - b.x, at.z - b.z).length() < b.w + reach:
			return true
	return false
