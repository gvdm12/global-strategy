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
		if ai_laws.has("public_education") or ai_laws.has("research_grants"):
			upkeep += 0.6
		if ai_laws.has("welfare") or ai_laws.has("public_health"):
			upkeep += 0.5
		if ai_laws.has("industrial_subsidies"):
			upkeep += 0.4
		treasury = clampf(treasury + income - upkeep, 0.0, 500.0)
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
			if occupied_count_for_peace > 0 or war_age >= 4:
				var requested_provinces: Array = peace_offer.get("province_ids", [])
				for province_index in range(provinces.size()):
					if typeof(provinces[province_index]) != TYPE_DICTIONARY:
						continue
					var peace_province: Dictionary = provinces[province_index]
					if str(peace_province.get("id", "")) in requested_provinces and str(peace_province.get("owner", "")) == nation_id and str(peace_province.get("occupied_by", "")) == player_id:
						peace_province["owner"] = player_id
						peace_province["occupied_by"] = ""
						provinces[province_index] = peace_province
				var player_resources: Dictionary = state.get("resources", {})
				player_resources["gold"] = float(player_resources.get("gold", 0.0)) + float(peace_offer.get("reparations", 0.0))
				state["resources"] = player_resources
				relation["status"] = "peace"
				relation["peace_offer"] = {}
				relation["trust"] = maxi(0, trust - 3)
				status = "peace"
				action = "Приняты условия мирного договора"
				var news: Array = state.get("world_news", [])
				news.push_front({"turn":turn,"year":year,"month":int(state.get("month", 1)),"category":"diplomacy","headline":"Мирный договор подписан","body":"Государство %s приняло предложенные условия мира." % str(relation.get("name", nation_id))})
				state["world_news"] = news
			elif turn - int(peace_offer.get("offered_turn", turn)) >= 3:
				relation["peace_offer"] = {}
				action = "Отклонено предложение о мире"
				var news: Array = state.get("world_news", [])
				news.push_front({"turn":turn,"year":year,"month":int(state.get("month", 1)),"category":"diplomacy","headline":"Мирные переговоры сорваны","body":"Государство %s отклонило предложение о мире." % str(relation.get("name", nation_id))})
				state["world_news"] = news
		if personality == "aggressor" and status == "peace":
			var earliest_year := int({"DEU":1939,"ITA":1940,"SOV":1939,"JPN":1937}.get(nation_id, 1936))
			var aggression := (power_ratio * 38.0 + float(100 - trust) * 0.42 + float(relation.get("tension", 0)) * 0.28) * (1.25 if str(state.get("difficulty", "normal")) == "hard" else (0.8 if str(state.get("difficulty", "normal")) == "easy" else 1.0))
			if year >= earliest_year and aggression >= 58.0 and _deterministic_roll(nation_id, turn, "war") < clampi(roundi(aggression - 48.0), 3, 18):
				relation["status"] = "war"
				relation["war_started_turn"] = turn
				relation["trust"] = maxi(0, trust - 35)
				status = "war"
				action = "Объявлена война"
			else:
				strategy = "military_buildup" if threat > 0.9 else "regional_pressure"
		elif personality == "trader":
			strategy = "economic_growth"
			industry = minf(100.0, industry + (0.6 if treasury > 15.0 else 0.1))
			science = minf(30.0, science + 0.08)
			if not bool(relation.get("trade", false)) and trust >= 42 and status == "peace" and _deterministic_roll(nation_id, turn, "trade") < 12:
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
			if treasury > 28.0 and not capital_id.is_empty() and nation_armies < maxi(2, owned_count):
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

	# Armies at war advance toward adjacent player provinces; peaceful AI never trespasses.
	for army_index in range(armies.size()):
		if typeof(armies[army_index]) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = armies[army_index]
		var owner := str(army.get("owner", ""))
		if owner.is_empty() or owner == player_id or not str(army.get("destination", "")).is_empty():
			continue
		var at_war := false
		for relation_value in relations:
			if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("id", "")) == owner and (str(relation_value.get("status", "peace")) == "war" or not str(relation_value.get("joined_war_target", "")).is_empty()):
				at_war = true
				break
		if not at_war:
			continue
		var current := str(army.get("location", ""))
		var war_target := player_id
		for relation_value in relations:
			if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("id", "")) == owner and not str(relation_value.get("joined_war_target", "")).is_empty():
				war_target = str(relation_value.get("joined_war_target", ""))
				break
		var candidates: Array = []
		for next_id in Military4X.ADJACENCY.get(current, []):
			for province_value in provinces:
				if typeof(province_value) != TYPE_DICTIONARY:
					continue
				var province: Dictionary = province_value
				if str(province.get("id", "")) == str(next_id) and str(province.get("owner", "")) == war_target:
					candidates.append(str(next_id))
					break
		if not candidates.is_empty():
			candidates.sort()
			army["destination"] = str(candidates[0])
			army["movement_progress"] = 0
			armies[army_index] = army
	state["armies"] = armies

static func _deterministic_roll(nation_id: String, turn: int, purpose: String) -> int:
	return posmod(absi(hash(nation_id + ":" + str(turn) + ":" + purpose)), 100)
