extends SceneTree

const Repository = preload("res://scripts/data/profile_repository.gd")
const Chain = preload("res://scripts/input/action_chain.gd")
const MapPage = preload("res://scripts/ui/city_map.gd")
const Locations = preload("res://scripts/world/locations.gd")

var failures := 0
var received: Array[Key] = []


func _initialize() -> void:
	var chain := Chain.new()
	chain.register([_pass, _consume, _pass])
	check(chain.handle(KEY_E) and received == [KEY_E, KEY_E], "first consumer stops propagation")
	chain.register([_pass])
	check(not chain.handle(KEY_Q), "unhandled keys pass through")
	check(Locations.SITES.size() == 11, "building count")
	check(MapPage.point_on_map(Vector3.ZERO, 0, 0) == Vector2(752, 377), "map origin")
	test_profile()
	print("END SERVICES ", failures)
	quit(failures)


func _pass(key: Key) -> bool:
	received.append(key)
	return false


func _consume(key: Key) -> bool:
	received.append(key)
	return true


func test_profile() -> void:
	var store := Repository.new()
	var path := "user://test_profile_%s_%s.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	check(store.open(path) == OK, "empty save")
	store.before_save.connect(func(cfg: ConfigFile): cfg.set_value("score", "credits", 125))
	check(store.commit() == OK, "save")
	var other := Repository.new()
	check(
		other.open(path) == OK and other.data.get_value("score", "credits", 0) == 125, "round trip"
	)
	check(other.open("") == OK and not other.data.has_section("score"), "isolation")
	other.data.set_value("score", "credits", 999)
	check(
		(
			other.commit() == OK
			and other.open(path) == OK
			and other.data.get_value("score", "credits") == 125
		),
		"isolated commit"
	)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func check(ok: bool, message: String) -> void:
	if not ok:
		print("FAIL ", message)
		failures += 1
