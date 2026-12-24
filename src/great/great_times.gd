class_name GreatTimes
## When what happens, in seconds from the bell. Everything anybody sees or hears is worked out
## from the one number `t`, so it's the same for all, and somebody who comes late is in time.

const SMALL_OUT := 4.0             # the three swim out past the end of the pier
const SMALL_PURR := 12.0
const HUSH := 24.0                 # they stop. Fish go, the wind drops
const DARK := 29.0                 # lamps go out, from the pier inland
const EBB := 36.0                  # the water sinks
const FAR := 42.0                  # one stripe, far out
const FAR_ALL := 60.0
const FAR_OUT := 66.0              # and dark again
const RISE := 69.0                 # something in front of the stars
const EYES := 88.0                 # one after the other
const LEAN := 99.0
const FAN := 115.0                 # the mane opens
const SMALL_LOOK := 124.0          # at the three
const BREATH := 130.0              # a warm wind
const EACH := 136.0                # at everybody who's near, one by one
const BLINK := 150.0
const LEAVE := 156.0
const GONE := 176.0
const WAVE := 178.0                # the sea comes back
const LAMPS := 183.0
const OVER := 192.0


static func ease(t: float, from: float, to: float) -> float:
	var x := clampf((t - from) / (to - from), 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


## Up between a and b, down again between c and d.
static func between(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))
