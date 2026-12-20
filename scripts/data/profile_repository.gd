extends RefCounted

signal before_save(data: ConfigFile)
signal failed(error: Error)
signal saved

const FILE := "user://costa_runs_v1.cfg"
const PREVIOUS_FOLDER := "Neon Streets — Коста"

var data := ConfigFile.new()
var _path := ""
var _read_error := OK


func open(path: String = FILE) -> Error:
	_path = path
	_read_error = OK
	data.clear()
	if path.is_empty():
		return OK
	var source := path
	if path == FILE and not FileAccess.file_exists(path):
		source = OS.get_user_data_dir().get_base_dir().path_join(PREVIOUS_FOLDER).path_join(
			FILE.get_file()
		)
	if FileAccess.file_exists(source):
		_read_error = data.load(source)
		if _read_error != OK:
			data.clear()
			push_warning("Cannot load profile. Saving is disabled for this session.")
	return _read_error


func read_error() -> Error:
	return _read_error


func commit() -> Error:
	# Never overwrite an unreadable profile with defaults.
	if _read_error != OK:
		failed.emit(_read_error)
		return _read_error
	before_save.emit(data)
	if _path.is_empty():
		return OK
	var result := data.save(_path)
	if result != OK:
		failed.emit(result)
	else:
		saved.emit()
	return result
