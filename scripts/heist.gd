extends Node

const ProfileRepository = preload("res://scripts/data/profile_repository.gd")
const Walk = preload("res://scripts/walk.gd")
const DIRECTIONS := {"J": "Прыжок", "L": "Проход слева", "R": "Проход справа"}
var jobs
var sites: Array
var player: Walk
var run: Dictionary = {}
var stage := 0
var held := false
var timer := 0.
var total := 0
var message := ""
var message_time := 0.
var pulse := 0.
var mistakes := 0
var repository := ProfileRepository.new()
var profile: ConfigFile = repository.data
var speaker := AudioStreamPlayer.new()
var clips: Dictionary = {}


func setup(city: Node3D, person: Walk, use_profile: bool) -> void:
	player = person
	repository.open(ProfileRepository.FILE if use_profile else "")
	total = int(profile.get_value("score", "credits", 0))
	sites = JSON.parse_string(FileAccess.get_file_as_string("res://assets/contracts.json"))
	for job: Dictionary in sites:
		var n := int(job.id)
		job.prize = city.get_node("Prize%d" % n)
		job.plinth = city.get_node("Plinth%d" % n)
		job.path = city.get_node("Path%d" % n)
		job.y = job.prize.position.y
		job.gates = []
		for i in job.stages.size():
			job.gates.append(city.get_node("Pulse%dG%d" % [n, i]))
		display(job, false)
		var trophy: Node3D = job.prize.duplicate()
		city.add_child(trophy)
		trophy.position = Vector3(-103 + (n - 6) * 1.25, 1.346, -6.34)
		trophy.rotation = Vector3.ZERO
		trophy.visible = (
			profile.has_section_key("museum", str(n))
			or (
				profile.has_section_key("best", str(n))
				and not profile.has_section_key("career", "lock" + str(n))
			)
		)
		job.trophy = trophy
	add_child(speaker)
	speaker.volume_db = -12.
	for name_ in ["pickup", "tap", "lost", "paid"]:
		clips[clips.size()] = load("res://assets/audio/" + name_ + ".wav")


func play(n: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	speaker.volume_db = -18. if n == 1 else -11.
	speaker.stream = clips[n]
	speaker.play()


func display(job: Dictionary, on: bool) -> void:
	if job.id == 14:
		return
	job.prize.visible = not on
	job.path.visible = on
	for gate: Node3D in job.gates:
		gate.visible = on


func busy() -> bool:
	return not run.is_empty()


func nearby() -> Dictionary:
	if busy():
		return {}
	for job: Dictionary in sites:
		var d: Vector3 = player.position - job.plinth.position
		if absf(d.y) < .92 and Vector2(d.x, d.z).length() <= 1.78:
			return job
	return {}


func tip() -> String:
	if busy():
		if held:
			return "Отпусти W перед стартом"
		return jobs.course.guide()
	if message_time > 0:
		return message
	var job := nearby()
	if not job.is_empty():
		if jobs.remaining(int(job.id)) > 0:
			return "Закрыто ещё на %d с" % jobs.remaining(int(job.id))
		return "E    Взять   ·   %s    +%d ₽" % [job.title, job.reward]
	if player.near_gallery():
		return "E    Экспресс-лифт   ·   Галерея, 6-й этаж"
	if player.at_lift >= 0:
		if player.at_lift in [4, 5] and player.floor_idx == 0:
			return "Лифт   ·   Q   К ценности на верхнем этаже      E   Выше"
		if player.at_lift in [1, 2] and player.floor_idx != 5:
			return "Лифт   ·   Этаж %d     E / Q   Галерея на 6-м этаже" % (player.floor_idx + 1)
		if player.at_lift == 0 and player.floor_idx == 0:
			return "Лифт   ·   Q   На 13-й этаж к призме      E   Выше"
		return "Лифт   ·   Этаж %d     E  выше     Q  ниже" % (player.floor_idx + 1)
	var shortest := 21.
	var best: Dictionary = {}
	for candidate: Dictionary in sites:
		var point: Vector3 = candidate.plinth.position
		if player.position.y < 4. and int(candidate.id) in [5, 6, 7, 9]:
			var ids := {5: 0, 6: 4, 7: 5, 9: 1}
			point = (
				player.gallery_lobby
				if int(candidate.id) == 9
				else player.lifts[ids[int(candidate.id)]][0]
			)
		if point.distance_to(player.position) < shortest:
			shortest = point.distance_to(player.position)
			best = candidate
	if best.is_empty():
		return ""
	if int(best.id) in [5, 6, 7, 9] and player.position.y < 4.:
		return "К лифту   ·   %d м" % ceili(shortest)
	return "%s    ·    %d м" % [best.title, ceili(shortest)]


func score() -> String:
	var count := 0
	for section in ["best", "waterfront"]:
		if profile.has_section(section):
			count += profile.get_section_keys(section).size()
	return "%d ₽    ·    %d / %d" % [total, count, sites.size() + 3]


func title() -> String:
	if not busy():
		return score()
	return (
		"%s     %d / %d      Осталось %.1f с"
		% [
			["", "★ ", "★★ "][jobs.rarity] + run.title,
			stage,
			jobs.course.pieces.size(),
			maxf(0., jobs.course.limit - timer)
		]
	)


func introduce(index: int) -> void:
	var job: Dictionary = sites[index - 1]
	var anchor: Node3D = job.plinth
	var pos: Vector3 = anchor.to_global(Vector3(0, .098, 1.51))
	var yaw := anchor.rotation.y
	if index in [6, 7]:
		pos = anchor.to_global(Vector3(0, .093, -1.52))
		yaw += PI
	if index == 5:
		pos = player.lifts[0][12]
		pos.x += .52
		yaw -= PI * .5
	player.spawn(pos, yaw)
	player.first_person = true
	player.pitch = -.19
	message_time = 0


func interact() -> bool:
	var job := nearby()
	if job.is_empty():
		return false
	if not jobs.available(int(job.id)):
		return false
	run = job
	mistakes = 0
	restart()
	play(0)
	return true


func restart(miss: bool = false) -> void:
	if not busy():
		return
	jobs.start(run)
	held = Input.is_physical_key_pressed(KEY_W)
	run.prize.hide()
	stage = 0
	timer = 0.
	message_time = 0.


func abort() -> void:
	if busy():
		jobs.course.clear()
		display(run, false)
		run = {}
	message_time = 0.


func win() -> void:
	var job := run
	display(run, false)
	run = {}
	jobs.finish_roof(job, timer)
	play(3)


func advance(dt: float) -> void:
	message_time = maxf(message_time - dt, 0.)
	pulse += dt
	for job: Dictionary in sites:
		job.prize.visible = (
			run != job
			and jobs.remaining(int(job.id)) == 0
			and int(jobs.bag.get("id", 0)) != int(job.id)
		)
		job.prize.position.y = job.y + .034 * sin(2.46 * pulse + job.id)
		job.prize.rotation.y = job.path.rotation.y + .37 * sin(1.37 * pulse + job.id)
	if not busy() or jobs.busy():
		return
	if held and Input.is_physical_key_pressed(KEY_W):
		return
	held = false
	timer += dt
	var state: int = jobs.course.evaluate()
	stage = jobs.course.index
	if state < 0:
		jobs.fail(jobs.course.fail_reason)
	if state == 1:
		win()
	if state == 2 and stage % 7 == 6:
		play(1)
