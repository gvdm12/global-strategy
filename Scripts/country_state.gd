extends RefCounted
class_name CountryState

var country_id: String = ""
var country_name: String = ""
var population: int = 0
var area_km2: float = 0.0
var gdp_usd: float = -1.0
var gdp_year: int = 0
var unemployment_percent: float = -1.0
var stability: int = 50
var development: int = 50
var industry: int = 50
var agriculture: int = 50
var infrastructure: int = 50
var treasury: float = 0.0
var resources: Array = []

static func _number_or(value: Variant, fallback: float) -> float:
	var value_type := typeof(value)
	if value_type == TYPE_INT or value_type == TYPE_FLOAT:
		return value
	if value_type == TYPE_STRING:
		var text_value: String = value
		if text_value.is_valid_float():
			return text_value.to_float()
	return fallback

static func from_profile(profile: Dictionary) -> CountryState:
	var state := CountryState.new()
	state.country_id = str(profile.get("id", ""))
	state.country_name = str(profile.get("name", ""))
	state.population = roundi(_number_or(profile.get("population", null), 0.0))
	state.area_km2 = _number_or(profile.get("area_km2", null), 0.0)

	var economy_value = profile.get("economy", {})
	var economy: Dictionary = economy_value if typeof(economy_value) == TYPE_DICTIONARY else {}
	var gdp_value = economy.get("gdp_usd", null)
	if gdp_value != null:
		state.gdp_usd = _number_or(gdp_value, -1.0)
	state.gdp_year = roundi(_number_or(economy.get("gdp_year", null), 0.0))
	var unemployment_value = economy.get("unemployment_percent", null)
	if unemployment_value != null:
		state.unemployment_percent = _number_or(unemployment_value, -1.0)

	var gameplay_value = profile.get("gameplay", {})
	var gameplay: Dictionary = gameplay_value if typeof(gameplay_value) == TYPE_DICTIONARY else {}
	state.stability = roundi(_number_or(gameplay.get("stability", null), 50.0))
	state.development = roundi(_number_or(gameplay.get("development", null), 50.0))
	state.industry = roundi(_number_or(gameplay.get("industry", null), 50.0))
	state.agriculture = roundi(_number_or(gameplay.get("agriculture", null), 50.0))
	state.infrastructure = roundi(_number_or(gameplay.get("infrastructure", null), 50.0))
	state.treasury = _number_or(gameplay.get("treasury", null), 0.0)
	var resources_value = profile.get("resources", [])
	state.resources = resources_value.duplicate(true) if typeof(resources_value) == TYPE_ARRAY else []
	return state

func change_population(amount: int) -> void:
	population = maxi(0, population + amount)

func change_stability(amount: int) -> void:
	stability = clampi(stability + amount, 0, 100)

func change_treasury(amount: float) -> void:
	treasury = maxf(0.0, treasury + amount)

func apply_gdp_growth(percent: float) -> void:
	if gdp_usd < 0.0:
		return
	gdp_usd = maxf(0.0, gdp_usd * (1.0 + percent / 100.0))

func invest_in_infrastructure(cost: float, points: int = 1) -> bool:
	if cost <= 0.0 or points <= 0 or treasury < cost or infrastructure >= 100:
		return false
	treasury -= cost
	infrastructure = mini(100, infrastructure + points)
	return true

func to_dictionary() -> Dictionary:
	return {
		"id": country_id,
		"name": country_name,
		"population": population,
		"area_km2": area_km2,
		"gdp_usd": gdp_usd if gdp_usd >= 0.0 else null,
		"gdp_year": gdp_year if gdp_year > 0 else null,
		"unemployment_percent": unemployment_percent if unemployment_percent >= 0.0 else null,
		"stability": stability,
		"development": development,
		"industry": industry,
		"agriculture": agriculture,
		"infrastructure": infrastructure,
		"treasury": treasury,
		"resources": resources.duplicate(true)
	}
