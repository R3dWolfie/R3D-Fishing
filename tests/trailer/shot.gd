extends RefCounted
## One shot of the trailer. A file in shots/ says when, how long, where the camera goes and who does
## what; trailer.gd runs it frame by frame, so it can be filmed again whenever the game changes.

var s: Node                      # the stage, tests/trailer/trailer.gd
var world: World
var base: Base

var seconds := 6.0               # how long it runs, half as long again as the film needs
var still := 3.0                 # the second the storyboard shows
var day := 8.0                   # days since the start: 8 is the second day of summer
var part := 0.3                  # share of the day: 0 sunrise, 0.68 sunset
var path: Array = []             # [second, from, to, field of view], smooth in between
var warm := 2                    # frames drawn small before the first one that counts
var runs_up := 0                 # frames that stand still before the first one
var holds: Array = []            # who holds on to whom: those may touch
var eyes := false                # through the player's own eyes, with the game's screen on
var fov := 60.0


## Puts everything in its place. Runs before the first frame and may take its time.
func build() -> void:
	pass


## What happens at second `t`, called before every frame.
func play(_t: float, _delta: float) -> void:
	pass


## Where the camera is at second `t`: [from, to, field of view].
func look(t: float) -> Array:
	if path.size() == 1:
		return [path[0][1], path[0][2], path[0][3]]
	var i := 0
	while i < path.size() - 2 and t > float(path[i + 1][0]):
		i += 1
	var a: Array = path[i]
	var b: Array = path[i + 1]
	var k := smoothstep(0.0, 1.0, clampf(inverse_lerp(float(a[0]), float(b[0]), t), 0.0, 1.0)) if path.size() == 2 \
		else clampf(inverse_lerp(float(a[0]), float(b[0]), t), 0.0, 1.0)
	return [(a[1] as Vector3).lerp(b[1], k), (a[2] as Vector3).lerp(b[2], k), lerpf(a[3], b[3], k)]
