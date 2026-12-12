class_name MapLayout
extends RefCounted
## Coordenadas em pixels a partir do acampamento. A subida tem y negativo.
const SIZE := Vector2(478, 312)
const CAMP := Vector2(SIZE.x / 2, SIZE.y - 36)
const MIN_X := 106  # placa de 90 px com folga nas duas pontas
const TOP := 82     # espaço para a fortaleza, a seta e o poder do chefe


static func arrange(rows: Array, campaign_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([campaign_seed, "map"])
	var base_y := int(CAMP.y)
	for row in rows:
		if row[0].kind == "boss":
			# Reserva a lateral direita para a descrição do General.
			row[0].point = Vector2(CAMP.x - 60, base_y - 132)
			continue
		var count: int = row.size()
		var xs := _spread(count, rng)
		var rise := rng.randi_range(32, 48) if count > 1 else 0
		var offsets := [0]
		if count > 1:
			offsets.append(rise)
			for i in range(2, count):
				offsets.append(rng.randi_range(7, rise - 7))
		# A margem começa no ponto mais alto anterior. Mesmo o trecho
		# mais curto deixa espaço para o nome, o sprite e a seta.
		base_y -= rng.randi_range(92, 108)
		for i in count:
			var dy: int = offsets.pop_at(rng.randi_range(0, offsets.size() - 1))
			row[i].point = Vector2(xs[i], base_y - dy)
		base_y -= rise


static func _spread(count: int, rng: RandomNumberGenerator) -> Array:
	if count == 1:
		return [rng.randi_range(158, 320)]
	var edge := 54
	var span := rng.randi_range((count - 1) * MIN_X + 44, int(SIZE.x) - edge * 2)
	var left := rng.randi_range(edge, int(SIZE.x) - span - edge)
	var right := left + span
	var xs := [left]
	for i in range(1, count - 1):
		xs.append(rng.randi_range(xs.back() + MIN_X, right - MIN_X * (count - 1 - i)))
	xs.append(right)
	return xs
