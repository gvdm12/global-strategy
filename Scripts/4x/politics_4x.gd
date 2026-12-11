extends RefCounted
class_name Politics4X

static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var support: Dictionary = state.get("factions", {"nobility":35.0,"merchants":30.0,"people":35.0})
	var laws: Array = state.get("active_laws", [])
	var stability := int(state.get("stability", 0))
	var happiness := int(state.get("happiness", 55))
	var trust := int(state.get("government_trust", 50))
	var gold_modifier := 0.0
	var science_modifier := 0.0
	var food_modifier := 0.0
	var defense_modifier := 0.0
	var social_modifier := 0.0

	# Laws have persistent monthly effects and political trade-offs.
	for law_id in laws:
		match str(law_id):
			"public_works", "infrastructure_act":
				stability = mini(3, stability + 1)
				gold_modifier -= 0.8
			"censorship":
				support["people"] = maxf(0.0, float(support.get("people", 0.0)) - 1.5)
				support["nobility"] = minf(100.0, float(support.get("nobility", 0.0)) + 1.0)
				trust = maxi(0, trust - 1)
			"press_freedom":
				support["people"] = minf(100.0, float(support.get("people", 0.0)) + 1.0)
				happiness = mini(100, happiness + 1)
			"public_education", "research_grants":
				science_modifier += 0.75
				gold_modifier -= 0.5
			"industrial_subsidies", "military_industry":
				gold_modifier -= 0.6
				if str(law_id) == "military_industry":
					defense_modifier += 1.0
			"food_rationing":
				food_modifier += 0.2
				happiness = maxi(0, happiness - 1)
			"welfare", "housing_program", "labor_protection":
				social_modifier += 1.0
				happiness = mini(100, happiness + 1)
			"conscription":
				defense_modifier += 1.5
				happiness = maxi(0, happiness - 1)
			"professional_army":
				defense_modifier -= 1.0
				gold_modifier -= 0.8
			"free_trade":
				gold_modifier += 0.6
			"tariffs", "corporate_tax":
				gold_modifier += 0.8
				support["merchants"] = maxf(0.0, float(support.get("merchants", 0.0)) - 0.8)
			"neutrality_act":
				defense_modifier -= 0.5
				trust = mini(100, trust + 1)
			"central_planning":
				gold_modifier -= 0.3
				science_modifier += 0.3
			"local_autonomy":
				stability = mini(3, stability + 1)
				gold_modifier -= 0.2
			"civil_service":
				trust = mini(100, trust + 1)
				gold_modifier -= 0.2
			"currency_control":
				gold_modifier += 0.4
				happiness = maxi(0, happiness - 1)
			"environmental_standards":
				gold_modifier -= 0.3
				happiness = mini(100, happiness + 1)

	var government := str(state.get("government_form", "parliamentary"))
	match government:
		"parliamentary":
			happiness = mini(100, happiness + 1)
			support["people"] = minf(100.0, float(support.get("people", 0.0)) + 0.3)
		"authoritarian":
			stability = mini(3, stability + 1)
			happiness = maxi(0, happiness - 1)
			support["nobility"] = minf(100.0, float(support.get("nobility", 0.0)) + 0.3)
		"technocratic":
			science_modifier += 1.0
			gold_modifier -= 0.4
			support["merchants"] = minf(100.0, float(support.get("merchants", 0.0)) + 0.3)

	var total := 0.0
	for key in support.keys():
		support[key] = clampf(float(support[key]), 0.0, 100.0)
		total += float(support[key])
	if total > 0.0:
		for key in support.keys():
			support[key] = roundf(float(support[key]) * 100.0 / total)
	state["factions"] = support
	state["stability"] = clampi(stability, -3, 3)
	state["happiness"] = clampi(happiness, 0, 100)
	state["government_trust"] = clampi(trust, 0, 100)
	state["law_modifiers"] = {
		"gold":gold_modifier,"science":science_modifier,"food":food_modifier,
		"defense":defense_modifier,"social":social_modifier
	}

static func toggle_law(state: Dictionary, law_id: String, data: Dictionary) -> bool:
	var law: Dictionary = {}
	for item in data.get("laws", []):
		if str(item.get("id", "")) == law_id:
			law = item
			break
	if law.is_empty():
		return false
	var active: Array = state.get("active_laws", [])
	if active.has(law_id):
		active.erase(law_id)
	else:
		var cost := float(law.get("cost", 0.0))
		var resources: Dictionary = state.get("resources", {})
		if float(resources.get("gold", 0.0)) < cost:
			return false
		resources["gold"] = float(resources.get("gold", 0.0)) - cost
		state["resources"] = resources
		active.append(law_id)
		var faction := str(law.get("faction", "people"))
		var factions: Dictionary = state.get("factions", {})
		factions[faction] = minf(100.0, float(factions.get(faction, 0.0)) + 3.0)
		state["factions"] = factions
	state["active_laws"] = active
	return true
