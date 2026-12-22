class_name CampaignData
extends BSRecord
## Alles, was ueber Naechte hinweg bestehen bleibt (Port von UE FBSCampaignData). Wird 1:1 gespeichert.

## Ein Eintrag im Schuldbuch.
class Debt extends BSRecord:
	var id := ""
	## Die andere Seite, z. B. "Graf von Wedelstein".
	var party := ""
	var faction: int = BS.Faction.NONE
	var size: int = BS.DebtSize.KLEIN
	## true = du schuldest der Partei etwas.
	var i_owe := true
	var reason := ""
	var night := 1
	var called_in := false
	var settled := false
	var refused := false
	## Was der Glaeubiger einfordert (Akt III).
	var demand := ""

## Ein Gebundener (Mensch, der dein Blut trinkt).
class Bound extends BSRecord:
	var name := ""
	var skill: int = BS.BoundSkill.WUNDARZT
	var loyalty := 50.0
	var dependency := 10.0
	var consent := true
	var task: int = BS.BoundTask.KEINE
	var last_result := ""

## Beziehung zu einer Schluesselfigur.
class Relation extends BSRecord:
	var name := ""
	var affinity := 0.0
	## Drei Mal von dieser Figur getrunken = Blutbund.
	var blood_drinks := 0
	var blood_bond := false
	var romance := false
	var romanceable := false
	var hostile := false

class QuestState extends BSRecord:
	var id := ""
	var status: int = BS.QuestStatus.INACTIVE
	var step := 0
	var decision := ""
	var fired_events: Array[String] = []

## Ein Unterschlupf mit Ausbaustufen.
class Shelter extends BSRecord:
	var id := ""
	var name := ""
	var district: int = BS.District.ALTSTADT
	var unlocked := false
	var blackout := false
	var blood_stock := 0
	var secured := false
	var escape := false
	var faction: int = BS.Faction.NONE

# --- Figur ---
var player_name := "Johanne"
var imprint: int = BS.Imprint.HELFER
var appearance_preset := 0
var character_created := false
# --- Werte ---
var night := 1
var humanity := 7.0
var blood := 46.0
var health := 100.0
## Blutpotenz: Punkte zum Aufsteigen in den Adern.
var potency_points := 0
var potency_total := 0.0
## Stufe je Ader (Schatten, Wille, Fleisch, Erbe).
var vein_levels: Array[int] = []
## Vier Schnelltasten-Plaetze mit Gaben-Kennungen.
var equipped_gifts: Array[String] = []
## Gaben, die unabhaengig von der Aderstufe frei sind.
var bonus_gifts: Array[String] = []
var first_victim := ""
var note: int = BS.Note.NONE
var note_effect: int = BS.Note.NONE
var money := 12
var blood_bags := 0
## Besessene Nahkampfwaffen, "faeuste" immer dabei.
var weapons: Array[String] = []
var weapon := "faeuste"
var pistol := false
var pistol_loaded := false
var bullets := 0
# --- Welt ---
var district: int = BS.District.ALTSTADT
## Schleier je Bezirk (0..100).
var schleier: Array[float] = []
var shelters: Array[Shelter] = []
var current_shelter := ""
# --- Schuldbuch, Gebundene, Beziehungen, Quests ---
var debts: Array[Debt] = []
var bound: Array[Bound] = []
var relations: Array[Relation] = []
var quests: Array[QuestState] = []
var flags: Array[String] = []
var vars: Dictionary = {}
var herd: Array[String] = []
var lore_found: Array[String] = []
var closed_valves: Array[String] = []
var gasometer_sabotaged := false
var dreams_unlocked: Array[String] = []
var notes: Array[String] = []
## Wegweiser: 0 aus, 1 nur Richtung, 2 Pfeil mit Entfernung.
var waypoint_mode := 2
var dreams_seen: Array[String] = []
# --- Statistik ---
var kills := 0
var spared := 0
var max_schleier := 0.0
# --- Optionen ---
var night_real_minutes := 20.0
var camera_mode: int = BS.CameraMode.THIRD_PERSON
var reduced_blood := false
var soft_rage_camera := false
var announce_drugs := true
var muted := false
var volume := 0.8
var rain := true
var fog := true
var quality := 3
var target_fps := 60

func item_types() -> Dictionary:
	return {"shelters": Shelter, "debts": Debt, "bound": Bound, "relations": Relation, "quests": QuestState}
