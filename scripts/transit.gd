extends RefCounted

signal looted(value: int)
signal paid(value: int)

const DOCKS := [Vector3(-19.3, .27, 58.89), Vector3(49, .28, 45.65)]
const LABELS := ["Экспресс C-17", "«Нереида»"]
const AMOUNT := [3100, 3800]
const BOARD := [Vector3(-14.277, 4.26, 0), Vector3(-11.35, 1.91, 0)]
const TARGET := [8.55, 9.]
const POS := [Vector3(-19.3, 0, 61.7), Vector3(49, 0, 54)]
const DECK := [4.222, 1.869]
const PERIOD := [31., 41.]
const COAST := [14., 17.]
const TRACK_GAPS := [-7.5, 1.5]
const CONTAINERS := [-5., 0., 5.]
const Walk = preload("res://scripts/walk.gd")
const Heist = preload("res://scripts/heist.gd")
var rail := preload("res://scripts/rail.gd").new()
var player: Walk
var bank: Heist
var vehicles: Array[Node3D] = []
var prizes: Array[Node3D] = []
var phase := [0., 0.]
var call_time := [0., 0.]
var approach := [0., 0.]
var active := -1
var bag := false
var cargo := 0
var obstacle: Node3D
var extra_x := 0.
var beacon: Node3D
const LOADS := 2
var timer := 0.
var paused := false
var toast := ""
var toast_left := 0.


func setup(city: Node3D, person: Walk, heist: Heist) -> void:
	bank = heist
	player = person
	rail.setup(city)
	for part in ["Freight2", "CargoVessel"]:
		vehicles.append(city.get_node(part))
	for part in ["RailPrize", "SeaPrize"]:
		prizes.append(city.get_node(part))
	for i in 2:
		prizes[i].reparent(vehicles[i], true)


func busy() -> bool:
	return active >= 0


func _near() -> int:
	for i in 2:
		if player.position.distance_to(DOCKS[i]) < 2.32:
			return i
	return -1


func _rel() -> Vector3:
	if active == 0:
		return rail.rel(player.position)
	return player.position - vehicles[active].global_position


func _say(text: String, hold: float = 1.6) -> void:
	toast = text
	toast_left = hold


func title() -> String:
	if not busy():
		return bank.score()
	return "%s    ·    Ящик %d / %d    ·    %.1f с" % [LABELS[active], cargo + 1, LOADS, timer]


func _docked(i: int) -> bool:
	if i == 0:
		return rail.docked()
	return call_time[i] <= 0. and phase[i] < COAST[i]


func tip() -> String:
	if busy():
		if paused:
			return "Отпусти W перед стартом"
		if toast_left > 0.:
			return toast
		var here := _rel()
		var target: float = BOARD[active].x if bag else TARGET[active]
		var d := absf(target - here.x)
		if d < 1.53 and absf(here.z) < 1.17:
			if bag:
				return "E   Сойти с добычей" if cargo == LOADS - 1 else "E   Закрепить ящик"
			return "E   Взять ящик   ·   %d / %d" % [cargo + 1, LOADS]
		if cargo > 0 and absf(here.x - extra_x) < 4.:
			return "Прыгай через луч" if not bag else "Ctrl   Пригнись"
		var hint := "Прыгай через стыки" if active == 0 else "Обходи ящики по стрелкам"
		return "%s   ·   %s %.1f м" % [hint, "Сход" if bag else "Груз", d]
	if toast_left > 0.:
		return toast
	if bank.busy():
		return ""
	var i := _near()
	if i >= 0:
		if call_time[i] > 0.:
			return "%s    ·    Прибытие через %.1f с" % [LABELS[i], call_time[i]]
		if _docked(i):
			return "E    На борт   ·   %s    +%d ₽" % [LABELS[i], AMOUNT[i]]
		return "E    Вызвать    ·    %s" % LABELS[i]
	var closest := (
		0 if player.position.distance_to(DOCKS[0]) < player.position.distance_to(DOCKS[1]) else 1
	)
	var distance := player.position.distance_to(DOCKS[closest])
	if distance < 11.:
		return "%s   ·   К бирюзовому кругу  %d м" % [LABELS[closest], ceili(distance)]
	return ""


func obstacle_for_load() -> void:
	clear_gate()
	if cargo == 0:
		return
	var g = bank.jobs.g
	extra_x = -3. if active == 0 else -7.87
	obstacle = g.props.make("Vault" if not bag else "Duck", g, Vector3.ZERO)
	if active == 0:
		obstacle.scale.x = .8
	place_gate()


func clear_gate() -> void:
	if is_instance_valid(obstacle):
		obstacle.queue_free()
		obstacle = null


func place_gate() -> void:
	if not is_instance_valid(obstacle) or not busy():
		return
	var v := Vector3(extra_x, DECK[active], 0)
	obstacle.position = rail.world_pos(v) if active == 0 else vehicles[1].position + v
	obstacle.rotation.y = PI * .5 + (rail.heading(extra_x) if active == 0 else 0.)


func shortcut(i: int) -> void:
	if busy() or bank.busy() or i < 0 or i > 1:
		return
	if not bank.jobs.available(12 + i):
		return
	active = i
	phase[i] = COAST[i] - .25
	call_time[i] = 0.
	if i == 0:
		rail.depart()
	else:
		vehicles[i].position = POS[i]
	bag = false
	bank.play(0)
	restart()


func restart() -> void:
	if not busy():
		return
	cargo = 0
	clear_gate()
	prizes[active].show()
	bag = false
	timer = 0.
	toast_left = 0.
	_place(BOARD[active], -PI * .5)


func _place(offset: Vector3, yaw: float) -> void:
	if active == 0:
		player.spawn(rail.world_pos(offset), yaw + rail.heading(offset.x))
	else:
		player.spawn(vehicles[active].global_position + offset, yaw)
	player.pitch = -.337
	paused = Input.is_physical_key_pressed(KEY_W)


func _retry() -> void:
	bank.jobs.fail("Срыв с транспорта")


func abort() -> void:
	if busy():
		_land()
	toast_left = 0.


func _land() -> void:
	clear_gate()
	prizes[active].show()
	player.spawn(DOCKS[active], 0.)
	active = -1
	bag = false
	paused = false


func interact() -> bool:
	if not busy():
		var i := _near()
		if i < 0 or bank.busy():
			return false
		if _docked(i):
			shortcut(i)
		elif call_time[i] <= 0.:
			approach[i] = vehicles[i].position.x - POS[i].x
			if i == 0:
				rail.summon()
				call_time[0] = rail.recall
			else:
				call_time[i] = 3.5
			bank.play(1)
		return true
	if paused:
		return true
	var here := _rel()
	var target: float = BOARD[active].x if bag else TARGET[active]
	if absf(here.x - target) > 1.53 or absf(here.z) >= 1.17:
		_say("Подойди к кругу" if bag else "Подойди к грузу", .65)
		return true
	var amount: int = AMOUNT[active]
	if not bag:
		bag = true
		obstacle_for_load()
		prizes[active].hide()
		_place(Vector3(TARGET[active] - .92, BOARD[active].y, 0), PI * .5)
		_say("Груз у тебя   ·   Назад к бирюзовому кругу")
		bank.play(0)
		looted.emit(amount)
		return true
	if cargo < LOADS - 1:
		cargo += 1
		bag = false
		prizes[active].show()
		_place(BOARD[active], -PI * .5)
		obstacle_for_load()
		_say("Ящик закреплён    ·    Следующий маршрут сложнее")
		bank.play(1)
		return true
	var id := active
	_land()
	bank.jobs.carry(12 + id, LABELS[id], amount, timer)
	bank.play(3)
	return true


func advance(dt: float, walking: bool) -> void:
	toast_left = maxf(0., toast_left - dt)
	if vehicles.size() < 2:
		return
	rail.update(dt, player, active == 0, walking)
	call_time[0] = rail.recall
	if active == 0 and not paused:
		timer += dt
	for i in [1]:
		var v := vehicles[i]
		var was := v.global_position
		var next: float = phase[i] + dt
		var offset := 0.
		var recalling: bool = call_time[i] > 0.
		if recalling:
			offset = approach[i] * smoothstep(0., 3.5, call_time[i] - dt)
			next = 0.
		else:
			if next >= PERIOD[i]:
				next -= PERIOD[i]
			var travel := clampf((next - COAST[i]) / (PERIOD[i] - COAST[i]), 0., 1.)
			offset = (1. - cos(TAU * travel)) * 31.
		var destination: Vector3 = (
			POS[i] + Vector3.RIGHT * offset + Vector3.UP * (.063 * sin(TAU * next * 7. / PERIOD[i]))
		)
		if recalling:
			call_time[i] = maxf(0., call_time[i] - dt)
		phase[i] = next
		v.global_position = destination
		if active == i:
			player.position += destination - was
			player.old_ground += destination - was
			if not paused:
				timer += dt
	place_gate()
	if busy() and paused and not Input.is_physical_key_pressed(KEY_W):
		paused = false


func finish_step() -> void:
	if not busy():
		return
	var here := _rel()
	if paused:
		var at: Vector3 = (
			Vector3(TARGET[active] - .92, BOARD[active].y, 0) if bag else BOARD[active]
		)
		player.position = (
			rail.world_pos(at) if active == 0 else vehicles[active].global_position + at
		)
		player.velocity = Vector3.ZERO
		return
	if cargo > 0 and absf(here.x - extra_x) < .255:
		if (not bag and here.y < DECK[active] + .46) or (bag and not player.crouched):
			_retry()
			return
	if (
		here.x < BOARD[active].x - 1.37
		or here.x > TARGET[active] + 1.46
		or here.y < DECK[active] - .22
	):
		_retry()
		return
	if active == 0:
		# Include the runner’s own distance along the curve in the rotation.
		var turn := wrapf(rail.heading(here.x) - rail.rider_heading, -PI, PI)
		player.yaw += turn
		player.velocity = player.velocity.rotated(Vector3.UP, turn)
		if absf(here.z) > 1.44:
			_retry()
			return
		for gap in TRACK_GAPS:
			if absf(here.x - gap) < .36 and here.y < DECK[active] + .26:
				_retry()
				return
	else:
		if absf(here.z) > 2.24:
			_retry()
			return
		for i in CONTAINERS.size():
			if absf(here.x - CONTAINERS[i]) < .47 and here.z * (1. if i != 1 else -1.) < .47:
				_retry()
				return
