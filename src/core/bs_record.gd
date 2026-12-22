class_name BSRecord
extends RefCounted
## Speicherbarer Datensatz: Felder werden per Reflexion in ein Dictionary geschrieben und gelesen.
## Listen aus Unter-Datensaetzen nennen ihren Typ in item_types().
##
## Beispiel:
##     var d := CampaignData.new()
##     var copy := CampaignData.new()
##     copy.from_dict(d.to_dict())

## Feldname -> Skript der Elemente (fuer Arrays aus Datensaetzen).
func item_types() -> Dictionary:
	return {}

## Alle Skript-Felder als Dictionary (JSON-tauglich).
func to_dict() -> Dictionary:
	var out := {}
	for p in get_property_list():
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		out[p.name] = _encode(get(p.name))
	return out

## Felder aus einem Dictionary uebernehmen; fehlende Felder behalten ihren Vorgabewert.
func from_dict(d: Dictionary) -> void:
	var types := item_types()
	for p in get_property_list():
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or not d.has(p.name):
			continue
		var v: Variant = d[p.name]
		var cur: Variant = get(p.name)
		if types.has(p.name) and v is Array:
			var arr: Array = cur
			arr.clear()
			for item: Variant in v:
				var rec: BSRecord = (types[p.name] as Script).new()
				if item is Dictionary:
					rec.from_dict(item)
				arr.append(rec)
		elif cur is Array and v is Array:
			var arr2: Array = cur
			arr2.clear()
			for item: Variant in v:
				arr2.append(int(item) if (arr2.is_typed() and arr2.get_typed_builtin() == TYPE_INT) else item)
		elif cur is Dictionary and v is Dictionary:
			var dict: Dictionary = cur
			dict.clear()
			dict.merge(v)
		elif cur is int and (v is float or v is int):
			set(p.name, int(v))
		elif cur is float and (v is float or v is int):
			set(p.name, float(v))
		else:
			set(p.name, v)

## Tiefe Kopie ueber to_dict/from_dict.
func copy() -> BSRecord:
	var r: BSRecord = (get_script() as Script).new()
	r.from_dict(to_dict())
	return r

static func _encode(v: Variant) -> Variant:
	if v is BSRecord:
		return (v as BSRecord).to_dict()
	if v is Array:
		var out := []
		for item: Variant in v:
			out.append(_encode(item))
		return out
	if v is Dictionary:
		return (v as Dictionary).duplicate(true)
	return v
