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

static func from_profile(profile: Dictionary) -> CountryState:
	var state := CountryState.new()
	state.country_id = str(profile.get("id", ""))
	state.country_name = str(profile.get("name", ""))
	state.population = roundi(float(profile.get("population", 0)))
	state.area_km2 = float(profile.get("area_km2", 0.0))

	var economy: Dictionary = profile.get("economy", {})
	var gdp_value = economy.get("gdp_usd", null)
	if gdp_value != null:
		state.gdp_usd = float(gdp_value)
	state.gdp_year = roundi(float(economy.get("gdp_year", 0)))
	var unemployment_value = economy.get("unemployment_percent", null)
	if unemployment_value != null:
		state.unemployment_percent = float(unemployment_value)

	var gameplay: Dictionary = profile.get("gameplay", {})
	state.stability = roundi(float(gameplay.get("stability", 50)))
	state.development = roundi(float(gameplay.get("development", 50)))
	state.industry = roundi(float(gameplay.get("industry", 50)))
	state.agriculture = roundi(float(gameplay.get("agriculture", 50)))
	state.infrastructure = roundi(float(gameplay.get("infrastructure", 50)))
	state.treasury = float(gameplay.get("treasury", 0.0))
	state.resources = profile.get("resources", []).duplicate(true)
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
