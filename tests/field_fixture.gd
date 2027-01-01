extends "res://tests/neighbour_fixture.gd"
## A small farm on the west meadow: three strips of three fields, the shed with a full jar of sparks beside it, and
## the packing table.

const MEADOW := Vector3(-24.0, 0.0, 6.0)
const TABLE_AT := Vector3(-15.2, 0.0, 12.0)
const SHED_AT := Vector3(-24.0, 0.0, -2.6)

var land: Terrain
var ids := {}


func _init(on: Terrain) -> void:
	land = on


func ground(at: Vector3) -> Vector3:
	return Vector3(at.x, land.height(at.x, at.z), at.z)


## Nothing in the way: as if somebody had been here with an axe and a pick.
static func clear(h: Harvest) -> void:
	for i in h.spots.size():
		if h.is_there(i) and Vector2(h.spots[i].x - MEADOW.x, h.spots[i].z - MEADOW.z + 2.0).length() < 16.0:
			h.away[i] = 99999.0
			h._set_there.rpc(i, false)


## Strips run north and south, so a tractor out of the shed is in front of the middle one.
func farm(strips := 3, long := 3, plots := [], moist := 0.5) -> Dictionary:
	var fields: Array = []
	for s in strips:
		for n in long:
			var at := MEADOW + Vector3((s - (strips - 1) * 0.5) * FieldRow.SIZE.z, 0, (n - 1) * FieldRow.SIZE.x)
			var data := {"plots": [], "moisture": moist, "rich": 0}
			for i in Garden.PLACES:
				data.plots.append((plots[i % plots.size()] as Dictionary).duplicate(true) if not plots.is_empty() else Garden.empty())
			fields.append(prop(FieldData.ROW, ground(at), PI / 2, data))
	ids["fields"] = fields
	ids["shed"] = prop(FieldData.SHED, ground(SHED_AT), 0.0)
	ids["jar"] = prop("granny_jar", ground(SHED_AT + Vector3(-3.4, 0, 0.4)), 0.0, {"sparks": 2000.0})
	ids["table"] = prop(FieldData.TABLE, ground(TABLE_AT), -PI / 2)
	return ids
