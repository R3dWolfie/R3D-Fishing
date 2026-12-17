class_name Clock
extends Node
## World time, run by the host. One day is DAY seconds; 0 is sunrise.

static var DAY := 840.0           # set from the rules when a world opens
const NIGHT_AT := 0.68            # share of the day that is light
const MORNING := 0.04

static var now := 67.0
signal new_day(day: int)

var _send_left := 0.0
var _seen_day := 0


static func day() -> int:
	return int(now / DAY) + 1


## 0 at sunrise, 1 at the next sunrise.
static func part() -> float:
	return fposmod(now / DAY, 1.0)


static func is_night() -> bool:
	return part() > NIGHT_AT


## How high the sun is: 1 at noon, 0 at the horizon, -1 at midnight.
static func sun(at := now) -> float:
	var p := fposmod(at / DAY, 1.0)
	if p < NIGHT_AT:
		return sin(PI * p / NIGHT_AT)
	return -sin(PI * (p - NIGHT_AT) / (1.0 - NIGHT_AT))


func _process(delta: float) -> void:
	if not Net.active:
		return
	now += delta
	if multiplayer.is_server():
		_send_left -= delta
		if _send_left <= 0.0 or day() > _seen_day:
			_send_left = 5.0
			_set_now.rpc(now)


func begin(host: bool) -> void:
	_seen_day = day() if host else 0
	_send_left = 0.0


## Host: jump ahead to morning. Returns how many seconds were skipped.
func sleep() -> float:
	var to := (floorf(now / DAY) + 1.0 + MORNING) * DAY
	var skipped := to - now
	_set_now.rpc(to)
	return skipped


## Host: move to another time of this day, or to the next one if that's past.
func jump(to: float) -> void:
	var at := (floorf(now / DAY) + to) * DAY
	_set_now.rpc(at if at > now else at + DAY)


func send_to(peer: int) -> void:
	_set_now.rpc_id(peer, now)


@rpc("authority", "reliable", "call_local")
func _set_now(value: float) -> void:
	now = value
	var morning := day()
	if morning > _seen_day:
		var had_time := _seen_day > 0
		_seen_day = morning
		if had_time:
			new_day.emit(morning)
