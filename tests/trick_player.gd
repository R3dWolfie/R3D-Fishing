class_name TrickPlayer
extends RefCounted
## Somebody who plays the tricks of the fish, for tests and films: a good one who finds the answer
## a moment after it starts, and a clumsy one who finds it late or never.

var good := true
var luck := 0                # a clumsy one with 0 here never finds out
var _last := 0
var _since := 0.0
var _nod := 0.0
var _tap := 0.0
var _cool := false


## What the hands do about the trick just now: {"reel", "lift", "drag", "look"}. `look` is how many
## radians to the right of the fish. Empty when there is nothing special to do.
func answer(f: FishFight, delta: float) -> Dictionary:
	var t := f.trick
	if t == null or t.stage == FishTrick.Stage.OFF:
		_since = 0.0
		return {}
	if t.stage != _last:
		_last = t.stage
		_since = 0.0
	_since += delta
	if not good and luck % 3 == 0:
		return {}
	var slow := 0.45 if good else 1.7
	var on := t.stage == FishTrick.Stage.ON
	match t.kind:
		"sprat":
			return {"reel": f.tension < 0.63, "lift": false, "drag": 3, "look": 0.0} if on else {}
		"butterbelly":
			return {"reel": false, "lift": false, "drag": 1, "look": 0.0} if on and _since > slow else {}
		"grumpfish":
			_tap = fposmod(_tap + delta, 0.46 if good else 0.8)
			return {"reel": false, "lift": on and _tap < 0.16, "look": 0.0} if on and _since > slow else {}
		"noodle_eel":
			return {"reel": f.tension < 0.75, "lift": false, "look": 0.34 * t.side} if on and _since > slow else {}
		"lantern_gob":
			_nod = _nod + delta if t._open else 0.0
			return {"reel": _nod > (0.22 if good else 0.45), "lift": false, "look": 0.0} if on else {}
		"moonjaw":
			return {"reel": false, "lift": false, "look": 0.0 if t.amount < 0.5 or t.age > (0.7 if good else 1.8) else PI} if on else {}
		"blind_loach":
			return {"reel": t.amount > 1.0 + 0.3 / 1.9, "lift": false, "still": true} if on and _since > slow else {}
		"twain":
			return {"reel": f.tension < 0.6, "lift": false, "look": 0.0} if on and _since > slow else {}
		"nightbloom":
			return {"reel": t.amount < 0.4, "lift": false, "look": 0.0} if on and _since > slow else {}
		"prismit":
			return {"reel": false, "lift": false, "look": atan(BayTricks.Three.real_of(t.amount) * BayTricks.Three.gap(t.distance()) / maxf(3.0, t.distance()))} if on and _since > slow + 0.5 else {}
		"beadle":
			return {"reel": false, "lift": false, "drag": 3, "look": 0.0} if on and _since > slow else {}
		"lampion":
			return {"reel": true, "lift": false, "look": 0.0} if on and _since > slow - 0.2 else ({"reel": false} if not good else {})
		"mother":
			return {"reel": t.amount <= 0.0, "lift": false, "look": 0.0} if on and _since > slow else {}
		"thief":
			return {"reel": false, "lift": false, "look": atan(BayTricks.Three.real_of(t.amount) * BayTricks.Three.gap(t.distance()) / maxf(3.0, t.distance()))} if on and _since > slow + 0.5 else {}
		"sunday":
			_tap = fposmod(_tap + delta, 1.9 if good else 2.6)
			return {"reel": on and _tap < (1.0 if good else 1.9), "lift": false, "look": 0.0}
		"mayor":
			if on and t.amount >= 2.0:
				_tap = fposmod(_tap + delta, 0.46 if good else 0.8)
				return {"reel": false, "lift": _tap < 0.16, "look": 0.0} if _since > slow else {}
			return {"reel": false, "lift": false, "drag": 1, "look": 0.0} if on and _since > slow else {}
		"nobody":
			return {"reel": true, "lift": false, "look": 0.0} if on and _since > slow else {}
		"kettle":
			_cool = t.amount > (0.62 if good else 0.9) or _cool and t.amount > 0.08
			return {"reel": false, "lift": false, "drag": 1} if _cool else {}
		"echo":
			return {"reel": false, "lift": false, "still": true} if on and _since > slow else {}
	return {}
