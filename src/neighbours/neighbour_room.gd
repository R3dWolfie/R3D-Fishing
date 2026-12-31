class_name NeighbourRoom
extends RefCounted
## The mat points to a doorway. Search inward on that storey, using the same
## slots as the hammer. Doors divide rooms even when their leaves are open.

const MAX_CELLS := Base.MAX_PIECES
const LIGHTS := ["lamp", "wall_lantern", "moon_lamp", "candle", "work_light", "crystal_lamp",
	"garden_light", "shell_lamp", "petal_lamp", "string_lights", "fireplace",
	"paper_lamp", "chandelier", "sea_glass_lamp", "wax_lantern", DeepData.LAMP, SeaPower.JELLY, "clam_light"]
const PLANTS := ["planter", "flower_bed", "pot", "vase", "rose_trellis", "tree_palm", "tree_pine"] + Orchard.KINDS + DeckData.FLOWERY
const DOORS := ["door", "gate"]

var base: Base
var free: Dictionary = {}
var kinds: Dictionary = {}
var dirty := true
var _enclosed: Dictionary = {}


func index() -> void:
	if not dirty:
		return
	dirty = false
	free.clear()
	kinds.clear()
	_enclosed.clear()
	for p: Base.Piece in base.pieces.values():
		if Pieces.LIST[p.kind].slot == "free":
			var list: Array = free.get_or_add(cell_at(p.pos), [])
			list.append(p)
		var group: Array = kinds.get_or_add(p.kind, [])
		group.append(p)


static func cell_at(at: Vector3) -> Vector3i:
	return Pieces.cell_of(at + Vector3.UP * 0.57)


func edge(cell: Vector3i, d: int) -> Base.Piece:
	return base.piece_in(Base.edge_key(cell, d))


func mostly_wall(kind: String) -> bool:
	return kind in DOORS or Pieces.role(kind) in ["wall", "window"]


func covered(c: Vector3i) -> bool:
	var at := Pieces.center(c) + Vector3.UP * 1.2
	if base.world.caves.is_inside(at) and base.world.cover_at(at) > 0.40:
		return true
	return base.is_room(c) or Pieces.role(base.kind_in(Base.key(c + Vector3i.UP, 1))) == "roof" 		or Pieces.role(base.kind_in(Base.key(c + Vector3i.UP, 0))) in ["floor", "hatch"]


func inspect(mat: Base.Piece, fresh := false) -> Dictionary:
	index()
	var candidates: Array = []
	var c := cell_at(mat.pos)
	for side: Vector3i in [Vector3i.ZERO, Pieces.DIRS[0], Pieces.DIRS[1], Pieces.DIRS[2], Pieces.DIRS[3]]:
		var door_cell := c + side
		for d in 4:
			var p := edge(door_cell, d)
			var step := Pieces.center(door_cell) + Vector3(Pieces.DIRS[d]) * 1.5
			var gap := mat.pos.distance_squared_to(step)
			if gap > 1.75 ** 2:
				continue
			if p != null and p.kind in DOORS:
				candidates.append([door_cell, gap, step, p.id])
			elif p != null and p.kind == ReefHome.DOOR and base.is_room(door_cell):
				candidates.append([door_cell, gap, step, 0])         # a home on the sea floor has its sea door
			elif base.is_dug(door_cell) and not base.is_room(door_cell + Pieces.DIRS[d]) and base.side_open(door_cell, d):
				candidates.append([door_cell, gap, step, 0])
		var below := door_cell - Vector3i.UP
		var hatch := base.piece_in(Base.key(door_cell, 0))
		if hatch != null and hatch.kind == "hatch" and base.is_room(below):
			var top := Pieces.center(door_cell)
			var gap := mat.pos.distance_squared_to(top)
			if gap <= 1.85 ** 2:
				candidates.append([below, gap, Pieces.center(below), 0])
		# A mat on the lower side of an entrance works too.
		if base.is_room(door_cell) and base.has_hatch(door_cell + Vector3i.UP):
			var under := Pieces.center(door_cell)
			var gap := mat.pos.distance_squared_to(under)
			if gap <= 1.85 ** 2:
				candidates.append([door_cell, gap, under, 0])
	if candidates.is_empty():
		return {"why": "Put the mat by a door, gate or room hatch"}
	var best: Dictionary = {}
	var best_score := -INF
	for entry: Array in candidates:
		var inside: Vector3i = entry[0]
		var result: Dictionary = _enclosed[inside].duplicate() if _enclosed.has(inside) and not fresh else _inside(inside)
		result.entry_cell = inside
		var score: float = result.score * 5.0 - entry[1]
		if score > best_score:
			best_score = score
			best = result
			best.entry = entry[2]
			best.door = entry[3]
	return best


func _inside(start: Vector3i) -> Dictionary:
	var room := {"why": "", "score": 0, "entry_cell": start, "cells": {}, "bed": 0, "light": 0,
		"seat": 0, "lights": [], "plants": false, "windows": 0, "paint": false, "stairs": false,
		"pod": base.is_pod(start), "cave": base.is_dug(start) or base.world.caves.is_inside(Pieces.center(start) + Vector3.UP), "high": start.y > 0, "view": false}
	var built_in := base.is_room(start)
	var todo: Array[Vector3i] = [start]
	room.cells[start] = true
	var open := false
	var no_roof := false
	var roof_over_bed := true
	var for_two := false
	var i := 0
	while i < todo.size():
		var c := todo[i]
		i += 1
		var roof := covered(c)
		no_roof = no_roof or not roof
		for p: Base.Piece in free.get(c, []):
			for_two = for_two or Bedding.for_two(p.kind)
			if p.kind == "bed":
				if room.bed == 0:
					room.bed = p.id
				roof_over_bed = roof_over_bed and roof
			if p.kind in LIGHTS:
				room.lights.append(p.id)
				if room.light == 0:
					room.light = p.id
			if Pieces.LIST[p.kind].has("seat") and room.seat == 0:
				room.seat = p.id
			room.plants = room.plants or p.kind in PLANTS
			room.paint = room.paint or int(p.data.get("color", -1)) >= 0
		var floor_piece := base.piece_in(Base.key(c, 0))
		if floor_piece != null:
			room.paint = room.paint or int(floor_piece.data.get("color", -1)) >= 0
		var volume := base.kind_in(Base.key(c, 1))
		room.stairs = room.stairs or Pieces.role(volume) == "stairs"
		for d in 4:
			var side := c + Pieces.DIRS[d]
			var p := edge(c, d)
			if p != null and mostly_wall(p.kind):
				room.paint = room.paint or int(p.data.get("color", -1)) >= 0
				if Pieces.role(p.kind) == "window":
					room.windows += 1
					room.view = room.view or sea_facing(c, d)
				continue
			if room.cells.has(side):
				continue
			if built_in and not base.is_room(side):
				continue
			if room.cave and not built_in and base.world.is_rock(Pieces.center(side) + Vector3.UP * 1.1):
				continue
			if not built_in and (not has_floor(side) or not covered(side) and not _bounds_room(side)):
				open = true
				continue
			if todo.size() == MAX_CELLS:
				open = true
				continue
			room.cells[side] = true
			todo.append(side)
	if not has_floor(start):
		room.why = "The room needs a floor"
	elif room.bed > 0 and not roof_over_bed:
		room.why = "It needs a roof over the bed"
	elif open:
		room.why = "A wall is missing around the room"
	elif no_roof:
		room.why = "The room needs a roof"
	elif room.bed == 0:
		room.why = "The bed for two is yours. A neighbour needs a bed too" if for_two else "The room needs a bed"
	elif room.light == 0:
		room.why = "The room needs a light"
	elif room.seat == 0:
		room.why = "The room needs a seat"
	room.score = (2 if not open else 0) + (2 if not no_roof else 0) + int(room.bed > 0) + int(room.light > 0) + int(room.seat > 0)
	if room.why.is_empty():
		room.score = 12
		for d in 4:
			var side := start + Pieces.DIRS[d]
			var here := base.kind_in(Base.key(side, 1))
			var below := base.kind_in(Base.key(side - Vector3i.UP, 1))
			room.stairs = room.stairs or Pieces.role(here) == "stairs" or Pieces.role(below) == "stairs"
			room.view = room.view or sea_facing(start, d)
		var shared := room.duplicate()
		for cell: Vector3i in room.cells:
			_enclosed[cell] = shared
	return room


func _bounds_room(cell: Vector3i) -> bool:
	for d in 4:
		if mostly_wall(base.kind_in(Base.edge_key(cell, d))):
			return true
	return false


func has_floor(c: Vector3i) -> bool:
	if base.is_room(c) or Pieces.role(base.kind_in(Base.key(c, 0))) in ["floor", "hatch"]:
		return true
	var at := Pieces.center(c)
	var floor_y := base.world.ground_at(at + Vector3.UP * 1.2)
	return absf(floor_y - at.y) <= 0.55 and not base.is_wet(Vector3(at.x, floor_y + 0.18, at.z))


func sea_facing(c: Vector3i, d: int) -> bool:
	var side := Pieces.center(c) + Vector3(Pieces.DIRS[d]) * 10.0
	return base.world.terrain.height(side.x, side.z) < 0.28
