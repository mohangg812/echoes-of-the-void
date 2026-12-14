extends RefCounted

# A single key may belong to a room, a mission or the street. First consumer wins.
var _handlers: Array[Callable] = []


func register(handlers: Array[Callable]) -> void:
	_handlers.assign(handlers)


func handle(key: Key) -> bool:
	for handler in _handlers:
		if handler.is_valid() and handler.call(key):
			return true
	return false
