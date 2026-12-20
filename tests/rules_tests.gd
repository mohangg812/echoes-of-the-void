extends SceneTree

# Fast checks for isolated rules and data tables used by the 3D game.
# Run: godot --headless --path . --script res://tests/rules_tests.gd -- --no-save

const Repository = preload("res://scripts/data/profile_repository.gd")
const Chain = preload("res://scripts/input/action_chain.gd")
const Locations = preload("res://scripts/world/locations.gd")
const MapPage = preload("res://scripts/ui/city_map.gd")
const Wanted = preload("res://scripts/wanted.gd")
const Fall = preload("res://scripts/fall.gd")

var failures := 0
var checks := 0
var received: Array[Key] = []
var consume_key: Key = KEY_E
var saved_count := 0
var failed_code := OK
var temp_paths: Array[String] = []


func _initialize() -> void:
	test_action_chain()
	test_profile_repository()
	test_locations_and_contracts()
	test_city_map()
	test_wanted()
	test_fall_skeleton_data()
	for path in temp_paths:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RULES ", checks, " checks")
	print("END RULES ", failures)
	quit(failures)


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		print("FAIL ", message)
		failures += 1


func _pass(key: Key) -> bool:
	received.append(key)
	return false


func _consume(key: Key) -> bool:
	received.append(key)
	return true


func _consume_key(key: Key) -> bool:
	received.append(key)
	return key == consume_key


func _before_save(cfg: ConfigFile) -> void:
	saved_count += 1
	cfg.set_value("score", "credits", 125)


func _on_failed(error: Error) -> void:
	failed_code = error


func temp_path(prefix: String) -> String:
	var path := "user://rules_%s_%d_%d.cfg" % [prefix, OS.get_process_id(), temp_paths.size()]
	temp_paths.append(path)
	return path


func test_action_chain() -> void:
	var chain := Chain.new()
	received.clear()
	check(not chain.handle(KEY_E), "empty chain passes key through")
	check(received.is_empty(), "empty chain calls no handlers")

	chain.register([_pass, _consume, _pass])
	check(chain.handle(KEY_E), "consumer stops the chain")
	check(received == [KEY_E, KEY_E], "handlers run in order until first consumer")

	received.clear()
	chain.register([_pass, _pass])
	check(not chain.handle(KEY_Q), "all declining handlers pass key through")
	check(received == [KEY_Q, KEY_Q], "every declining handler is called")

	received.clear()
	chain.register([_consume])
	check(chain.handle(KEY_E), "register replaces previous handlers")
	check(received.size() == 1, "old handlers are not kept after register")

	received.clear()
	consume_key = KEY_Q
	chain.register([_consume_key])
	check(chain.handle(KEY_Q), "handler can consume specific key")
	check(not chain.handle(KEY_E), "handler declines other keys")
	check(received == [KEY_Q, KEY_E], "declined key still reaches the end")

	received.clear()
	var invalid := Callable()
	chain.register([invalid, _consume_key])
	check(chain.handle(KEY_Q), "invalid callable is skipped")
	check(received == [KEY_Q], "valid handler still runs after invalid callable")

	received.clear()
	chain.register([])
	check(not chain.handle(KEY_E) and received.is_empty(), "empty register clears handlers")


func test_profile_repository() -> void:
	var path := temp_path("roundtrip")
	var memory := Repository.new()
	saved_count = 0
	failed_code = OK
	memory.before_save.connect(_before_save)
	memory.failed.connect(_on_failed)
	check(memory.open("") == OK, "memory profile opens")
	check(memory.commit() == OK, "memory profile commits without a file")
	check(saved_count == 1, "before_save fires for memory profile")
	check(memory.data.get_value("score", "credits", 0) == 125, "before_save can update the profile")
	check(failed_code == OK, "successful commit does not emit failed")
	check(not FileAccess.file_exists(path), "memory profile does not create files")

	var repo := Repository.new()
	check(repo.open(path) == OK, "new profile path opens")
	saved_count = 0
	repo.before_save.connect(_before_save)
	check(repo.commit() == OK, "new profile saves")
	check(FileAccess.file_exists(path), "profile file is created")
	check(saved_count == 1, "before_save fires on real save")

	var other := Repository.new()
	check(other.open(path) == OK, "saved profile reopens")
	check(other.data.get_value("score", "credits", 0) == 125, "profile value round-trips")
	check(other.open("") == OK and not other.data.has_section("score"), "empty path isolates data")
	other.data.set_value("score", "credits", 999)
	check(other.commit() == OK, "isolated commit succeeds in memory")
	check(other.open(path) == OK and other.data.get_value("score", "credits", 0) == 125,
		"isolated commit does not overwrite saved file")

	# Simulate a failed read without invoking ConfigFile's parser (which prints
	# an engine ERROR line that tools/run_tests.py treats as a test failure).
	var blocked_path := temp_path("blocked")
	var blocked := Repository.new()
	blocked.set("_path", blocked_path)
	blocked.set("_read_error", ERR_FILE_CORRUPT)
	blocked.data.set_value("score", "credits", 777)
	failed_code = OK
	blocked.failed.connect(_on_failed)
	check(blocked.commit() == ERR_FILE_CORRUPT, "commit refuses after failed read")
	check(failed_code == ERR_FILE_CORRUPT, "failed signal reports read error")
	check(not FileAccess.file_exists(blocked_path), "failed read never writes a profile")

	var missing_file := temp_path("missing")
	var fresh := Repository.new()
	check(fresh.open(missing_file) == OK, "missing profile opens as empty")
	check(fresh.commit() == OK and FileAccess.file_exists(missing_file),
		"missing profile is created on commit")

	var unwritable := "user://rules_missing_dir_%d/profile.cfg" % OS.get_process_id()
	var denied := Repository.new()
	failed_code = OK
	denied.failed.connect(_on_failed)
	check(denied.open(unwritable) == OK, "unwritable profile path opens as empty")
	var save_error := denied.commit()
	check(save_error != OK, "save error is returned for missing directory")
	check(failed_code == save_error, "failed signal reports save error")


func test_locations_and_contracts() -> void:
	check(Locations.SITES.size() == 11, "eleven building sites")
	check(Locations.CASINO_ID == 14, "casino id")
	check(Locations.site(1) == Locations.SITES[0], "site() is one-based")
	check(Locations.site(11) == Locations.SITES[10], "site() reaches last building")

	var names := {}
	for i in Locations.SITES.size():
		var site: Dictionary = Locations.SITES[i]
		var site_name := String(site.get("name", ""))
		check(not site_name.is_empty(), "site %d has a name" % (i + 1))
		check(not names.has(site_name), "site name is unique: " + site_name)
		names[site_name] = true
		var pos: Vector3 = site.get("position", Vector3.INF)
		check(is_finite(pos.x) and is_finite(pos.y) and is_finite(pos.z),
			"site %d position is finite" % (i + 1))
		check(pos.distance_to(Locations.BASE) > .01, "site %d is not at base" % (i + 1))
		check(absf(float(site.get("yaw", 0.))) <= 180., "site %d yaw is in degrees" % (i + 1))

	var file := FileAccess.open("res://assets/contracts.json", FileAccess.READ)
	check(file != null, "contracts JSON opens")
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	check(parsed is Array, "contracts JSON is an array")
	if not (parsed is Array):
		return
	var jobs: Array = parsed
	check(jobs.size() == 11, "eleven building contracts")
	var titles := {}
	for i in mini(jobs.size(), Locations.SITES.size()):
		var job: Dictionary = jobs[i]
		check(int(job.get("id", 0)) == i + 1, "contract id matches table: %d" % (i + 1))
		var title := String(job.get("title", "")).strip_edges()
		check(not title.is_empty(), "contract title is not empty: %d" % (i + 1))
		check(not titles.has(title), "contract title is unique: %d" % (i + 1))
		titles[title] = true
		check(not String(job.get("host", "")).strip_edges().is_empty(),
			"contract host is not empty: %d" % (i + 1))
		check(int(job.get("reward", 0)) > 0, "contract reward is positive: %d" % (i + 1))
		check(float(job.get("half", 0.)) > 0., "contract width is positive: %d" % (i + 1))
		var exit_distance := float(job.get("exit", -1.))
		check(exit_distance > 0., "contract exit is positive: %d" % (i + 1))
		var stages: Array = job.get("stages", [])
		check(not stages.is_empty(), "contract has stages: %d" % (i + 1))
		var previous := 0.
		for stage: Array in stages:
			check(stage.size() == 2, "stage has two fields: %d" % (i + 1))
			var distance := float(stage[0])
			check(distance > previous and distance < exit_distance,
				"stage distance is ordered and before exit: %d" % (i + 1))
			check(String(stage[1]) in ["L", "R", "J"], "stage action is known: %d" % (i + 1))
			previous = distance


func test_city_map() -> void:
	check(MapPage.point_on_map(Vector3.ZERO, 0, 0) == Vector2(752, 377), "map origin")
	var p := MapPage.point_on_map(Vector3(10, 7, -4), 100, 50)
	check(p.is_equal_approx(Vector2(100 + 752 + 22.8, 50 + 377 - 9.12)),
		"map point uses x/z with panel offsets")
	check(MapPage.point_on_map(Vector3(10, 0, -4), 100, 50).is_equal_approx(p),
		"map projection ignores height")
	var a := MapPage.point_on_map(Vector3(2, 0, 6), 10, 20)
	var b := MapPage.point_on_map(Vector3(10, 0, -2), 10, 20)
	var mid := MapPage.point_on_map(Vector3(6, 0, 2), 10, 20)
	check(mid.is_equal_approx((a + b) * .5), "map projection is affine")


func test_wanted() -> void:
	var w := Wanted.new()
	check(w.level == 0, "wanted starts clear")
	w._ready()
	check(w.size == Vector2(184, 44), "wanted badge size")
	check(w.mouse_filter == Control.MOUSE_FILTER_IGNORE, "wanted badge ignores mouse")
	w.alert(3799)
	check(w.level == 1, "regular alert adds one star")
	w.reset()
	check(w.level == 0, "wanted reset clears stars")
	w.alert(3800)
	check(w.level == 2, "large reward adds two stars")
	w.alert(99999)
	w.alert(99999)
	check(w.level == 5, "wanted level is capped at five")
	w.alert(99999)
	check(w.level == 5, "wanted level stays capped")
	w.reset()
	check(w.level == 0, "reset after high level")
	w.free()


func test_fall_skeleton_data() -> void:
	var fall := Fall.new()
	var parents: Dictionary = fall.parent_bone
	var ends: Dictionary = fall.end_bone
	check(parents.size() == 11, "fall rig defines eleven joints")
	check(parents.keys().size() == ends.keys().size(), "every fall joint has an end bone")
	for bone: int in parents:
		var parent: int = parents[bone]
		check(ends.has(bone), "fall joint %d has an end bone" % bone)
		check(parent == -1 or parents.has(parent), "fall parent of %d exists" % bone)
		check(parent != bone, "fall joint %d is not its own parent" % bone)
		check(int(ends[bone]) >= 0, "fall end bone of %d is non-negative" % bone)
		check(ends[bone] != bone, "fall end bone of %d is different" % bone)
		var seen := {}
		var current := bone
		var steps := 0
		while current != -1 and steps <= parents.size():
			check(not seen.has(current), "fall hierarchy has no cycle at %d" % bone)
			if seen.has(current):
				break
			seen[current] = true
			current = int(parents.get(current, -1))
			steps += 1
		check(current == -1, "fall hierarchy reaches root from %d" % bone)
	check(int(parents.get(0, 0)) == -1, "fall root joint has no parent")
	fall.free()
