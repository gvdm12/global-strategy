extends RefCounted
class_name AI4X

static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var relations: Array = state.get("relations", [])
	var turn := int(state.get("turn", 1))
	var year := int(state.get("year", 1936))
	var player_power := maxf(1.0, float(state.get("military_power", 50.0)))
	var provinces: Array = state.get("provinces", [])
	var armies: Array = state.get("armies", [])
	var player_id := str(state.get("player_id", ""))
	for relation_index in range(relations.size()):
		if typeof(relations[relation_index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[relation_index]
		var nation_id := str(relation.get("id", ""))
		var personality := str(relation.get("personality", "cautious"))
		var trust := int(relation.get("trust", 50))
		var status := str(relation.get("status", "peace"))
		if not str(relation.get("joined_war_target", "")).is_empty():
			status = "war"
		var power := maxf(1.0, float(relation.get("power", 40.0)))
		var owned_count := 0
		var capital_id := ""
		var gold_output := 0.0
		var food_output := 0.0
		var population := 0.0
		var player_occupied_count := 0
		for province_value in provinces:
			if typeof(province_value) != TYPE_DICTIONARY:
				continue
			var province: Dictionary = province_value
			if str(province.get("owner", "")) != nation_id:
				continue
			owned_count += 1
			population += float(province.get("population", 1.0))
			gold_output += float(province.get("gold", 1.0))
			food_output += float(province.get("food", 1.0))
			if bool(province.get("capital", false)):
				capital_id = str(province.get("id", ""))
			if str(province.get("occupied_by", "")) == player_id:
				player_occupied_count += 1

		var nation_armies := 0
		for army_value in armies:
			if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", "")) == nation_id:
				nation_armies += 1
		var ai_manpower_capacity := maxf(10.0, population * 8.0 + float(owned_count) * 2.0)
		var ai_manpower := minf(ai_manpower_capacity, float(relation.get("ai_manpower", ai_manpower_capacity * 0.45)) + 0.5 + float(owned_count) * 0.12)
		var treasury := float(relation.get("ai_treasury", 45.0 + power * 0.65))
		var industry := float(relation.get("ai_industry", power))
		var science := float(relation.get("ai_science", 3.0))
		var ai_tax_rate := clampf(float(relation.get("ai_tax_rate", 15.0)), 5.0, 32.0)
		var ai_laws: Array = relation.get("ai_active_laws", [])
		var ai_unrest := clampf(float(relation.get("ai_unrest", 35.0)), 0.0, 100.0)
		var ai_happiness := clampf(float(relation.get("ai_happiness", 65.0)), 0.0, 100.0)
		var ai_ideology_support: Dictionary = relation.get("ai_ideology_support", {"communism":7.0,"socialism":12.0,"social_democracy":20.0,"liberalism":18.0,"conservatism":17.0,"nationalism":10.0,"fascism":4.0,"agrarianism":8.0,"monarchism":4.0})
		var ai_factions: Dictionary = relation.get("ai_factions", {"people":35.0,"merchants":30.0,"nobility":35.0})
		var ai_ruling_faction := str(relation.get("ai_ruling_faction", "people"))
		var ai_election_countdown := maxi(0, int(relation.get("ai_months_to_election", 48)) - 1)
		var ai_tax_efficiency := 1.0 + (0.08 if ai_laws.has("tax_reform") else 0.0)
		var income := gold_output + population * (0.12 + ai_tax_rate * 0.006) * ai_tax_efficiency + industry * 0.018
		if bool(relation.get("trade", false)):
			income += float(relation.get("trade_income", 1.0))
		var upkeep := float(nation_armies) * 0.9 + float(owned_count) * 0.18
		var ai_debt := maxf(0.0, float(relation.get("ai_debt", 0.0)))
		var ai_inflation := clampf(float(relation.get("ai_inflation", 0.0)), 0.0, 50.0)
		var ai_bankrupt_previous := bool(relation.get("ai_bankrupt", false))
		income *= clampf(1.0 - ai_inflation * 0.004, 0.65, 1.0) * (0.9 if ai_bankrupt_previous else 1.0)
		upkeep += ai_debt * (0.01 + ai_inflation * 0.0004)
		if ai_laws.has("public_education") or ai_laws.has("research_grants"):
			upkeep += 0.6
		if ai_laws.has("welfare") or ai_laws.has("public_health"):
			upkeep += 0.5
		if ai_laws.has("industrial_subsidies"):
			upkeep += 0.4
		var ai_balance := income - upkeep
		if ai_balance < 0.0:
			ai_debt += absf(ai_balance)
		else:
			var debt_payment := minf(ai_debt, ai_balance * 0.5)
			ai_debt -= debt_payment
			ai_balance -= debt_payment
		ai_inflation = clampf(ai_inflation + maxf(0.0, -ai_balance) * 0.012 - (0.04 if ai_balance > 0.0 else 0.0), 0.0, 50.0)
		treasury = clampf(treasury + ai_balance, 0.0, 500.0)
		var ai_food_consumption := 0.28 - (0.04 if ai_laws.has("food_rationing") else 0.0)
		var food_stock := float(relation.get("ai_food", 35.0)) + food_output - population * ai_food_consumption
		food_stock = clampf(food_stock, 0.0, 300.0)
		var power_ratio := power / player_power
		var threat := player_power / power
		var strategy := "balanced"
		var action := "Экономика и управление обновлены"
		var peace_offer_value: Variant = relation.get("peace_offer", {})
		var peace_offer: Dictionary = peace_offer_value if typeof(peace_offer_value) == TYPE_DICTIONARY else {}
		if not peace_offer.is_empty() and str(peace_offer.get("from", "")) == player_id and status == "war":
			var occupied_count_for_peace := player_occupied_count
			var war_age := turn - int(relation.get("war_started_turn", turn))
			var requested_provinces: Array = peace_offer.get("province_ids", [])
			var settlement := str(peace_offer.get("settlement", "annexation"))
			var war_score := float(relation.get("war_score", 0.0))
			var exhaustion: Dictionary = state.get("war_exhaustion", {})
			var ai_exhaustion := float(exhaustion.get(nation_id, 0.0))
			var annex_cost := 12.0 + float(requested_provinces.size()) * 8.0
			var accepts_offer := false
			if settlement == "vassal":
				accepts_offer = (player_power >= power * 1.35 and war_score >= 25.0) or (war_score >= 55.0 and ai_exhaustion >= 45.0)
			elif settlement == "contribution":
				accepts_offer = war_score >= 12.0 or (war_age >= 5 and ai_exhaustion >= 35.0)
			else:
				accepts_offer = requested_provinces.size() <= 3 and (war_score >= annex_cost or (war_age >= 4 + requested_provinces.size() and ai_exhaustion >= 35.0))
			if accepts_offer:
				var transferred := 0
				if settlement == "annexation":
					for province_index in range(provinces.size()):
						if typeof(provinces[province_index]) != TYPE_DICTIONARY:
							continue
						var peace_province: Dictionary = provinces[province_index]
						if str(peace_province.get("id", "")) in requested_provinces and str(peace_province.get("owner", "")) == nation_id and str(peace_province.get("occupied_by", "")) == player_id:
							peace_province["owner"] = player_id
							peace_province["occupied_by"] = ""
							provinces[province_index] = peace_province
							transferred += 1
				elif settlement == "vassal":
					relation["status"] = "vassal"
					relation["vassal_of"] = player_id
					relation["monthly_tribute"] = maxf(1.0, power * 0.025)
				for province_index in range(provinces.size()):
					if typeof(provinces[province_index]) != TYPE_DICTIONARY:
						continue
					var occupied_province: Dictionary = provinces[province_index]
					if str(occupied_province.get("owner", "")) == nation_id and str(occupied_province.get("occupied_by", "")) == player_id:
						occupied_province["occupied_by"] = ""
						provinces[province_index] = occupied_province
				var player_resources: Dictionary = state.get("resources", {})
				var requested_reparations := clampf(float(peace_offer.get("reparations", 0.0)), 0.0, 25.0)
				var paid_reparations := minf(requested_reparations, float(relation.get("ai_treasury", 0.0)))
				treasury = maxf(0.0, treasury - paid_reparations)
				relation["ai_treasury"] = treasury
				player_resources["gold"] = float(player_resources.get("gold", 0.0)) + paid_reparations
				state["resources"] = player_resources
				if settlement != "vassal":
					relation["status"] = "peace"
				relation["peace_offer"] = {}
				relation["war_score"] = 0.0
				relation["trust"] = maxi(0, trust - 3)
				status = str(relation.get("status", "peace"))
				action = "Приняты условия мирной конференции: %s" % settlement
				var news: Array = state.get("world_news", [])
				news.push_front({"turn":turn,"year":year,"month":int(state.get("month", 1)),"category":"diplomacy","headline":"Мирная конференция завершена","body":"Государство %s приняло условия: %s. Передано провинций: %d." % [str(relation.get("name", nation_id)), settlement, transferred]})
				state["world_news"] = news
			elif turn - int(peace_offer.get("offered_turn", turn)) >= 3:
				relation["peace_offer"] = {}
				action = "Отклонено предложение мирной конференции"
				var news: Array = state.get("world_news", [])
				news.push_front({"turn":turn,"year":year,"month":int(state.get("month", 1)),"category":"diplomacy","headline":"Мирные переговоры сорваны","body":"Государство %s отклонило предложенные условия." % str(relation.get("name", nation_id))})
				state["world_news"] = news
		if personality == "aggressor" and status == "peace":
			# War declarations are handled by the bilateral planner after evaluating borders and coalitions.
			strategy = "military_buildup" if threat > 0.9 else "regional_pressure"
		elif personality == "trader":
			strategy = "economic_growth"
			industry = minf(100.0, industry + (0.6 if treasury > 15.0 else 0.1))
			science = minf(30.0, science + 0.08)
			if not bool(relation.get("trade", false)) and trust >= 42 and status == "peace" and _seeded_roll(nation_id, turn, "trade", int(state.get("ai_seed", 1936))) < 12:
				relation["trade"] = true
				relation["trade_income"] = 1.5 + float(owned_count) * 0.2
				relation["trust"] = mini(100, trust + 4)
				action = "Открыто торговое соглашение"
		else:
			strategy = "defense" if threat > 1.15 else "balanced_development"
			if treasury > 35.0:
				industry = minf(100.0, industry + 0.25)
				science = minf(30.0, science + 0.12)

		if food_stock < 5.0:
			strategy = "food_security"
			action = "Приоритет продовольственной безопасности"
			food_stock += 2.0
			treasury = maxf(0.0, treasury - 2.0)
		if status == "war":
			strategy = "wartime_mobilization"
			var legacy_army_limit := 3 if str(state.get("difficulty", "normal")) == "easy" else (6 if str(state.get("difficulty", "normal")) == "hard" else 5)
			if treasury > 28.0 and not capital_id.is_empty() and nation_armies < legacy_army_limit:
				var new_army_id := int(state.get("next_army_id", 1))
				armies.append({
					"id":new_army_id,"unit_id":"infantry","name":"Мобилизованная армия",
					"owner":nation_id,"strength":clampf(65.0 + industry * 0.25, 65.0, 100.0),
					"morale":62,"supplied":true,"location":capital_id,"destination":"","movement_progress":0
				})
				state["next_army_id"] = new_army_id + 1
				treasury -= 22.0
				nation_armies += 1
				action = "Проведена мобилизация"
		# AI governments adjust taxes and adopt policies in response to their economy and public mood.
		if food_stock < 12.0 and treasury > 12.0 and not ai_laws.has("food_rationing"):
			ai_laws.append("food_rationing")
			treasury -= 3.0
			action = "Введено нормирование продовольствия"
		elif food_stock > 50.0 and ai_laws.has("food_rationing"):
			ai_laws.erase("food_rationing")
			action = "Отменено нормирование после стабилизации поставок"
		elif ai_unrest > 62.0 and treasury > 20.0 and not ai_laws.has("welfare"):
			ai_laws.append("welfare")
			treasury -= 8.0
			action = "Принята программа социальной поддержки"
		elif treasury > 65.0 and science < 5.0 and not ai_laws.has("public_education"):
			ai_laws.append("public_education")
			treasury -= 7.0
			action = "Увеличено финансирование образования и науки"
		if treasury < 14.0:
			ai_tax_rate = maxf(7.0, ai_tax_rate - 1.5)
		elif treasury > 90.0 and ai_unrest < 55.0:
			ai_tax_rate = minf(27.0, ai_tax_rate + 1.0)
		var ai_government := str(relation.get("ai_government_form", "parliamentary"))
		var ai_government_cooldown := maxi(0, int(relation.get("ai_government_cooldown", 0)) - 1)
		if ai_government_cooldown == 0:
			var desired_government := ai_government
			if status == "war" and treasury > 20.0:
				desired_government = "authoritarian"
			elif personality == "trader" and treasury > 40.0:
				desired_government = "technocratic"
			elif ai_unrest > 65.0:
				desired_government = "parliamentary"
			if desired_government != ai_government:
				ai_government = desired_government
				ai_government_cooldown = 12
				action += " • изменён политический курс"
		var unrest_delta := (ai_tax_rate - 18.0) * 0.035
		if food_stock < 8.0:
			unrest_delta += 1.8
		if ai_laws.has("welfare"):
			unrest_delta -= 1.0
		if ai_laws.has("local_autonomy"):
			unrest_delta -= 0.45
		if ai_government == "authoritarian":
			unrest_delta += 0.2
		elif ai_government == "technocratic":
			science = minf(30.0, science + 0.25)
			treasury = maxf(0.0, treasury - 0.2)
		elif ai_government == "parliamentary":
			unrest_delta -= 0.25
		ai_unrest = clampf(ai_unrest + unrest_delta, 0.0, 100.0)
		ai_happiness = clampf(100.0 - ai_unrest, 0.0, 100.0)
		# Ideological movements respond to unrest, war, trade and the AI's own laws.
		var ideology_deltas := {"communism":(ai_unrest - 45.0) * 0.01 + (1.0 if ai_laws.has("central_planning") else 0.0),"socialism":(55.0 - ai_happiness) * 0.008 + (1.2 if ai_laws.has("welfare") else 0.0),"social_democracy":(ai_happiness - 45.0) * 0.006,"liberalism":(1.0 if treasury > 40.0 and ai_tax_rate < 20.0 else 0.0),"conservatism":(2.0 if ai_government == "authoritarian" else 0.0),"nationalism":(2.0 if status == "war" else 0.0),"fascism":(ai_unrest - 65.0) * 0.012 + (2.0 if status == "war" and ai_happiness < 40.0 else 0.0),"agrarianism":(2.0 if food_stock < 25.0 else 0.0),"monarchism":0.0}
		for ideology_id in ideology_deltas.keys():
			ai_ideology_support[ideology_id] = clampf(float(ai_ideology_support.get(ideology_id, 4.0)) + float(ideology_deltas[ideology_id]) * 0.06, 0.5, 65.0)
		var ideology_total := 0.0
		for ideology_id in ai_ideology_support.keys():
			ideology_total += float(ai_ideology_support[ideology_id])
		for ideology_id in ai_ideology_support.keys():
			ai_ideology_support[ideology_id] = roundf(float(ai_ideology_support[ideology_id]) * 1000.0 / maxf(1.0, ideology_total)) / 10.0
		var ai_dominant_ideology := str(relation.get("ai_government_ideology", "social_democracy"))
		var ai_dominant_support := -1.0
		for ideology_id in ai_ideology_support.keys():
			if float(ai_ideology_support[ideology_id]) > ai_dominant_support:
				ai_dominant_support = float(ai_ideology_support[ideology_id])
				ai_dominant_ideology = str(ideology_id)
		if turn % 12 == 0 and ai_dominant_support >= 18.0:
			relation["ai_government_ideology"] = ai_dominant_ideology
			action += " • политический курс: " + ai_dominant_ideology
		var ai_faction_total := 0.0
		for faction_id in ["people", "merchants", "nobility"]:
			var faction_support := float(ai_factions.get(faction_id, 33.3))
			if faction_id == "people":
				faction_support += (ai_happiness - 50.0) * 0.012 - ai_unrest * 0.008 - maxf(0.0, ai_tax_rate - 20.0) * 0.02
			elif faction_id == "merchants":
				faction_support += (20.0 - ai_tax_rate) * 0.018 + (0.2 if ai_laws.has("free_trade") else 0.0)
			else:
				faction_support += (0.2 if ai_government == "authoritarian" else -0.05)
			ai_factions[faction_id] = maxf(0.0, faction_support)
			ai_faction_total += float(ai_factions[faction_id])
		if ai_faction_total > 0.0:
			for faction_id in ["people", "merchants", "nobility"]:
				ai_factions[faction_id] = roundf(float(ai_factions[faction_id]) * 100.0 / ai_faction_total)
		var ai_party_weights := {
			"social_democrats":{"people":0.82,"merchants":0.18,"nobility":0.05},
			"liberals":{"people":0.28,"merchants":0.82,"nobility":0.12},
			"conservatives":{"people":0.12,"merchants":0.28,"nobility":0.82},
			"nationalists":{"people":0.32,"merchants":0.18,"nobility":0.72},
			"agrarians":{"people":0.58,"merchants":0.08,"nobility":0.42}
		}
		var ai_party_support: Dictionary = {}
		var ai_party_total := 0.0
		for party_id in ai_party_weights.keys():
			var weights: Dictionary = ai_party_weights[party_id]
			var score := float(ai_factions.get("people", 35.0)) * float(weights["people"]) + float(ai_factions.get("merchants", 30.0)) * float(weights["merchants"]) + float(ai_factions.get("nobility", 35.0)) * float(weights["nobility"])
			ai_party_support[party_id] = maxf(0.1, score)
			ai_party_total += maxf(0.1, score)
		for party_id in ai_party_support.keys():
			ai_party_support[party_id] = float(ai_party_support[party_id]) * 100.0 / maxf(1.0, ai_party_total)
		var ai_ideology_to_party := {"communism":"social_democrats","socialism":"social_democrats","social_democracy":"social_democrats","liberalism":"liberals","conservatism":"conservatives","monarchism":"conservatives","nationalism":"nationalists","fascism":"nationalists","agrarianism":"agrarians"}
		for ideology_id in ai_ideology_support.keys():
			var mapped_party := str(ai_ideology_to_party.get(str(ideology_id), "social_democrats"))
			ai_party_support[mapped_party] = float(ai_party_support.get(mapped_party, 0.0)) + float(ai_ideology_support[ideology_id]) * 0.3
		var adjusted_party_total := 0.0
		for party_id in ai_party_support.keys():
			adjusted_party_total += float(ai_party_support[party_id])
		for party_id in ai_party_support.keys():
			ai_party_support[party_id] = roundf(float(ai_party_support[party_id]) * 100.0 / maxf(1.0, adjusted_party_total))
		var ai_parliament: Dictionary = relation.get("ai_parliament", {})
		var ai_ruling_party := str(relation.get("ai_ruling_party", "social_democrats"))
		var ai_seats: Dictionary = {}
		var ai_seat_total := 0
		for party_id in ai_party_support.keys():
			ai_seats[party_id] = roundi(float(ai_party_support[party_id]))
			ai_seat_total += int(ai_seats[party_id])
		if ai_seat_total != 100:
			var largest_ai_party := "social_democrats"
			for party_id in ai_seats.keys():
				if int(ai_seats[party_id]) > int(ai_seats.get(largest_ai_party, 0)):
					largest_ai_party = str(party_id)
			ai_seats[largest_ai_party] = maxi(0, int(ai_seats[largest_ai_party]) + 100 - ai_seat_total)
		if ai_election_countdown == 0:
			var election_party := "social_democrats"
			for party_id in ai_party_support.keys():
				if float(ai_party_support[party_id]) > float(ai_party_support.get(election_party, 0.0)):
					election_party = str(party_id)
			ai_ruling_party = election_party
			var ai_coalition: Array = [election_party]
			var coalition_seats := int(ai_seats.get(election_party, 0))
			if coalition_seats < 51:
				var partner := ""
				var partner_support := -1.0
				for party_id in ai_party_support.keys():
					if ai_coalition.has(party_id):
						continue
					if float(ai_party_support[party_id]) > partner_support:
						partner_support = float(ai_party_support[party_id])
						partner = str(party_id)
				if not partner.is_empty():
					ai_coalition.append(partner)
					coalition_seats += int(ai_seats.get(partner, 0))
			ai_parliament = {"party_support":ai_party_support,"seats":ai_seats,"ruling_party":ai_ruling_party,"coalition":ai_coalition,"majority_seats":coalition_seats,"opposition_seats":maxi(0,100-coalition_seats),"last_election_turn":turn}
			action += " • парламентские выборы: " + election_party
		else:
			var ai_coalition_current: Array = ai_parliament.get("coalition", [ai_ruling_party])
			if ai_parliament.is_empty():
				ai_ruling_party = "social_democrats"
				for party_id in ai_party_support.keys():
					if float(ai_party_support[party_id]) > float(ai_party_support.get(ai_ruling_party, 0.0)):
						ai_ruling_party = str(party_id)
				ai_coalition_current = [ai_ruling_party]
				var initial_partner := ""
				var initial_partner_support := -1.0
				for party_id in ai_party_support.keys():
					if ai_coalition_current.has(party_id):
						continue
					if float(ai_party_support[party_id]) > initial_partner_support:
						initial_partner_support = float(ai_party_support[party_id])
						initial_partner = str(party_id)
				if not initial_partner.is_empty():
					ai_coalition_current.append(initial_partner)
			var ai_majority := 0
			for party_id in ai_coalition_current:
				ai_majority += int(ai_seats.get(str(party_id), 0))
			ai_parliament = {"party_support":ai_party_support,"seats":ai_seats,"ruling_party":ai_ruling_party,"coalition":ai_coalition_current,"majority_seats":ai_majority,"opposition_seats":maxi(0,100-ai_majority),"last_election_turn":int(ai_parliament.get("last_election_turn", 1))}
		var ai_cabinet: Dictionary = relation.get("ai_cabinet", {})
		if ai_cabinet.is_empty() or turn % 24 == 0:
			var cabinet_party := ai_ruling_party
			var cabinet_skill := 3 if treasury > 60.0 else (2 if treasury > 25.0 else 1)
			ai_cabinet = {
				"economy":{"party":cabinet_party,"skill":cabinet_skill},
				"interior":{"party":cabinet_party,"skill":2 if ai_unrest > 55.0 else cabinet_skill},
				"foreign":{"party":cabinet_party,"skill":2},
				"defense":{"party":cabinet_party,"skill":3 if status == "war" else 2}
			}
			action += " • обновлён кабинет министров"
		treasury += float(ai_cabinet.get("economy", {}).get("skill", 0)) * 0.12
		ai_unrest = maxf(0.0, ai_unrest - float(ai_cabinet.get("interior", {}).get("skill", 0)) * 0.08)
		ai_happiness = clampf(100.0 - ai_unrest, 0.0, 100.0)
		science += float(ai_cabinet.get("foreign", {}).get("skill", 0)) * 0.025
		power += float(ai_cabinet.get("defense", {}).get("skill", 0)) * 0.015
		if ai_election_countdown == 0:
			var election_winner := "people"
			for faction_id in ["merchants", "nobility"]:
				if float(ai_factions.get(faction_id, 0.0)) > float(ai_factions.get(election_winner, 0.0)):
					election_winner = faction_id
			ai_ruling_faction = election_winner
			ai_election_countdown = 48
			action += " • проведены выборы"
		var ai_military_influence := float(relation.get("ai_military_influence", 28.0))
		ai_military_influence = clampf(ai_military_influence + (0.35 if status == "war" else -0.12) + (0.1 if ai_laws.has("conscription") else 0.0), 0.0, 100.0)
		if (float(ai_factions.get(ai_ruling_faction, 0.0)) < 18.0 or ai_unrest > 82.0) and not bool(relation.get("ai_political_crisis", false)):
			if treasury > 18.0:
				var ai_new_ruling := "people"
				for faction_id in ["merchants", "nobility"]:
					if float(ai_factions.get(faction_id, 0.0)) > float(ai_factions.get(ai_new_ruling, 0.0)):
						ai_new_ruling = faction_id
				ai_ruling_faction = ai_new_ruling
				ai_government = "parliamentary" if ai_new_ruling == "people" else ("technocratic" if ai_new_ruling == "merchants" else "authoritarian")
				treasury -= 8.0
				ai_unrest = maxf(0.0, ai_unrest - 8.0)
				action += " • сформировано новое правительство после кризиса"
			else:
				relation["ai_political_crisis"] = true
				action += " • начался политический кризис"
		elif bool(relation.get("ai_political_crisis", false)) and treasury > 10.0:
			if ai_military_influence >= 70.0 and ai_unrest >= 75.0 and trust < 30:
				ai_government = "authoritarian"
				ai_ruling_faction = "nobility"
				ai_unrest = minf(100.0, ai_unrest + 2.0)
				action += " • произошла внеочередная смена режима"
			else:
				var crisis_winner := "people"
				for faction_id in ["merchants", "nobility"]:
					if float(ai_factions.get(faction_id, 0.0)) > float(ai_factions.get(crisis_winner, 0.0)):
						crisis_winner = faction_id
				ai_ruling_faction = crisis_winner
				ai_government = "parliamentary" if crisis_winner == "people" else ("technocratic" if crisis_winner == "merchants" else "authoritarian")
				treasury -= 6.0
				ai_unrest = maxf(0.0, ai_unrest - 12.0)
				action += " • политический кризис урегулирован сменой кабинета"
			relation["ai_political_crisis"] = false
		var research_progress := float(relation.get("ai_research_progress", 0.0)) + science
		var completed_techs: Array = relation.get("ai_completed_technologies", [])
		if research_progress >= 80.0:
			research_progress -= 80.0
			completed_techs.append("ai_technology_" + str(completed_techs.size() + 1))
			industry = minf(100.0, industry + 1.0)
			power += 1.5
			action += " • завершено исследование"
		relation["ai_treasury"] = treasury
		relation["ai_debt"] = ai_debt
		relation["ai_inflation"] = ai_inflation
		relation["ai_manpower"] = ai_manpower
		relation["ai_manpower_capacity"] = ai_manpower_capacity
		relation["ai_bankrupt"] = ai_debt > maxf(50.0, income * 12.0) and treasury <= 0.0
		relation["ai_tax_rate"] = ai_tax_rate
		relation["ai_active_laws"] = ai_laws
		relation["ai_unrest"] = ai_unrest
		relation["ai_happiness"] = ai_happiness
		relation["ai_government_form"] = ai_government
		relation["ai_military_influence"] = ai_military_influence
		relation["ai_government_cooldown"] = ai_government_cooldown
		relation["ai_factions"] = ai_factions
		relation["ai_ideology_support"] = ai_ideology_support
		relation["ai_government_ideology"] = str(relation.get("ai_government_ideology", "social_democracy"))
		relation["ai_ruling_faction"] = ai_ruling_faction
		relation["ai_months_to_election"] = ai_election_countdown
		relation["ai_political_leader"] = "Народная коалиция" if ai_ruling_faction == "people" else ("Технократическая коалиция" if ai_ruling_faction == "merchants" else "Кабинет знати")
		relation["ai_party_support"] = ai_party_support
		relation["ai_parliament"] = ai_parliament
		relation["ai_ruling_party"] = ai_ruling_party
		relation["ai_cabinet"] = ai_cabinet
		relation["ai_food"] = food_stock
		relation["ai_industry"] = industry
		relation["ai_science"] = science
		relation["ai_research_progress"] = research_progress
		relation["ai_completed_technologies"] = completed_techs
		relation["ai_strategy"] = strategy
		relation["ai_last_action"] = action
		relation["ai_owned_provinces"] = owned_count
		relation["ai_armies"] = nation_armies
		relation["power"] = power
		relations[relation_index] = relation

	state["relations"] = relations
	state["provinces"] = provinces
	state["armies"] = armies
	state["army_count"] = armies.size()

	_process_world_strategy(state, _data)

static func _deterministic_roll(nation_id: String, turn: int, purpose: String) -> int:
	return _seeded_roll(nation_id, turn, purpose, 1936)


static func initialize_world(state: Dictionary) -> void:
	var provinces: Array = state.get("provinces", [])
	var relations: Array = state.get("relations", [])
	var player_id := str(state.get("player_id", ""))
	var known: Dictionary = {}
	for relation_value in relations:
		if typeof(relation_value) == TYPE_DICTIONARY:
			known[str(relation_value.get("id", ""))] = true
	var owners: Dictionary = {}
	for province_value in provinces:
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var owner := str(province.get("owner", ""))
		if owner.is_empty() or owner == player_id:
			continue
		if not owners.has(owner):
			owners[owner] = {"count":0,"population":0.0,"capital":"","name":str(province.get("country_name", owner))}
		var info: Dictionary = owners[owner]
		info["count"] = int(info["count"]) + 1
		info["population"] = float(info["population"]) + float(province.get("population", 1.0))
		if bool(province.get("capital", false)):
			info["capital"] = str(province.get("id", ""))
		owners[owner] = info
	for owner_value in owners.keys():
		var owner := str(owner_value)
		if known.has(owner):
			continue
		var info: Dictionary = owners[owner]
		var province_count := int(info.get("count", 1))
		var estimated_power := clampf(18.0 + sqrt(float(province_count)) * 5.5 + float(info.get("population", 0.0)) * 0.25, 18.0, 100.0)
		var personality_roll := _seeded_roll(owner, 0, "personality", int(state.get("ai_seed", 1936))) % 3
		var personality: String = ["cautious", "trader", "aggressor"][personality_roll]
		relations.append({
			"id":owner,"name":str(info.get("name", owner)),"map_name":str(info.get("name", owner)),"status":"peace","trust":48,
			"personality":personality,"power":estimated_power,"benefit":20.0,"trade":false,
			"ai_treasury":clampf(35.0 + estimated_power * 0.8, 30.0, 150.0),
			"ai_food":35.0,"ai_industry":estimated_power * 0.75,"ai_science":3.0,
			"ai_research_progress":0.0,"ai_completed_technologies":[],"ai_strategy":"balanced",
			"ai_last_action":"Государство включено в мировую симуляцию","ai_mobilization":0,
			"ai_tax_rate":15.0,"ai_active_laws":[],"ai_unrest":35.0,"ai_happiness":65.0,
			"ai_government_form":"parliamentary","ai_government_cooldown":0,
			"ai_factions":{"people":35.0,"merchants":30.0,"nobility":35.0},
			"ai_ideology_support":{"communism":7.0,"socialism":12.0,"social_democracy":20.0,"liberalism":18.0,"conservatism":17.0,"nationalism":10.0,"fascism":4.0,"agrarianism":8.0,"monarchism":4.0},
			"ai_ruling_faction":"people","ai_months_to_election":48,
			"ai_party_support":{"social_democrats":30.0,"liberals":22.0,"conservatives":22.0,"nationalists":16.0,"agrarians":10.0},
			"ai_parliament":{},"ai_ruling_party":"social_democrats","ai_cabinet":{}
		})
		known[owner] = true
	state["relations"] = relations
	# Give every represented country a defensible capital even when the map data has no explicit capital marker.
	var capital_by_owner: Dictionary = {}
	for province_index in range(provinces.size()):
		if typeof(provinces[province_index]) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = provinces[province_index]
		var owner := str(province.get("owner", ""))
		if owner.is_empty() or owner == player_id:
			continue
		if bool(province.get("capital", false)):
			capital_by_owner[owner] = str(province.get("id", ""))
		elif not capital_by_owner.has(owner):
			capital_by_owner[owner] = str(province.get("id", ""))
		else:
			var current_id := str(capital_by_owner[owner])
			var current_province := _find_province_in(provinces, current_id)
			if float(province.get("population", 0.0)) > float(current_province.get("population", 0.0)) and not bool(current_province.get("capital", false)):
				capital_by_owner[owner] = str(province.get("id", ""))
	for province_index in range(provinces.size()):
		if typeof(provinces[province_index]) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = provinces[province_index]
		var owner := str(province.get("owner", ""))
		if capital_by_owner.has(owner) and str(province.get("id", "")) == str(capital_by_owner[owner]):
			province["capital"] = true
			provinces[province_index] = province
	state["provinces"] = provinces
	state["ai_seed"] = int(state.get("ai_seed", 1936))
	state["ai_player_grace_until"] = int(state.get("ai_player_grace_until", 18))
	state["ai_diplomacy"] = state.get("ai_diplomacy", [])
	state["ai_metrics"] = state.get("ai_metrics", {"wars_started":0,"provinces_captured":0,"alliances_formed":0,"turns_simulated":0})
	state["ai_log"] = state.get("ai_log", [])

static func _process_world_strategy(state: Dictionary, data: Dictionary) -> void:
	var turn := int(state.get("turn", 1))
	var difficulty := str(state.get("difficulty", "normal"))
	var player_id := str(state.get("player_id", ""))
	var provinces: Array = state.get("provinces", [])
	var relations: Array = state.get("relations", [])
	var armies: Array = state.get("armies", [])
	var seed := int(state.get("ai_seed", 1936))
	var metrics: Dictionary = state.get("ai_metrics", {"wars_started":0,"provinces_captured":0,"alliances_formed":0,"turns_simulated":0})
	metrics["turns_simulated"] = int(metrics.get("turns_simulated", 0)) + 1
	var relation_by_id: Dictionary = {}
	for relation_value in relations:
		if typeof(relation_value) == TYPE_DICTIONARY:
			relation_by_id[str(relation_value.get("id", ""))] = relation_value
	var province_by_id: Dictionary = {}
	var owner_counts: Dictionary = {}
	var owner_power: Dictionary = {}
	var capital_by_owner: Dictionary = {}
	for province_value in provinces:
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var province_id := str(province.get("id", ""))
		var owner := str(province.get("owner", ""))
		province_by_id[province_id] = province
		if owner.is_empty():
			continue
		owner_counts[owner] = int(owner_counts.get(owner, 0)) + 1
		if bool(province.get("capital", false)):
			capital_by_owner[owner] = province_id
	# Ensure each AI country has a capital garrison. One defensive army remains behind at the capital.
	var army_counts: Dictionary = {}
	for army_value in armies:
		if typeof(army_value) == TYPE_DICTIONARY:
			var army: Dictionary = army_value
			var owner := str(army.get("owner", ""))
			army_counts[owner] = int(army_counts.get(owner, 0)) + 1
	for owner_value in owner_counts.keys():
		var owner := str(owner_value)
		if owner == player_id or not relation_by_id.has(owner) or int(army_counts.get(owner, 0)) > 0:
			continue
		var capital_id := str(capital_by_owner.get(owner, ""))
		if capital_id.is_empty():
			continue
		var relation: Dictionary = relation_by_id[owner]
		var new_id := int(state.get("next_army_id", 1))
		armies.append({"id":new_id,"unit_id":"infantry","name":"Армия обороны","owner":owner,"strength":clampf(62.0 + float(relation.get("power", 30.0)) * 0.2, 65.0, 90.0),"morale":62,"supplied":true,"location":capital_id,"destination":"","movement_progress":0})
		state["next_army_id"] = new_id + 1
		army_counts[owner] = 1
	# Derive actual military power from the field, not just the scenario's starting score.
	for army_value in armies:
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = army_value
		var owner := str(army.get("owner", ""))
		owner_power[owner] = float(owner_power.get(owner, 0.0)) + float(army.get("strength", 0.0)) * (0.65 + float(army.get("morale", 50)) / 200.0)
	# Discover real land borders from the generated map adjacency graph.
	var border_pairs: Dictionary = {}
	for province_value in provinces:
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var owner := str(province.get("owner", ""))
		for neighbor_value in province.get("neighbors", []):
			var neighbor_id := str(neighbor_value)
			if not province_by_id.has(neighbor_id):
				continue
			var other_owner := str(province_by_id[neighbor_id].get("owner", ""))
			if owner.is_empty() or other_owner.is_empty() or owner == other_owner:
				continue
			if owner != player_id and not relation_by_id.has(owner):
				continue
			if other_owner != player_id and not relation_by_id.has(other_owner):
				continue
			var key := _pair_key(owner, other_owner)
			border_pairs[key] = {"a":(owner if owner < other_owner else other_owner),"b":(other_owner if owner < other_owner else owner)}
	var ai_pairs: Array = state.get("ai_diplomacy", [])
	var pair_indices: Dictionary = {}
	for index in range(ai_pairs.size()):
		if typeof(ai_pairs[index]) == TYPE_DICTIONARY:
			pair_indices[_pair_key(str(ai_pairs[index].get("a", "")), str(ai_pairs[index].get("b", "")))] = index
	for key_value in border_pairs.keys():
		var key := str(key_value)
		if pair_indices.has(key):
			continue
		var border: Dictionary = border_pairs[key]
		var a := str(border["a"])
		var b := str(border["b"])
		var trust := 48
		if a == player_id or b == player_id:
			var other := b if a == player_id else a
			trust = int(relation_by_id.get(other, {}).get("trust", 48))
		ai_pairs.append({"a":a,"b":b,"status":"peace","trust":trust,"tension":0,"trade":false,"non_aggression":false,"alliance":false,"war_started_turn":0,"war_score":0})
		pair_indices[key] = ai_pairs.size() - 1
	# Keep the player-facing relation state and the AI bilateral treaty record in sync.
	for pair_index in range(ai_pairs.size()):
		if typeof(ai_pairs[pair_index]) != TYPE_DICTIONARY:
			continue
		var pair: Dictionary = ai_pairs[pair_index]
		var a := str(pair.get("a", ""))
		var b := str(pair.get("b", ""))
		if a != player_id and b != player_id:
			continue
		var other := b if a == player_id else a
		if not relation_by_id.has(other):
			continue
		var relation: Dictionary = relation_by_id[other]
		if bool(relation.get("guaranteed", false)):
			pair["guaranteed"] = true
			pair["guarantee_from"] = player_id
		var player_grace_active := turn < int(state.get("ai_player_grace_until", 18))
		if player_grace_active and str(relation.get("war_initiated_by", "ai")) != "player":
			pair["status"] = "peace"
			pair["war_score"] = 0
			pair["truce_until"] = int(state.get("ai_player_grace_until", 18))
			relation["status"] = "peace"
		elif str(relation.get("status", "peace")) == "war" and str(pair.get("status", "peace")) != "war":
			pair["status"] = "war"
			pair["war_started_turn"] = int(relation.get("war_started_turn", turn))
		elif str(relation.get("status", "peace")) == "alliance" and str(pair.get("status", "peace")) == "peace":
			pair["status"] = "alliance"
			pair["alliance"] = true
		elif str(relation.get("status", "peace")) == "vassal":
			pair["status"] = "vassal"
			pair["vassal_of"] = player_id
			pair["war_score"] = 0
		elif str(pair.get("status", "peace")) == "vassal" and str(relation.get("status", "peace")) == "peace":
			pair["status"] = "peace"
			pair.erase("vassal_of")
		elif str(pair.get("status", "peace")) == "war" and str(relation.get("status", "peace")) == "peace":
			pair["status"] = "peace"
			pair["war_score"] = 0
			pair["truce_until"] = turn + 8
		ai_pairs[pair_index] = pair
		relation_by_id[other] = relation
	# Economic, diplomatic and military decisions are made once per country each turn.
	var active_wars: Dictionary = {}
	for pair_value in ai_pairs:
		if typeof(pair_value) == TYPE_DICTIONARY and str(pair_value.get("status", "peace")) == "war":
			active_wars[str(pair_value.get("a", ""))] = int(active_wars.get(str(pair_value.get("a", "")), 0)) + 1
			active_wars[str(pair_value.get("b", ""))] = int(active_wars.get(str(pair_value.get("b", "")), 0)) + 1
	var wars_started_this_turn := 0
	for pair_index in range(ai_pairs.size()):
		if typeof(ai_pairs[pair_index]) != TYPE_DICTIONARY:
			continue
		var pair: Dictionary = ai_pairs[pair_index]
		var a := str(pair.get("a", ""))
		var b := str(pair.get("b", ""))
		var status := str(pair.get("status", "peace"))
		var trust := int(pair.get("trust", 48))
		var tension := int(pair.get("tension", 0))
		var a_relation: Dictionary = relation_by_id.get(a, {})
		var b_relation: Dictionary = relation_by_id.get(b, {})
		var a_personality := str(a_relation.get("personality", "cautious"))
		var b_personality := str(b_relation.get("personality", "cautious"))
		var a_power := (float(state.get("military_power", 45.0)) if a == player_id else float(a_relation.get("power", 35.0))) + float(owner_power.get(a, 0.0)) * 0.12 + _allied_power(ai_pairs, a, relation_by_id, owner_power)
		var b_power := (float(state.get("military_power", 45.0)) if b == player_id else float(b_relation.get("power", 35.0))) + float(owner_power.get(b, 0.0)) * 0.12 + _allied_power(ai_pairs, b, relation_by_id, owner_power)
		var a_threat := float(active_wars.get(a, 0))
		var b_threat := float(active_wars.get(b, 0))
		if status == "war":
			var age := turn - int(pair.get("war_started_turn", turn))
			var occupied_by_a := _occupied_count_for(provinces, a, b)
			var occupied_by_b := _occupied_count_for(provinces, b, a)
			if age >= 5 and (occupied_by_a > 0 or occupied_by_b > 0 or age >= 9):
				var transferred := 0
				var winner := a if occupied_by_a > occupied_by_b else b
				var loser := b if winner == a else a
				var loser_count := int(owner_counts.get(loser, 0))
				for province_index in range(provinces.size()):
					if transferred >= 2 or loser_count <= 1:
						break
					if typeof(provinces[province_index]) != TYPE_DICTIONARY:
						continue
					var occupied: Dictionary = provinces[province_index]
					if str(occupied.get("owner", "")) == loser and str(occupied.get("occupied_by", "")) == winner:
						occupied["owner"] = winner
						occupied["province_of"] = winner
						occupied["occupied_by"] = ""
						provinces[province_index] = occupied
						transferred += 1
						loser_count -= 1
						owner_counts[winner] = int(owner_counts.get(winner, 0)) + 1
						owner_counts[loser] = loser_count
				# Release any occupied territory not included in the limited peace settlement.
				for province_index in range(provinces.size()):
					if typeof(provinces[province_index]) != TYPE_DICTIONARY:
						continue
					var occupied: Dictionary = provinces[province_index]
					if (str(occupied.get("owner", "")) == a or str(occupied.get("owner", "")) == b) and (str(occupied.get("occupied_by", "")) == a or str(occupied.get("occupied_by", "")) == b):
						occupied["occupied_by"] = ""
						provinces[province_index] = occupied
				pair["status"] = "alliance" if bool(pair.get("war_alliance", false)) else "peace"
				pair["alliance"] = bool(pair.get("war_alliance", false))
				pair.erase("war_alliance")
				pair.erase("war_guarantee")
				pair.erase("war_initiated_by")
				pair["war_score"] = 0
				pair["trust"] = maxi(0, trust - 8)
				pair["truce_until"] = turn + 8
				active_wars[a] = maxi(0, int(active_wars.get(a, 1)) - 1)
				active_wars[b] = maxi(0, int(active_wars.get(b, 1)) - 1)
				metrics["provinces_captured"] = int(metrics.get("provinces_captured", 0)) + transferred
				_add_ai_news(state, "Мирный договор", "%s и %s завершили войну. Передано провинций: %d." % [_country_name(a_relation, a), _country_name(b_relation, b), transferred])
			else:
				pair["war_score"] = int(pair.get("war_score", 0)) + int(occupied_by_a - occupied_by_b)
				pair["tension"] = mini(100, tension + 1)
			ai_pairs[pair_index] = pair
			continue
		# A country never opens a new front while already fighting; a defender may face two fronts at most.
		var a_is_player := a == player_id
		var b_is_player := b == player_id
		var truce_active := turn < int(pair.get("truce_until", 0))
		var border_threat := int(owner_counts.get(a, 0)) > 0 and int(owner_counts.get(b, 0)) > 0
		var common_threat := a_threat > 0.0 or b_threat > 0.0
		var aggressive_rivalry := a_personality == "aggressor" or b_personality == "aggressor"
		if bool(pair.get("trade", false)):
			trust = mini(100, trust + 2)
		elif aggressive_rivalry:
			# Aggressive border rivals do not drift into automatic pacts just by waiting.
			trust = maxi(0, trust - 1)
		else:
			trust = mini(100, trust + 1)
		if not truce_active and border_threat:
			if a_personality == "trader" or b_personality == "trader":
				if not bool(pair.get("trade", false)) and trust >= 52 and _seeded_roll(a, turn, "trade:" + b, seed) < (18 if a_personality == "trader" or b_personality == "trader" else 5):
					pair["trade"] = true
					trust = mini(100, trust + 4)
			if trust >= 65 and not bool(pair.get("non_aggression", false)) and _seeded_roll(a, turn, "pact:" + b, seed) < 8:
				pair["non_aggression"] = true
				trust = mini(100, trust + 3)
			if trust >= 76 and common_threat and not bool(pair.get("alliance", false)) and _seeded_roll(a, turn, "alliance:" + b, seed) < (12 if difficulty == "hard" else 8):
				pair["alliance"] = true
				pair["status"] = "alliance"
				metrics["alliances_formed"] = int(metrics.get("alliances_formed", 0)) + 1
				_add_ai_news(state, "Военный союз", "%s и %s заключили оборонительный союз." % [_country_name(a_relation, a), _country_name(b_relation, b)])
			if trust >= 70 and not bool(pair.get("guaranteed", false)) and (a_threat > 1.15 or b_threat > 1.15) and _seeded_roll(a, turn, "guarantee:" + b, seed) < 5:
				pair["guaranteed"] = true
				pair["guarantee_from"] = b if a_threat > b_threat else a
				var guarantor_id := str(pair.get("guarantee_from", ""))
				var protected_id := a if guarantor_id == b else b
				_add_ai_news(state, "Гарантия независимости", "%s гарантирует независимость государства %s." % [_country_name(relation_by_id.get(guarantor_id, {}), guarantor_id), _country_name(relation_by_id.get(protected_id, {}), protected_id)])
			if trust >= 80 and not bool(pair.get("military_access", false)) and _seeded_roll(a, turn, "passage:" + b, seed) < 4:
				pair["military_access"] = true
			if a != player_id and b != player_id and str(pair.get("status", "peace")) == "peace" and trust >= 82 and not bool(pair.get("alliance", false)):
				var stronger_id := a if a_power >= b_power else b
				var weaker_id := b if stronger_id == a else a
				var stronger_power := maxf(a_power, b_power)
				var weaker_power := minf(a_power, b_power)
				if stronger_power >= weaker_power * 1.8 and _seeded_roll(stronger_id, turn, "vassal:" + weaker_id, seed) < 3:
					pair["status"] = "vassal"
					pair["vassal_of"] = stronger_id
					pair["vassal_tribute"] = maxf(0.5, weaker_power * 0.02)
					trust = maxi(0, trust - 5)
					pair["trust"] = trust
					_add_ai_news(state, "Система вассалитета", "%s установило протекторат над государством %s." % [_country_name(relation_by_id.get(stronger_id, {}), stronger_id), _country_name(relation_by_id.get(weaker_id, {}), weaker_id)])
			# AI vassals pay a modest monthly tribute to their overlord.
			if str(pair.get("status", "peace")) == "vassal":
				var overlord_id := str(pair.get("vassal_of", ""))
				var vassal_id := b if overlord_id == a else a
				var overlord_relation: Dictionary = relation_by_id.get(overlord_id, {})
				var vassal_relation: Dictionary = relation_by_id.get(vassal_id, {})
				if not overlord_relation.is_empty() and not vassal_relation.is_empty():
					var tribute := minf(float(pair.get("vassal_tribute", 0.5)), float(vassal_relation.get("ai_treasury", 0.0)))
					vassal_relation["ai_treasury"] = maxf(0.0, float(vassal_relation.get("ai_treasury", 0.0)) - tribute)
					overlord_relation["ai_treasury"] = minf(500.0, float(overlord_relation.get("ai_treasury", 0.0)) + tribute)
					relation_by_id[vassal_id] = vassal_relation
					relation_by_id[overlord_id] = overlord_relation
			# Aggressive states seek limited wars only when they have a local advantage.
			var attacker := ""
			var defender := ""
			var attacker_personality := ""
			if a_personality == "aggressor":
				attacker = a
				defender = b
				attacker_personality = a_personality
			elif b_personality == "aggressor":
				attacker = b
				defender = a
				attacker_personality = b_personality
			elif difficulty == "hard" and (a_personality == "cautious" or b_personality == "cautious") and common_threat and trust < 22:
				attacker = a if a_power > b_power else b
				defender = b if attacker == a else a
				attacker_personality = "cautious"
			if not attacker.is_empty() and not truce_active and str(pair.get("status", "peace")) != "vassal" and not bool(pair.get("alliance", false)) and not bool(pair.get("non_aggression", false)):
				var attacker_relation: Dictionary = relation_by_id.get(attacker, {})
				var defender_relation: Dictionary = relation_by_id.get(defender, {})
				var attacker_power := a_power if attacker == a else b_power
				var defender_power := b_power if attacker == a else a_power
				var attacker_wars := int(active_wars.get(attacker, 0))
				var defender_wars := int(active_wars.get(defender, 0))
				var difficulty_gate := 1.15 if difficulty == "easy" else (0.72 if difficulty == "hard" else 0.88)
				var personality_gate := 0.0 if attacker_personality == "aggressor" else 0.12
				var power_advantage := attacker_power / maxf(1.0, defender_power)
				var can_start := attacker_wars == 0 and defender_wars < 2 and power_advantage >= difficulty_gate + personality_gate
				if attacker == player_id:
					can_start = false
				if attacker_relation.is_empty():
					can_start = false
				if defender == player_id:
					defender_relation = {"name":str(state.get("player_name", player_id))}
					if turn < 18:
						can_start = false
				elif defender_relation.is_empty():
					can_start = false
				if can_start and wars_started_this_turn < 1 and turn % 3 == 0:
					var chance := 9 if difficulty == "hard" else (3 if difficulty == "normal" else 1)
					if attacker_personality == "aggressor":
						chance += 6
					if trust < 35:
						chance += 3
					if common_threat:
						chance += 2
					if _seeded_roll(attacker, turn, "declare:" + defender, seed) < chance:
						pair["status"] = "war"
						pair["alliance"] = false
						pair["war_started_turn"] = turn
						pair["war_score"] = 0
						pair["war_goal"] = {"type":"limited_conquest","province_id":""}
						pair["trust"] = maxi(0, trust - 28)
						active_wars[attacker] = attacker_wars + 1
						active_wars[defender] = defender_wars + 1
						metrics["wars_started"] = int(metrics.get("wars_started", 0)) + 1
						wars_started_this_turn += 1
						_join_allied_wars(ai_pairs, attacker, defender, turn, player_id)
						_add_ai_news(state, "Началась война", "%s объявило войну государству %s." % [_country_name(attacker_relation, attacker), _country_name(defender_relation, defender)])
						if defender == player_id and relation_by_id.has(attacker):
							var player_relation: Dictionary = relation_by_id[attacker]
							player_relation["status"] = "war"
							player_relation["war_initiated_by"] = "ai"
							player_relation["war_started_turn"] = turn
							player_relation["war_goal"] = pair.get("war_goal", {"type":"limited_conquest","province_id":""})
							player_relation["trust"] = maxi(0, int(player_relation.get("trust", 50)) - 25)
							relation_by_id[attacker] = player_relation
						elif defender != player_id:
							var protected_relation: Dictionary = relation_by_id.get(defender, {})
							if bool(protected_relation.get("guaranteed", false)) and str(protected_relation.get("guarantee_from", player_id)) == player_id:
								var guarantor_relation: Dictionary = relation_by_id.get(attacker, {})
								if not guarantor_relation.is_empty():
									guarantor_relation["status"] = "war"
									guarantor_relation["war_initiated_by"] = "guarantee"
									guarantor_relation["war_started_turn"] = turn
									guarantor_relation["war_goal"] = {"type":"guarantee_independence","province_id":""}
									relation_by_id[attacker] = guarantor_relation
								var guarantee_pair_found := false
								for guarantee_pair_index in range(ai_pairs.size()):
									if typeof(ai_pairs[guarantee_pair_index]) != TYPE_DICTIONARY:
										continue
									var guarantee_pair: Dictionary = ai_pairs[guarantee_pair_index]
									if _pair_key(str(guarantee_pair.get("a", "")), str(guarantee_pair.get("b", ""))) == _pair_key(player_id, attacker):
										guarantee_pair["status"] = "war"
										guarantee_pair["war_started_turn"] = turn
										guarantee_pair["war_initiated_by"] = "guarantee"
										ai_pairs[guarantee_pair_index] = guarantee_pair
										guarantee_pair_found = true
										break
								if not guarantee_pair_found:
									var guarantee_a := player_id if player_id < attacker else attacker
									var guarantee_b := attacker if player_id < attacker else player_id
									ai_pairs.append({"a":guarantee_a,"b":guarantee_b,"status":"war","trust":35,"tension":65,"trade":false,"non_aggression":false,"alliance":false,"war_started_turn":turn,"war_score":0,"war_initiated_by":"guarantee"})
								active_wars[player_id] = int(active_wars.get(player_id, 0)) + 1
								active_wars[attacker] = int(active_wars.get(attacker, 0)) + 1
								_add_ai_news(state, "Гарантия независимости активирована", "Государство %s вступило в войну, защищая независимость %s." % [str(state.get("player_name", player_id)), str(protected_relation.get("name", defender))])
			pair["trust"] = trust
			pair["tension"] = tension
		ai_pairs[pair_index] = pair
	# Commit pair records and player-facing diplomacy updates.
	for relation_index in range(relations.size()):
		if typeof(relations[relation_index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[relation_index]
		var nation_id := str(relation.get("id", ""))
		relation = relation_by_id.get(nation_id, relation)
		for pair_value in ai_pairs:
			if typeof(pair_value) != TYPE_DICTIONARY:
				continue
			var pair: Dictionary = pair_value
			if str(pair.get("a", "")) != player_id and str(pair.get("b", "")) != player_id:
				continue
			var other := str(pair.get("b", "")) if str(pair.get("a", "")) == player_id else str(pair.get("a", ""))
			if other != nation_id:
				continue
			if str(pair.get("status", "peace")) == "war" and str(relation.get("status", "peace")) != "war":
				relation["status"] = "war"
				relation["war_started_turn"] = int(pair.get("war_started_turn", turn))
				relation["war_initiated_by"] = str(pair.get("war_initiated_by", "ai"))
				if str(pair.get("war_initiated_by", "")) == "guarantee":
					relation["war_goal"] = {"type":"guarantee_independence","province_id":""}
			elif str(pair.get("status", "peace")) == "alliance":
				relation["status"] = "alliance"
			elif str(pair.get("status", "peace")) == "peace" and str(relation.get("status", "peace")) == "war" and int(pair.get("truce_until", 0)) > turn:
				relation["status"] = "peace"
			relation["trust"] = int(pair.get("trust", relation.get("trust", 50)))
			relation["trade"] = bool(pair.get("trade", relation.get("trade", false)))
			relation["non_aggression"] = bool(pair.get("non_aggression", relation.get("non_aggression", false)))
			relation["alliance"] = bool(pair.get("alliance", relation.get("alliance", false)))
			var pair_guarantor := str(pair.get("guarantee_from", ""))
			if bool(pair.get("guaranteed", false)) and pair_guarantor == player_id:
				relation["guaranteed"] = true
				relation["guarantee_from"] = player_id
				relation.erase("guaranteed_by")
			elif bool(pair.get("guaranteed", false)) and pair_guarantor == other:
				relation["guaranteed_by"] = other
			relation["military_access"] = bool(pair.get("military_access", relation.get("military_access", false)))
			break
		# AI construction queue: economy chooses food, industry or border defense according to conditions.
		var treasury := float(relation.get("ai_treasury", 0.0))
		var queue_value: Variant = relation.get("ai_build_queue", {})
		var queue: Dictionary = queue_value if typeof(queue_value) == TYPE_DICTIONARY else {}
		if not queue.is_empty():
			queue["months_remaining"] = maxi(0, int(queue.get("months_remaining", 1)) - 1)
			if int(queue["months_remaining"]) == 0:
				_apply_ai_building(provinces, str(queue.get("province_id", "")), str(queue.get("building_id", "")))
				relation["ai_last_construction"] = str(queue.get("building_id", ""))
				queue = {}
		elif treasury >= 58.0 and int(owner_counts.get(nation_id, 0)) > 0:
			var building_id := "factory"
			if float(relation.get("ai_food", 25.0)) < 16.0:
				building_id = "farm"
			elif str(relation.get("status", "peace")) == "war":
				building_id = "fortification"
			elif str(relation.get("personality", "cautious")) == "trader" and _best_build_province(provinces, nation_id, "port").is_empty():
				building_id = "market"
			elif str(relation.get("personality", "cautious")) == "trader":
				building_id = "port"
			elif int(relation.get("ai_armies", 0)) >= 2 and treasury >= 85.0:
				building_id = "barracks"
			var build_province := _best_build_province(provinces, nation_id, building_id)
			var gold_cost := 24.0 if building_id == "farm" or building_id == "barracks" else (38.0 if building_id == "port" else (34.0 if building_id == "factory" else 28.0))
			var build_reserve := 42.0 if difficulty == "hard" else (65.0 if difficulty == "easy" else 20.0)
			if not build_province.is_empty() and treasury >= gold_cost + build_reserve:
				treasury -= gold_cost
				queue = {"building_id":building_id,"province_id":str(build_province.get("id", "")),"months_remaining":2}
				relation["ai_last_action"] = "Начато строительство: " + building_id
		relation["ai_build_queue"] = queue
		relation["ai_treasury"] = treasury
		relations[relation_index] = relation
	# AI war armies pick the best adjacent front, leaving one capital guard in place.
	var capital_guard_reserved: Dictionary = {}
	for army_index in range(armies.size()):
		if typeof(armies[army_index]) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = armies[army_index]
		var owner := str(army.get("owner", ""))
		if owner.is_empty() or owner == player_id or not str(army.get("destination", "")).is_empty():
			continue
		var war_targets: Array[String] = _war_opponents(ai_pairs, owner)
		if war_targets.is_empty():
			continue
		var current := str(army.get("location", ""))
		var current_province: Dictionary = province_by_id.get(current, {})
		if current_province.is_empty():
			continue
		var capital_id := str(capital_by_owner.get(owner, ""))
		if current == capital_id and not capital_guard_reserved.has(owner):
			capital_guard_reserved[owner] = true
			continue
		var best_target := ""
		var best_step := ""
		var best_score := -INF
		for target_value in provinces:
			if typeof(target_value) != TYPE_DICTIONARY:
				continue
			var target: Dictionary = target_value
			var target_id := str(target.get("id", ""))
			if not war_targets.has(str(target.get("owner", ""))):
				continue
			var next_step := _next_step_to_front(province_by_id, current, target_id, owner)
			if next_step.is_empty():
				continue
			var enemy_owner := str(target.get("owner", ""))
			var enemy_strength := float(owner_power.get(enemy_owner, 0.0))
			var our_strength := float(owner_power.get(owner, 0.0))
			var score := float(target.get("population", 1.0)) * 1.5 + float(target.get("gold", 1.0)) * 2.0
			score += 24.0 if bool(target.get("capital", false)) else 0.0
			score += 4.0 if str(target.get("resource", "none")) != "none" else 0.0
			score += 6.0 if enemy_strength <= our_strength else -10.0
			score -= float(_path_distance(province_by_id, current, target_id, owner)) * 1.4
			score += float(_seeded_roll(owner, turn, "front:" + target_id, seed)) * 0.001
			if score > best_score:
				best_score = score
				best_target = target_id
				best_step = next_step
		if not best_step.is_empty():
			army["destination"] = best_step
			army["movement_progress"] = 0
			armies[army_index] = army
	# Recruit reserves for active wars, but cap the army count to prevent runaway mobilization.
	for relation_index in range(relations.size()):
		if typeof(relations[relation_index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[relation_index]
		var nation_id := str(relation.get("id", ""))
		var enemies := _war_opponents(ai_pairs, nation_id)
		if enemies.is_empty():
			relations[relation_index] = relation
			continue
		var count := 0
		var capital_id := str(capital_by_owner.get(nation_id, ""))
		for army_value in armies:
			if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", "")) == nation_id:
				count += 1
		var difficulty_army_limit := 3 if difficulty == "easy" else (6 if difficulty == "hard" else 5)
		var max_armies := mini(difficulty_army_limit, maxi(1, int(owner_counts.get(nation_id, 1)) / 2))
		var treasury := float(relation.get("ai_treasury", 0.0))
		var ai_reserve_manpower := float(relation.get("ai_manpower", maxf(10.0, float(relation.get("ai_owned_provinces", 1)) * 3.0)))
		if count < max_armies and treasury >= 42.0 and ai_reserve_manpower >= 2.0 and not capital_id.is_empty():
			var new_id := int(state.get("next_army_id", 1))
			armies.append({"id":new_id,"unit_id":"infantry","name":"Резервная армия","owner":nation_id,"strength":clampf(58.0 + float(relation.get("power", 30.0)) * 0.25, 65.0, 90.0),"morale":65,"supplied":true,"location":capital_id,"destination":"","movement_progress":0})
			state["next_army_id"] = new_id + 1
			relation["ai_treasury"] = treasury - 24.0
			relation["ai_manpower"] = ai_reserve_manpower - 2.0
			relation["ai_last_action"] = "Сформирован военный резерв"
		relations[relation_index] = relation
	state["relations"] = relations
	state["ai_diplomacy"] = ai_pairs
	state["provinces"] = provinces
	state["armies"] = armies
	state["army_count"] = armies.size()
	state["ai_metrics"] = metrics
	var log: Array = state.get("ai_log", [])
	if turn % 12 == 0:
		log.push_front({"turn":turn,"wars":_count_ai_wars(ai_pairs),"controlled_countries":owner_counts.size(),"alliances":int(metrics.get("alliances_formed", 0)),"captures":int(metrics.get("provinces_captured", 0))})
		while log.size() > 20:
			log.pop_back()
	state["ai_log"] = log

static func _next_step_to_front(provinces: Dictionary, start: String, target: String, owner: String) -> String:
	if start == target:
		return ""
	var queue: Array[String] = [start]
	var previous: Dictionary = {start:""}
	while not queue.is_empty():
		var current: String = queue.pop_front()
		var province: Dictionary = provinces.get(current, {})
		for neighbor_value in province.get("neighbors", []):
			var neighbor_id := str(neighbor_value)
			if previous.has(neighbor_id) or not provinces.has(neighbor_id):
				continue
			var neighbor: Dictionary = provinces[neighbor_id]
			if neighbor_id != target and str(neighbor.get("owner", "")) != owner:
				continue
			previous[neighbor_id] = current
			if neighbor_id == target:
				var step := target
				while str(previous.get(step, "")) != start and not str(previous.get(step, "")).is_empty():
					step = str(previous[step])
				return step
			queue.append(neighbor_id)
	return ""

static func _path_distance(provinces: Dictionary, start: String, target: String, owner: String) -> int:
	if start == target:
		return 0
	var queue: Array[String] = [start]
	var distance: Dictionary = {start:0}
	while not queue.is_empty():
		var current: String = queue.pop_front()
		var province: Dictionary = provinces.get(current, {})
		for neighbor_value in province.get("neighbors", []):
			var neighbor_id := str(neighbor_value)
			if distance.has(neighbor_id) or not provinces.has(neighbor_id):
				continue
			var neighbor: Dictionary = provinces[neighbor_id]
			if neighbor_id != target and str(neighbor.get("owner", "")) != owner:
				continue
			distance[neighbor_id] = int(distance[current]) + 1
			if neighbor_id == target:
				return int(distance[neighbor_id])
			queue.append(neighbor_id)
	return 999

static func _allied_power(pairs: Array, owner: String, relations: Dictionary, army_power: Dictionary) -> float:
	var total := 0.0
	for pair_value in pairs:
		if typeof(pair_value) != TYPE_DICTIONARY:
			continue
		var pair: Dictionary = pair_value
		var pair_status := str(pair.get("status", "peace"))
		if pair_status != "alliance" and not (pair_status == "vassal" and str(pair.get("vassal_of", "")) == owner):
			continue
		var ally := str(pair.get("b", "")) if str(pair.get("a", "")) == owner else (str(pair.get("a", "")) if str(pair.get("b", "")) == owner else "")
		if ally.is_empty():
			continue
		var relation: Dictionary = relations.get(ally, {})
		total += float(relation.get("power", 20.0)) * 0.45 + float(army_power.get(ally, 0.0)) * 0.08
	return total

static func _join_allied_wars(pairs: Array, attacker: String, defender: String, turn: int, player_id: String) -> void:
	var attacker_allies: Array[String] = []
	var defender_allies: Array[String] = []
	for pair_value in pairs:
		if typeof(pair_value) != TYPE_DICTIONARY:
			continue
		var pair: Dictionary = pair_value
		var pair_status := str(pair.get("status", "peace"))
		var pair_a := str(pair.get("a", ""))
		var pair_b := str(pair.get("b", ""))
		if pair_status == "alliance":
			if pair_a == attacker:
				attacker_allies.append(pair_b)
			elif pair_b == attacker:
				attacker_allies.append(pair_a)
			if pair_a == defender:
				defender_allies.append(pair_b)
			elif pair_b == defender:
				defender_allies.append(pair_a)
		elif pair_status == "vassal":
			var overlord := str(pair.get("vassal_of", ""))
			var subordinate := pair_b if overlord == pair_a else pair_a
			if overlord == attacker:
				attacker_allies.append(subordinate)
			elif overlord == defender:
				defender_allies.append(subordinate)
		elif bool(pair.get("guaranteed", false)):
			var guarantor := str(pair.get("guarantee_from", ""))
			var protected := pair_a if guarantor == pair_b else pair_b
			if protected == defender and not guarantor.is_empty() and guarantor != attacker:
				defender_allies.append(guarantor)
				var guarantee_pair_exists := false
				for candidate_value in pairs:
					if typeof(candidate_value) == TYPE_DICTIONARY and _pair_key(str(candidate_value.get("a", "")), str(candidate_value.get("b", ""))) == _pair_key(guarantor, attacker):
						guarantee_pair_exists = true
						break
				if not guarantee_pair_exists:
					var guarantee_a := guarantor if guarantor < attacker else attacker
					var guarantee_b := attacker if guarantor < attacker else guarantor
					pairs.append({"a":guarantee_a,"b":guarantee_b,"status":"peace","trust":35,"tension":65,"trade":false,"non_aggression":false,"alliance":false})
	for index in range(pairs.size()):
		if typeof(pairs[index]) != TYPE_DICTIONARY:
			continue
		var pair: Dictionary = pairs[index]
		if str(pair.get("status", "peace")) == "war":
			continue
		var a := str(pair.get("a", ""))
		var b := str(pair.get("b", ""))
		var joins_attacker := (attacker_allies.has(a) and b == defender) or (attacker_allies.has(b) and a == defender)
		var joins_defender := (defender_allies.has(a) and b == attacker) or (defender_allies.has(b) and a == attacker)
		if turn < 18 and (a == player_id or b == player_id) and not joins_defender:
			continue
		if joins_attacker or joins_defender:
			var was_alliance := str(pair.get("status", "peace")) == "alliance"
			pair["status"] = "war"
			pair["war_started_turn"] = turn
			pair["war_score"] = 0
			pair["war_alliance"] = was_alliance
			pair["war_side"] = "attacker" if joins_attacker else "defender"
			if joins_defender and not bool(pair.get("war_alliance", false)):
				pair["war_guarantee"] = true
				pair["war_initiated_by"] = "guarantee"
			pairs[index] = pair

static func _war_opponents(pairs: Array, owner: String) -> Array[String]:
	var result: Array[String] = []
	for pair_value in pairs:
		if typeof(pair_value) != TYPE_DICTIONARY:
			continue
		var pair: Dictionary = pair_value
		if str(pair.get("status", "peace")) != "war":
			continue
		if str(pair.get("a", "")) == owner:
			result.append(str(pair.get("b", "")))
		elif str(pair.get("b", "")) == owner:
			result.append(str(pair.get("a", "")))
	return result

static func _occupied_count_for(provinces: Array, occupier: String, defender: String) -> int:
	var count := 0
	for province_value in provinces:
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("occupied_by", "")) == occupier and str(province_value.get("owner", "")) == defender:
			count += 1
	return count

static func _count_ai_wars(pairs: Array) -> int:
	var count := 0
	for pair_value in pairs:
		if typeof(pair_value) == TYPE_DICTIONARY and str(pair_value.get("status", "peace")) == "war":
			count += 1
	return count

static func _pair_key(a: String, b: String) -> String:
	return (a if a < b else b) + "|" + (b if a < b else a)

static func _country_name(relation: Dictionary, fallback: String) -> String:
	return str(relation.get("name", fallback))

static func _find_province_in(provinces: Array, province_id: String) -> Dictionary:
	for province_value in provinces:
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == province_id:
			return province_value
	return {}

static func _best_build_province(provinces: Array, owner: String, building_id: String) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -INF
	for province_value in provinces:
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) != owner or str(province.get("occupied_by", "")) != "":
			continue
		var score := float(province.get("population", 1.0)) + float(province.get("gold", 1.0))
		if building_id == "port" and not bool(province.get("coastal", province.get("has_port_access", false))):
			continue
		if building_id == "fortification" and bool(province.get("capital", false)):
			score += 100.0
		elif building_id == "barracks" and bool(province.get("capital", false)):
			score += 60.0
		elif building_id == "factory":
			score += float(province.get("materials", 1.0)) * 2.0
		elif building_id == "farm":
			score += float(province.get("food", 1.0)) * 2.0
		elif building_id == "market":
			score += float(province.get("gold", 1.0)) * 1.5
		if score > best_score:
			best_score = score
			best = province
	return best

static func _apply_ai_building(provinces: Array, province_id: String, building_id: String) -> void:
	for index in range(provinces.size()):
		if typeof(provinces[index]) != TYPE_DICTIONARY or str(provinces[index].get("id", "")) != province_id:
			continue
		var province: Dictionary = provinces[index]
		var buildings: Array = province.get("buildings", [])
		buildings.append({"id":building_id,"name":building_id,"upkeep":0.45,"ai_built":true})
		province["buildings"] = buildings
		match building_id:
			"farm":
				province["food"] = float(province.get("food", 1.0)) + 1.0
			"factory":
				province["gold"] = float(province.get("gold", 1.0)) + 0.8
				province["materials"] = float(province.get("materials", 1.0)) + 0.6
			"fortification":
				province["fort_level"] = mini(5, int(province.get("fort_level", 0)) + 1)
			"port":
				province["gold"] = float(province.get("gold", 1.0)) + 1.0
				province["infrastructure"] = mini(100, int(province.get("infrastructure", 40)) + 8)
			"barracks":
				province["garrison"] = minf(150.0, float(province.get("garrison", 70.0)) + 15.0)
			"market":
				province["gold"] = float(province.get("gold", 1.0)) + 1.6
				province["trade_value"] = float(province.get("trade_value", 0.0)) + 0.8
		provinces[index] = province
		return

static func _add_ai_news(state: Dictionary, headline: String, body: String) -> void:
	var news: Array = state.get("world_news", [])
	news.push_front({"turn":int(state.get("turn", 1)),"year":int(state.get("year", 1936)),"month":int(state.get("month", 1)),"category":"world","headline":headline,"body":body})
	while news.size() > 60:
		news.pop_back()
	state["world_news"] = news

static func _seeded_roll(nation_id: String, turn: int, purpose: String, seed: int) -> int:
	var value := posmod(seed, 2147483647)
	var source := nation_id + ":" + str(turn) + ":" + purpose
	for index in range(source.length()):
		value = posmod(value * 31 + source.unicode_at(index), 2147483647)
	return posmod(value, 100)
