extends RefCounted
class_name CountryState

# Compatibility view over the canonical campaign Dictionary. It stores no
# independent mutable country snapshot once bind_state() has been called.
var _campaign: Dictionary = {}
var _seed: Dictionary = {}

func bind_state(campaign: Dictionary, seed: Dictionary = {}) -> void:
	_campaign = campaign
	if not seed.is_empty():
		_seed = seed.duplicate(true)
	var country: Dictionary = _campaign.get("country", {})
	if country.is_empty():
		country = _seed.duplicate(true)
		_campaign["country"] = country
	if not str(_campaign.get("player_id", "")).is_empty():
		_seed["id"] = str(_campaign.get("player_id", ""))
	if not str(_campaign.get("player_name", "")).is_empty():
		_seed["name"] = str(_campaign.get("player_name", ""))

func _country() -> Dictionary:
	if _campaign.is_empty():
		return _seed
	var value = _campaign.get("country", {})
	if typeof(value) != TYPE_DICTIONARY:
		value = {}
		_campaign["country"] = value
	return value

func _set_country(key: String, value: Variant) -> void:
	if _campaign.is_empty():
		_seed[key] = value
		return
	var country := _country()
	country[key] = value
	_campaign["country"] = country

var country_id: String:
	get:
		return str(_campaign.get("player_id", _seed.get("id", ""))) if not _campaign.is_empty() else str(_seed.get("id", ""))
	set(value):
		if _campaign.is_empty():
			_seed["id"] = value
		else:
			_campaign["player_id"] = value

var country_name: String:
	get:
		return str(_campaign.get("player_name", _seed.get("name", ""))) if not _campaign.is_empty() else str(_seed.get("name", ""))
	set(value):
		if _campaign.is_empty():
			_seed["name"] = value
		else:
			_campaign["player_name"] = value

var population: int:
	get:
		if _campaign.is_empty():
			return int(_seed.get("population", 0))
		return roundi(float(_campaign.get("population", float(_seed.get("population", 0)) / 1000000.0)) * 1000000.0)
	set(value):
		if _campaign.is_empty():
			_seed["population"] = maxi(0, value)
		else:
			_campaign["population"] = float(maxi(0, value)) / 1000000.0

var area_km2: float:
	get: return float(_country().get("area_km2", _seed.get("area_km2", 0.0)))
	set(value): _set_country("area_km2", value)

var gdp_usd: float:
	get: return float(_country().get("gdp_usd", _seed.get("gdp_usd", -1.0)))
	set(value): _set_country("gdp_usd", value)

var gdp_year: int:
	get: return int(_country().get("gdp_year", _seed.get("gdp_year", 0)))
	set(value): _set_country("gdp_year", value)

var unemployment_percent: float:
	get: return float(_country().get("unemployment_percent", _seed.get("unemployment_percent", -1.0)))
	set(value): _set_country("unemployment_percent", value)

var stability: int:
	get: return int(_country().get("stability", _seed.get("stability", 50)))
	set(value): _set_country("stability", clampi(value, 0, 100))

var development: int:
	get: return int(_country().get("development", _seed.get("development", 50)))
	set(value): _set_country("development", clampi(value, 0, 100))

var industry: int:
	get: return int(_country().get("industry", _seed.get("industry", 50)))
	set(value): _set_country("industry", clampi(value, 0, 100))

var agriculture: int:
	get: return int(_country().get("agriculture", _seed.get("agriculture", 50)))
	set(value): _set_country("agriculture", clampi(value, 0, 100))

var infrastructure: int:
	get: return int(_country().get("infrastructure", _seed.get("infrastructure", 50)))
	set(value): _set_country("infrastructure", clampi(value, 0, 100))

var treasury: float:
	get:
		if _campaign.is_empty():
			return float(_seed.get("treasury", 0.0))
		var resources: Dictionary = _campaign.get("resources", {})
		return float(resources.get("gold", _seed.get("treasury", 0.0)))
	set(value):
		if _campaign.is_empty():
			_seed["treasury"] = maxf(0.0, value)
		else:
			var resources: Dictionary = _campaign.get("resources", {})
			resources["gold"] = maxf(0.0, value)
			_campaign["resources"] = resources

var resources: Array:
	get: return _country().get("resources", _seed.get("resources", []))
	set(value): _set_country("resources", value)

static func _number_or(value: Variant, fallback: float) -> float:
	var value_type := typeof(value)
	if value_type == TYPE_INT or value_type == TYPE_FLOAT:
		return float(value)
	if value_type == TYPE_STRING and str(value).is_valid_float():
		return str(value).to_float()
	return fallback

static func from_profile(profile: Dictionary) -> CountryState:
	var result := CountryState.new()
	result._seed = {
		"id": str(profile.get("id", "")),
		"name": str(profile.get("name", "")),
		"population": roundi(_number_or(profile.get("population", null), 0.0)),
		"area_km2": _number_or(profile.get("area_km2", null), 0.0),
		"gdp_usd": _number_or(profile.get("economy", {}).get("gdp_usd", null), -1.0),
		"gdp_year": roundi(_number_or(profile.get("economy", {}).get("gdp_year", null), 0.0)),
		"unemployment_percent": _number_or(profile.get("economy", {}).get("unemployment_percent", null), -1.0),
		"stability": roundi(_number_or(profile.get("gameplay", {}).get("stability", null), 50.0)),
		"development": roundi(_number_or(profile.get("gameplay", {}).get("development", null), 50.0)),
		"industry": roundi(_number_or(profile.get("gameplay", {}).get("industry", null), 50.0)),
		"agriculture": roundi(_number_or(profile.get("gameplay", {}).get("agriculture", null), 50.0)),
		"infrastructure": roundi(_number_or(profile.get("gameplay", {}).get("infrastructure", null), 50.0)),
		"treasury": _number_or(profile.get("gameplay", {}).get("treasury", null), 0.0),
		"resources": profile.get("resources", []).duplicate(true)
	}
	return result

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
