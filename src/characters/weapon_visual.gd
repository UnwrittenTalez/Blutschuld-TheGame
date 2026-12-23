class_name WeaponVisual
## Sichtbares Waffenmodell (tools/asset-pipeline/geraete.py).
## Griff am Ursprung, Klinge entlang -Z (Godot-Vorwaerts).

## UE-Sichtkennung (Weapons.WeaponDef.visual) -> Modell.
const MODELS := {1: "stockdegen", 2: "saebel", 3: "dolch", 4: "totschlaeger", 5: "hammer", 6: "pistole"}

## Haengt das Modell der Waffe unter parent.
static func build(parent: Node3D, w: Weapons.WeaponDef) -> void:
	if not MODELS.has(w.visual):
		return
	var node := FigureBody.prop(MODELS[w.visual])
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
