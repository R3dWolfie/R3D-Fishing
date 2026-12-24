class_name IsleNote
extends Node3D
## An islander who has gone out to eat isn't on their island. A note on the front door says where
## they are, each in their own way of talking.

## %s is the restaurant's name, or "the restaurant".
const LINES := [
	"Eating at %s. The scarves are on the fence. Two dollars each, put it in the boot.",
	"I'm at %s, somebody else is cooking. There's soup on the stone. Lid back on, please.",
	"Gone to %s for lunch. Or supper. Leave the lamps on, I can't find the door otherwise.",
	"At %s till late. I've counted the mushrooms.",
	"Gone to %s. Back in 40 minutes, or 14. Mind the step, I measured it wrong.",
]
const SIZE := Vector2(0.40, 0.46)

static var _mesh: ArrayMesh


static func on_door(site: IsleSite) -> IsleNote:
	var note := IsleNote.new()
	var out := (2.08 if site.index == 0 else 2.33) + 0.15 + 0.235
	note.position = site.home + Vector3(-0.06, 1.12, out)
	note.rotation = Vector3(-0.10, 0, 0.09)
	var paper := MeshInstance3D.new()
	if _mesh == null:
		_mesh = _paper()
	paper.mesh = _mesh
	paper.material_override = Scenery.material()
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(paper, 45.0)
	note.add_child(paper)
	note.hide()
	return note


## A sheet with soft corners, a few lines of writing and a round nail.
static func _paper() -> ArrayMesh:
	var k := MeshKit.new()
	RoundLooks._board(k, Vector3.ZERO, Vector3(SIZE.x, 0.022, SIZE.y), 0.05, 0.008, Color("fff3d6"), Basis(Vector3.RIGHT, PI * 0.5))
	for i in 5:
		var long: float = [0.26, 0.29, 0.22, 0.28, 0.13][i]
		k.rod(Vector3(-0.145, 0.085 - i * 0.062, 0.013), Vector3(-0.145 + long, 0.090 - i * 0.062, 0.013), 0.009, 0.009, 5, Color("6d5a6e"))
	k.blob(Vector3(0, 0.185, 0.022), Vector3(0.032, 0.032, 0.022), Color("e06a5c"), 5, 9)
	return k.commit()


static func words(index: int, place: String) -> String:
	return LINES[index] % place
