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

func _province_metric(key: String, fallback: int) -> int:
	if _campaign.is_empty():
		return int(_seed.get(key, fallback))
	var player_id := str(_campaign.get("player_id", ""))
	var total := 0.0
	var count := 0
	for province_value in _campaign.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) != player_id:
			continue
		total += float(province.get(key, fallback))
		count += 1
	if count > 0:
		return roundi(total / float(count))
	return int(_country().get(key, _seed.get(key, fallback)))

func _set_province_metric(key: String, value: int) -> void:
	if _campaign.is_empty():
		_seed[key] = clampi(value, 0, 100)
		return
	var provinces: Array = _campaign.get("provinces", [])
	var player_id := str(_campaign.get("player_id", ""))
	var owned_indices: Array[int] = []
	var total := 0.0
	for index in range(provinces.size()):
		if typeof(provinces[index]) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = provinces[index]
		if str(province.get("owner", "")) != player_id:
			continue
		owned_indices.append(index)
		total += float(province.get(key, value))
	if owned_indices.is_empty():
		_set_country(key, clampi(value, 0, 100))
		return
	var average := roundi(total / float(owned_indices.size()))
	var delta := value - average
	for index in owned_indices:
		var province: Dictionary = provinces[index]
		province[key] = clampi(roundi(float(province.get(key, value))) + delta, 0, 100)
		provinces[index] = province
	_campaign["provinces"] = provinces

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

var income: float:
	get:
		if _campaign.is_empty():
			return float(_seed.get("income", 0.0))
		return float(_campaign.get("income", _country().get("income", _seed.get("income", 0.0))))
	set(value):
		if _campaign.is_empty():
			_seed["income"] = maxf(0.0, value)
		else:
			_campaign["income"] = maxf(0.0, value)
			var country := _country()
			country["income"] = maxf(0.0, value)
			_campaign["country"] = country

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
	get: return _province_metric("development", 50)
	set(value): _set_province_metric("development", value)

var industry: int:
	get: return _province_metric("industry", 50)
	set(value): _set_province_metric("industry", value)

var agriculture: int:
	get: return _province_metric("agriculture", 50)
	set(value): _set_province_metric("agriculture", value)

var infrastructure: int:
	get: return _province_metric("infrastructure", 50)
	set(value): _set_province_metric("infrastructure", value)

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
	var economy_value = profile.get("economy", {})
	var economy: Dictionary = economy_value if typeof(economy_value) == TYPE_DICTIONARY else {}
	var gameplay_value = profile.get("gameplay", {})
	var gameplay: Dictionary = gameplay_value if typeof(gameplay_value) == TYPE_DICTIONARY else {}
	var resources_value = profile.get("resources", [])
	var resources: Array = resources_value.duplicate(true) if typeof(resources_value) == TYPE_ARRAY else []
	result._seed = {
		"id": str(profile.get("id", "")),
		"name": str(profile.get("name", "")),
		"population": roundi(_number_or(profile.get("population", null), 0.0)),
		"income": 0.0,
		"area_km2": _number_or(profile.get("area_km2", null), 0.0),
		"gdp_usd": _number_or(economy.get("gdp_usd", null), -1.0),
		"gdp_year": roundi(_number_or(economy.get("gdp_year", null), 0.0)),
		"unemployment_percent": _number_or(economy.get("unemployment_percent", null), -1.0),
		"stability": roundi(_number_or(gameplay.get("stability", null), 50.0)),
		"development": roundi(_number_or(gameplay.get("development", null), 50.0)),
		"industry": roundi(_number_or(gameplay.get("industry", null), 50.0)),
		"agriculture": roundi(_number_or(gameplay.get("agriculture", null), 50.0)),
		"infrastructure": roundi(_number_or(gameplay.get("infrastructure", null), 50.0)),
		"treasury": _number_or(gameplay.get("treasury", null), 0.0),
		"resources": resources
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
		"income": income,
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
