extends RefCounted
class_name SaveMigrator

const CURRENT_VERSION := 7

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

const LEGACY_PROVINCE_CENTERS := {
	"P01":[13.4,52.5],"P02":[11.5,48.8],"P03":[7.5,50.0],"P04":[13.3,51.0],"P05":[21.0,54.5],
	"P06":[2.35,48.85],"P07":[0.0,49.0],"P08":[-3.0,48.0],"P09":[0.0,44.0],"P10":[6.0,43.5],
	"P11":[-0.1,51.5],"P12":[-4.2,56.0],"P13":[-3.5,52.5],"P14":[-1.5,52.5],"P15":[-2.5,54.5],
	"P16":[12.5,41.9],"P17":[9.5,45.5],"P18":[12.3,45.4],"P19":[11.0,43.0],"P20":[14.0,37.5],
	"P21":[21.0,52.2],"P22":[16.9,52.4],"P23":[19.9,50.0],"P24":[22.6,51.2],"P25":[18.0,54.0],
	"P26":[37.6,55.7],"P27":[30.3,59.9],"P28":[31.0,49.0],"P29":[28.0,53.0],"P30":[44.0,43.0],
	"P31":[-77.0,38.9],"P32":[-74.0,40.7],"P33":[-120.0,37.0],"P34":[-99.0,31.0],"P35":[-89.0,40.0],
	"P36":[139.7,35.7],"P37":[135.5,34.7],"P38":[142.5,43.0],"P39":[130.7,32.5],"P40":[133.0,34.5]
}

static func _normalize_country_id(country_id: String, iso3_to_iso2: Dictionary) -> String:
	if iso3_to_iso2.has(country_id):
		return str(iso3_to_iso2[country_id])
	match country_id:
		"SOV":
			return "RU"
		_:
			return country_id

static func _migrate_world_provinces(campaign: Dictionary) -> void:
	if int(campaign.get("world_map_version", 0)) >= 2:
		return
	var province_file := FileAccess.open("res://Data/world_provinces.json", FileAccess.READ)
	var profile_file := FileAccess.open("res://Data/world_country_profiles.json", FileAccess.READ)
	if province_file == null or profile_file == null:
		push_warning("World province migration skipped: local province database is unavailable.")
		return
	var province_data = JSON.parse_string(province_file.get_as_text())
	var profile_data = JSON.parse_string(profile_file.get_as_text())
	if typeof(province_data) != TYPE_DICTIONARY or typeof(profile_data) != TYPE_DICTIONARY:
		push_warning("World province migration skipped: invalid local data format.")
		return
	var iso3_to_iso2: Dictionary = {}
	var iso2_to_iso3: Dictionary = {}
	for profile_value in profile_data.get("profiles", []):
		if typeof(profile_value) != TYPE_DICTIONARY:
			continue
		var profile: Dictionary = profile_value
		var iso2 := str(profile.get("id", ""))
		var iso3 := str(profile.get("iso3", ""))
		if not iso2.is_empty() and not iso3.is_empty():
			iso3_to_iso2[iso3] = iso2
			iso2_to_iso3[iso2] = iso3
	var old_provinces: Array = campaign.get("provinces", [])
	var migrated_provinces: Array = []
	for source_value in province_data.get("provinces", []):
		if typeof(source_value) != TYPE_DICTIONARY:
			continue
		var source: Dictionary = source_value
		var province: Dictionary = source.duplicate(true)
		var owner_id := _normalize_country_id(str(province.get("owner", province.get("country", ""))), iso3_to_iso2)
		province["owner"] = owner_id
		province["province_of"] = owner_id
		province["original_owner"] = owner_id
		province["occupied_by"] = ""
		province["population"] = float(province.get("population_millions", 0.0))
		province.erase("polygon")
		province.erase("population_millions")
		province["buildings"] = province.get("buildings", []).duplicate(true)
		migrated_provinces.append(province)
	var old_id_to_new_id: Dictionary = {}
	var old_name_to_new_id: Dictionary = {}
	var merged_by_target: Dictionary = {}
	for old_value in old_provinces:
		if typeof(old_value) != TYPE_DICTIONARY or migrated_provinces.is_empty():
			continue
		var old_province: Dictionary = old_value
		var old_id := str(old_province.get("id", ""))
		var center_value = old_province.get("center", LEGACY_PROVINCE_CENTERS.get(old_id, []))
		if typeof(center_value) != TYPE_ARRAY or center_value.size() < 2:
			continue
		var center := Vector2(float(center_value[0]), float(center_value[1]))
		var original_owner := str(old_province.get("province_of", old_province.get("original_owner", old_province.get("owner", ""))))
		var original_iso3: String = str(iso2_to_iso3.get(original_owner, original_owner))
		var best_index := -1
		var best_distance := INF
		# Allow multiple legacy cells to fold into the nearest new admin-1 region.
		# This preserves the full old country totals instead of dropping cells when
		# the new administrative dataset has fewer regions in a country.
		for index in range(migrated_provinces.size()):
			var candidate: Dictionary = migrated_provinces[index]
			if not original_iso3.is_empty() and str(candidate.get("country", "")) != original_iso3:
				continue
			var candidate_center_value = candidate.get("center", [])
			if typeof(candidate_center_value) != TYPE_ARRAY or candidate_center_value.size() < 2:
				continue
			var candidate_center := Vector2(float(candidate_center_value[0]), float(candidate_center_value[1]))
			var distance := center.distance_squared_to(candidate_center)
			if distance < best_distance:
				best_distance = distance
				best_index = index
		if best_index < 0:
			for index in range(migrated_provinces.size()):
				var candidate: Dictionary = migrated_provinces[index]
				var candidate_center_value = candidate.get("center", [])
				if typeof(candidate_center_value) != TYPE_ARRAY or candidate_center_value.size() < 2:
					continue
				var candidate_center := Vector2(float(candidate_center_value[0]), float(candidate_center_value[1]))
				var distance := center.distance_squared_to(candidate_center)
				if distance < best_distance:
					best_distance = distance
					best_index = index
		if best_index < 0:
			continue
		var migrated: Dictionary = migrated_provinces[best_index]
		var target_id := str(migrated.get("id", ""))
		var aggregate: Dictionary = merged_by_target.get(target_id, {
			"owner_weights": {}, "original_weights": {}, "occupied_weights": {},
			"resource_weights": {}, "metric_sums": {}, "metric_weights": {},
			"population": 0.0, "has_population": false,
			"income": 0.0, "has_income": false, "gold": 0.0, "has_gold": false,
			"food": 0.0, "has_food": false, "materials": 0.0, "has_materials": false,
			"garrison": 0.0, "fort_level": 0, "buildings": [], "capital": false,
			"capital_city": ""
		})
		var old_owner := _normalize_country_id(str(old_province.get("owner", original_owner)), iso3_to_iso2)
		var normalized_original := _normalize_country_id(original_owner, iso3_to_iso2)
		var weight := maxf(1.0, float(old_province.get("population", 0.0)))
		var owner_weights: Dictionary = aggregate.get("owner_weights", {})
		owner_weights[old_owner] = float(owner_weights.get(old_owner, 0.0)) + weight
		aggregate["owner_weights"] = owner_weights
		var original_weights: Dictionary = aggregate.get("original_weights", {})
		original_weights[normalized_original] = float(original_weights.get(normalized_original, 0.0)) + weight
		aggregate["original_weights"] = original_weights
		var occupied_owner := _normalize_country_id(str(old_province.get("occupied_by", "")), iso3_to_iso2)
		if not occupied_owner.is_empty():
			var occupied_weights: Dictionary = aggregate.get("occupied_weights", {})
			occupied_weights[occupied_owner] = float(occupied_weights.get(occupied_owner, 0.0)) + weight
			aggregate["occupied_weights"] = occupied_weights
		for field in ["population", "income", "gold", "food", "materials"]:
			var source_value = old_province.get(field, old_province.get("gold", 0.0) if field == "income" else 0.0)
			if old_province.has(field) or (field == "income" and old_province.has("gold")):
				aggregate[field] = float(aggregate.get(field, 0.0)) + maxf(0.0, float(source_value))
				aggregate["has_" + field] = true
		aggregate["garrison"] = float(aggregate.get("garrison", 0.0)) + maxf(0.0, float(old_province.get("garrison", 0.0)))
		aggregate["fort_level"] = maxi(int(aggregate.get("fort_level", 0)), int(old_province.get("fort_level", 0)))
		var buildings: Array = aggregate.get("buildings", [])
		for building_value in old_province.get("buildings", []):
			if typeof(building_value) == TYPE_DICTIONARY:
				buildings.append(building_value.duplicate(true))
		aggregate["buildings"] = buildings
		aggregate["capital"] = bool(aggregate.get("capital", false)) or bool(old_province.get("capital", false))
		if bool(old_province.get("capital", false)):
			aggregate["capital_city"] = str(old_province.get("capital_city", ""))
		var metric_sums: Dictionary = aggregate.get("metric_sums", {})
		var metric_weights: Dictionary = aggregate.get("metric_weights", {})
		for metric in ["unrest", "happiness", "development", "industry"]:
			if old_province.has(metric):
				metric_sums[metric] = float(metric_sums.get(metric, 0.0)) + float(old_province.get(metric, 0.0)) * weight
				metric_weights[metric] = float(metric_weights.get(metric, 0.0)) + weight
		aggregate["metric_sums"] = metric_sums
		aggregate["metric_weights"] = metric_weights
		var resource := str(old_province.get("resource", ""))
		if not resource.is_empty():
			var resource_weights: Dictionary = aggregate.get("resource_weights", {})
			resource_weights[resource] = float(resource_weights.get(resource, 0.0)) + weight
			aggregate["resource_weights"] = resource_weights
		merged_by_target[target_id] = aggregate
		old_id_to_new_id[old_id] = target_id
		old_name_to_new_id[str(old_province.get("name", ""))] = target_id

	for index in range(migrated_provinces.size()):
		var migrated: Dictionary = migrated_provinces[index]
		var target_id := str(migrated.get("id", ""))
		var aggregate: Dictionary = merged_by_target.get(target_id, {})
		if aggregate.is_empty():
			continue
		var owner_weights: Dictionary = aggregate.get("owner_weights", {})
		var best_owner := str(migrated.get("owner", ""))
		var best_owner_weight := -1.0
		for owner_key in owner_weights.keys():
			var owner_weight := float(owner_weights[owner_key])
			if owner_weight > best_owner_weight:
				best_owner_weight = owner_weight
				best_owner = str(owner_key)
		migrated["owner"] = best_owner
		var original_weights: Dictionary = aggregate.get("original_weights", {})
		var best_original := best_owner
		var best_original_weight := -1.0
		for original_key in original_weights.keys():
			var original_weight := float(original_weights[original_key])
			if original_weight > best_original_weight:
				best_original_weight = original_weight
				best_original = str(original_key)
		migrated["province_of"] = best_original
		migrated["original_owner"] = best_original
		var occupied_weights: Dictionary = aggregate.get("occupied_weights", {})
		var best_occupied := ""
		var best_occupied_weight := -1.0
		for occupied_key in occupied_weights.keys():
			var occupied_weight := float(occupied_weights[occupied_key])
			if occupied_weight > best_occupied_weight:
				best_occupied_weight = occupied_weight
				best_occupied = str(occupied_key)
		migrated["occupied_by"] = best_occupied
		for field in ["population", "income", "gold", "food", "materials"]:
			if bool(aggregate.get("has_" + field, false)):
				migrated[field] = float(aggregate.get(field, 0.0))
		migrated["garrison"] = float(aggregate.get("garrison", migrated.get("garrison", 0.0)))
		migrated["fort_level"] = maxi(int(migrated.get("fort_level", 0)), int(aggregate.get("fort_level", 0)))
		migrated["buildings"] = aggregate.get("buildings", []).duplicate(true)
		migrated["capital"] = bool(migrated.get("capital", false)) or bool(aggregate.get("capital", false))
		if not str(aggregate.get("capital_city", "")).is_empty():
			migrated["capital_city"] = str(aggregate.get("capital_city", ""))
		var metric_sums: Dictionary = aggregate.get("metric_sums", {})
		var metric_weights: Dictionary = aggregate.get("metric_weights", {})
		for metric in metric_sums.keys():
			var total_weight := float(metric_weights.get(metric, 0.0))
			if total_weight > 0.0:
				migrated[str(metric)] = float(metric_sums[metric]) / total_weight
		var resource_weights: Dictionary = aggregate.get("resource_weights", {})
		var best_resource := str(migrated.get("resource", "none"))
		var best_resource_weight := -1.0
		for resource_key in resource_weights.keys():
			var resource_weight := float(resource_weights[resource_key])
			if resource_weight > best_resource_weight:
				best_resource_weight = resource_weight
				best_resource = str(resource_key)
		migrated["resource"] = best_resource
		migrated_provinces[index] = migrated
	campaign["provinces"] = migrated_provinces
	var player_id := _normalize_country_id(str(campaign.get("player_id", "")), iso3_to_iso2)
	campaign["player_id"] = player_id
	for relation_index in range(campaign.get("relations", []).size()):
		var relations: Array = campaign.get("relations", [])
		if typeof(relations[relation_index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[relation_index]
		relation["id"] = _normalize_country_id(str(relation.get("id", "")), iso3_to_iso2)
		relations[relation_index] = relation
		campaign["relations"] = relations
	for army_index in range(campaign.get("armies", []).size()):
		var armies: Array = campaign.get("armies", [])
		if typeof(armies[army_index]) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = armies[army_index]
		var old_location := str(army.get("location", ""))
		var old_destination := str(army.get("destination", ""))
		army["owner"] = _normalize_country_id(str(army.get("owner", player_id)), iso3_to_iso2)
		army["location"] = str(old_id_to_new_id.get(old_location, old_name_to_new_id.get(old_location, old_location)))
		army["destination"] = str(old_id_to_new_id.get(old_destination, old_name_to_new_id.get(old_destination, old_destination)))
		armies[army_index] = army
		campaign["armies"] = armies
	for project_index in range(campaign.get("construction_queue", []).size()):
		var queue: Array = campaign.get("construction_queue", [])
		if typeof(queue[project_index]) != TYPE_DICTIONARY:
			continue
		var project: Dictionary = queue[project_index]
		var old_province_id := str(project.get("province_id", ""))
		project["province_id"] = str(old_id_to_new_id.get(old_province_id, old_province_id))
		queue[project_index] = project
		campaign["construction_queue"] = queue
	var legacy_data: Dictionary = campaign.get("legacy", {})
	var legacy_relations: Array = legacy_data.get("legacy_relations", [])
	for legacy_index in range(legacy_relations.size()):
		if typeof(legacy_relations[legacy_index]) != TYPE_DICTIONARY:
			continue
		var legacy_relation: Dictionary = legacy_relations[legacy_index]
		legacy_relation["id"] = _normalize_country_id(str(legacy_relation.get("id", "")), iso3_to_iso2)
		legacy_relations[legacy_index] = legacy_relation
	legacy_data["legacy_relations"] = legacy_relations
	campaign["legacy"] = legacy_data
	campaign["player_capital_id"] = ""
	for province_value in migrated_provinces:
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == player_id and bool(province_value.get("capital", false)):
			campaign["player_capital_id"] = str(province_value.get("id", ""))
			break
	var owned_count := 0
	var total_population := 0.0
	for province_value in migrated_provinces:
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == player_id:
			owned_count += 1
			total_population += float(province_value.get("population", 0.0))
	campaign["owned_provinces"] = owned_count
	campaign["victory_province_control"] = maxi(15, owned_count * 2)
	campaign["population"] = total_population
	campaign["world_map_version"] = 2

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
	_migrate_world_provinces(campaign)
	# Rebuild country aggregates from province records without touching saved buildings,
	# armies, ownership, or diplomacy. This is safe for both old and current saves.
	var totals: Dictionary = {"population": 0.0, "income": 0.0, "province_count": 0}
	var player_for_totals := str(campaign.get("player_id", ""))
	var country_totals: Dictionary = {}
	for province_value in campaign.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var owner := str(province.get("owner", ""))
		if owner.is_empty() or bool(province.get("owner_unknown", false)):
			continue
		var owner_totals: Dictionary = country_totals.get(owner, {"population": 0.0, "income": 0.0, "province_count": 0})
		owner_totals["population"] = float(owner_totals.get("population", 0.0)) + maxf(0.0, float(province.get("population", 0.0)))
		owner_totals["income"] = float(owner_totals.get("income", province.get("gold", 0.0))) + maxf(0.0, float(province.get("income", province.get("gold", 0.0))))
		owner_totals["province_count"] = int(owner_totals.get("province_count", 0)) + 1
		country_totals[owner] = owner_totals
	totals = country_totals.get(player_for_totals, totals)
	campaign["population"] = float(totals.get("population", campaign.get("population", 0.0)))
	campaign["income"] = float(totals.get("income", campaign.get("income", 0.0)))
	campaign["owned_provinces"] = int(totals.get("province_count", campaign.get("owned_provinces", 0)))
	campaign["country_totals"] = country_totals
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
