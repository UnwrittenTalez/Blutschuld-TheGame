extends GdUnitTestSuite
## Figuren-KI (UE BSNPC): Geschlecht aus dem Namen, Gebundene nur mit Anlass feindlich, Zeugen.

var game: GameState
var director: NightDirector

func before_test() -> void:
	game = auto_free(GameState.new())
	game.new_campaign(BS.Imprint.HELFER, 0)
	director = auto_free(NightDirector.new())
	director.game = game

func _npc(kind: String, n: String, faction: String = "", state: String = "walk") -> NPC:
	var npc := NPC.new()
	npc.game = game
	npc.director = director
	npc.init_from({"kind": kind, "name": n, "faction": faction, "state": state}, 11)
	return auto_free(npc)

func test_gender_from_name_prefers_female_words() -> void:
	# Arrange / Act / Assert ("Wirtin" enthaelt "Wirt")
	assert_int(NPC.gender_from_name("Wirtin Grete")).is_equal(1)
	assert_int(NPC.gender_from_name("Dr. Friedrich Haller")).is_equal(0)
	assert_int(NPC.gender_from_name("Ratte")).is_equal(-1)

func test_bound_of_council_hunts_only_in_first_night() -> void:
	# Arrange
	var b := _npc("bound", "Gebundener des Rats", "rat", "patrol")
	# Act
	game.campaign.night = 1
	var night1 := b.is_hostile_to_player()
	game.campaign.night = 2
	var night2 := b.is_hostile_to_player()
	# Assert
	assert_bool(night1).is_true()
	assert_bool(night2).is_false()

func test_bound_without_cause_searches_instead_of_attacking() -> void:
	# Arrange
	game.campaign.night = 2
	var b := _npc("bound", "Gebundener", "rat", "patrol")
	# Act
	b.alert(Vector3.ZERO)
	# Assert
	assert_int(b.state).is_equal(BS.NPCState.SEARCH)

func test_lord_hostility_makes_bound_hostile() -> void:
	# Arrange
	game.campaign.night = 3
	var b := _npc("bound", "Lakai", "hof", "patrol")
	# Act
	game.relation("Graf von Wedelstein").affinity = -3.0
	# Assert
	assert_bool(b.is_hostile_to_player()).is_true()

func test_allies_and_sleepers_are_no_witnesses() -> void:
	# Arrange
	var ally := _npc("ally", "Hinrich Ohlendorf")
	var sleeper := _npc("beggar", "Bettler", "", "sleep")
	var walker := _npc("pedestrian", "Friedrich")
	# Act / Assert
	assert_bool(ally.can_witness()).is_false()
	assert_bool(sleeper.can_witness()).is_false()
	assert_bool(walker.can_witness()).is_true()

func test_animal_spawn_is_rat_kind() -> void:
	# Arrange / Act
	var n := _npc("animal", "Pferd")
	# Assert
	assert_int(n.kind).is_equal(BS.NPCKind.RAT)
	assert_bool(n.is_human()).is_false()
