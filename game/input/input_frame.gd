class_name InputFrame
extends RefCounted

var throttle := 0.0  # 0..1
var brake := 0.0  # 0..1
var steer := 0.0  # -1 left .. +1 right
var drift := false
var fire := false
var item := false
var pause := false


## analog: larger magnitude; buttons: OR
func merge(o: InputFrame) -> void:
	throttle = maxf(throttle, o.throttle)
	brake = maxf(brake, o.brake)
	if absf(o.steer) > absf(steer):
		steer = o.steer
	drift = drift or o.drift
	fire = fire or o.fire
	item = item or o.item
	pause = pause or o.pause
