class_name HUD
extends CanvasLayer
## On-screen info: health, stamina, unlocked moves, messages and controls.

var _health_bar: ProgressBar
var _stamina_bar: ProgressBar
var _stamina_fill: StyleBoxFlat
var _ki_bar: ProgressBar
var _moves_label: Label
var _toast: Label
var _banner: PanelContainer
var _banner_title: Label
var _banner_text: Label
var _focus_tint: ColorRect
var _help: Label
var _toast_tween: Tween
var _banner_tween: Tween


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_focus_tint = ColorRect.new()
	_focus_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_focus_tint.color = Color(0.4, 0.75, 1.0, 0.0)
	_focus_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_focus_tint)

	var bars := VBoxContainer.new()
	bars.position = Vector2(28, 24)
	bars.add_theme_constant_override("separation", 8)
	root.add_child(bars)
	_health_bar = _make_bar(Color(0.93, 0.32, 0.36), 320)
	bars.add_child(_labeled("Health", _health_bar))
	_stamina_bar = _make_bar(Color(0.55, 0.88, 0.45), 240)
	_stamina_fill = _stamina_bar.get_theme_stylebox("fill")
	bars.add_child(_labeled("Stamina", _stamina_bar))
	_ki_bar = _make_bar(Color(0.45, 0.9, 1.0), 240)
	bars.add_child(_labeled("Ki", _ki_bar))
	_moves_label = _make_label(16)
	_moves_label.modulate = Color(1, 1, 1, 0.9)
	bars.add_child(_moves_label)
	_refresh_moves()

	_toast = _make_label(26)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.position = Vector2(-400, -140)
	_toast.size = Vector2(800, 40)
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	_banner = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.16, 0.85)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	_banner.add_theme_stylebox_override("panel", sb)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.position = Vector2(-330, 90)
	_banner.custom_minimum_size = Vector2(660, 0)
	_banner.modulate.a = 0.0
	var vb := VBoxContainer.new()
	_banner.add_child(vb)
	_banner_title = _make_label(30)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_banner_title)
	_banner_text = _make_label(18)
	_banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_banner_text)
	root.add_child(_banner)

	_help = _make_label(15)
	_help.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_help.position = Vector2(-330, 24)
	_help.size = Vector2(300, 400)
	_help.text = """CONTROLS  (H to hide)
WASD / Left stick – Move
Mouse / Right stick – Camera
Shift / RB – Sprint
Space / A – Jump
Q / B – Dodge (dodge right as
    an enemy strikes = Focus Time)
E / RT – Ki blast
Left click / X – Light attack (combo x3)
Right click / Y – Heavy attack
Tab / LB – Lock on
Esc – Free the mouse"""
	root.add_child(_help)

	GameState.ability_unlocked.connect(_on_ability_unlocked)
	GameState.focus_started.connect(func(): _tween_focus(0.18))
	GameState.focus_ended.connect(func(): _tween_focus(0.0))


func connect_player(p: Player) -> void:
	p.health_changed.connect(_on_health)
	p.stamina_changed.connect(_on_stamina)
	p.ki_changed.connect(_on_ki)
	p.notify.connect(show_toast)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_help"):
		_help.visible = not _help.visible


func show_toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast.modulate.a = 1.0
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func show_banner(title: String, text: String, color: Color) -> void:
	_banner_title.text = title
	_banner_title.modulate = color
	_banner_text.text = text
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.3)
	_banner_tween.tween_interval(5.0)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.8)


func _on_health(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_ki(current: float, maximum: float) -> void:
	_ki_bar.max_value = maximum
	_ki_bar.value = current


func _on_stamina(current: float, maximum: float, exhausted: bool) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current
	_stamina_fill.bg_color = Color(0.95, 0.45, 0.3) if exhausted else Color(0.55, 0.88, 0.45)


func _on_ability_unlocked(id: String) -> void:
	var info: Dictionary = GameState.ABILITIES[id]
	show_banner("%s found!" % info["item"], "New move: %s\n%s" % [info["move"], info["how"]], info["color"])
	_refresh_moves()


func _refresh_moves() -> void:
	var lines := ["Moves: Run, Jump, Dodge, Katana Light & Heavy, Ki Blast"]
	for id in GameState.ABILITIES:
		var info: Dictionary = GameState.ABILITIES[id]
		if GameState.has_ability(id):
			lines.append("  + %s" % info["move"])
		else:
			lines.append("  ? ??? (find a beam of light)")
	_moves_label.text = "\n".join(lines)


func _tween_focus(alpha: float) -> void:
	create_tween().tween_property(_focus_tint, "color:a", alpha, 0.2)


func _make_bar(color: Color, width: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, 16)
	bar.show_percentage = false
	bar.value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.12, 0.7)
	bg.set_corner_radius_all(8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _labeled(text: String, bar: Control) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var l := _make_label(16)
	l.text = text
	l.custom_minimum_size = Vector2(72, 0)
	hb.add_child(l)
	hb.add_child(bar)
	return hb


func _make_label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
