class_name CarTuning
extends Resource
## Driving values (default_tuning.tres)

@export var max_speed := 19.0
@export var accel := 23.0
@export var brake_decel := 40.0
@export var reverse_max := 7.0
@export var reverse_accel := 14.0
@export var rolling_drag := 2.5
@export var steer_rate := 2.6
@export var steer_full_speed := 6.0
@export var grip := 8.0
## units/s²; turn rate capped at corner_grip / speed
@export var corner_grip := 32.0
@export var drift_grip := 2.5
@export var drift_steer_mult := 1.5
@export var drift_min_speed := 8.0
@export var boost_charge_1 := 0.5
@export var boost_charge_2 := 1.1
@export var boost_time_1 := 0.8
@export var boost_time_2 := 1.6
## seconds
@export var boost_time_item := 2.5
@export var boost_speed_mult := 1.4
@export var boost_accel := 45.0
## top speed share in full slipstream
@export var draft_bonus := 0.06
## keys: SurfaceMap.Surface
@export var surface_speed := {0: 1.0, 1: 1.0, 2: 0.6, 3: 0.8, 4: 0.55, 5: 0.4, 6: 0.55}
@export var surface_grip := {0: 1.0, 1: 0.95, 2: 0.6, 3: 0.85, 4: 0.5, 5: 0.55, 6: 0.5}
