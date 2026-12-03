# tests/persistence_tests.gd
# Headless tests for the "specification 2.0" additions:
# level schema validation, atomic local saves, run checkpoints, profile
# validation/migration, key rebinding, achievements and turn-phase regressions.
#
# Run:
#   godot --headless --path . --script res://tests/persistence_tests.gd
#
# Exit code 0 — all checks passed, 1 — at least one failure.
extends SceneTree

var checks: int = 0
var failures: int = 0
var current_test: String = ""
var _temp_seq: int = 0
var _temp_files: Array[String] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var tests: Array[String] = [
		"test_schema_helpers",
		"test_schema_accepts_campaign",
		"test_level_loader_errors",
		"test_schema_layout_errors",
		"test_schema_text_and_gadgets",
		"test_schema_entity_errors",
		"test_schema_geometry_errors",
		"test_local_save",
		"test_checkpoint_pack_action",
		"test_checkpoint_roundtrip",
		"test_checkpoint_rejects_bad_data",
		"test_profile_validation",
		"test_bindings",
		"test_progress_records",
		"test_victory_achievements",
		"test_profile_file_roundtrip",
		"test_audio_levels",
		"test_alarm_lighting_state",
		"test_turn_phase_guard",
		"test_invalid_action_restores_player_state",
		"test_preview_preserves_transient_state",
	]
	for name in tests:
		current_test = name
		var before := failures
		call(name)
		print(("OK    " if failures == before else "FAIL  ") + name)
	for path in _temp_files:
		_remove_with_siblings(path)
	print("")
	print("persistence checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ───────────────────────────── helpers ─────────────────────────────

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("  [%s] %s" % [current_test, message])


func eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("  [%s] %s: expected <%s>, got <%s>" % [current_test, message, str(expected), str(actual)])


func v2(actual: Vector2i, expected: Vector2i, message: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("  [%s] %s: expected %s, got %s" % [current_test, message, expected, actual])


func temp_path(prefix: String) -> String:
	_temp_seq += 1
	var path := "user://test-%s-%d-%d.json" % [prefix, OS.get_process_id(), _temp_seq]
	_temp_files.append(path)
	return path


func remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _remove_with_siblings(path: String) -> void:
	for p in [path, path + ".tmp", path + ".bak", path + ".corrupt"]:
		remove(p)


func write_raw(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	check(f != null, "can write temporary file")
	if f != null:
		f.store_string(text)
		f.close()


func read_bytes(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return FileAccess.get_file_as_bytes(path)


func write_bytes(path: String, bytes: Variant) -> void:
	if bytes == null:
		remove(path)
		return
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes as PackedByteArray)
		f.close()


func level1_data() -> Dictionary:
	var loaded: Dictionary = LevelLoader.read_file(GameState.LEVEL_FILES[0])
	check(loaded.has("data"), "training level loads for the test")
	return (loaded.get("data", {}) as Dictionary).duplicate(true)


func expect_invalid(data: Dictionary, label: String) -> void:
	var errors: PackedStringArray = LevelSchema.validate(data)
	check(errors.size() > 0, label + " (expected a schema error)")
	if errors.is_empty():
		printerr("      no validation errors for: ", label)


func expect_valid(data: Dictionary, label: String) -> void:
	var errors: PackedStringArray = LevelSchema.validate(data)
	check(errors.is_empty(), label + " (unexpected: %s)" % "\n".join(errors))


func room_layout(w: int, h: int, start: Vector2i = Vector2i(1, 1), gold: Vector2i = Vector2i(-1, -1)) -> Array:
	var rows: Array = []
	for y in range(h):
		var row: String = ""
		for x in range(w):
			var p := Vector2i(x, y)
			if x == 0 or y == 0 or x == w - 1 or y == h - 1:
				row += "#"
			elif p == start:
				row += "E"
			elif p == gold:
				row += "G"
			else:
				row += "."
		rows.append(row)
	return rows


func make_sim(layout: Array, extra: Dictionary = {}) -> TurnManager:
	var data: Dictionary = {
		"level_id": 0,
		"title": "unit-test",
		"par_turns": 40,
		"starting_gadgets": {"smoke": 1, "decoy": 1, "emp": 1, "cloak": 1, "shock": 1},
		"layout": layout,
		"guards": [],
		"cameras": [],
		"lasers": [],
		"switches": [],
		"doors": [],
		"secondary_loot": [],
		"turrets": [],
		"items": [],
	}
	data.merge(extra, true)
	return LevelLoader.build(data)


func wait(sim: TurnManager) -> Dictionary:
	return sim.execute_player_turn({"type": "wait"})


# ───────────────────────────── LevelSchema ─────────────────────────────

func test_schema_helpers() -> void:
	check(LevelSchema.integer(0, 0, 5), "integer accepts lower bound")
	check(LevelSchema.integer(5, 0, 5), "integer accepts upper bound")
	check(LevelSchema.integer(2.0, 0, 5), "integral float is accepted")
	check(not LevelSchema.integer(2.5, 0, 5), "fractional float is rejected")
	check(not LevelSchema.integer(-1, 0, 5), "below range is rejected")
	check(not LevelSchema.integer(6, 0, 5), "above range is rejected")
	check(not LevelSchema.integer("2", 0, 5), "string is rejected")
	check(not LevelSchema.integer(null, 0, 5), "null is rejected")

	check(LevelSchema.point([0, 0], 5, 4), "point lower corner")
	check(LevelSchema.point([4, 3], 5, 4), "point upper corner")
	check(not LevelSchema.point([5, 0], 5, 4), "point x out of bounds")
	check(not LevelSchema.point([0, 4], 5, 4), "point y out of bounds")
	check(not LevelSchema.point([1], 5, 4), "point needs two values")
	check(not LevelSchema.point([1, 2, 3], 5, 4), "point rejects extra values")
	check(not LevelSchema.point([1.5, 2], 5, 4), "point rejects fractions")
	check(not LevelSchema.point("1,2", 5, 4), "point rejects strings")

	check(LevelSchema.direction([1, 0]), "direction right")
	check(LevelSchema.direction([-1, 0]), "direction left")
	check(LevelSchema.direction([0, 1]), "direction down")
	check(LevelSchema.direction([0, -1]), "direction up")
	check(not LevelSchema.direction([0, 0]), "zero direction is invalid")
	check(not LevelSchema.direction([1, 1]), "diagonal direction is invalid")
	check(not LevelSchema.direction([2, 0]), "long direction is invalid")
	check(not LevelSchema.direction([0]), "direction needs two values")

	v2(LevelSchema.cell([3, 7]), Vector2i(3, 7), "cell converts to Vector2i")
	v2(LevelSchema.cell([-1, 2]), Vector2i(-1, 2), "cell keeps negative values")


func test_schema_accepts_campaign() -> void:
	eq(GameState.LEVEL_FILES.size(), 7, "seven campaign levels")
	for path in GameState.LEVEL_FILES:
		var loaded: Dictionary = LevelLoader.read_file(path)
		check(loaded.has("data"), "campaign level loads: %s" % path)
		if not loaded.has("data"):
			continue
		var errors: PackedStringArray = LevelSchema.validate(loaded["data"])
		check(errors.is_empty(), "campaign level passes schema: %s (%s)" % [path, "\n".join(errors)])


func test_level_loader_errors() -> void:
	var missing := temp_path("missing")
	check(LevelLoader.read_file(missing).has("error"), "missing level returns structured error")

	var invalid := temp_path("invalid")
	write_raw(invalid, "{ not json")
	var result: Dictionary = LevelLoader.read_file(invalid)
	check(result.has("error"), "invalid JSON returns error")
	check("line" in String(result.get("error", "")).to_lower() or ":" in String(result.get("error", "")),
		"invalid JSON error contains location")

	var root_array := temp_path("root-array")
	write_raw(root_array, "[1, 2, 3]")
	result = LevelLoader.read_file(root_array)
	check(result.has("error"), "non-object JSON root is rejected")

	var empty_object := temp_path("empty-object")
	write_raw(empty_object, "{}")
	result = LevelLoader.read_file(empty_object)
	check(result.has("error"), "empty object is rejected by the schema")
	check("level_id" in String(result.get("error", "")), "schema error mentions the first missing field")

	var valid: Dictionary = LevelLoader.read_file(GameState.LEVEL_FILES[0])
	check(valid.has("data") and not valid.has("error"), "valid level returns data without error")
	check(String((valid.get("data", {}) as Dictionary).get("title", "")) != "", "valid level has a title")


func test_schema_layout_errors() -> void:
	var data := level1_data()
	expect_valid(data, "original training level")

	var no_layout := data.duplicate(true)
	no_layout.erase("layout")
	expect_invalid(no_layout, "missing layout")

	var empty_layout := data.duplicate(true)
	empty_layout["layout"] = []
	expect_invalid(empty_layout, "empty layout")

	var non_string_rows := data.duplicate(true)
	non_string_rows["layout"] = [1, 2, 3]
	expect_invalid(non_string_rows, "non-string layout rows")

	var non_rectangular := data.duplicate(true)
	non_rectangular["layout"] = data["layout"].duplicate()
	non_rectangular["layout"][1] = String(non_rectangular["layout"][1]).substr(1)
	expect_invalid(non_rectangular, "non-rectangular layout")

	var unknown_tile := data.duplicate(true)
	unknown_tile["layout"] = data["layout"].duplicate()
	unknown_tile["layout"][1] = "#" + "?" + String(unknown_tile["layout"][1]).substr(2)
	expect_invalid(unknown_tile, "unknown tile character")

	var too_wide_row := ""
	for _i in range(41):
		too_wide_row += "#"
	var too_wide := data.duplicate(true)
	too_wide["layout"] = [too_wide_row]
	expect_invalid(too_wide, "layout wider than 40")

	var too_many_rows: Array = []
	for _i in range(26):
		too_many_rows.append("###")
	var too_high := data.duplicate(true)
	too_high["layout"] = too_many_rows
	expect_invalid(too_high, "layout taller than 25")

	var no_exit := data.duplicate(true)
	no_exit["layout"] = ["#####", "#...#", "#.G.#", "#####"]
	expect_invalid(no_exit, "layout without E")

	var two_exits := data.duplicate(true)
	two_exits["layout"] = ["#####", "#E.E#", "#.G.#", "#####"]
	expect_invalid(two_exits, "layout with two E cells")

	var no_vault := data.duplicate(true)
	no_vault["layout"] = ["#####", "#E..#", "#...#", "#####"]
	expect_invalid(no_vault, "layout without G")

	var two_vaults := data.duplicate(true)
	two_vaults["layout"] = ["#####", "#E..#", "#G.G#", "#####"]
	expect_invalid(two_vaults, "layout with two G cells")


func test_schema_text_and_gadgets() -> void:
	var data := level1_data()
	expect_valid(data, "training text and gadgets")

	var bad_level_id := data.duplicate(true)
	bad_level_id["level_id"] = 0
	expect_invalid(bad_level_id, "level_id below 1")
	bad_level_id["level_id"] = 1000
	expect_invalid(bad_level_id, "level_id above 999")
	bad_level_id["level_id"] = 1.5
	expect_invalid(bad_level_id, "fractional level_id")

	var bad_par := data.duplicate(true)
	bad_par["par_turns"] = 0
	expect_invalid(bad_par, "par_turns below 1")
	bad_par["par_turns"] = 10001
	expect_invalid(bad_par, "par_turns above 10000")

	var bad_titles := data.duplicate(true)
	bad_titles["title"] = 42
	expect_invalid(bad_titles, "non-string title")
	bad_titles = data.duplicate(true)
	bad_titles.erase("subtitle")
	expect_invalid(bad_titles, "missing subtitle")

	var bad_briefing := data.duplicate(true)
	bad_briefing["briefing"] = "not an array"
	expect_invalid(bad_briefing, "briefing is not an array")
	bad_briefing["briefing"] = [1, 2]
	expect_invalid(bad_briefing, "briefing entries are not strings")

	var bad_intro := data.duplicate(true)
	bad_intro["intro"] = [["only one"]]
	expect_invalid(bad_intro, "intro entry has one value")
	bad_intro["intro"] = [[1, 2]]
	expect_invalid(bad_intro, "intro entry is not a pair of strings")

	var bad_lines := data.duplicate(true)
	bad_lines["lines"] = "not a dictionary"
	expect_invalid(bad_lines, "lines is not a dictionary")
	bad_lines["lines"] = {"hero": ["not a pair"]}
	expect_invalid(bad_lines, "line entry is not a dialogue pair")

	var bad_gadgets := data.duplicate(true)
	bad_gadgets.erase("starting_gadgets")
	expect_invalid(bad_gadgets, "missing starting_gadgets")
	bad_gadgets["starting_gadgets"] = []
	expect_invalid(bad_gadgets, "starting_gadgets is not a dictionary")
	for key in ["smoke", "decoy", "emp", "cloak", "shock"]:
		var negative := data.duplicate(true)
		negative["starting_gadgets"] = data["starting_gadgets"].duplicate(true)
		negative["starting_gadgets"][key] = -1
		expect_invalid(negative, "negative gadget count: " + key)
		var too_many := data.duplicate(true)
		too_many["starting_gadgets"] = data["starting_gadgets"].duplicate(true)
		too_many["starting_gadgets"][key] = 100
		expect_invalid(too_many, "gadget count above 99: " + key)
		var fractional := data.duplicate(true)
		fractional["starting_gadgets"] = data["starting_gadgets"].duplicate(true)
		fractional["starting_gadgets"][key] = 1.5
		expect_invalid(fractional, "fractional gadget count: " + key)

	var optional_shock := data.duplicate(true)
	optional_shock["starting_gadgets"] = data["starting_gadgets"].duplicate(true)
	optional_shock["starting_gadgets"].erase("shock")
	expect_valid(optional_shock, "shock has a default value")


func test_schema_entity_errors() -> void:
	var data := level1_data()

	var guard_cases: Array = [
		[{"start": [999, 0], "facing": [1, 0]}, "guard outside the map"],
		[{"start": [5, 1], "type": "boss", "facing": [1, 0]}, "unknown guard type"],
		[{"start": [5, 1], "facing": [0, 0]}, "guard with zero facing"],
		[{"start": [5, 1], "facing": [1, 1]}, "guard with diagonal facing"],
		[{"start": [5, 1], "facing": [1, 0], "waypoints": [[99, 0]]}, "guard waypoint outside the map"],
		[{"start": [5, 1], "facing": [1, 0], "ping_pong": "yes"}, "guard with non-bool ping_pong"],
		[{"start": [5, 1], "facing": [1, 0], "keycard": "GREEN"}, "guard with unknown keycard"],
		[{"start": [5, 1], "facing": [1, 0], "wait": -1}, "guard with negative wait"],
	]
	for pair in guard_cases:
		var changed := data.duplicate(true)
		changed["guards"] = pair[0]
		expect_invalid(changed, pair[1])

	var camera_cases: Array = [
		[{"pos": [13, 2], "initial_facing": [0, 0]}, "camera with zero facing"],
		[{"pos": [13, 2]}, "camera without initial facing"],
		[{"pos": [13, 2], "initial_facing": [-1, 0], "rotation_mode": "spin"}, "camera with unknown rotation"],
		[{"pos": [13, 2], "initial_facing": [-1, 0], "period": 0}, "camera with zero period"],
		[{"pos": [13, 2], "initial_facing": [-1, 0], "range": 0}, "camera with zero range"],
		[{"pos": [999, 0], "initial_facing": [-1, 0]}, "camera outside the map"],
		[{"pos": [13, 2], "initial_facing": [-1, 0], "group_id": 5}, "camera with non-string group"],
	]
	for pair in camera_cases:
		var changed := data.duplicate(true)
		changed["cameras"] = pair[0]
		expect_invalid(changed, pair[1])

	var laser_cases: Array = [
		[{"pos": [5, 1], "dir": [0, 0]}, "laser with zero direction"],
		[{"pos": [5, 1], "dir": [1, 0], "on_turns": 0}, "laser with zero on_turns"],
		[{"pos": [5, 1], "dir": [1, 0], "off_turns": -1}, "laser with negative off_turns"],
		[{"pos": [5, 1], "dir": [1, 0], "phase": -1}, "laser with negative phase"],
		[{"pos": [5, 1], "dir": [1, 0], "activate_on_loot": 1}, "laser with non-bool activation"],
		[{"pos": [5, 1]}, "laser without direction"],
	]
	for pair in laser_cases:
		var changed := data.duplicate(true)
		changed["lasers"] = pair[0]
		expect_invalid(changed, pair[1])

	var switch_cases: Array = [
		[{"pos": [5, 1]}, "switch without target group"],
		[{"pos": [5, 1], "target_group_id": ""}, "switch with empty group"],
		[{"pos": [5, 1], "target_group_id": "PWR"}, "switch with unbound group"],
		[{"pos": [5, 1], "target_group_id": "PWR", "kind": "lever"}, "switch with unknown kind"],
		[{"pos": [999, 0], "target_group_id": "PWR"}, "switch outside the map"],
	]
	for pair in switch_cases:
		var changed := data.duplicate(true)
		changed["switches"] = pair[0]
		expect_invalid(changed, pair[1])

	var door_cases: Array = [
		[{"pos": [13, 4], "required_keycard": "", "group_id": ""}, "door with no opening method"],
		[{"pos": [13, 4], "required_keycard": "GREEN"}, "door with unknown card"],
		[{"pos": [5, 1], "required_keycard": "RED"}, "door without a D tile"],
	]
	for pair in door_cases:
		var changed := data.duplicate(true)
		changed["doors"] = pair[0]
		expect_invalid(changed, pair[1])

	var missing_door := data.duplicate(true)
	missing_door["doors"] = []
	expect_invalid(missing_door, "layout D tile without door description")

	var extra_door := data.duplicate(true)
	extra_door["doors"] = data["doors"].duplicate(true)
	extra_door["doors"].append({"pos": [5, 1], "required_keycard": "RED"})
	expect_invalid(extra_door, "extra door does not match a D tile")

	var conflict := data.duplicate(true)
	conflict["guards"] = [{"start": [13, 4], "facing": [1, 0]}]
	expect_invalid(conflict, "guard conflicts with a door position")

	var turret_cases: Array = [
		[{"pos": [1, 10], "facing": [1, 0]}, "turret on the extraction cell"],
		[{"pos": [17, 2], "facing": [1, 0]}, "turret on the vault cell"],
		[{"pos": [5, 1], "facing": [0, 0]}, "turret with zero facing"],
		[{"pos": [999, 0], "facing": [1, 0]}, "turret outside the map"],
	]
	for pair in turret_cases:
		var changed := data.duplicate(true)
		changed["turrets"] = pair[0]
		expect_invalid(changed, pair[1])

	var item_cases: Array = [
		[{"kind": "gold", "pos": [1, 1]}, "unknown item kind"],
		[{"kind": "keycard", "pos": [1, 1]}, "keycard without a color"],
		[{"kind": "keycard", "pos": [1, 1], "color": "GREEN"}, "keycard with unknown color"],
		[{"kind": "keycard", "pos": [999, 0], "color": "BLUE"}, "item outside the map"],
		[{"kind": "keycard", "pos": [0, 0], "color": "BLUE"}, "keycard on a wall"],
	]
	for pair in item_cases:
		var changed := data.duplicate(true)
		changed["items"] = pair[0]
		expect_invalid(changed, pair[1])

	var loot_cases: Array = [
		[{"pos": [999, 0]}, "loot outside the map"],
		[{"pos": [0, 0]}, "loot on a wall"],
		[{"pos": [5, 1], "value": -1}, "negative loot value"],
	]
	for pair in loot_cases:
		var changed := data.duplicate(true)
		changed["secondary_loot"] = pair[0]
		expect_invalid(changed, pair[1])

	var missing_guards := data.duplicate(true)
	missing_guards.erase("guards")
	expect_invalid(missing_guards, "missing guards array")
	missing_guards["guards"] = {}
	expect_invalid(missing_guards, "guards is not an array")

	var groups_ok := data.duplicate(true)
	groups_ok["doors"] = [{"pos": [13, 4], "group_id": "PWR"}]
	groups_ok["switches"] = [{"pos": [5, 1], "target_group_id": "PWR", "kind": "terminal"}]
	expect_valid(groups_ok, "switch and door sharing an existing group")

	var items_ok := data.duplicate(true)
	items_ok["items"] = [
		{"kind": "keycard", "pos": [1, 1], "color": "BLUE"},
		{"kind": "medkit", "pos": [2, 1]},
	]
	expect_valid(items_ok, "valid items")


func test_schema_geometry_errors() -> void:
	var data := level1_data()

	var disconnected := data.duplicate(true)
	disconnected["layout"] = ["#####", "#E#G#", "#####"]
	expect_invalid(disconnected, "vault is disconnected from extraction")

	var occupied_exit := data.duplicate(true)
	occupied_exit["turrets"] = [{"pos": [1, 10], "facing": [1, 0]}]
	expect_invalid(occupied_exit, "extraction cell is occupied by equipment")

	var occupied_vault := data.duplicate(true)
	occupied_vault["turrets"] = [{"pos": [17, 2], "facing": [1, 0]}]
	expect_invalid(occupied_vault, "vault cell is occupied by equipment")

	var unreachable_loot := data.duplicate(true)
	unreachable_loot["secondary_loot"] = [{"pos": [13, 6]}]
	# (13,6) is inside the wall block on the right side of the training map
	expect_invalid(unreachable_loot, "loot is not reachable")

	var enclosed_switch := data.duplicate(true)
	enclosed_switch["layout"] = [
		"#######",
		"#E.#..#",
		"#.#.#.#",
		"#.#.G.#",
		"#######",
	]
	enclosed_switch["guards"] = []
	enclosed_switch["cameras"] = []
	enclosed_switch["doors"] = []
	enclosed_switch["switches"] = [{"pos": [3, 2], "target_group_id": "PWR"}]
	expect_invalid(enclosed_switch, "switch has no accessible neighbour")


# ───────────────────────────── LocalSave ─────────────────────────────

func test_local_save() -> void:
	var path := temp_path("local")
	eq(LocalSave.read_json(path), null, "missing file returns null")

	eq(LocalSave.replace_json(path, {"answer": 42, "text": "Привет"}), OK, "replace_json writes a dictionary")
	var loaded: Variant = LocalSave.read_json(path)
	check(loaded is Dictionary, "saved JSON reads back as a dictionary")
	if loaded is Dictionary:
		eq(int(loaded["answer"]), 42, "saved number")
		eq(String(loaded["text"]), "Привет", "saved UTF-8 text")
	check(not FileAccess.file_exists(path + ".tmp"), "temporary file is renamed away")

	eq(LocalSave.replace_json(path, {"answer": 43, "nested": {"x": [1, 2]}}), OK, "replace_json overwrites")
	loaded = LocalSave.read_json(path)
	eq(int((loaded as Dictionary)["answer"]), 43, "overwritten value")
	var nested_x: Array = ((loaded as Dictionary)["nested"] as Dictionary)["x"]
	eq(int(nested_x[0]), 1, "nested JSON number 1")
	eq(int(nested_x[1]), 2, "nested JSON number 2")
	check(not FileAccess.file_exists(path + ".tmp"), "overwrite leaves no temporary file")

	write_raw(path, "{broken")
	eq(LocalSave.read_json(path), null, "invalid JSON returns null")

	var array_path := temp_path("local-array")
	write_raw(array_path, "[1, 2, 3]")
	var array_value: Variant = LocalSave.read_json(array_path)
	check(array_value is Array, "read_json also accepts a JSON array")
	if array_value is Array:
		eq((array_value as Array).size(), 3, "array length")

	var big_path := temp_path("local-big")
	var big_text := "{\"payload\":\""
	for _i in range(200):
		big_text += "x"
	big_text += "\"}"
	write_raw(big_path, big_text)
	eq(LocalSave.read_json(big_path, 10), null, "size limit rejects a large file")
	check(LocalSave.read_json(big_path) is Dictionary, "default size limit accepts the file")

	eq(LocalSave.replace_json("user://missing-dir-for-test/file.json", {"a": 1}) != OK, true,
		"replace_json reports an unwritable path")


# ───────────────────────────── RunCheckpoint ─────────────────────────────

func test_checkpoint_pack_action() -> void:
	eq(RunCheckpoint.pack_action({"type": "wait"}), {"type": "wait"}, "pack wait")
	eq(RunCheckpoint.pack_action({"type": "interact"}), {"type": "interact"}, "pack interact")
	eq(RunCheckpoint.pack_action({"type": "move", "dir": Vector2i(1, 0)}),
		{"type": "move", "dir": [1, 0]}, "pack move")
	eq(RunCheckpoint.pack_action({"type": "dash", "dir": Vector2i(0, -1)}),
		{"type": "dash", "dir": [0, -1]}, "pack dash")
	eq(RunCheckpoint.pack_action({"type": "gadget", "slot": 2, "target": Vector2i(4, 5)}),
		{"type": "gadget", "slot": 2, "target": [4, 5]}, "pack gadget")
	eq(RunCheckpoint.pack_action({"type": "wait", "unused": true}), {"type": "wait"},
		"pack drops unknown keys")


func test_checkpoint_roundtrip() -> void:
	var loaded: Dictionary = LevelLoader.read_file(GameState.LEVEL_FILES[0])
	check(loaded.has("data"), "level data for checkpoint")
	if not loaded.has("data"):
		return
	var actions: Array = [
		{"type": "wait"},
		{"type": "move", "dir": Vector2i(1, 0)},
	]
	var original: TurnManager = LevelLoader.build(loaded["data"])
	for action: Dictionary in actions:
		check(original.execute_player_turn(action)["ok"], "checkpoint action accepted")
	var packed: Array = actions.map(RunCheckpoint.pack_action)
	var path := temp_path("checkpoint")
	eq(RunCheckpoint.store(0, packed, 2, path), OK, "checkpoint stores")

	var saved: Dictionary = RunCheckpoint.read(path)
	eq(int(saved.get("version", 0)), RunCheckpoint.VERSION, "checkpoint version")
	eq(int(saved.get("level", -1)), 0, "checkpoint level")
	eq(String(saved.get("map_hash", "")), RunCheckpoint.map_hash(0), "checkpoint map hash")
	eq((saved.get("actions", []) as Array).size(), 2, "checkpoint actions")
	eq(int(saved.get("undos", -1)), 2, "checkpoint undo count")

	var resumed: TurnManager = RunCheckpoint.restore(saved, 0, loaded["data"])
	check(resumed != null, "checkpoint restores")
	if resumed != null:
		eq(resumed.snapshot(), original.snapshot(), "restored simulation matches direct replay")
		eq(resumed.undo_count, 2, "restored undo counter")
		check(resumed.undo(), "restored simulation has undo history")
		eq(resumed.turn_number, 1, "undo returns to the first turn")

	var gadget_actions: Array = [{"type": "gadget", "slot": 1, "target": Vector2i(2, 10)}]
	var gadget_sim: TurnManager = LevelLoader.build(loaded["data"])
	check(gadget_sim.execute_player_turn(gadget_actions[0])["ok"], "gadget action is valid in the training level")
	var gadget_packed: Array = gadget_actions.map(RunCheckpoint.pack_action)
	var gadget_path := temp_path("checkpoint-gadget")
	eq(RunCheckpoint.store(0, gadget_packed, 0, gadget_path), OK, "gadget checkpoint stores")
	var gadget_resumed: TurnManager = RunCheckpoint.restore(RunCheckpoint.read(gadget_path), 0, loaded["data"])
	check(gadget_resumed != null, "gadget checkpoint restores")
	if gadget_resumed != null:
		eq(gadget_resumed.snapshot(), gadget_sim.snapshot(), "gadget action replays identically")

	eq(RunCheckpoint.map_hash(0).length(), 64, "map hash is a sha256 hex string")
	eq(RunCheckpoint.map_hash(0), RunCheckpoint.map_hash(0), "map hash is stable")
	check(RunCheckpoint.map_hash(0) != RunCheckpoint.map_hash(1), "map hash differs between levels")


func test_checkpoint_rejects_bad_data() -> void:
	var loaded: Dictionary = LevelLoader.read_file(GameState.LEVEL_FILES[0])
	if not loaded.has("data"):
		check(false, "level data for rejection tests")
		return
	var data: Dictionary = loaded["data"]

	var path := temp_path("checkpoint-bad")
	var valid: Dictionary = {
		"version": RunCheckpoint.VERSION,
		"level": 0,
		"map_hash": RunCheckpoint.map_hash(0),
		"actions": [{"type": "wait"}],
		"undos": 0,
	}
	var cases: Array = [
		["version", 2, "wrong version"],
		["level", -1, "negative level"],
		["level", 7, "level out of range"],
		["level", "0", "non-numeric level"],
		["map_hash", 5, "non-string map hash"],
		["actions", {}, "non-array actions"],
		["undos", -1, "negative undo counter"],
		["undos", 1.5, "fractional undo counter"],
	]
	for case in cases:
		var bad: Dictionary = valid.duplicate(true)
		bad[case[0]] = case[1]
		eq(LocalSave.replace_json(path, bad), OK, "write invalid checkpoint")
		eq(RunCheckpoint.read(path), {}, case[2])

	var too_many: Array = []
	for _i in range(20001):
		too_many.append({"type": "wait"})
	var too_many_checkpoint: Dictionary = valid.duplicate(true)
	too_many_checkpoint["actions"] = too_many
	eq(LocalSave.replace_json(path, too_many_checkpoint), OK, "write oversized checkpoint")
	eq(RunCheckpoint.read(path), {}, "too many actions are rejected")

	var root_array := temp_path("checkpoint-array")
	write_raw(root_array, "[]")
	eq(RunCheckpoint.read(root_array), {}, "non-dictionary checkpoint is rejected")

	var too_large_path := temp_path("checkpoint-large")
	eq(RunCheckpoint.store(0, too_many, 0, too_large_path), ERR_OUT_OF_MEMORY, "store rejects too many actions")
	check(not FileAccess.file_exists(too_large_path), "rejected checkpoint is not written")

	var restored: Dictionary = valid.duplicate(true)
	eq(RunCheckpoint.restore({}, 0, data), null, "empty checkpoint is rejected")
	eq(RunCheckpoint.restore(valid, 1, data), null, "wrong level is rejected")
	var wrong_hash: Dictionary = valid.duplicate(true)
	wrong_hash["map_hash"] = "changed"
	eq(RunCheckpoint.restore(wrong_hash, 0, data), null, "changed map is rejected")

	var invalid_actions: Array = [
		[{"type": "move", "dir": [1, 1]}],
		[{"type": "move", "dir": [2, 0]}],
		[{"type": "gadget", "slot": 0, "target": [2, 10]}],
		[{"type": "gadget", "slot": 1, "target": [999, 0]}],
		[{"type": "unknown"}],
		["not a dictionary"],
	]
	for action in invalid_actions:
		var bad: Dictionary = valid.duplicate(true)
		bad["actions"] = action
		eq(RunCheckpoint.restore(bad, 0, data), null, "invalid stored action is rejected")


# ───────────────────────────── GameState ─────────────────────────────

func test_profile_validation() -> void:
	var state: Node = root.get_node("GameState")
	check(state.call("valid_progress", {"unlocked": 1}), "minimal legacy profile is valid")
	check(state.call("valid_progress", {
		"unlocked": 7,
		"best": {"1": {"rank": "S", "turns": 10, "score": 100}},
		"ach": {"ghost": true},
		"muted": true,
		"audio": {"Master": 0, "SFX": 100, "Ambience": 50, "AlarmSiren": 25},
		"fullscreen": true,
		"rebinds": {"up": KEY_I},
	}), "full profile is valid")

	var invalid_profiles: Array = [
		[null, "null profile"],
		[[], "array profile"],
		[{"unlocked": 0}, "unlocked below 1"],
		[{"unlocked": 8}, "unlocked above level count"],
		[{"unlocked": 1.5}, "fractional unlocked"],
		[{"unlocked": "1"}, "string unlocked"],
		[{"unlocked": 1, "best": []}, "best is not a dictionary"],
		[{"unlocked": 1, "best": {"0": {"rank": "S", "turns": 1, "score": 1}}}, "best key below 1"],
		[{"unlocked": 1, "best": {"8": {"rank": "S", "turns": 1, "score": 1}}}, "best key above level count"],
		[{"unlocked": 1, "best": {"x": {"rank": "S", "turns": 1, "score": 1}}}, "non-numeric best key"],
		[{"unlocked": 1, "best": {"1": []}}, "best record is not a dictionary"],
		[{"unlocked": 1, "best": {"1": {"rank": "", "turns": 1, "score": 1}}}, "empty rank"],
		[{"unlocked": 1, "best": {"1": {"rank": "X", "turns": 1, "score": 1}}}, "unknown rank"],
		[{"unlocked": 1, "best": {"1": {"rank": "S", "turns": -1, "score": 1}}}, "negative turns"],
		[{"unlocked": 1, "best": {"1": {"rank": "S", "turns": 1, "score": -1}}}, "negative score"],
		[{"unlocked": 1, "ach": []}, "achievements are not a dictionary"],
		[{"unlocked": 1, "ach": {"ghost": 1}}, "achievement is not bool"],
		[{"unlocked": 1, "muted": 1}, "muted is not bool"],
		[{"unlocked": 1, "audio": []}, "audio is not a dictionary"],
		[{"unlocked": 1, "audio": {"Master": -1}}, "negative audio level"],
		[{"unlocked": 1, "audio": {"Master": 101}}, "audio level above 100"],
		[{"unlocked": 1, "fullscreen": 1}, "fullscreen is not bool"],
		[{"unlocked": 1, "rebinds": []}, "rebinds are not a dictionary"],
		[{"unlocked": 1, "rebinds": {"nope": KEY_I}}, "unknown rebind action"],
		[{"unlocked": 1, "rebinds": {"up": KEY_ESCAPE}}, "reserved rebind key"],
		[{"unlocked": 1, "rebinds": {"up": 0}}, "zero rebind key"],
		[{"unlocked": 1, "rebinds": {"up": KEY_S}}, "rebind conflicts with another default"],
		[{"unlocked": 1, "rebinds": {"up": KEY_I, "left": KEY_I}}, "two actions share a rebind"],
	]
	for case in invalid_profiles:
		check(not state.call("valid_progress", case[0]), "invalid profile rejected: " + case[1])

	check(not state.call("valid_progress", {"unlocked": 1, "audio": {"Master": 100.5}}),
		"fractional audio level is rejected")


func test_bindings() -> void:
	var state: Node = root.get_node("GameState")
	var old_rebinds: Dictionary = (state.get("rebinds") as Dictionary).duplicate(true)
	var old_needs: bool = bool(state.get("needs_profile_reset"))
	state.set("needs_profile_reset", true)
	state.set("rebinds", {})

	check(state.call("can_bind", "up", KEY_I, {}), "free key can be bound")
	check(state.call("can_bind", "up", KEY_W, {}), "own default key can be reset")
	check(not state.call("can_bind", "up", KEY_S, {}), "another action's default key is rejected")
	check(not state.call("can_bind", "up", KEY_I, {"left": KEY_I}), "custom duplicate is rejected")
	check(not state.call("can_bind", "unknown", KEY_I, {}), "unknown action is rejected")
	for key in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_TAB, KEY_UP, KEY_R, KEY_SHIFT, KEY_NONE]:
		check(not state.call("can_bind", "up", key, {}), "reserved key rejected: %d" % key)

	check(state.call("set_binding", "up", KEY_I), "set a new binding")
	eq(int((state.get("rebinds") as Dictionary).get("up", 0)), KEY_I, "new binding is stored")
	check(not state.call("set_binding", "up", KEY_ESCAPE), "cannot bind a reserved key")
	check(not state.call("set_binding", "up", KEY_S), "cannot bind a duplicate key")
	check(not state.call("set_binding", "unknown", KEY_I), "cannot bind an unknown action")
	check(state.call("set_binding", "up", KEY_W), "restore the default binding")
	check(not (state.get("rebinds") as Dictionary).has("up"), "default binding is removed from overrides")

	state.set("rebinds", {"up": KEY_I, "left": KEY_J})
	eq(int(state.call("gameplay_key", KEY_I)), KEY_W, "custom key maps back to the action")
	eq(int(state.call("gameplay_key", KEY_J)), KEY_A, "second custom key maps back")
	eq(int(state.call("gameplay_key", KEY_W)), KEY_NONE, "freed default key is disabled")
	eq(int(state.call("gameplay_key", KEY_A)), KEY_NONE, "freed second default is disabled")
	eq(int(state.call("gameplay_key", KEY_K)), KEY_K, "unrelated key is unchanged")
	state.set("rebinds", {})
	eq(int(state.call("gameplay_key", KEY_W)), KEY_W, "default key works without overrides")

	state.set("rebinds", old_rebinds)
	state.set("needs_profile_reset", old_needs)


func test_progress_records() -> void:
	var state: Node = root.get_node("GameState")
	var old_unlocked: int = int(state.get("unlocked"))
	var old_best: Dictionary = (state.get("best") as Dictionary).duplicate(true)
	var old_ach: Dictionary = (state.get("achievements") as Dictionary).duplicate(true)
	var old_needs: bool = bool(state.get("needs_profile_reset"))
	var old_index: int = int(state.get("current_level_index"))
	state.set("needs_profile_reset", true)
	state.set("unlocked", 1)
	state.set("best", {})
	state.set("achievements", {})

	state.call("record_result", 0, "B", 50, 1000)
	eq(int(state.get("unlocked")), 2, "first result unlocks the next mission")
	var record: Dictionary = (state.get("best") as Dictionary).get("1", {})
	eq(String(record.get("rank", "")), "B", "record stores rank")
	eq(int(record.get("turns", 0)), 50, "record stores turns")
	eq(int(record.get("score", 0)), 1000, "record stores score")

	state.call("record_result", 0, "A", 60, 900)
	record = (state.get("best") as Dictionary)["1"]
	eq(String(record["rank"]), "A", "better rank replaces the record")
	eq(int(record["turns"]), 60, "better rank stores its turns")
	eq(int(state.get("unlocked")), 2, "unlock does not regress")

	state.call("record_result", 0, "A", 55, 950)
	record = (state.get("best") as Dictionary)["1"]
	eq(int(record["turns"]), 55, "same rank with fewer turns replaces the record")
	eq(int(record["score"]), 950, "same rank stores its score")

	state.call("record_result", 0, "A", 70, 800)
	record = (state.get("best") as Dictionary)["1"]
	eq(int(record["turns"]), 55, "same rank with more turns is ignored")
	eq(int(record["score"]), 950, "ignored result does not change score")

	state.call("record_result", 0, "S", 90, 700)
	record = (state.get("best") as Dictionary)["1"]
	eq(String(record["rank"]), "S", "higher rank replaces slower record")

	state.call("record_result", 1, "C", 10, 10)
	state.call("record_result", 6, "S", 1, 1)
	eq(int(state.get("unlocked")), 7, "unlock is capped at the last mission")
	eq(String(state.call("best_rank", 0)), "S", "best_rank reads the record")
	eq(String(state.call("best_rank", 5)), "", "best_rank is empty for unplayed mission")
	state.set("current_level_index", 0)
	check(bool(state.call("has_next_level")), "has_next_level on mission 1")
	state.set("current_level_index", 6)
	check(not bool(state.call("has_next_level")), "has_next_level on last mission")

	check(bool(state.call("unlock", "ghost")), "first achievement unlock returns true")
	check(not bool(state.call("unlock", "ghost")), "repeated achievement unlock returns false")
	eq((state.get("achievements") as Dictionary).has("ghost"), true, "achievement is stored")

	state.set("unlocked", old_unlocked)
	state.set("best", old_best)
	state.set("achievements", old_ach)
	state.set("needs_profile_reset", old_needs)
	state.set("current_level_index", old_index)


func test_victory_achievements() -> void:
	var state: Node = root.get_node("GameState")
	var old_best: Dictionary = (state.get("best") as Dictionary).duplicate(true)
	var old_ach: Dictionary = (state.get("achievements") as Dictionary).duplicate(true)
	var old_needs: bool = bool(state.get("needs_profile_reset"))
	var old_index: int = int(state.get("current_level_index"))
	state.set("needs_profile_reset", true)
	state.set("best", {})
	state.set("achievements", {})

	var sim := make_sim(room_layout(7, 5, Vector2i(1, 1), Vector2i(5, 3)))
	sim.level_data = {"par_turns": 20}
	sim.turn_number = 10
	sim.chips_total = 2
	sim.player.chips = 2
	sim.hp_lost = 0
	sim.alarm.times_triggered = 0
	sim.stats["gadgets"] = 0
	sim.stats["pick"] = 2
	sim.stats["maxmult"] = 4
	sim.result = "won"
	for level in range(1, GameState.LEVEL_FILES.size()):
		(state.get("best") as Dictionary)[str(level + 1)] = {"rank": "A", "turns": 20, "score": 100}
	var got: Array = state.call("check_victory_achievements", sim, 0)
	for id in ["ghost", "collector", "speed", "untouched", "minimal", "thief", "perfect", "showman", "legend"]:
		check(got.has(id), "clean flawless run unlocks: " + id)
	check(not got.has("survivor"), "clean run does not unlock survivor")

	state.set("achievements", {})
	state.set("best", {})
	var loud := make_sim(room_layout(7, 5, Vector2i(1, 1), Vector2i(5, 3)))
	loud.level_data = {"par_turns": 20}
	loud.turn_number = 5
	loud.hp_lost = 1
	loud.alarm.times_triggered = 1
	loud.stats["gadgets"] = 1
	loud.stats["pick"] = 0
	loud.stats["maxmult"] = 1
	loud.result = "won"
	got = state.call("check_victory_achievements", loud, 0)
	check(got.has("survivor"), "mission with alarm unlocks survivor")
	check(not got.has("ghost"), "mission with alarm does not unlock ghost")
	check(not got.has("untouched"), "lost HP does not unlock untouched")
	check(not got.has("minimal"), "used gadget does not unlock minimal")
	check(not got.has("legend"), "legend needs every other mission completed")

	state.set("best", old_best)
	state.set("achievements", old_ach)
	state.set("needs_profile_reset", old_needs)
	state.set("current_level_index", old_index)


func test_profile_file_roundtrip() -> void:
	# This test exercises the real user:// profile, so it preserves and restores
	# every file and every in-memory field it touches.
	var state: Node = root.get_node("GameState")
	var save_path: String = GameState.SAVE_PATH
	var bak_path: String = save_path + ".bak"
	var corrupt_path: String = save_path + ".corrupt"
	var old_files: Dictionary = {
		save_path: read_bytes(save_path),
		bak_path: read_bytes(bak_path),
		corrupt_path: read_bytes(corrupt_path),
	}
	var old_state: Dictionary = _snapshot_state(state)
	_remove_with_siblings(save_path)

	state.set("needs_profile_reset", false)
	state.set("profile_warning", "")
	state.set("unlocked", 3)
	state.set("best", {"1": {"rank": "S", "turns": 10, "score": 1000}})
	state.set("sfx_muted", true)
	state.set("audio_levels", {"Master": 40, "SFX": 60, "Ambience": 80, "AlarmSiren": 20})
	state.set("fullscreen", false)
	state.set("rebinds", {"up": KEY_I})
	state.call("save_progress")
	check(FileAccess.file_exists(save_path), "save_progress creates the profile")
	var saved: Variant = LocalSave.read_json(save_path)
	check(saved is Dictionary, "profile is valid JSON")
	if saved is Dictionary:
		eq(int((saved as Dictionary)["unlocked"]), 3, "profile saves unlock count")
		eq(int(((saved as Dictionary)["audio"] as Dictionary)["Master"]), 40, "profile saves audio levels")
		eq(int(((saved as Dictionary)["rebinds"] as Dictionary)["up"]), KEY_I, "profile saves rebinds")
		eq(bool((saved as Dictionary)["muted"]), true, "profile saves mute state")

	state.set("unlocked", 4)
	state.call("save_progress")
	var backup: Variant = LocalSave.read_json(bak_path)
	check(backup is Dictionary, "second save creates a backup")
	if backup is Dictionary:
		eq(int((backup as Dictionary)["unlocked"]), 3, "backup contains the previous profile")

	state.set("unlocked", 1)
	state.set("best", {})
	state.set("audio_levels", {"Master": 100, "SFX": 100, "Ambience": 100, "AlarmSiren": 100})
	state.set("rebinds", {})
	state.call("load_progress")
	eq(int(state.get("unlocked")), 4, "load_progress reads the main profile")
	eq(int((state.get("rebinds") as Dictionary).get("up", 0)), KEY_I, "load_progress restores rebinds")
	eq(int((state.get("audio_levels") as Dictionary)["Master"]), 40, "load_progress restores audio")

	write_raw(save_path, "{ corrupt")
	state.set("profile_warning", "")
	state.set("needs_profile_reset", false)
	state.call("load_progress")
	eq(int(state.get("unlocked")), 3, "corrupt main profile falls back to the backup")
	check(String(state.get("profile_warning")) != "", "backup fallback shows a warning")
	check(not bool(state.get("needs_profile_reset")), "backup fallback does not require a reset")

	write_raw(save_path, "{ corrupt")
	write_raw(bak_path, "{ also corrupt")
	state.set("profile_warning", "")
	state.set("needs_profile_reset", false)
	state.call("load_progress")
	check(bool(state.get("needs_profile_reset")), "two corrupt profiles require a reset")
	check(String(state.get("profile_warning")) != "", "corrupt profile warning is set")

	remove(corrupt_path)
	check(bool(state.call("confirm_new_profile")), "confirm_new_profile succeeds")
	check(not bool(state.get("needs_profile_reset")), "new profile clears the reset flag")
	eq(int(state.get("unlocked")), 1, "new profile starts at mission 1")
	eq((state.get("best") as Dictionary).size(), 0, "new profile clears records")
	eq((state.get("achievements") as Dictionary).size(), 0, "new profile clears achievements")
	check(FileAccess.file_exists(corrupt_path), "corrupt profile is preserved for diagnosis")
	check(state.call("valid_progress", LocalSave.read_json(save_path)), "new profile is valid")

	_restore_state(state, old_state)
	_remove_with_siblings(save_path)
	# put the original profile files back after removing test leftovers
	for path in old_files:
		write_bytes(path, old_files[path])


func _snapshot_state(state: Node) -> Dictionary:
	return {
		"unlocked": int(state.get("unlocked")),
		"best": (state.get("best") as Dictionary).duplicate(true),
		"achievements": (state.get("achievements") as Dictionary).duplicate(true),
		"sfx_muted": bool(state.get("sfx_muted")),
		"audio_levels": (state.get("audio_levels") as Dictionary).duplicate(true),
		"fullscreen": bool(state.get("fullscreen")),
		"rebinds": (state.get("rebinds") as Dictionary).duplicate(true),
		"profile_warning": String(state.get("profile_warning")),
		"needs_profile_reset": bool(state.get("needs_profile_reset")),
		"resume_requested": bool(state.get("resume_requested")),
		"current_level_index": int(state.get("current_level_index")),
	}


func _restore_state(state: Node, snapshot: Dictionary) -> void:
	state.set("unlocked", snapshot["unlocked"])
	state.set("best", (snapshot["best"] as Dictionary).duplicate(true))
	state.set("achievements", (snapshot["achievements"] as Dictionary).duplicate(true))
	state.set("sfx_muted", snapshot["sfx_muted"])
	state.set("audio_levels", (snapshot["audio_levels"] as Dictionary).duplicate(true))
	state.set("fullscreen", snapshot["fullscreen"])
	state.set("rebinds", (snapshot["rebinds"] as Dictionary).duplicate(true))
	state.set("profile_warning", snapshot["profile_warning"])
	state.set("needs_profile_reset", snapshot["needs_profile_reset"])
	state.set("resume_requested", snapshot["resume_requested"])
	state.set("current_level_index", snapshot["current_level_index"])


func test_audio_levels() -> void:
	var state: Node = root.get_node("GameState")
	var sfx: Node = root.get_node("ProceduralSFX")
	var buses: Array[String] = ["Master", "SFX", "Ambience", "AlarmSiren"]
	var old_levels: Dictionary = (state.get("audio_levels") as Dictionary).duplicate(true)
	var old_db: Dictionary = {}
	for bus in buses:
		var index: int = AudioServer.get_bus_index(bus)
		check(index >= 0, "audio bus exists: " + bus)
		if index >= 0:
			old_db[bus] = AudioServer.get_bus_volume_db(index)

	state.set("audio_levels", {"Master": 50, "SFX": 0, "Ambience": 100, "AlarmSiren": 25})
	sfx.call("apply_audio_levels")
	for pair in [["Master", 0.5], ["Ambience", 1.0], ["AlarmSiren", 0.25]]:
		var index: int = AudioServer.get_bus_index(pair[0])
		var actual: float = db_to_linear(AudioServer.get_bus_volume_db(index))
		check(absf(actual - float(pair[1])) < 0.01, "bus volume is applied: " + pair[0])
	var zero_index: int = AudioServer.get_bus_index("SFX")
	var zero_gain: float = db_to_linear(AudioServer.get_bus_volume_db(zero_index))
	check(zero_gain <= 0.01, "zero volume is muted but not invalid")

	state.set("audio_levels", old_levels)
	sfx.call("apply_audio_levels")
	for bus in buses:
		var index: int = AudioServer.get_bus_index(bus)
		if old_db.has(bus):
			check(absf(AudioServer.get_bus_volume_db(index) - float(old_db[bus])) < 0.01,
				"bus volume is restored: " + bus)


func test_alarm_lighting_state() -> void:
	var light := AlarmLightingController.new()
	light.set_alarm(AlarmManager.State.ALARM_ACTIVE, 3)
	check(light.alarm, "alarm state enables alarm lighting")
	check(not light._suspicious, "alarm state is not suspicious")
	check(absf(light._cooldown_ratio - 0.5) < 0.001, "cooldown ratio is stored")

	light.set_alarm(AlarmManager.State.SUSPICION, 0)
	check(not light.alarm, "suspicion does not enable alarm lighting")
	check(light._suspicious, "suspicion flag is set")
	eq(light._cooldown_ratio, 0.0, "zero cooldown gives zero ratio")

	light.set_alarm(AlarmManager.State.STEALTH, 100)
	check(not light.alarm, "stealth disables alarm lighting")
	check(not light._suspicious, "stealth clears suspicion")
	eq(light._cooldown_ratio, 1.0, "cooldown ratio is clamped to one")
	light.free()


# ───────────────────────────── TurnManager regressions ─────────────────────────────

func test_turn_phase_guard() -> void:
	var sim := make_sim(room_layout(7, 5))
	sim.current_phase = TurnManager.TurnPhase.PLAYER_ACTION
	var r := wait(sim)
	check(not r["ok"], "action is rejected outside AWAITING_INPUT")
	eq(sim.turn_number, 0, "rejected action does not advance the turn")
	eq(sim.current_phase, TurnManager.TurnPhase.PLAYER_ACTION, "rejected action does not change the phase")

	sim.current_phase = TurnManager.TurnPhase.GAME_OVER_LOCKED
	r = wait(sim)
	check(not r["ok"], "action is rejected when the game is locked")
	eq(sim.turn_number, 0, "locked action does not advance the turn")

	sim.current_phase = TurnManager.TurnPhase.AWAITING_INPUT
	r = wait(sim)
	check(r["ok"], "wait works when input is awaited")
	eq(sim.turn_number, 1, "valid action advances the turn")
	eq(sim.current_phase, TurnManager.TurnPhase.AWAITING_INPUT, "phase returns to awaiting input")


func test_invalid_action_restores_player_state() -> void:
	var sim := make_sim(room_layout(7, 5))
	sim.player.facing = Vector2i.LEFT
	sim.player.vent_charge = Vector2i(3, 3)
	sim.player.cloak_turns = 2
	sim.player.gadgets["shock"] = 0
	# moving into the left wall fails after _do_move has already changed facing
	var r := sim.execute_player_turn({"type": "move", "dir": Vector2i(-1, 0)})
	check(not r["ok"], "invalid move fails")
	eq(sim.turn_number, 0, "invalid move does not consume a turn")
	v2(sim.player.facing, Vector2i.LEFT, "invalid move restores facing")
	v2(sim.player.vent_charge, Vector2i(3, 3), "invalid move restores vent charge")
	eq(sim.player.cloak_turns, 2, "invalid move restores cloak timer")
	eq(int(sim.player.gadgets["shock"]), 0, "invalid move restores gadget state")
	eq(sim.current_phase, TurnManager.TurnPhase.AWAITING_INPUT, "invalid move restores phase")
	eq(sim.history.size(), 0, "invalid move does not create undo history")


func test_preview_preserves_transient_state() -> void:
	var sim := make_sim(room_layout(9, 7, Vector2i(2, 2)), {
		"turrets": [{"pos": [6, 2], "facing": [-1, 0]}],
		"lasers": [{"pos": [8, 2], "dir": [-1, 0]}],
	})
	sim.trigger_alarm(sim.player.grid_pos, "test")
	sim.turrets[0].update_lock(sim)
	check(sim.turrets[0].locked, "turret is locked before preview")
	sim.laser_cells[Vector2i(3, 2)] = sim.lasers[0]
	sim.noise_queue = [{"cell": Vector2i(4, 4), "r": 2, "decoy": false}]
	sim.last_guard_attacked = true
	sim.turn_player_seen = true
	var turn_before: int = sim.turn_number
	var pos_before: Vector2i = sim.player.grid_pos
	var state_before: int = sim.alarm.state
	var events_before: int = sim.events.size()
	var laser_before: Dictionary = sim.laser_cells.duplicate()
	var noise_before: Array = sim.noise_queue.duplicate(true)
	var phase_before: int = sim.current_phase
	var result_before: String = sim.result
	var reason_before: String = sim.fail_reason

	var preview: Dictionary = sim.compute_preview()
	eq(sim.turn_number, turn_before, "preview keeps the turn counter")
	v2(sim.player.grid_pos, pos_before, "preview keeps the player position")
	eq(sim.alarm.state, state_before, "preview keeps the alarm state")
	eq(sim.events.size(), events_before, "preview keeps the event log")
	eq(sim.laser_cells, laser_before, "preview restores active laser cells")
	eq(sim.noise_queue, noise_before, "preview restores the noise queue")
	eq(sim.last_guard_attacked, true, "preview restores the guard attack flag")
	eq(sim.turn_player_seen, true, "preview restores the seen flag")
	eq(sim.current_phase, phase_before, "preview restores the phase")
	eq(sim.result, result_before, "preview restores the result")
	eq(sim.fail_reason, reason_before, "preview restores the failure reason")
	check(sim.turrets[0].locked, "preview restores turret lock")
	check(preview.has("guards") and preview.has("cams") and preview.has("turrets") and preview.has("lasers"),
		"preview still contains all sections")
