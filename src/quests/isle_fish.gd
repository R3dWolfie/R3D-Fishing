class_name IsleFish
## Five shallow-water shapes. These use the fins and animation of the fish book.


static func shape(k: MeshKit, spec: Dictionary) -> void:
	var n: int = spec.isle
	var h: float = [0.16, 0.24, 0.17, 0.15, 0.13][n]
	var w: float = [0.105, 0.15, 0.12, 0.11, 0.29][n]
	var top: Color = spec.top
	var belly: Color = spec.belly
	var fin: Color = spec.fin
	var a := -0.51
	var rings := FishMesh.smooth([[a, 0.05, 0.049, 0], [-0.43, h * 0.73, w * 0.69, 0.0],
		[-0.25, h, w, 0.01], [-0.05, h * 0.93, w * 0.92, 0.015],
		[0.19, h * 0.58, w * 0.61, 0.006], [0.34, 0.045, 0.046, 0], [0.43, 0.029, 0.024, -0.007]], 2)
	FishMesh.skin(k, rings, 12, func(t: float, y: float) -> Color:
		var pigment := belly.lerp(top, smoothstep(-0.65, 0.5, y))
		var bands := 0.5 + 0.5 * cos(t * (17.0 if n == 1 else 27.0) + y * 3.8)
		return pigment.lerp(fin, 0.29 * bands * smoothstep(-0.45, 0.25, y)))
	var stripe := MeshKit.glow(fin.lightened(0.36), 0.95 if n == 2 else 0.25)
	FishMesh.vein(k, rings, [[-0.34, 0.0], [-0.15, 0.09], [0.07, 0.03], [0.23, 0.14], [0.37, 0.0]], 0.026 if n == 2 else 0.015, stripe)
	for side: float in [-1.0, 1.0]:
		var tail := Vector3(0.0, (0.13 + n * 0.025) * side, 0.64 if n != 3 else 0.59)
		FishMesh.blade(k, Vector3(0, 0, 0.33), Vector3(0, side * 0.031, 0.47), tail,
			Vector3(0.052, 0.052 * side, -0.035), fin, stripe, 4)
		var p := Vector3(side * w * 0.74, -h * 0.20, -0.17)
		FishMesh.blade(k, p, p + Vector3(side * 0.06, -0.044, 0.14),
			p + Vector3(side * (0.18 if n != 4 else 0.35), -0.075, 0.23),
			Vector3(side * 0.012, 0.034, 0), fin, fin.lightened(0.2), 4)
	FishMesh.blade(k, Vector3(0, h * 0.9, -0.22), Vector3(0, h * 0.71, 0.20),
		Vector3(0, h * (1.85 if n == 2 else 1.47), 0.10), Vector3(0.035, 0.028, -0.012), fin, stripe, 5)
	FishMesh.eye(k, Vector3(w * 0.72, h * 0.23, -0.35), Vector3(1, 0.12, -0.15), 0.058, Color("efc485"))
