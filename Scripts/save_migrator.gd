extends RefCounted
class_name SaveMigrator

const CURRENT_VERSION := 4

const LEGACY_KEYS := [
	"country_profile", "country_profiles", "country_state",
	"armies", "next_army_id", "conflicts",
	"president_name", "government_name", "political_course",
	"trade_bonus", "policy_expense_modifier",
	"buildings", "city_buildings", "world_states",
	"head_of_state_title", "head_of_government_name",
	"head_of_government_title", "region_states", "region_country_id",
	"event_log"
]

static func migrate(source: Dictionary) -> Dictionary:
	var payload := source.duplicate(true)
	var version := int(payload.get("version", 1))
	var campaign_value = payload.get("campaign_state", {})
	var campaign: Dictionary = campaign_value.duplicate(true) if typeof(campaign_value) == TYPE_DICTIONARY else {}

	# v1/v2 stored the 4X campaign under campaign_4x; v3 stored it directly
	# but kept the old GameState model beside it. Fold both into one root.
	if campaign.is_empty():
		var old_campaign = payload.get("campaign_4x", {})
		if typeof(old_campaign) == TYPE_DICTIONARY:
			var old_state = old_campaign.get("state", old_campaign)
			if typeof(old_state) == TYPE_DICTIONARY:
				campaign = old_state.duplicate(true)

	var had_4x_campaign := not campaign.is_empty()
	var legacy_value = campaign.get("legacy", {})
	var legacy: Dictionary = legacy_value.duplicate(true) if typeof(legacy_value) == TYPE_DICTIONARY else {}
	for key in LEGACY_KEYS:
		if payload.has(key) and not legacy.has(key):
			legacy[key] = payload[key].duplicate(true) if payload[key] is Dictionary or payload[key] is Array else payload[key]
	# The former relation and construction models remain namespaced inside the
	# same campaign root; they must not overwrite the 4X relation/queue arrays.
	if payload.has("relations") and not legacy.has("legacy_relations"):
		legacy["legacy_relations"] = payload["relations"].duplicate(true)
	if payload.has("construction_queue") and not legacy.has("construction_queue"):
		legacy["construction_queue"] = payload["construction_queue"].duplicate(true)
	if payload.has("completed_research") and not campaign.has("completed_technologies"):
		campaign["completed_technologies"] = payload["completed_research"].duplicate(true)
	if payload.has("active_research") and not campaign.has("active_technology"):
		campaign["active_technology"] = str(payload["active_research"])
	if payload.has("research_progress") and not campaign.has("research_progress"):
		campaign["research_progress"] = float(payload["research_progress"])

	var saved_country_value = payload.get("country_state", {})
	var saved_country: Dictionary = saved_country_value if typeof(saved_country_value) == TYPE_DICTIONARY else {}
	if not saved_country.is_empty():
		var country_value = campaign.get("country", {})
		var country: Dictionary = country_value.duplicate(true) if typeof(country_value) == TYPE_DICTIONARY else {}
		for key in ["area_km2", "gdp_usd", "gdp_year", "unemployment_percent", "stability", "development", "industry", "agriculture", "infrastructure", "resources"]:
			if saved_country.has(key) and not country.has(key):
				country[key] = saved_country[key]
		campaign["country"] = country
		if not campaign.has("player_id"):
			campaign["player_id"] = str(saved_country.get("id", ""))
		if not campaign.has("player_name"):
			campaign["player_name"] = str(saved_country.get("name", ""))
		if not campaign.has("population"):
			campaign["population"] = float(saved_country.get("population", 0.0)) / 1000000.0
		var resources_value = campaign.get("resources", {})
		var resources: Dictionary = resources_value.duplicate(true) if typeof(resources_value) == TYPE_DICTIONARY else {}
		if not resources.has("gold"):
			resources["gold"] = maxf(0.0, float(saved_country.get("treasury", 120.0)))
		campaign["resources"] = resources

	# Rebuild completed buildings and pending projects on the canonical province
	# records. Old city/region collections are consumed after mapping.
	var profile_value = legacy.get("country_profile", {})
	var profile: Dictionary = profile_value if typeof(profile_value) == TYPE_DICTIONARY else {}
	var capital_name := str(profile.get("capital", ""))
	var player_id_for_buildings := str(campaign.get("player_id", ""))
	var province_list: Array = campaign.get("provinces", [])
	var legacy_buildings: Array = legacy.get("buildings", [])
	var legacy_city_buildings: Dictionary = legacy.get("city_buildings", {})
	var unmapped_buildings: Array = []
	for city_name_value in legacy_city_buildings.keys():
		var city_name := str(city_name_value)
		for building_value in legacy_city_buildings[city_name_value]:
			if typeof(building_value) == TYPE_DICTIONARY:
				var city_building: Dictionary = building_value.duplicate(true)
				city_building["city"] = city_name
				legacy_buildings.append(city_building)
	var legacy_regions_value = legacy.get("region_states", {})
	if typeof(legacy_regions_value) == TYPE_DICTIONARY:
		for region_value in legacy_regions_value.values():
			if typeof(region_value) != TYPE_DICTIONARY:
				continue
			var region: Dictionary = region_value
			for building_value in region.get("buildings", []):
				if typeof(building_value) == TYPE_DICTIONARY:
					var region_building: Dictionary = building_value.duplicate(true)
					region_building["city"] = str(region.get("name", ""))
					legacy_buildings.append(region_building)
	for building_value in legacy_buildings:
		if typeof(building_value) != TYPE_DICTIONARY:
			continue
		var building: Dictionary = building_value
		var location_name := str(building.get("city", building.get("region", "")))
		var target_index := -1
		for index in range(province_list.size()):
			if typeof(province_list[index]) == TYPE_DICTIONARY and str(province_list[index].get("owner", "")) == player_id_for_buildings and str(province_list[index].get("name", "")) == location_name:
				target_index = index
				break
		if target_index < 0 and (location_name.is_empty() or location_name == capital_name):
			for index in range(province_list.size()):
				if typeof(province_list[index]) == TYPE_DICTIONARY and str(province_list[index].get("owner", "")) == player_id_for_buildings and bool(province_list[index].get("capital", false)):
					target_index = index
					break
		if target_index < 0:
			unmapped_buildings.append(building.duplicate(true))
			continue
		var province: Dictionary = province_list[target_index]
		var province_buildings: Array = province.get("buildings", [])
		var building_id := str(building.get("id", "road"))
		var building_name := str(building.get("name", "Постройка"))
		var already_present := false
		for existing_value in province_buildings:
			if typeof(existing_value) == TYPE_DICTIONARY and str(existing_value.get("id", "")) == building_id and str(existing_value.get("name", "")) == building_name:
				already_present = true
				break
		if not already_present:
			province_buildings.append({
				"id": building_id,
				"name": building_name,
				"upkeep": float(building.get("upkeep", 0.0))
			})
		province["buildings"] = province_buildings
		province_list[target_index] = province
	campaign["provinces"] = province_list
	if not unmapped_buildings.is_empty():
		legacy["unmapped_legacy_buildings"] = unmapped_buildings
	legacy.erase("buildings")
	legacy.erase("city_buildings")
	legacy.erase("country_state")

	var old_queue: Array = legacy.get("construction_queue", [])
	var canonical_queue: Array = campaign.get("construction_queue", [])
	var next_project_id := int(campaign.get("next_project_id", 1))
	var unmapped_projects: Array = []
	for project_value in old_queue:
		if typeof(project_value) != TYPE_DICTIONARY:
			continue
		var project: Dictionary = project_value
		var building_value = project.get("building", {})
		var building: Dictionary = building_value if typeof(building_value) == TYPE_DICTIONARY else {}
		var location_name := str(project.get("city", project.get("region", building.get("region", ""))))
		var target_id := ""
		for province_value in province_list:
			if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == player_id_for_buildings and str(province_value.get("name", "")) == location_name:
				target_id = str(province_value.get("id", ""))
				break
		if target_id.is_empty() and (location_name.is_empty() or location_name == capital_name):
			for province_value in province_list:
				if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == player_id_for_buildings and bool(province_value.get("capital", false)):
					target_id = str(province_value.get("id", ""))
					break
		var building_id := str(building.get("id", project.get("id", "road")))
		if building_id == "research":
			building_id = "research_center"
		if target_id.is_empty() or not ["farm","factory","road","railway","port","university","fortification","barracks","military_base","housing","school","hospital","power","research_center"].has(building_id):
			unmapped_projects.append(project.duplicate(true))
			continue
		canonical_queue.append({
			"id": next_project_id,
			"province_id": target_id,
			"building_id": building_id,
			"name": str(project.get("name", building.get("name", "Проект"))),
			"months_remaining": maxi(1, ceili(float(project.get("days_remaining", 30)) / 30.0)),
			"upkeep": float(building.get("upkeep", 0.0))
		})
		next_project_id += 1
	campaign["construction_queue"] = canonical_queue
	campaign["next_project_id"] = next_project_id
	if not unmapped_projects.is_empty():
		legacy["unmapped_legacy_projects"] = unmapped_projects
	legacy.erase("construction_queue")

	# Convert old city-army records into province armies. The former city
	# records are consumed, not kept as a second army collection.
	var old_armies: Array = legacy.get("armies", [])
	var canonical_armies: Array = campaign.get("armies", [])
	var player_id := str(campaign.get("player_id", ""))
	var provinces: Array = campaign.get("provinces", [])
	if canonical_armies.is_empty() and not old_armies.is_empty():
		var capital_id := ""
		for province_value in provinces:
			if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == player_id and bool(province_value.get("capital", false)):
				capital_id = str(province_value.get("id", ""))
				break
		var next_id := int(campaign.get("next_army_id", 1))
		for old_value in old_armies:
			if typeof(old_value) != TYPE_DICTIONARY or capital_id.is_empty():
				continue
			var old_army: Dictionary = old_value
			var location_id := capital_id
			for province_value in provinces:
				if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("name", "")) == str(old_army.get("location", "")) and str(province_value.get("owner", "")) == player_id:
					location_id = str(province_value.get("id", capital_id))
					break
			var soldiers := maxf(1000.0, float(old_army.get("soldiers", 1000)))
			canonical_armies.append({
				"id": int(old_army.get("id", next_id)),
				"unit_id": "infantry",
				"name": str(old_army.get("name", "Армия")),
				"owner": player_id,
				"strength": clampf(soldiers / 1000.0, 20.0, 100.0),
				"morale": clampi(int(old_army.get("morale", 70)), 0, 100),
				"supplied": true,
				"location": location_id,
				"destination": "",
				"movement_progress": 0
			})
			next_id = maxi(next_id, int(old_army.get("id", next_id)) + 1)
		campaign["armies"] = canonical_armies
		campaign["next_army_id"] = next_id
	legacy.erase("armies")
	legacy.erase("next_army_id")

	# Promote old conflict flags onto the single canonical diplomatic relation.
	var old_conflicts: Array = legacy.get("conflicts", [])
	var relations: Array = campaign.get("relations", [])
	for conflict_value in old_conflicts:
		if typeof(conflict_value) != TYPE_DICTIONARY or str(conflict_value.get("status", "")) != "active":
			continue
		var conflict: Dictionary = conflict_value
		for index in range(relations.size()):
			if typeof(relations[index]) != TYPE_DICTIONARY or str(relations[index].get("id", "")) != str(conflict.get("country_id", "")):
				continue
			var relation: Dictionary = relations[index]
			relation["status"] = "war"
			relation["war_score"] = roundi(float(conflict.get("score", 0.0)))
			relation["relation"] = int(relation.get("trust", relation.get("relation", 20)))
			relations[index] = relation
			break
	campaign["relations"] = relations
	legacy.erase("conflicts")

	# Legacy daily turns are converted to monthly strategic turns. A true
	# 4X save keeps its exact canonical clock.
	if had_4x_campaign:
		campaign["turn"] = maxi(1, int(campaign.get("turn", payload.get("current_turn", 1))))
		campaign["year"] = maxi(1, int(campaign.get("year", payload.get("current_year", 1936))))
		campaign["month"] = clampi(int(campaign.get("month", payload.get("current_month", 1))), 1, 12)
	else:
		var old_year := maxi(1936, int(payload.get("current_year", 1936)))
		var old_month := clampi(int(payload.get("current_month", 1)), 1, 12)
		campaign["year"] = old_year
		campaign["month"] = old_month
		campaign["turn"] = maxi(1, (old_year - 1936) * 12 + old_month)
	campaign["public_debt"] = maxf(0.0, float(campaign.get("public_debt", payload.get("public_debt", 0.0))))
	legacy["monthly_income_override"] = float(legacy.get("monthly_income_override", payload.get("monthly_income", 0.0)))
	legacy["monthly_expenses_override"] = float(legacy.get("monthly_expenses_override", payload.get("monthly_expenses", 0.0)))
	legacy.erase("budget_breakdown")
	legacy.erase("world_diplomacy")
	legacy.erase("world_conflicts")
	campaign["tax_rate"] = clampf(float(campaign.get("tax_rate", payload.get("tax_rate", 15.0))), 5.0, 35.0)
	campaign["happiness"] = clampi(int(campaign.get("happiness", payload.get("happiness", 55))), 0, 100)
	campaign["government_trust"] = clampi(int(campaign.get("government_trust", payload.get("government_trust", 50))), 0, 100)
	for key in ["education_budget", "healthcare_budget", "infrastructure_budget", "defense_budget"]:
		campaign[key] = clampf(float(campaign.get(key, payload.get(key, 8.0))), 0.0, 30.0)
	campaign["legacy"] = legacy
	campaign["campaign_initialized"] = bool(payload.get("campaign_initialized", had_4x_campaign))
	campaign["auto_turn_enabled"] = bool(payload.get("auto_turn_enabled", false))
	campaign["auto_turn_speed"] = clampi(int(payload.get("auto_turn_speed", 1)), 1, 5)
	payload["campaign_state"] = campaign
	payload["campaign_initialized"] = bool(campaign.get("campaign_initialized", false))
	payload["version"] = CURRENT_VERSION
	payload.erase("campaign_4x")
	for key in LEGACY_KEYS + ["relations", "construction_queue", "completed_research", "active_research", "current_turn", "current_year", "current_month", "current_day", "days_elapsed", "budget_breakdown", "world_diplomacy", "world_conflicts"]:
		payload.erase(key)
	return payload
