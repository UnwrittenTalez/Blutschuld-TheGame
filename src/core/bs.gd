class_name BS
## Gemeinsame Aufzaehlungen (Port von UE Core/BSTypes.h).
## Reihenfolge und Zahlenwerte entsprechen UE: der Selbsttest gibt Zustaende als Zahl aus.

## Blutnoten - Gefuehlslage im Blut eines Menschen.
enum Note { NONE, ANGST, EUPHORIE, WUT, TRAUER, RAUSCH }
## Ablaufphase einer Nacht.
enum Phase { INTRO, CREATION, PLAY, KISS, END, DAY }
enum Ending { NONE, WIN, SUNRISE, TORPOR, BEAST, STAKED }
## Viertel Hannovers 1843.
enum District { BAHNHOF, NEUSTADT, ALTSTADT, GLOCKSEE, MASCH, HERRENHAUSEN, MAX }
enum Faction { NONE, HOF, RAT, ERTRUNKENE, LICHTWACHE }
## Die vier Adern der Blutgaben.
enum Vein { SCHATTEN, WILLE, FLEISCH, ERBE, MAX }
enum DebtSize { KLEIN, GROSS, LEBEN }
## Praegung der Spielfigur.
enum Imprint { HELFER, ZYNIKER, UEBERLEBENDER }
enum BoundSkill { WUNDARZT, SETZERIN, KUTSCHER, POLIZEIDIENER }
enum BoundTask { KEINE, INFORMATIONEN, EINKAUFEN, SABOTAGE, ZEITUNG }
enum NPCKind { PEDESTRIAN, BOUND, BEGGAR, RAT, WATCHMAN, LICHTWACHE, VAMPIRE, ALLY, LAMPLIGHTER, PHOTOGRAPHER }
enum Animal { RATTE, TAUBE, PFERD, KATZE, HUND }
enum NPCState { WALK, IDLE, FLEE, DAZED, SLEEP, KISS, DEAD, PATROL, ALERT, SEARCH, CHARMED, COMMANDED, PUPPET, STUNNED, CARRIED, HIDDEN, FOLLOW, STAND }
enum CameraMode { TOP_DOWN, THIRD_PERSON }
enum QuestType { MAIN, FACTION, SIDE }
enum QuestStatus { INACTIVE, ACTIVE, DONE, FAILED }
## Ergebnis eines Nahkampftreffers gegen die Spielfigur (UE ReceiveMelee).
enum Melee { HIT, BLOCKED, PARRIED, MISSED }

## Bezirk aus dem Text der Daten (UE ParseDistrict).
static func parse_district(s: String) -> District:
	match s:
		"bahnhof", "ernst-august-stadt":
			return District.BAHNHOF
		"neustadt", "calenberg":
			return District.NEUSTADT
		"glocksee", "linden":
			return District.GLOCKSEE
		"masch", "unterstadt":
			return District.MASCH
		"herrenhausen":
			return District.HERRENHAUSEN
	return District.ALTSTADT

## Fraktion aus dem Text der Daten (UE ParseFaction).
static func parse_faction(s: String) -> Faction:
	match s:
		"hof":
			return Faction.HOF
		"rat":
			return Faction.RAT
		"ertrunkene":
			return Faction.ERTRUNKENE
		"lichtwache":
			return Faction.LICHTWACHE
	return Faction.NONE

## Ader aus dem Text der Daten.
static func parse_vein(s: String) -> Vein:
	match s:
		"wille":
			return Vein.WILLE
		"fleisch":
			return Vein.FLEISCH
		"erbe":
			return Vein.ERBE
	return Vein.SCHATTEN
