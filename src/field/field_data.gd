class_name FieldData
extends RefCounted
## Two ways to do more with a garden. "Little tractor": rows of earth on open ground, a shed and the tractor that
## lives in it. "Farm boxes": a table where you pack what you grew for people who asked for some.

const ROW := "field_row"
const SHED := "tractor_shed"
const TABLE := "packing_table"
const KINDS := [ROW, SHED, TABLE]

const TRACTOR := "little_tractor"
const BOXES := "farm_boxes"

const PIECES := {
	ROW: {"name": "Field", "tab": "Garden", "slot": "free", "cost": {"plank": 1, "fibre": 2}, "size": Vector3(2.9, 0.30, 1.9), "dry": true,
		"about": "Six places in open ground, wide enough for the tractor. Fields join up in rows"},
	SHED: {"name": "Tractor shed", "tab": "Garden", "slot": "free", "cost": {"plank": 10, "copper": 6, "gear": 3, "circuit": 1}, "size": Vector3(2.9, 3.0, 3.3), "dry": true,
		"about": "The tractor lives here, charges and fills its water. It drives in at one end and out at the other"},
	TABLE: {"name": "Packing table", "tab": "Garden", "slot": "free", "cost": {"plank": 8, "fibre": 4, "rope": 1}, "size": Vector3(2.3, 1.67, 1.05), "dry": true,
		"about": "People ask for a box of what you grow. Pack it by hand, and somebody comes for it"},
}
const IDEAS := {
	TRACTOR: {"name": "Little tractor", "about": "On sparks: ploughs, sows, waters and picks wide fields while you drive", "price": 2800, "needs": "first_sparks", "branch": "Big plans", "card": Vector2i(0, 3), "pieces": [SHED, ROW],
		"tip": "Put the shed on open ground near your sparks. The tractor is in it"},
	BOXES: {"name": "Farm boxes", "about": "Neighbours and islanders order a wooden box of what you grew", "price": 1500, "branch": "Big plans", "card": Vector2i(1, 3), "pieces": [TABLE],
		"tip": "Put the packing table up. The first card hangs on it soon"},
}

const SOUNDS := ["tractor_putt", "tractor_horn", "field_turn", "field_seed", "field_pick", "box_put", "box_lid", "box_tie", "post_gull"]

## Sparks a second while the tractor charges in its shed.
const DRAW := 3.0
const POWER := {"draw": DRAW, "external": true, "rank": 2}
