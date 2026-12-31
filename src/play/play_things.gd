class_name PlayThings
## What you need for doing nothing in particular: four instruments and a kite, what they cost and
## what a player keeps of it.

const GUITAR := "nut_guitar"
const FLUTE := "reed_flute"
const DRUM := "stump_drum"
const RATTLE := "shell_rattle"
const KITE := "paper_kite"
const PEBBLE := "stone"                 # any stone skips, no new thing for it
const PIANO := "grand_piano"           # nobody carries it: whoever sits at one plays it (src/grand/)
const SOUNDS := {GUITAR: "guitar", FLUTE: "flute", DRUM: "drum", RATTLE: "rattle", PIANO: "piano"}

const ITEMS := {
	FLUTE: {"name": "Reed flute", "hold": true, "about": "Take it in hand and play along. Friends close by fall into the same song"},
	RATTLE: {"name": "Shell rattle", "hold": true, "about": "Take it in hand and shake it to the song. Nicer with a friend"},
	DRUM: {"name": "Stump drum", "hold": true, "about": "Take it in hand and drum along. The ones who listen tap their feet"},
	GUITAR: {"name": "Nut guitar", "hold": true, "about": "Half a nutshell with strings. Take it in hand and play along"},
	KITE: {"name": "Paper kite", "hold": true, "about": "Take it in hand and the wind takes it up. Ties to a fence or a ship"},
}
const RECIPES := [
	{"at": "hand", "gives": FLUTE, "cost": {"fibre": 3}},
	{"at": "hand", "gives": RATTLE, "cost": {"sand": 1, "fibre": 2}},
	{"at": "workbench", "gives": DRUM, "cost": {"wood": 3, "rope": 1}},
	{"at": "workbench", "gives": GUITAR, "cost": {"plank": 2, "rope": 1}},
	{"at": "hand", "gives": KITE, "cost": {"note_paper": 2, "wood": 1, "rope": 1}},
]
const FIELDS := ["play_book"]


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)
	list[PEBBLE].about = "Lies about, and boulders give more, with a pickaxe. A flat one skips over water"


static func plays(item: String) -> bool:
	return SOUNDS.has(item)


static func item_mesh(id: String) -> ArrayMesh:
	if plays(id):
		return PlayLooks.instrument(id, 1.9)
	var parts := id.split(":")                        # "kite:2:4" is a shape and a paper, for the window
	return KiteLooks.small(parts[1].to_int(), parts[2].to_int()) if parts.size() == 3 else KiteLooks.small(1, 0)


## What we keep: the song and the kite chosen last.
static func tidy(raw: Variant) -> Dictionary:
	var out := {"song": 0, "shape": 0, "colour": 0}
	if raw is Dictionary:
		for key: String in out:
			var n: Variant = raw.get(key, 0)
			if n is int or n is float and is_finite(n):
				out[key] = maxi(0, int(n))
	out.song = out.song % Tunes.SONGS.size()
	return out
