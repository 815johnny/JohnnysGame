class_name Inventory
extends CanvasLayer
## The inventory screen (I key / Start button): the hero's skills, the items
## he has found and his stats. The game pauses while it is open.

const SKILLS := [
	# [name, description, controls, ability needed ("" = always known), color]
	["Katana Combo", "Three quick slashes. The third hits harder and knocks droids back.", "Left click / X", "", Color(0.85, 0.85, 0.9)],
	["Heavy Strike", "A slow, two-handed cut that breaks through tough droids' guard.", "Right click / Y", "", Color(0.95, 0.7, 0.4)],
	["Dodge Roll", "Roll out of danger. Costs stamina.", "Q / B", "", Color(0.6, 0.85, 0.6)],
	["Perfect Dodge", "Dodge right as a droid strikes: time slows and your hits do 50% more.", "Q / B (timed)", "", Color(0.5, 0.9, 1.0)],
	["Ki Blast", "Fire a ball of Ki energy at range. Uses Ki.", "E / RT", "", Color(0.45, 0.9, 1.0)],
	["Glide", "Ride the wind from high places. Jump again in midair.", "Space / A (midair)", "glide", Color(0.8, 0.85, 0.9)],
	["Ki Blade", "Your katana is charged with Ki: +50% damage and Ki waves on heavy attacks.", "Passive", "ki_blade", Color(0.45, 0.9, 1.0)],
	["Ki Burst", "Ki blasts explode on impact; slam down from midair with a shockwave.", "Right click / Y (midair)", "ki_burst", Color(0.7, 0.55, 1.0)],
	["Shadow Armor", "Your clan's black lacquered armor. You take 35% less damage.", "Passive", "shadow_armor", Color(0.55, 0.55, 0.62)],
]

var player: Player
var _root: Control
var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _detail_icon: TextureRect
var _detail_title: Label
var _detail_type: Label
var _detail_text: Label
var _detail_box: VBoxContainer
var _stats_box: VBoxContainer
var _skills_grid: GridContainer
var _items_grid: GridContainer


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		toggle()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	visible = not visible
	get_tree().paused = visible
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh()
		_select_tab(0)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- layout

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var vignette := TextureRect.new()
	var vt := GradientTexture2D.new()
	vt.fill = GradientTexture2D.FILL_RADIAL
	vt.fill_from = Vector2(0.5, 0.5)
	vt.fill_to = Vector2(1.1, 0.5)
	var vg := Gradient.new()
	vg.set_color(0, Color(0, 0, 0, 0))
	vg.set_color(1, Color(0, 0, 0, 0.75))
	vt.gradient = vg
	vignette.texture = vt
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(vignette)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var main := PanelContainer.new()
	main.custom_minimum_size = Vector2(1180, 660)
	main.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG, UiStyle.BORDER, 2, 6, 24, 22))
	center.add_child(main)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	main.add_child(col)

	# Header
	var header := HBoxContainer.new()
	col.add_child(header)
	var title := UiStyle.label("INVENTORY", 30, Color(1.0, 0.9, 0.65), 6)
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	header.add_child(UiStyle.label("[I] / [Esc]  Close", 15, UiStyle.TEXT_DIM))
	col.add_child(_rule())

	# Tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	col.add_child(tabs)
	var group := ButtonGroup.new()
	for i in 3:
		var b := UiStyle.tab_button(["SKILLS", "ITEMS", "STATS"][i])
		b.button_group = group
		b.pressed.connect(_select_tab.bind(i))
		tabs.add_child(b)
		_tabs.append(b)

	# Body: page on the left, details on the right
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	col.add_child(body)
	var page_holder := PanelContainer.new()
	page_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_holder.add_theme_stylebox_override("panel", UiStyle.panel(Color(0.035, 0.04, 0.045, 0.9), UiStyle.BORDER_DIM, 1, 4, 0, 14))
	body.add_child(page_holder)

	_skills_grid = GridContainer.new()
	_skills_grid.columns = 2
	_skills_grid.add_theme_constant_override("h_separation", 10)
	_skills_grid.add_theme_constant_override("v_separation", 10)
	_items_grid = GridContainer.new()
	_items_grid.columns = 6
	_items_grid.add_theme_constant_override("h_separation", 10)
	_items_grid.add_theme_constant_override("v_separation", 10)
	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 6)
	for page in [_skills_grid, _items_grid, _stats_box]:
		page_holder.add_child(page)
		_pages.append(page)

	var details := PanelContainer.new()
	details.custom_minimum_size = Vector2(330, 0)
	details.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG_LIGHT, UiStyle.BORDER, 1, 4, 8, 18))
	body.add_child(details)
	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 10)
	details.add_child(_detail_box)
	_detail_icon = UiStyle.orb(UiStyle.ACCENT, 96)
	_detail_box.add_child(_detail_icon)
	_detail_title = UiStyle.label("", 22, Color(1.0, 0.9, 0.65))
	_detail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_box.add_child(_detail_title)
	_detail_type = UiStyle.label("", 13, UiStyle.TEXT_DIM)
	_detail_type.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_box.add_child(_detail_type)
	_detail_box.add_child(_rule())
	_detail_text = UiStyle.label("", 15, UiStyle.TEXT, 2)
	_detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_text.custom_minimum_size = Vector2(290, 0)
	_detail_box.add_child(_detail_text)


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(UiStyle.BORDER, 0.6)
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _select_tab(i: int) -> void:
	for k in _pages.size():
		_pages[k].visible = k == i
		_tabs[k].set_pressed_no_signal(k == i)
	match i:
		0: _show_detail("Skills", "Your moves and powers", "Select a skill to read about it. New skills are awakened by relics found across the wasteland.", UiStyle.ACCENT)
		1: _show_detail("Items", "Relics and parts", "Select an item to inspect it. Beams of light in the distance mark relics waiting to be found.", Color(0.9, 0.75, 0.45))
		2: _show_detail("The Wanderer", "Heir of the Ki clan", "Stranded on the droid dump world in the year 10333. Rebuild the ship. Restore order.", Color(0.8, 0.8, 0.85))


func _show_detail(title: String, type: String, text: String, color: Color, locked: bool = false) -> void:
	var icon := UiStyle.orb(color, 96, locked)
	_detail_box.remove_child(_detail_icon)
	_detail_icon.queue_free()
	_detail_icon = icon
	_detail_box.add_child(icon)
	_detail_box.move_child(icon, 0)
	_detail_title.text = title
	_detail_type.text = type.to_upper()
	_detail_text.text = text


# ---------------------------------------------------------------- content

func _refresh() -> void:
	for page in [_skills_grid, _items_grid, _stats_box]:
		for c in page.get_children():
			c.queue_free()
	_fill_skills()
	_fill_items()
	_fill_stats()


func _fill_skills() -> void:
	for sk in SKILLS:
		var need: String = sk[3]
		var known: bool = need == "" or GameState.has_ability(need)
		var card := _card_button(Vector2(370, 92))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(row)
		row.add_child(UiStyle.orb(sk[4], 56, not known))
		var text := VBoxContainer.new()
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		text.add_child(UiStyle.label(sk[0] if known else "???", 18, UiStyle.TEXT if known else UiStyle.TEXT_DIM))
		var sub := UiStyle.label(sk[2] if known else "Locked", 13, UiStyle.ACCENT if known else UiStyle.TEXT_DIM, 2)
		text.add_child(sub)
		var desc := sk[1] as String if known else "Find the %s to awaken this skill." % GameState.ABILITIES[need]["item"]
		card.pressed.connect(_show_detail.bind(sk[0] if known else "Locked skill", "Skill  ·  " + (sk[2] as String if known else "?"), desc, sk[4], not known))
		_skills_grid.add_child(card)


func _fill_items() -> void:
	var slots := 24
	var entries := []
	for id in GameState.items:
		var info: Dictionary = GameState.ABILITIES[id]
		entries.append([info["item"], "Relic  ·  Teaches " + info["move"], GameState.ITEM_LORE.get(id, ""), info["color"]])
	entries.append(["Ship Parts", "Key item  ·  %d / %d" % [GameState.ship_parts, GameState.SHIP_PARTS_NEEDED],
			"Parts torn from the droid bosses. Collect them all to rebuild the ship and leave this world.", Color(0.55, 0.6, 0.7)])
	for i in slots:
		var slot := _card_button(Vector2(108, 108))
		if i < entries.size():
			var e: Array = entries[i]
			var v := VBoxContainer.new()
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			slot.add_child(v)
			var orb := UiStyle.orb(e[3], 54)
			orb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(orb)
			var name_label := UiStyle.label(e[0], 12, UiStyle.TEXT, 2)
			name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			name_label.custom_minimum_size = Vector2(92, 0)
			v.add_child(name_label)
			slot.pressed.connect(_show_detail.bind(e[0], e[1], e[2], e[3]))
		else:
			slot.disabled = true
		_items_grid.add_child(slot)


func _fill_stats() -> void:
	if player == null:
		return
	var atk := Player.ATTACKS["light_1"]["damage"] * (Player.KI_BLADE_BONUS if GameState.has_ability("ki_blade") else 1.0)
	var ki_power := player.ki_blast_damage * (1.5 if GameState.has_ability("ki_burst") else 1.0)
	var rows := [
		["Health", "%d / %d" % [player.health, player.max_health], player.health / player.max_health, Color(0.85, 0.25, 0.25)],
		["Stamina", "%d / %d" % [player.stamina, player.max_stamina], player.stamina / player.max_stamina, Color(0.45, 0.78, 0.35)],
		["Ki", "%d / %d" % [player.ki, player.max_ki], player.ki / player.max_ki, Color(0.35, 0.8, 0.95)],
		["Attack", "%d" % atk, -1.0, null],
		["Ki Power", "%d" % ki_power, -1.0, null],
		["Defense", "%d" % (14 if GameState.has_ability("shadow_armor") else 5), -1.0, null],
		["Speed", "%.1f m/s  (sprint %.1f)" % [player.run_speed, player.sprint_speed], -1.0, null],
		["Droids Defeated", "%d" % GameState.droids_defeated, -1.0, null],
		["Relics Found", "%d / %d" % [GameState.items.size(), GameState.ABILITIES.size()], -1.0, null],
		["Ship Parts", "%d / %d" % [GameState.ship_parts, GameState.SHIP_PARTS_NEEDED], -1.0, null],
		["Time Stranded", "%d:%02d" % [int(GameState.play_time) / 60, int(GameState.play_time) % 60], -1.0, null],
	]
	for r in rows:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiStyle.panel(Color(0.07, 0.075, 0.085, 0.9), UiStyle.BORDER_DIM, 1, 3, 0, 10))
		var h := HBoxContainer.new()
		row.add_child(h)
		var name_label := UiStyle.label(r[0], 17, UiStyle.TEXT_DIM)
		name_label.custom_minimum_size = Vector2(200, 0)
		h.add_child(name_label)
		if r[2] >= 0.0:
			var b := UiStyle.bar(r[3], 300, 14)
			b.value = r[2] * 100.0
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(b)
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(sp)
		h.add_child(UiStyle.label(r[1], 18, UiStyle.TEXT))
		_stats_box.add_child(row)


func _card_button(min_size: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", UiStyle.panel(Color(0.075, 0.08, 0.09, 0.95), UiStyle.BORDER_DIM, 1, 4, 4, 10))
	b.add_theme_stylebox_override("hover", UiStyle.panel(Color(0.11, 0.11, 0.12, 0.98), UiStyle.BORDER, 2, 4, 8, 10))
	b.add_theme_stylebox_override("pressed", UiStyle.panel(Color(0.15, 0.13, 0.10, 0.98), UiStyle.BORDER, 2, 4, 8, 10))
	b.add_theme_stylebox_override("disabled", UiStyle.panel(Color(0.05, 0.055, 0.06, 0.7), Color(0.16, 0.16, 0.17), 1, 4, 0, 10))
	return b
