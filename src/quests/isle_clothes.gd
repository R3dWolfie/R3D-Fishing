class_name IsleClothes
## Island clothes use the same seams as the rest of the wardrobe, with their
## own trim cut to the animal.

const CUTS := {"purl_cap": "straw_hat", "marm_apron": "cafe_apron", "wick_hood": "beanie",
	"moth_cape": "cape", "tuck_beret": "beret"}


static func trim(id: String, c: Color, fig: Figure, kits: Dictionary) -> void:
	if not CUTS.has(id):
		return
	var head: Soft = kits.face
	var body: Soft = kits.torso
	match id:
		"purl_cap":
			var t := fig.on_head(-0.56, 0.68, 0.113)
			for j in 3:
				head.drop(t * Vector3(j * 0.03, 0, 0), t * Vector3(0.07 + j * 0.03, 0.15, 0.025), 0.021, 0.017, Color("eac67a"))
			head.ball(t * Vector3(0.021, 0.008, 0.024), Vector3(0.055, 0.028, 0.019), Color("aa5a68"), t.basis, 6)
		"marm_apron":
			for j in 3:
				var at := fig.body_at(0.24 + j * 0.18, 0.41 + 0.025 * j, 0.053, 0.31)
				body.ball(at, Vector3(0.038, 0.018, 0.042), Color("b9d7a5"), Basis(Vector3.BACK, 0.36 * j), 6)
		"wick_hood":
			var t := fig.on_head(0, 0.84, 0.092)
			head.ball(t.origin, Vector3(0.085, 0.063, 0.042), c.lightened(0.22), t.basis, 7)
			head.ball(t * Vector3(0, 0, 0.03), Vector3(0.038, 0.036, 0.025), MeshKit.glow(Color("a2e7d7"), 0.44), t.basis, 7)
		"moth_cape":
			for j in 5:
				var at := fig.body_at(PI + 0.24 * sin(j * 2.4), 0.52 - 0.04 * j, 0.085, 0.31)
				body.ball(at, Vector3(0.015, 0.019, 0.015), Color("efc7a9"), Basis.IDENTITY, 5)
		"tuck_beret":
			var t := fig.on_head(0.84, 0.77, 0.101)
			head.ball(t.origin, Vector3(0.055, 0.065, 0.04), Color("cf9555"), t.basis, 7)
			head.ball(t * Vector3(0, 0.042, 0), Vector3(0.060, 0.025, 0.044), Color("7d7d50"), t.basis, 7)
