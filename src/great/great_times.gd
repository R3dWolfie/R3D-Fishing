class_name GreatTimes
## The night has acts. The host says which one it is and since when, and everything anybody sees
## or hears is worked out from those two, so it's the same for all, and somebody who comes late
## is in the right place. Only short things have a clock; between them it's the players' pace.

enum Act { NONE, CALL, ANSWER, LEAP, FACE, RIDE, BYE }

## Calling: everybody near the pier may join in. The times are the music's, which is one piece
## from the first ring to the last lamp: calling, the leap, face to face, the ride, goodbye.
const CALL_LASTS := 27.0             # then all let go
const ANSWER_LASTS := 4.2            # and the lamps go out

## The leap, in seconds from the lamps going out. How she moves in it is in GreatLeap.
const DARK := 2.0                    # so long the lamps take, from the pier inland
const HUSH := 1.0                    # small fish go, the wind drops
const LIGHT := 4.0                   # far out her stripes light up
const HOLD := 12.2                   # and go dark for a breath, just before she comes
const LEAP_LASTS := 35.0

## Face to face. It goes on in rounds until everybody who's near is up on her head, or nobody wants to.
const ROUND := 19.2
const FACE_MOST := 96.0
const WAITS := 15.0                  # for the others, once the first one is up

const RIDE_LASTS := 66.6
const OFF_BY := 78.0                 # whoever is still on her then is put down

## Goodbye, and everything as it was.
const LAMPS := 11.6
const BYE_LASTS := 26.0


static func ease(t: float, from: float, to: float) -> float:
	var x := clampf((t - from) / (to - from), 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


## Up between a and b, down again between c and d.
static func between(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))
