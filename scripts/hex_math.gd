class_name HexMath
extends RefCounted

##Список направлений
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

##Получить расстояние между 2 гексами
static func distance(a: Vector2i, b: Vector2i) -> int:
	var difference: Vector2i = a - b

	return maxi(
		absi(difference.x),
		maxi(
			absi(difference.y),
			absi(difference.x + difference.y)
		)
	)

##Получить все соседние гексы
static func neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []

	for direction in DIRECTIONS:
		result.append(cell + direction)

	return result

##Получить координаты на экране по гексу
static func to_pixel(
	cell: Vector2i,
	size: float,
	origin: Vector2
) -> Vector2:
	var x: float = sqrt(3.0) * (
		float(cell.x) + float(cell.y) / 2.0
	)
	var y: float = 1.5 * float(cell.y)

	return origin + Vector2(x, y) * size

##Получить гекс по координатам на экране
static func from_pixel(
	point: Vector2,
	size: float,
	origin: Vector2
) -> Vector2i:
	var local: Vector2 = (point - origin) / size

	var q: float = (
		sqrt(3.0) / 3.0 * local.x
		- local.y / 3.0
	)
	var r: float = 2.0 / 3.0 * local.y

	return round_hex(q, r)

##Найти ближайший гекс по паре координат
static func round_hex(q: float, r: float) -> Vector2i:
	var x: float = q
	var z: float = r
	var y: float = -x - z

	var rounded_x: int = roundi(x)
	var rounded_y: int = roundi(y)
	var rounded_z: int = roundi(z)

	var difference_x: float = absf(float(rounded_x) - x)
	var difference_y: float = absf(float(rounded_y) - y)
	var difference_z: float = absf(float(rounded_z) - z)

	if difference_x > difference_y and difference_x > difference_z:
		rounded_x = -rounded_y - rounded_z
	elif difference_z > difference_y:
		rounded_z = -rounded_x - rounded_y

	return Vector2i(rounded_x, rounded_z)

##Число гексов между 2 точками
static func cells_between(
	a: Vector2i,
	b: Vector2i
) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var steps: int = distance(a, b)

	if steps <= 1:
		return result

	for step in range(1, steps):
		var t: float = float(step) / float(steps)

		# Две небольшие поправки позволяют проверить обе
		# стороны неоднозначного округления на границе.
		for sign_value in [-1.0, 1.0]:
			var bias: float = float(sign_value) * 0.00001

			var q: float = lerpf(
				float(a.x),
				float(b.x),
				t
			) + bias

			var r: float = lerpf(
				float(a.y),
				float(b.y),
				t
			) + bias

			var cell: Vector2i = round_hex(q, r)

			if cell != a and cell != b and not result.has(cell):
				result.append(cell)

	return result
