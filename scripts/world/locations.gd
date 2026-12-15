extends RefCounted

# Matches the one-based IDs in contracts.json. Coordinates are already in Godot space.
const BASE := Vector3(-103, .15, 11.7)
const CASINO_ID := 14
const SITES := [
	{"name": "Вилла", "position": Vector3(-50.5, 4.59, -6.52), "yaw": 13},
	{"name": "Банк", "position": Vector3(3.3, 0.23, -30.0), "yaw": 0},
	{"name": "Музей", "position": Vector3(30.7, 0.16, -29.0), "yaw": 0},
	{"name": "Грань", "position": Vector3(-22.87, 0.18, 51.8), "yaw": -9},
	{"name": "Аврора", "position": Vector3(42.76, 0.2, -4.3), "yaw": 1},
	{"name": "Солнце", "position": Vector3(2, 0.19, -77), "yaw": 0},
	{"name": "Ривьера", "position": Vector3(32, 0.19, -78), "yaw": 0},
	{"name": "Орион", "position": Vector3(57, 0.2, -76.8), "yaw": 0},
	{"name": "Галерея близнецов", "position": Vector3(-20.97, 0.18, -60.1), "yaw": -8},
	{"name": "Звукозапись", "position": Vector3(-8.37, 0.19, 10.41), "yaw": 90},
	{"name": "Депо", "position": Vector3(16, 0.16, 27.25), "yaw": 0},
]


static func site(id: int) -> Dictionary:
	assert(id >= 1 and id <= SITES.size(), "Unknown building contract")
	return SITES[id - 1]
