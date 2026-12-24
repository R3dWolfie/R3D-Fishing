class_name SnowThings
## The one thing you make for the snow: a tray to slide down on. The rest lies about for nothing.

const TRAY := "snow_tray"
const ITEMS := {
	TRAY: {"name": "Snow tray", "hold": true, "about": "Click it down on snow at the top of a slope and sit on it. There's room for a friend"},
}
const RECIPES := [
	{"at": "hand", "gives": TRAY, "cost": {"wood": 3, "rope": 1}},
]


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)


static func item_mesh(_id: String) -> ArrayMesh:
	return SnowLooks.tray()
