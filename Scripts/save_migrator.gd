extends RefCounted
class_name SaveMigrator

const CURRENT_VERSION := 4

const LEGACY_KEYS := [
	"country_profile", "country_profiles", "country_state",
	"armies", "next_army_id", "conflicts", "world_diplomacy", "world_conflicts",
	"president_name", "government_name", "political_course",
	"monthly_income", "monthly_expenses", "budget_breakdown",
	"public_debt", "trade_bonus", "policy_expense_modifier",
	"buildings", "city_buildings", "world_states",
	"current_leaders", "head_of_state_title", "head_of_government_name",
	"head_of_government_title", "region_states", "region_country_id",
	"event_log", "auto_turn_enabled", "auto_turn_speed"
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

	# Preserve the old clock only when the canonical campaign did not contain it.
	campaign["turn"] = maxi(1, int(campaign.get("turn", payload.get("current_turn", 1))))
	campaign["year"] = maxi(1, int(campaign.get("year", payload.get("current_year", 1936))))
	campaign["month"] = clampi(int(campaign.get("month", payload.get("current_month", 1))), 1, 12)
	campaign["tax_rate"] = clampf(float(campaign.get("tax_rate", payload.get("tax_rate", 15.0))), 5.0, 35.0)
	campaign["happiness"] = clampi(int(campaign.get("happiness", payload.get("happiness", 55))), 0, 100)
	campaign["government_trust"] = clampi(int(campaign.get("government_trust", payload.get("government_trust", 50))), 0, 100)
	for key in ["education_budget", "healthcare_budget", "infrastructure_budget", "defense_budget"]:
		campaign[key] = clampf(float(campaign.get(key, payload.get(key, 8.0))), 0.0, 30.0)
	campaign["legacy"] = legacy
	campaign["campaign_initialized"] = bool(payload.get("campaign_initialized", not campaign.is_empty()))
	campaign["auto_turn_enabled"] = bool(payload.get("auto_turn_enabled", false))
	campaign["auto_turn_speed"] = clampi(int(payload.get("auto_turn_speed", 1)), 1, 5)
	payload["campaign_state"] = campaign
	payload["campaign_initialized"] = bool(campaign.get("campaign_initialized", false))
	payload["version"] = CURRENT_VERSION
	payload.erase("campaign_4x")
	for key in LEGACY_KEYS + ["relations", "construction_queue", "completed_research", "active_research", "current_turn", "current_year", "current_month", "current_day", "days_elapsed"]:
		payload.erase(key)
	return payload
