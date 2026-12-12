extends RefCounted
class_name SaveMigrator

const CURRENT_VERSION := 3

static func migrate(source: Dictionary) -> Dictionary:
	var payload := source.duplicate(true)
	var version := int(payload.get("version", 1))
	if version < CURRENT_VERSION:
		var old_campaign = payload.get("campaign_4x", {})
		if typeof(old_campaign) == TYPE_DICTIONARY:
			var canonical = old_campaign.get("state", old_campaign)
			if typeof(canonical) == TYPE_DICTIONARY and not canonical.is_empty():
				payload["campaign_state"] = canonical.duplicate(true)
		payload.erase("campaign_4x")
		# The former day counter is retained only as a derived compatibility value.
		payload["current_day"] = 1
		payload["days_elapsed"] = maxi(0, (int(payload.get("current_turn", 1)) - 1) * 30)
	payload["version"] = CURRENT_VERSION
	return payload
