extends GdUnitTestSuite
## Spieldaten (UE BSGameData): Mengen wie im UE-Log, Zeit-Umrechnung, JSON-Wirkungen.

func test_counts_match_unreal_log() -> void:
	var d := GameData.new()
	# UE SelfTest.log: "Spieldaten: 20 Gaben, 35 Quests, 40 Dialoge, 3 Bluttraeume"
	assert_str(d.load_all()).is_equal("Spieldaten: 20 Gaben, 35 Quests, 40 Dialoge, 3 Bluttraeume")
	assert_int(d.rumors.size()).is_equal(20)

func test_parse_time_rolls_early_hours_into_next_night() -> void:
	assert_float(GameData.parse_time("17:04")).is_equal(1024.0)
	assert_float(GameData.parse_time("03:00")).is_equal(27.0 * 60.0)
	assert_float(GameData.parse_time("06:30")).is_equal(30.5 * 60.0)
	assert_str(GameData.format_time(27.0 * 60.0 + 5.0)).is_equal("03:05")

func test_gift_values_from_table() -> void:
	var d := GameData.new()
	d.load_all()
	var g := d.gift("schattenschritt")
	assert_object(g).is_not_null()
	assert_int(g.vein).is_equal(BS.Vein.SCHATTEN)
	assert_int(g.level).is_equal(2)
	assert_float(g.cost).is_equal(8.0)
	assert_bool(d.gift("lautlos").passive).is_true()
	assert_bool(d.gift("bezaubern").targeted).is_true()
	assert_object(d.gift("gibt_es_nicht")).is_null()

func test_effects_keep_values_as_text_like_unreal() -> void:
	var o := {"on": [{"op": "add_debt", "party": "Dr. Haller", "owe": true, "size": 2}]}
	var e := GameData.parse_effects(o, "on")
	assert_int(e.size()).is_equal(1)
	assert_str(e[0].op).is_equal("add_debt")
	assert_str(e[0].get_s("party")).is_equal("Dr. Haller")
	assert_bool(e[0].boolean("owe")).is_true()
	assert_float(e[0].num("size")).is_equal(2.0)
	assert_bool(e[0].a.has("op")).is_false()

func test_cond_reads_time_and_flag() -> void:
	var c := GameData.parse_cond({"type": "time_min", "value": "23:20"})
	assert_float(c.f).is_equal(23.0 * 60.0 + 20.0)
	var f := GameData.parse_cond({"type": "flag", "flag": "haller_offen"})
	assert_str(f.s).is_equal("haller_offen")

func test_dialog_find_falls_back_to_first_node() -> void:
	var d := GameData.new()
	d.load_all()
	var dlg := d.dialogs[0]
	assert_object(dlg.find("gibt_es_nicht")).is_same(dlg.nodes[0])
