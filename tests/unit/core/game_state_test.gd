extends GdUnitTestSuite
## Kampagnenstand (UE BSGameInstance): neue Kampagne, Hunger, Schleier, Adern, Schuldbuch, Speicherform.

func _game() -> GameState:
	var g := GameState.new()
	auto_free(g)
	return g

func test_new_campaign_per_imprint() -> void:
	var g := _game()
	g.new_campaign(BS.Imprint.ZYNIKER, 1)
	assert_str(g.campaign.player_name).is_equal("Jakob Albers")
	assert_float(g.campaign.humanity).is_equal(6.0)
	assert_array(g.campaign.bonus_gifts).contains_exactly(["bezaubern"])
	assert_array(g.campaign.weapons).contains_exactly(["faeuste"])
	assert_int(g.campaign.shelters.size()).is_equal(5)
	assert_int(g.campaign.relations.size()).is_equal(8)
	g.new_campaign(BS.Imprint.HELFER, 0)
	assert_str(g.campaign.player_name).is_equal("Johanne Albers")
	assert_float(g.campaign.humanity).is_equal(8.0)
	# Helfer: Regeneration als Bonus, Schatten Stufe 2 -> Schnelltaste belegt
	assert_array(g.campaign.equipped_gifts).contains(["regeneration"])
	assert_bool(g.is_gift_unlocked("schattenschritt")).is_true()

func test_hunger_stage_thresholds() -> void:
	var g := _game()
	g.new_campaign(BS.Imprint.UEBERLEBENDER, 0)   # Menschlichkeit 7 -> Raserei unter 15
	for pair in [[85.0, 0], [79.0, 1], [59.0, 2], [46.0, 2], [39.0, 3], [14.0, 4]]:
		g.campaign.blood = pair[0]
		assert_int(g.hunger_stage()).is_equal(pair[1])
	g.campaign.humanity = 2.0   # Menschlichkeit <= 3: Raserei schon unter 25
	g.campaign.blood = 20.0
	assert_int(g.hunger_stage()).is_equal(4)

func test_schleier_is_clamped_and_tracks_maximum() -> void:
	var g := _game()
	g.add_schleier(BS.District.ALTSTADT, 70.0)
	g.add_schleier(BS.District.ALTSTADT, 50.0)
	assert_float(g.current_schleier()).is_equal(100.0)
	g.add_schleier(BS.District.ALTSTADT, -150.0)
	assert_float(g.current_schleier()).is_equal(0.0)
	assert_float(g.campaign.max_schleier).is_equal(100.0)

func test_potency_and_raise_vein() -> void:
	var g := _game()
	g.add_potency(0.6)
	g.add_potency(0.6)
	assert_int(g.campaign.potency_points).is_equal(1)
	assert_str(g.raise_vein_reason(BS.Vein.FLEISCH)).is_equal("")
	assert_bool(g.raise_vein(BS.Vein.FLEISCH)).is_true()
	assert_int(g.vein_level(BS.Vein.FLEISCH)).is_equal(1)
	assert_str(g.raise_vein_reason(BS.Vein.FLEISCH)).is_equal("braucht 2 Blutpotenz")
	assert_str(g.raise_vein_reason(BS.Vein.ERBE)).is_equal("Erbe-Ader verschlossen")

func test_high_humanity_locks_level_five_flesh_and_will() -> void:
	var g := _game()
	g.campaign.humanity = 9.0
	assert_bool(g.is_gift_locked(g.data.gift("blutsturm"))).is_true()
	assert_bool(g.is_gift_locked(g.data.gift("schattengestalt"))).is_false()

func test_debts_settle_refuse_trade() -> void:
	var g := _game()
	g.add_debt("Fiete Ahlers", BS.Faction.ERTRUNKENE, BS.DebtSize.LEBEN, false, "Rettung")
	g.add_debt("Magdalena Kroll", BS.Faction.RAT, BS.DebtSize.KLEIN, true, "Schutz")
	assert_int(g.open_debts(true)).is_equal(1)
	assert_bool(g.trade_debt(0, "Graf von Wedelstein", BS.Faction.HOF)).is_true()
	assert_int(g.campaign.debts[2].size).is_equal(BS.DebtSize.GROSS)
	assert_bool(g.refuse_debt(1)).is_true()
	assert_float(g.relation("Magdalena Kroll").affinity).is_equal(-3.0)
	assert_bool(g.relation("Magdalena Kroll").hostile).is_true()

func test_bound_limit_and_consent() -> void:
	var g := _game()
	var h := g.campaign.humanity
	assert_bool(g.add_bound("A", BS.BoundSkill.WUNDARZT, false)).is_true()
	assert_float(g.campaign.humanity).is_equal(h - 1.0)
	assert_bool(g.add_bound("A", BS.BoundSkill.KUTSCHER, true)).is_false()
	g.add_bound("B", BS.BoundSkill.KUTSCHER, true)
	g.add_bound("C", BS.BoundSkill.SETZERIN, true)
	assert_bool(g.add_bound("D", BS.BoundSkill.POLIZEIDIENER, true)).is_false()

func test_campaign_round_trips_through_dictionary() -> void:
	var g := _game()
	g.set_flag("haller_offen")
	g.set_var("down_testfeind", 2.0)
	g.add_debt("Fiete Ahlers", BS.Faction.ERTRUNKENE, BS.DebtSize.LEBEN, false, "Rettung")
	g.quest_state("q01").step = 3
	var json := JSON.stringify(g.campaign.to_dict())
	var c := CampaignData.new()
	c.from_dict(JSON.parse_string(json))
	assert_array(c.flags).contains(["haller_offen"])
	assert_float(float(c.vars["down_testfeind"])).is_equal(2.0)
	assert_str(c.debts[0].party).is_equal("Fiete Ahlers")
	assert_int(c.debts[0].size).is_equal(BS.DebtSize.LEBEN)
	assert_int(c.quests[0].step).is_equal(3)
	assert_int(c.vein_levels[0]).is_equal(2)
	assert_int(c.schleier.size()).is_equal(BS.District.MAX)
