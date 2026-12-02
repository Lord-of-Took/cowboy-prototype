extends Node2D


const HEX_SIZE: float = 38.0 ## Размер гекса
const BOARD_ORIGIN: Vector2 = Vector2(55.0, 150.0) ## ???

const INVALID_HEX: Vector2i = Vector2i(-999, -999) ## Некорректный гекс


var battle: BattleModel ## Скрипт битвы

var selected_mode: String = "move" ## Выбранное действие
var hover_hex: Vector2i = INVALID_HEX ## Выбранный гекс

var turn_label: Label ## Табличка хода
var stats_label: Label ## Табличка характеристик
var hint_label: Label ## Табличка подсказок
var journal: RichTextLabel ## Журнал

var move_button: Button ## Кнопка движения
var shoot_button: Button ## Кнопка стрельбы
var melee_button: Button ## Кнопка рукопашной
var rest_button: Button ## Кнопка передышки
var reload_button: Button ## Кнопка перезарядки
var end_button: Button ## Кнопка конца хода

## Инициализация
func _ready() -> void:
	print("Игровая сцена запущена")
	battle = BattleModel.new()
	battle.reset()

	_build_ui()
	_refresh()

## Инициализация интерфейса
func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)

	var heading: Label = Label.new()
	heading.position = Vector2(24.0, 20.0)
	heading.size = Vector2(890.0, 90.0)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_font_size_override("font_size", 18)
	heading.text = (
		"КОВБОЙСКАЯ ТАКТИКА — ПРОТОТИП\n"
		+ "Выбери режим справа, затем нажми на клетку или противника.\n"
		+ "Обоими персонажами управляет игрок. Ход завершается кнопкой."
	)
	layer.add_child(heading)

	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(940.0, 16.0)
	panel.size = Vector2(324.0, 768.0)
	layer.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	turn_label = Label.new()
	turn_label.add_theme_font_size_override("font_size", 19)
	column.add_child(turn_label)

	stats_label = Label.new()
	column.add_child(stats_label)

	move_button = _add_button(
		column,
		"Движение",
		_set_mode.bind("move")
	)

	shoot_button = _add_button(
		column,
		"Стрельба",
		_set_mode.bind("shoot")
	)

	melee_button = _add_button(
		column,
		"Ближний бой",
		_set_mode.bind("melee")
	)

	rest_button = _add_button(
		column,
		"Передышка",
		_rest
	)

	reload_button = _add_button(
		column,
		"Перезарядить +1",
		_reload
	)

	end_button = _add_button(
		column,
		"Завершить ход",
		_end_turn
	)

	_add_button(
		column,
		"Начать бой заново",
		_restart
	)

	hint_label = Label.new()
	hint_label.custom_minimum_size = Vector2(0.0, 64.0)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint_label)

	var journal_title: Label = Label.new()
	journal_title.text = "Журнал боя"
	column.add_child(journal_title)

	journal = RichTextLabel.new()
	journal.bbcode_enabled = false
	journal.scroll_following = true
	journal.custom_minimum_size = Vector2(0.0, 120.0)
	journal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(journal)


func _add_button(
	parent: VBoxContainer,
	caption: String,
	callback: Callable
) -> Button:
	var button: Button = Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0.0, 32.0)
	button.pressed.connect(callback)

	parent.add_child(button)
	return button


func _set_mode(new_mode: String) -> void:
	selected_mode = new_mode
	_refresh()


func _rest() -> void:
	battle.rest()
	_refresh()


func _reload() -> void:
	battle.reload_weapon()
	_refresh()


func _end_turn() -> void:
	if battle.end_turn():
		selected_mode = "move"

	_refresh()


func _restart() -> void:
	battle.reset()
	selected_mode = "move"
	hover_hex = INVALID_HEX
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_hex = HexMath.from_pixel(
			get_global_mouse_position(),
			HEX_SIZE,
			BOARD_ORIGIN
		)

		_update_hint()
		queue_redraw()

	if event is InputEventMouseButton:
		if (
			event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT
		):
			var cell: Vector2i = HexMath.from_pixel(
				get_global_mouse_position(),
				HEX_SIZE,
				BOARD_ORIGIN
			)

			if not battle.cells.has(cell):
				return

			if battle.finished:
				return

			match selected_mode:
				"move":
					battle.move_to(cell)

				"shoot":
					battle.attack(
						battle.fighter_at(cell),
						false
					)

				"melee":
					battle.attack(
						battle.fighter_at(cell),
						true
					)

			_refresh()


func _refresh() -> void:
	var actor: CowboyData = battle.current()

	if battle.finished:
		turn_label.text = "Бой завершён"
	else:
		turn_label.text = (
			"Ход %d: %s"
			% [battle.turn_number, actor.display_name]
		)

	stats_label.text = (
		"Удача: %d/%d | Раны: %d/3\n"
		+ "Патроны: %d/6\n"
		+ "Движение: %d | Действие: %d"
	) % [
		actor.luck,
		actor.max_luck,
		actor.wounds,
		actor.ammo,
		actor.movement_points,
		actor.action_points
	]

	move_button.text = (
		"▶ Движение" if selected_mode == "move"
		else "Движение"
	)

	shoot_button.text = (
		"▶ Стрельба" if selected_mode == "shoot"
		else "Стрельба"
	)

	melee_button.text = (
		"▶ Ближний бой" if selected_mode == "melee"
		else "Ближний бой"
	)

	move_button.disabled = not battle.can_move()

	shoot_button.disabled = (
		battle.finished
		or actor.action_points <= 0
		or actor.ammo <= 0
	)

	melee_button.disabled = (
		battle.finished
		or actor.action_points <= 0
	)

	rest_button.disabled = (
		battle.finished
		or actor.action_points <= 0
		or actor.luck >= actor.max_luck
	)

	reload_button.disabled = (
		battle.finished
		or actor.action_points <= 0
		or actor.ammo >= BattleModel.MAX_AMMO
	)

	end_button.disabled = battle.finished

	journal.text = "\n".join(battle.messages)

	_update_hint()
	queue_redraw()


func _update_hint() -> void:
	if battle.finished:
		hint_label.text = battle.result_text
		return

	if not battle.cells.has(hover_hex):
		hint_label.text = (
			"Наведи курсор на клетку.\n"
			+ "Подсветка покажет доступные действия."
		)
		return

	if selected_mode == "move":
		var available: Dictionary = battle.reachable()

		if hover_hex == battle.current().hex:
			hint_label.text = "Здесь стоит активный персонаж."
		elif available.has(hover_hex):
			hint_label.text = (
				"Доступно перемещение: %d шаг."
				% int(available[hover_hex])
			)
		else:
			hint_label.text = "Эта клетка недоступна для перемещения."

		return

	var target: CowboyData = battle.fighter_at(hover_hex)

	var info: Dictionary = battle.attack_info(
		target,
		selected_mode == "melee"
	)

	hint_label.text = str(info["reason"])

	if target != null and target.team != battle.current().team:
		hint_label.text += (
			"\nЦель: Удача %d/%d, Раны %d/3."
			% [
				target.luck,
				target.max_luck,
				target.wounds
			]
		)


func _hex_polygon(cell: Vector2i) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()

	var center: Vector2 = HexMath.to_pixel(
		cell,
		HEX_SIZE,
		BOARD_ORIGIN
	)

	for index in range(6):
		var angle: float = deg_to_rad(
			60.0 * float(index) - 30.0
		)

		points.append(
			center + Vector2.from_angle(angle) * HEX_SIZE
		)

	return points


func _draw() -> void:
	if battle == null:
		return

	draw_rect(
		Rect2(0.0, 0.0, 1280.0, 800.0),
		Color("#151c25")
	)

	var font: Font = ThemeDB.fallback_font
	var available: Dictionary = {}

	if selected_mode == "move":
		available = battle.reachable()

	for raw_cell in battle.cells:
		var cell: Vector2i = raw_cell
		var terrain: int = int(battle.cells[cell])

		var fill: Color = Color("#293747")

		if terrain == BattleModel.Terrain.OBSTACLE:
			fill = Color("#86613c")
		elif terrain == BattleModel.Terrain.WALL:
			fill = Color("#626a73")
		elif (
			available.has(cell)
			and cell != battle.current().hex
		):
			fill = Color("#315b57")

		var polygon: PackedVector2Array = _hex_polygon(cell)

		draw_colored_polygon(polygon, fill)

		var outline: PackedVector2Array = polygon.duplicate()
		outline.append(polygon[0])

		draw_polyline(
			outline,
			Color("#9ba6b2"),
			1.0,
			true
		)

		var center: Vector2 = HexMath.to_pixel(
			cell,
			HEX_SIZE,
			BOARD_ORIGIN
		)

		var terrain_mark: String = ""

		if terrain == BattleModel.Terrain.OBSTACLE:
			terrain_mark = "П"
		elif terrain == BattleModel.Terrain.WALL:
			terrain_mark = "С"

		if terrain_mark != "":
			draw_string(
				font,
				center + Vector2(-7.0, 6.0),
				terrain_mark,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				18,
				Color.WHITE
			)

		if cell == hover_hex:
			draw_polyline(
				outline,
				Color("#f5d779"),
				3.0,
				true
			)

	for fighter in battle.fighters:
		if not fighter.is_alive():
			continue

		var center: Vector2 = HexMath.to_pixel(
			fighter.hex,
			HEX_SIZE,
			BOARD_ORIGIN
		)

		if fighter == battle.current() and not battle.finished:
			draw_circle(
				center,
				24.0,
				Color("#f5d779")
			)

		if selected_mode != "move":
			var info: Dictionary = battle.attack_info(
				fighter,
				selected_mode == "melee"
			)

			if bool(info["ok"]):
				draw_circle(
					center,
					27.0,
					Color("#e88369")
				)

		var body_color: Color = (
			Color("#568fe0") if fighter.team == 0
			else Color("#cf655b")
		)

		draw_circle(center, 19.0, body_color)

		draw_string(
			font,
			center + Vector2(-7.0, 6.0),
			fighter.display_name.substr(0, 1),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			18,
			Color.WHITE
		)

		draw_string(
			font,
			center + Vector2(-23.0, -27.0),
			fighter.display_name,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			13,
			Color.WHITE
		)

		draw_string(
			font,
			center + Vector2(-25.0, 33.0),
			"У%d / Р%d" % [fighter.luck, fighter.wounds],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			13,
			Color.WHITE
		)

	draw_string(
		font,
		Vector2(28.0, 645.0),
		"П — препятствие: мешает движению, может ослаблять выстрел.",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		17,
		Color.WHITE
	)

	draw_string(
		font,
		Vector2(28.0, 677.0),
		"С — стена: мешает движению и полностью блокирует выстрел.",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		17,
		Color.WHITE
	)

	if battle.finished:
		draw_string(
			font,
			Vector2(28.0, 730.0),
			battle.result_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			26,
			Color("#f5d779")
		)
