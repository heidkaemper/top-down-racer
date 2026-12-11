extends Control
## Cup winner trophy; ties win together. Presses in the first INPUT_LOCK seconds ignored.

const INPUT_LOCK := 1.5

var _age := 0.0
var _winners: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiStyle.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 24)
	add_child(root)
	if Session.cup != null:
		_winners = Session.cup.winners()
	root.add_child(UiStyle.label("CUP-SIEGER" if _winners.size() <= 1 else "CUP-SIEGER  (punktgleich!)", 76))
	var center := CenterContainer.new()
	root.add_child(center)
	center.add_child(UiStyle._preview(TrophyModel.build(), Vector2i(420, 420), Vector3(0, 2.2, 6.0), Vector3(0, 1.25, 0)))
	for w in _winners:
		root.add_child(UiStyle.label("%s  ·  %d Punkte" % [w["name"], w["total"]], 52, w["color"]))
	root.add_child(UiStyle.label("A / Leertaste: Zurück zum Menü", 30))
	add_child(ScreenshotOnArgs.new())
	Audio.listeners.clear()
	Audio.play_music("menu")
	Audio.play_ui("finish")


func winner_names() -> Array:
	return _winners.map(func(w: Dictionary) -> String: return w["name"])


func _process(delta: float) -> void:
	_age += delta


func _input(event: InputEvent) -> void:
	if _age < INPUT_LOCK:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.pressed)
	if pressed:
		Audio.play_ui("ui_confirm")
		Session.end_cup()
		if get_tree().current_scene == self:
			get_tree().change_scene_to_file("res://scenes/join.tscn")
