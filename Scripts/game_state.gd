extends Node

signal state_changed
signal log_added(message: String)

const COUNTRY_STATE_MODEL = preload("res://Scripts/country_state.gd")

var country_state: CountryState
var country_profile: Dictionary = {}
var country_profiles: Array = []
var current_turn: int = 1
var current_year: int = 2026
var current_month: int = 1
var tax_rate: int = 15
var happiness: int = 62
var government_trust: int = 55
var president_name: String = "Глава государства не назначен"
var government_name: String = "Национальное правительство"
var political_course: String = "Сбалансированное развитие"
var monthly_income: float = 0.0
var monthly_expenses: float = 0.0
var trade_bonus: float = 0.0
var policy_expense_modifier: float = 0.0
var buildings: Array[Dictionary] = []
var city_buildings: Dictionary = {}
var relations: Array[Dictionary] = []
var active_research: String = ""
var research_progress: int = 0
var completed_research: Array[String] = []
var technologies: Array[Dictionary] = []
var event_log: Array[String] = []

func start_new_game(profile: Dictionary, all_profiles: Array) -> void:
	country_profile = profile.duplicate(true)
	country_profiles = all_profiles.duplicate(true)
	country_state = COUNTRY_STATE_MODEL.from_profile(country_profile)
	country_state.treasury = maxf(500.0, 600.0 + (country_state.population / 1000000.0) * 20.0)
	current_turn = 1
	current_year = 2026
	current_month = 1
	tax_rate = 15
	happiness = 62
	government_trust = 55
	president_name = "Глава государства не назначен"
	government_name = "Национальное правительство"
	political_course = "Сбалансированное развитие"
	monthly_income = 0.0
	monthly_expenses = 0.0
	trade_bonus = 0.0
	policy_expense_modifier = 0.0
	buildings.clear()
	city_buildings.clear()
	relations.clear()
	active_research = ""
	research_progress = 0
	completed_research.clear()
	technologies = [
		{"id":"agriculture", "name":"Современное сельское хозяйство", "cost":180, "effect":"Сельское хозяйство +5"},
		{"id":"education", "name":"Реформа образования", "cost":220, "effect":"Развитие +4, доверие +2"},
		{"id":"industry", "name":"Промышленная автоматизация", "cost":300, "effect":"Промышленность +6"},
		{"id":"energy", "name":"Энергетическая эффективность", "cost":260, "effect":"Инфраструктура +4"}
	]
	event_log.clear()
	_calculate_budget()
	_build_relations()
	_add_log("Начало нового государства: %s." % country_state.country_name)
	state_changed.emit()

func _build_relations() -> void:
	var neighbor_ids: Array = country_profile.get("neighbors", [])
	for neighbor_id in neighbor_ids:
		for profile in country_profiles:
			if str(profile.get("id", "")) == str(neighbor_id):
				relations.append({
					"id": str(profile.get("id", "")),
					"name": str(profile.get("name", "Неизвестная страна")),
					"relation": 50,
					"trade": false,
					"aid_received": 0
				})
				break

func _number_or(value: Variant, fallback: float) -> float:
	var value_type := typeof(value)
	if value_type == TYPE_INT or value_type == TYPE_FLOAT:
		return value
	if value_type == TYPE_STRING:
		var text_value: String = value
		if text_value.is_valid_float():
			return text_value.to_float()
	return fallback

func _calculate_budget() -> void:
	if country_state == null:
		return
	var population_millions: float = country_state.population / 1000000.0
	monthly_income = 35.0 + population_millions * tax_rate * 0.22 + country_state.industry * 0.55 + trade_bonus
	monthly_expenses = 42.0 + population_millions * 1.15 + country_state.infrastructure * 0.24 + buildings.size() * 1.8 + policy_expense_modifier
	monthly_income = maxf(0.0, monthly_income)
	monthly_expenses = maxf(0.0, monthly_expenses)

func appoint_president(name: String) -> void:
	var cleaned_name := name.strip_edges()
	if cleaned_name.is_empty():
		return
	president_name = cleaned_name
	_add_log("Назначен глава государства: %s." % president_name)
	state_changed.emit()

func set_tax_rate(value: int) -> void:
	tax_rate = clampi(value, 5, 35)
	_calculate_budget()
	if tax_rate >= 27:
		happiness = maxi(0, happiness - 2)
		government_trust = maxi(0, government_trust - 1)
	elif tax_rate <= 10:
		happiness = mini(100, happiness + 1)
	_calculate_budget()
	_add_log("Налоговая ставка установлена на уровне %d%%." % tax_rate)
	state_changed.emit()

func apply_policy(policy: String) -> void:
	political_course = policy
	policy_expense_modifier = 0.0
	match policy:
		"Социальные инвестиции":
			happiness = mini(100, happiness + 4)
			government_trust = mini(100, government_trust + 3)
			policy_expense_modifier = 8.0
		"Экономический рост":
			country_state.industry = mini(100, country_state.industry + 3)
			country_state.development = mini(100, country_state.development + 2)
		"Инфраструктурное развитие":
			country_state.infrastructure = mini(100, country_state.infrastructure + 4)
			policy_expense_modifier = 5.0
		"Финансовая экономия":
			policy_expense_modifier = -8.0
			happiness = maxi(0, happiness - 1)
	_calculate_budget()
	_add_log("Правительство выбрало курс: %s." % policy)
	state_changed.emit()

func build_in_city(city_name: String, building: Dictionary) -> bool:
	if country_state == null:
		return false
	var cost: float = _number_or(building.get("cost", 0.0), 0.0)
	if cost <= 0.0 or country_state.treasury < cost:
		_add_log("Недостаточно средств для строительства: %s." % str(building.get("name", "объект")))
		state_changed.emit()
		return false
	country_state.treasury -= cost
	var entry := {
		"city": city_name,
		"name": str(building.get("name", "Объект")),
		"category": str(building.get("category", "Городское развитие")),
		"cost": cost
	}
	buildings.append(entry)
	if not city_buildings.has(city_name):
		city_buildings[city_name] = []
	city_buildings[city_name].append(entry)
	match str(building.get("id", "")):
		"road":
			country_state.infrastructure = mini(100, country_state.infrastructure + 4)
		"school":
			country_state.development = mini(100, country_state.development + 2)
			government_trust = mini(100, government_trust + 1)
		"university":
			country_state.development = mini(100, country_state.development + 4)
		"hospital":
			happiness = mini(100, happiness + 3)
		"housing":
			happiness = mini(100, happiness + 2)
		"factory":
			country_state.industry = mini(100, country_state.industry + 4)
		"power":
			country_state.infrastructure = mini(100, country_state.infrastructure + 3)
		"research":
			country_state.development = mini(100, country_state.development + 2)
		"civil_protection":
			country_state.infrastructure = mini(100, country_state.infrastructure + 2)
			happiness = mini(100, happiness + 1)
		"defense_industry":
			country_state.industry = mini(100, country_state.industry + 2)
	_calculate_budget()
	_add_log("В городе %s построено: %s." % [city_name, str(building.get("name", "объект"))])
	state_changed.emit()
	return true

func establish_trade(neighbor_id: String) -> void:
	for relation in relations:
		if str(relation.get("id", "")) == neighbor_id:
			if bool(relation.get("trade", false)):
				_add_log("Торговое соглашение уже действует.")
			else:
				relation["trade"] = true
				relation["relation"] = mini(100, roundi(_number_or(relation.get("relation", 50), 50.0)) + 8)
				trade_bonus += 12.0
				_add_log("Подписано торговое соглашение с %s." % str(relation.get("name", "соседом")))
			_calculate_budget()
			state_changed.emit()
			return

func send_humanitarian_aid(neighbor_id: String) -> void:
	if country_state == null or country_state.treasury < 50.0:
		_add_log("Недостаточно средств для гуманитарной помощи.")
		state_changed.emit()
		return
	for relation in relations:
		if str(relation.get("id", "")) == neighbor_id:
			country_state.treasury -= 50.0
			relation["relation"] = mini(100, roundi(_number_or(relation.get("relation", 50), 50.0)) + 12)
			government_trust = mini(100, government_trust + 1)
			_add_log("Гуманитарная помощь отправлена: %s." % str(relation.get("name", "сосед")))
			state_changed.emit()
			return

func start_research(technology_id: String) -> void:
	if not active_research.is_empty():
		_add_log("Сначала завершите текущее исследование.")
		state_changed.emit()
		return
	for technology in technologies:
		if str(technology.get("id", "")) == technology_id and not completed_research.has(technology_id):
			var cost: float = _number_or(technology.get("cost", 0), 0.0)
			if country_state.treasury < cost:
				_add_log("Недостаточно средств для исследования.")
				state_changed.emit()
				return
			country_state.treasury -= cost
			active_research = technology_id
			research_progress = 0
			_add_log("Начато исследование: %s." % str(technology.get("name", "")))
			state_changed.emit()
			return

func advance_month() -> void:
	if country_state == null:
		return
	_calculate_budget()
	var balance: float = monthly_income - monthly_expenses
	country_state.treasury = maxf(0.0, country_state.treasury + balance)
	if balance >= 0.0:
		government_trust = mini(100, government_trust + 1)
	else:
		government_trust = maxi(0, government_trust - 2)
		happiness = maxi(0, happiness - 1)
	if tax_rate > 25:
		happiness = maxi(0, happiness - 1)
	elif tax_rate < 12:
		happiness = mini(100, happiness + 1)
	if country_state.stability < 40:
		government_trust = maxi(0, government_trust - 1)
	var monthly_growth_rate: float = 0.00005 if happiness < 50 else 0.00008
	var population_growth: int = maxi(0, roundi(country_state.population * monthly_growth_rate))
	country_state.change_population(population_growth)
	if active_research != "":
		research_progress += 25
		if research_progress >= 100:
			_complete_research()
	current_month += 1
	current_turn += 1
	if current_month > 12:
		current_month = 1
		current_year += 1
	_add_log("Месячный баланс бюджета: %s%.1f млн игровых единиц." % [
		"+" if balance >= 0.0 else "", balance
	])
	_calculate_budget()
	state_changed.emit()

func _complete_research() -> void:
	for technology in technologies:
		if str(technology.get("id", "")) == active_research:
			completed_research.append(active_research)
			match active_research:
				"agriculture":
					country_state.agriculture = mini(100, country_state.agriculture + 5)
				"education":
					country_state.development = mini(100, country_state.development + 4)
					government_trust = mini(100, government_trust + 2)
				"industry":
					country_state.industry = mini(100, country_state.industry + 6)
				"energy":
					country_state.infrastructure = mini(100, country_state.infrastructure + 4)
			_add_log("Исследование завершено: %s." % str(technology.get("name", "")))
			break
	active_research = ""
	research_progress = 0

func _add_log(message: String) -> void:
	event_log.push_front(message)
	while event_log.size() > 12:
		event_log.pop_back()
	log_added.emit(message)
