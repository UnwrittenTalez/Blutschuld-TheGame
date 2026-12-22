class_name BSSettings
## Spielwerte aus data/game_settings.json (Port der UE-Projekteinstellungen BSSettings.h).
## Laengen in cm, wie in UE. Fehlt ein Schluessel, gilt der Vorgabewert des Aufrufers.

const PATH := "res://data/game_settings.json"

static var _values: Dictionary = {}

## Zahlenwert zum Schluessel.
static func num(key: String, fallback: float = 0.0) -> float:
	_ensure()
	return float(_values.get(key, fallback))

## Wahrheitswert zum Schluessel.
static func flag(key: String, fallback: bool = false) -> bool:
	_ensure()
	return bool(_values.get(key, fallback))

## Werte neu einlesen (Tests, Entwicklerkonsole).
static func reload() -> void:
	_values = {}
	_ensure()

static func _ensure() -> void:
	if not _values.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_values = parsed
	else:
		push_error("game_settings.json fehlt oder ist fehlerhaft")
		_values = {"_leer": true}
