class_name JoinRoster
extends RefCounted
## joined players; one device each, keyboard once

const MAX_PLAYERS := 4

var players: Array[Dictionary] = []  # {device: DeviceRef, color: Color, name: String, settings: PlayerSettings}
## "" = not saved
var settings_path := ""


func join(device: DeviceRef) -> bool:
	if players.size() >= MAX_PLAYERS or has_device(device):
		return false
	var slot := players.size()
	var settings := PlayerSettings.load_slot(settings_path, slot)
	var taken := taken_colors()
	if settings.color in taken:
		settings.color = _next_free(settings.color, 1, taken)
	players.append({"device": device, "color": CarModel.PALETTE[settings.color], "name": "", "settings": settings})
	_renumber()
	return true


## palette indices
func taken_colors(except := -1) -> Array[int]:
	var out: Array[int] = []
	for i in players.size():
		if i != except:
			out.append((players[i]["settings"] as PlayerSettings).color)
	return out


## skips taken colours
func cycle_color(index: int, d: int) -> void:
	var s: PlayerSettings = players[index]["settings"]
	s.color = _next_free(s.color, d, taken_colors(index))
	players[index]["color"] = CarModel.PALETTE[s.color]


func save() -> void:
	for i in players.size():
		(players[i]["settings"] as PlayerSettings).save_slot(settings_path, i)


static func _next_free(from: int, d: int, taken: Array[int]) -> int:
	var n := CarModel.PALETTE.size()
	var c := from
	for k in n:
		c = posmod(c + d, n)
		if not c in taken:
			return c
	return from


func leave(device: DeviceRef) -> void:
	for i in players.size():
		if _same(players[i]["device"], device):
			players.remove_at(i)
			_renumber()
			return


func has_device(device: DeviceRef) -> bool:
	for p in players:
		if _same(p["device"], device):
			return true
	return false


## own device only
func input_for(index: int, source: InputSource) -> InputFrame:
	return PlayerInput.read(source, players[index]["device"])


func _renumber() -> void:
	for i in players.size():
		players[i]["name"] = "Spieler %d" % (i + 1)


static func _same(a: DeviceRef, b: DeviceRef) -> bool:
	return a.kind == b.kind and (a.kind != DeviceRef.Kind.JOYPAD or a.joy_id == b.joy_id)
