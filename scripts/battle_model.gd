class_name BattleModel
extends RefCounted

##Типы местности
enum Terrain {
	EMPTY,
	OBSTACLE,
	WALL,
}

##Параметры поля
const BOARD_WIDTH: int = 10
const BOARD_HEIGHT: int = 8

const MOVE_RANGE: int = 3 ##Дальность движения
const SHOOT_RANGE: int = 6 ##Дальность стрельбы
const MAX_AMMO: int = 6 ##Макс. боезапас

var cells: Dictionary = {} ##Список гексов
var fighters: Array[CowboyData] = [] ##Список бойцов
var messages: Array[String] = [] ##Журнал

var active_index: int = 0 ##Идентификатор выделенного ковбоя
var turn_number: int = 1 ##Номер хода

var finished: bool = false ##Бой окончен
var result_text: String = "" ##Итоговое сообщение

##Генератор случайных чисел
var rng: RandomNumberGenerator = RandomNumberGenerator.new() 

##Инициализирует новый бой
func reset() -> void:
	cells.clear()
	fighters.clear()
	messages.clear()

	active_index = 0
	turn_number = 1
	finished = false
	result_text = ""

	# Одинаковая последовательность действий даст
	# одинаковые случайные результаты после перезапуска.
	rng.seed = 12345

	for q in range(BOARD_WIDTH):
		for r in range(BOARD_HEIGHT):
			cells[Vector2i(q, r)] = Terrain.EMPTY

	for cell in [
		Vector2i(4, 1),
		Vector2i(4, 3),
		Vector2i(5, 5),
		Vector2i(6, 4),
	]:
		cells[cell] = Terrain.OBSTACLE

	for cell in [
		Vector2i(5, 2),
		Vector2i(5, 3),
	]:
		cells[cell] = Terrain.WALL

	fighters.append(
		CowboyData.new("Билл", 0, Vector2i(1, 3))
	)

	fighters.append(
		CowboyData.new("Джек", 1, Vector2i(7, 3))
	)

	_say("Бой начинается.")
	_begin_turn()

##Возвращает текущего ковбоя
func current() -> CowboyData:
	return fighters[active_index]

##Возвращает ковбоя в переданном гексе
func fighter_at(cell: Vector2i) -> CowboyData:
	for fighter in fighters:
		if fighter.is_alive() and fighter.hex == cell:
			return fighter

	return null
	
##Проверка - может ли ковбой ходить?
func can_move() -> bool:
	if finished:
		return false

	var actor: CowboyData = current()

	return (
		actor.movement_points > 0
		or actor.action_points > 0
	)

##Возвращает список гексов, до которых текущий ковбой может дойти
func reachable() -> Dictionary:
	var distances: Dictionary = {}

	if not can_move():
		return distances

	var start: Vector2i = current().hex
	var frontier: Array[Vector2i] = [start]
	var frontier_index: int = 0

	distances[start] = 0

	while frontier_index < frontier.size():
		var cell: Vector2i = frontier[frontier_index]
		frontier_index += 1

		var traveled: int = int(distances[cell])

		if traveled >= MOVE_RANGE:
			continue

		for neighbor in HexMath.neighbors(cell):
			if not cells.has(neighbor):
				continue

			if int(cells[neighbor]) != Terrain.EMPTY:
				continue

			if distances.has(neighbor):
				continue

			if fighter_at(neighbor) != null:
				continue

			distances[neighbor] = traveled + 1
			frontier.append(neighbor)

	return distances

##Передвинуть ковбоя
func move_to(destination: Vector2i) -> bool:
	if not can_move():
		return _reject("Нет очков для перемещения.")

	var actor: CowboyData = current()

	if destination == actor.hex:
		return _reject("Персонаж уже находится в этой клетке.")

	var available: Dictionary = reachable()

	if not available.has(destination):
		return _reject("В эту клетку нельзя переместиться.")

	var used_point: String = ""

	if actor.movement_points > 0:
		actor.movement_points -= 1
		used_point = "Движение"
	else:
		actor.action_points -= 1
		used_point = "Действие"

	var steps: int = int(available[destination])
	actor.hex = destination

	_say(
		"%s перемещается на %d гекс. Потрачено: %s."
		% [actor.display_name, steps, used_point]
	)

	return true

##Информация об атаке
func attack_info(
	target: CowboyData,
	close_combat: bool
) -> Dictionary:
	if finished:
		return {
			"ok": false,
			"reason": "Бой уже завершён."
		}

	var actor: CowboyData = current()

	if actor.action_points <= 0:
		return {
			"ok": false,
			"reason": "Нет очка Действия."
		}

	if target == null:
		return {
			"ok": false,
			"reason": "Выберите противника."
		}

	if not target.is_alive():
		return {
			"ok": false,
			"reason": "Цель уже выбыла."
		}

	if target.team == actor.team:
		return {
			"ok": false,
			"reason": "Нельзя атаковать союзника."
		}

	var distance_to_target: int = HexMath.distance(
		actor.hex,
		target.hex
	)

	if close_combat:
		if distance_to_target != 1:
			return {
				"ok": false,
				"reason": "Для удара нужно стоять рядом."
			}

		return {
			"ok": true,
			"weak": false,
			"minimum": 2,
			"maximum": 3,
			"reason": "Удар: 2–3 урона и ошеломление."
		}

	if actor.ammo <= 0:
		return {
			"ok": false,
			"reason": "Нет патронов."
		}

	if distance_to_target > SHOOT_RANGE:
		return {
			"ok": false,
			"reason": "Цель дальше шести гексов."
		}

	var weak: bool = distance_to_target == 1
	var covered: bool = false

	for cell in HexMath.cells_between(actor.hex, target.hex):
		var terrain: int = int(
			cells.get(cell, Terrain.WALL)
		)

		if terrain == Terrain.WALL:
			return {
				"ok": false,
				"reason": "Линию выстрела перекрывает стена."
			}

		if (
			terrain == Terrain.OBSTACLE
			and HexMath.distance(actor.hex, cell) > 1
		):
			covered = true

	weak = weak or covered

	var explanation: String = "Выстрел: 4–6 урона."

	if weak:
		explanation = "Выстрел: 2–3 урона."

		if covered:
			explanation += " Цель в укрытии."

		if distance_to_target == 1:
			explanation += " Цель вплотную."

	return {
		"ok": true,
		"weak": weak,
		"minimum": 2 if weak else 4,
		"maximum": 3 if weak else 6,
		"reason": explanation
	}

##Действие - Атака
func attack(
	target: CowboyData,
	close_combat: bool
) -> bool:
	var info: Dictionary = attack_info(target, close_combat)

	if not bool(info["ok"]):
		return _reject(str(info["reason"]))

	var actor: CowboyData = current()
	actor.action_points -= 1

	var raw_damage: int = 0

	if close_combat:
		raw_damage = rng.randi_range(2, 3)
	else:
		actor.ammo -= 1
		raw_damage = rng.randi_range(4, 6)

	var damage: int = raw_damage

	if bool(info["weak"]):
		damage = int(floor(float(raw_damage) / 2.0))

	var action_name: String = (
		"бьёт" if close_combat else "стреляет в"
	)

	_say(
		"%s %s %s. Урон: %d → %d."
		% [
			actor.display_name,
			action_name,
			target.display_name,
			raw_damage,
			damage
		]
	)

	_apply_damage(target, damage)

	if close_combat and target.is_alive():
		target.stunned = true
		_say(
			"%s ошеломлён до следующего хода."
			% target.display_name
		)

	_check_victory()
	return true

##Действие - передышка
func rest() -> bool:
	if finished:
		return _reject("Бой уже завершён.")

	var actor: CowboyData = current()

	if actor.action_points <= 0:
		return _reject("Нет очка Действия.")

	if actor.luck >= actor.max_luck:
		return _reject("Удача уже восстановлена.")

	actor.action_points -= 1

	var rolled: int = rng.randi_range(1, 3)
	var restored: int = mini(
		rolled,
		actor.max_luck - actor.luck
	)

	actor.luck += restored

	_say(
		"%s восстанавливает %d Удачи. Теперь: %d/%d."
		% [
			actor.display_name,
			restored,
			actor.luck,
			actor.max_luck
		]
	)

	return true

##Действие - перезарядка
func reload_weapon() -> bool:
	if finished:
		return _reject("Бой уже завершён.")

	var actor: CowboyData = current()

	if actor.action_points <= 0:
		return _reject("Нет очка Действия.")

	if actor.ammo >= MAX_AMMO:
		return _reject("Револьвер уже полностью заряжен.")

	actor.action_points -= 1
	actor.ammo += 1

	_say(
		"%s заряжает один патрон. Патроны: %d/%d."
		% [
			actor.display_name,
			actor.ammo,
			MAX_AMMO
		]
	)

	return true

##Завершение хода
func end_turn() -> bool:
	if finished:
		return _reject("Бой уже завершён.")

	for offset in range(1, fighters.size() + 1):
		var next_index: int = (
			active_index + offset
		) % fighters.size()

		if fighters[next_index].is_alive():
			active_index = next_index
			break

	turn_number += 1
	_begin_turn()

	return true

##Начало хода
func _begin_turn() -> void:
	var actor: CowboyData = current()

	actor.action_points = 1
	actor.movement_points = 0 if actor.stunned else 1

	_say(
		"Ход %d: %s."
		% [turn_number, actor.display_name]
	)

	if actor.stunned:
		_say("Ошеломление: очко Движения не получено.")

	# Эффект уже применён к очкам этого хода.
	actor.stunned = false

##Нанесение ковбою урона
func _apply_damage(
	target: CowboyData,
	damage: int
) -> void:
	var remaining: int = damage

	while remaining > 0 and target.is_alive():
		if remaining < target.luck:
			target.luck -= remaining
			remaining = 0
		else:
			remaining -= target.luck
			target.wounds += 1

			_say(
				"%s получает Рану. Раны: %d/3."
				% [
					target.display_name,
					target.wounds
				]
			)

			if target.is_alive():
				target.luck = target.max_luck
			else:
				target.luck = 0
				_say(
					"%s выбывает из боя."
					% target.display_name
				)

	_say(
		"%s: Удача %d/%d, Раны %d/3."
		% [
			target.display_name,
			target.luck,
			target.max_luck,
			target.wounds
		]
	)

##Проверка - окончен ли бой?
func _check_victory() -> void:
	var living_teams: Dictionary = {}

	for fighter in fighters:
		if fighter.is_alive():
			living_teams[fighter.team] = true

	if living_teams.size() > 1:
		return

	finished = true

	if living_teams.is_empty():
		result_text = "Ничья."
	else:
		var winner: int = int(living_teams.keys()[0])

		result_text = (
			"Победила сторона %d."
			% (winner + 1)
		)

	_say(result_text)

##Ошибка - действие недоступно
func _reject(message: String) -> bool:
	_say(message)
	return false

##Вывести сообщение
func _say(message: String) -> void:
	messages.append(message)

	if messages.size() > 80:
		messages.pop_front()
