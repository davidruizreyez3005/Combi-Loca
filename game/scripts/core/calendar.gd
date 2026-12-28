class_name Calendar
extends RefCounted
## The day of the week in the game. It starts with the real day of the phone, because the
## tianguis of Neza have real days. The player can choose another one.

const NAMES := ["DAY_SUNDAY", "DAY_MONDAY", "DAY_TUESDAY", "DAY_WEDNESDAY", "DAY_THURSDAY", "DAY_FRIDAY", "DAY_SATURDAY"]

## 0 is Sunday, like in Godot.
static var _day := -1


static func today() -> int:
	if _day < 0:
		_day = Time.get_date_dict_from_system().weekday
	return _day


static func set_day(day: int) -> void:
	_day = posmod(day, 7)


static func name_key() -> String:
	return NAMES[today()]
