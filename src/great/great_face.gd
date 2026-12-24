class_name GreatFace
extends GreatMotion
## Face to face, in seconds from when the bay is calm again. She stands before the pier, as the
## last blow of the leap left her, and lays her chin into the water at the pier's end. There she
## stays for as long as anybody likes. Most of her lies round the bay, and the last of her makes
## an arch east of the pier. The end of the leap uses this too, with seconds below 0.

const SHAKE := -1.7                  # she shakes herself
const FAN := 0.0                     # the mane opens, with the first beat
const LOW := 2.4                     # she begins to lower her head
const LIES := 6.2                    # her chin is down: from here on we may come close
const ARCH := 5.0                    # the arch rises
const LAST := 116.0

## Where she lies: the middle of her head first, then along her body. Not with her nose at us but
## aslant, a cheek beside the end of the pier, so that a whole row of eyes has us in view.
const REST := [Vector3(-32.5, 7, -121), Vector3(-52, 2, -145), Vector3(-78, -18, -176), Vector3(-112, -44, -206), Vector3(-155, -58, -228), Vector3(-215, -62, -262), Vector3(-262, -62, -330), Vector3(-248, -62, -415), Vector3(-160, -62, -488),
	Vector3(-30, -62, -500), Vector3(100, -62, -440), Vector3(196, -62, -345), Vector3(200, -62, -265), Vector3(165, -62, -205), Vector3(132, -62, -160), Vector3(113, -62, -110), Vector3(101, -62, -60), Vector3(92, -56, -22),
	Vector3(83, -30, -6), Vector3(78, 6, -14), Vector3(76, 42, -34), Vector3(75, 62, -64), Vector3(77, 36, -90), Vector3(80, -8, -104), Vector3(83, -60, -110), Vector3(85, -140, -112)]
const AHEAD := Vector3(0.62, 0.03, 0.784)            # the way her nose points then
## And how she stands when she looks at us from above, until it joins the other.
const TALL := [Vector3(-16, 62, -176), Vector3(-17, 20, -176), Vector3(-22, -32, -178), Vector3(-46, -72, -185), Vector3(-84, -78, -198), Vector3(-125, -64, -218)]
const PIER := Vector3(0, 3, -62)

var _rest := GreatPath.new(REST, 4.0, false)
var _tall := GreatPath.new(TALL + REST.slice(4), 4.0, false)


func _plan() -> PackedFloat32Array:
	begin = -2.0                         # she's still wet and shaking when the act begins
	var out := PackedFloat32Array()
	out.resize(int((LAST - begin) / STEP) + 1)
	return out


static func low(t: float) -> float:
	return smoothstep(LOW, LIES - 0.4, t)


func _goal(t: float, _d: float, _fast: float) -> Transform3D:
	var here := TALL[0] as Vector3
	var way := (PIER - here).normalized()
	# She shakes herself like something wet and very big.
	var since := t - SHAKE
	var shake := smoothstep(0.0, 0.22, since) * (1.0 - smoothstep(0.95, 1.9, since))
	var roll := 0.52 * shake * sin(since * TAU * 1.58)
	way = way.rotated(Vector3.UP, 0.13 * shake * sin(since * TAU * 1.58 + 1.1))
	# Then she leans closer, and tilts her head: who are you? First to one side, then to the other.
	since = t - 0.7
	roll += 0.24 * smoothstep(0.0, 0.7, since) * (1.0 - smoothstep(1.5, 2.3, since)) - 0.16 * smoothstep(1.9, 2.7, since) * (1.0 - smoothstep(2.9, 4.0, since))
	here += Vector3(3.0, -9.0, 15.0) * smoothstep(-0.4, 1.4, since) * (1.0 - low(t))
	here += Vector3(1.5 * sin(t * 0.7), 1.2 * sin(t * 0.9), 0)
	var k := low(t)
	if k > 0.0:
		var a := here.lerp(Vector3(-28, 50, -134), k)
		var b := Vector3(-28, 50, -134).lerp(_rest.at(0.0), k)
		here = a.lerp(b, k)
		way = way.slerp(AHEAD.normalized(), smoothstep(0.25, 1.0, k)).normalized()
	# Never quite still, even now: she breathes, shifts her weight, gets curious.
	var idle := smoothstep(LIES - 0.5, LIES + 2.0, t)
	here += Vector3(0.35 * sin(t * 0.23), 0.42 * sin(t * 0.86) + 0.20 * sin(t * 0.41), 0.25 * sin(t * 0.31)) * idle
	way = way.rotated(Vector3.UP, 0.022 * sin(t * 0.27) * idle)
	roll += (0.030 * sin(t * 0.37) + 0.035 * sin(t * 0.13 + 1.0)) * idle
	return Transform3D(_facing(way, roll), here)


func _piece(_i: int, s: float, t: float, _d: float) -> Vector3:
	var share := clampf(s / LONG, 0.0, 1.0)
	var p := _tall.at(NECK + s)
	var k := low(t - minf(s, 400.0) * 0.0022)
	if k > 0.0:
		p = p.lerp(_rest.at(NECK + s), k)
	var r := GreatMeshes.radius(share, GreatBody.BIG.thick) * 10.5
	p.y += (50.0 - r) * smoothstep(-80.0, -58.0, p.y) * (1.0 - smoothstep(-40.0, -20.0, p.y)) * smoothstep(260.0, 420.0, s)
	# Slow waves run down her, and somewhere behind her a coil rises and goes down again.
	var dir := _rest.way(NECK + s)
	p += Vector3(-dir.z, 0, dir.x).normalized() * lerpf(1.0, 9.0, share) * sin(0.011 * s - t * 0.55) * smoothstep(60.0, 300.0, s)
	p.y += 62.0 * exp(-pow((s - 470.0) / 95.0, 2.0)) * (0.5 - 0.5 * cos(maxf(t - 5.0, 0.0) * 0.30))
	# The arch.
	var arch := smoothstep(1174.0, 1244.0, s)
	if arch > 0.0:
		var up_ := smoothstep(ARCH, ARCH + 4.0, t - (s - 1360.0) * 0.0035)
		p.y = lerpf(p.y, lerpf(minf(p.y, -85.0), p.y + 2.0 * sin(t * 0.5 + s * 0.02), up_), arch)
	return p


func _roll(_i: int, s: float, t: float, _d: float, _p: Vector3) -> float:
	return 0.14 * sin(0.010 * s - t * 0.4) * smoothstep(80.0, 300.0, s)


## It opens with a snap, one ray after the other, and then it breathes with her.
func _ray(k: int, way: Vector3, t: float, _fast: float) -> float:
	var i := k % 8
	var open := smoothstep(0.0, 0.16, t - FAN - i * 0.045)
	var want := lerpf(1.05, -0.05 + 0.16 * low(t) + 0.07 * sin(t * 0.86 - i * 0.35), open)
	# What hangs into the water when she lies low is drawn in.
	want += 0.55 * clampf(-way.y * 1.3 - 0.1, 0.0, 1.0) * low(t)
	return want


func _own_hits() -> Array:
	return [hit(Vector2(-10, -90), LIES - 0.55, 1.9, 22.0, Vector2(34, 13), atan2(AHEAD.z, AHEAD.x), 30.0, 4.0)]


func swell(_t: float) -> Array:
	return [Vector4.ZERO, Vector4(42, 42, 42, 0)]
