extends RefCounted

const CONTINENTS := {
	0: ["Eastern Kingdoms", "easternkingdoms", Rect2(0.727, 0.16, 0.21, 0.60)],
	1: ["Kalimdor", "kalimdor", Rect2(0.053, 0.245, 0.275, 0.538)],
	571: ["Northrend", "northrend", Rect2(0.35, 0.068, 0.29, 0.25)],
	1220: ["Broken Isles", "broken_isles", Rect2(0.579, 0.345, 0.094, 0.136)],
	1642: ["Zandalar", "zandalar", Rect2(0.492, 0.609, 0.064, 0.104)],
	1643: ["Kul Tiras", "kul_tiras", Rect2(0.662, 0.465, 0.069, 0.084)],
}

const REGIONS := {
	0: {
		"3430": Vector2(0.616, 0.092), "3433": Vector2(0.585, 0.154),
		"85": Vector2(0.415, 0.239), "1497": Vector2(0.453, 0.264), "130": Vector2(0.403, 0.367),
		"28": Vector2(0.475, 0.223), "139": Vector2(0.567, 0.217), "36": Vector2(0.466, 0.294),
		"267": Vector2(0.454, 0.344), "47": Vector2(0.544, 0.310), "45": Vector2(0.535, 0.372),
		"11": Vector2(0.499, 0.465), "1": Vector2(0.459, 0.559), "1537": Vector2(0.479, 0.532),
		"38": Vector2(0.569, 0.532), "51": Vector2(0.483, 0.607), "3": Vector2(0.553, 0.623),
		"46": Vector2(0.474, 0.650), "1519": Vector2(0.427, 0.681),
		"12": Vector2(0.463, 0.704), "44": Vector2(0.532, 0.715), "40": Vector2(0.421, 0.760),
		"10": Vector2(0.473, 0.768), "41": Vector2(0.508, 0.775), "8": Vector2(0.551, 0.760),
		"4": Vector2(0.542, 0.824), "33": Vector2(0.480, 0.868), "90019": Vector2(0.333, 0.420),
	},
	1: {
		"141": Vector2(0.422, 0.112), "148": Vector2(0.474, 0.323), "361": Vector2(0.492, 0.274),
		"493": Vector2(0.535, 0.198), "618": Vector2(0.566, 0.265), "331": Vector2(0.495, 0.382),
		"16": Vector2(0.620, 0.347), "406": Vector2(0.448, 0.437), "17": Vector2(0.501, 0.531),
		"1637": Vector2(0.572, 0.439), "14": Vector2(0.575, 0.494), "405": Vector2(0.414, 0.575),
		"215": Vector2(0.468, 0.590), "1638": Vector2(0.454, 0.561), "15": Vector2(0.560, 0.677),
		"357": Vector2(0.417, 0.719), "400": Vector2(0.481, 0.751), "490": Vector2(0.479, 0.805),
		"1377": Vector2(0.426, 0.874), "440": Vector2(0.554, 0.878), "1657": Vector2(0.387, 0.133),
	},
	571: {
		"3537": Vector2(0.240, 0.641), "3711": Vector2(0.250, 0.415), "210": Vector2(0.392, 0.277),
		"4197": Vector2(0.324, 0.515), "65": Vector2(0.476, 0.577), "2817": Vector2(0.488, 0.467),
		"4395": Vector2(0.421, 0.435), "67": Vector2(0.576, 0.298), "66": Vector2(0.695, 0.442),
		"394": Vector2(0.727, 0.575), "495": Vector2(0.790, 0.802), "4742": Vector2(0.460, 0.155),
	},
	1220: {
		"90001": Vector2(0.470, 0.182), "90002": Vector2(0.296, 0.362), "90003": Vector2(0.620, 0.308),
		"90004": Vector2(0.470, 0.435), "90005": Vector2(0.339, 0.555), "90006": Vector2(0.638, 0.646),
	},
	1642: {"90007": Vector2(0.580, 0.524), "90008": Vector2(0.370, 0.320), "90009": Vector2(0.650, 0.208)},
	1643: {"90010": Vector2(0.318, 0.615), "90011": Vector2(0.675, 0.676), "90012": Vector2(0.557, 0.292)},
}

const EXTRA_ZONES := {
	"90001": {"name": "Highmountain", "continent": 1220},
	"90002": {"name": "Val’sharah", "continent": 1220},
	"90003": {"name": "Stormheim", "continent": 1220},
	"90004": {"name": "Suramar", "continent": 1220},
	"90005": {"name": "Azsuna", "continent": 1220},
	"90006": {"name": "Broken Shore", "continent": 1220},
	"90007": {"name": "Zuldazar", "continent": 1642, "map": "zuldazar"},
	"90008": {"name": "Vol’dun", "continent": 1642},
	"90009": {"name": "Nazmir", "continent": 1642},
	"90010": {"name": "Drustvar", "continent": 1643},
	"90011": {"name": "Tiragarde Sound", "continent": 1643},
	"90012": {"name": "Stormsong Valley", "continent": 1643},
	"90019": {"name": "Gilneas", "continent": 0, "map": "gilneas"},
	"90020": {"name": "Underbelly", "continent": 571, "map": "underbelly"},
}

# Source coordinates are normalized to the parent map. The four illustrated
# sheets have their own scale, calibrated against the starter settlements.
const STARTERS := {
	"9":   ["12", Vector2(.489,.416), Rect2(.342,.279,.42,.266)],
	"132": ["1", Vector2(.288,.67), Rect2(.13,.535,.245,.29)],
	"154": ["85", Vector2(.311,.66), Rect2(.182,.523,.234,.253)],
	"363": ["14", Vector2(.426,.688), Rect2(.332,.596,.216,.14)],
	"188": ["141", Vector2(.59,.41), Rect2(.505,.29,.19,.195)],
	"220": ["215", Vector2(.445,.765), Rect2(.35,.715,.31,.235)]
}
const INSETS := ["188","220"]

static func region(id: String) -> String:
	return STARTERS[id][0] if STARTERS.has(id) else id

const SUBREGIONS := {"141": ["188"], "215": ["220"], "1": ["132"], "12": ["9"], "14": ["363"], "85": ["154"], "4395": ["90020"]}
const MAPS := {
	"world": "azeroth", "northrend": "northrend", "broken_isles": "broken-isles", "kul_tiras": "kul-tiras",
	"zandalar": "zandalar", "zuldazar": "zuldazar", "gilneas": "gilneas", "dalaran": "dalaran",
	"underbelly": "underbelly", "northrend_3537": "borean-tundra", "northrend_65": "dragonblight",
	"northrend_394": "grizzly-hills", "northrend_495": "howling-fjord", "northrend_67": "storm-peaks",
	"northrend_4197": "wintergrasp", "northrend_210": "icecrown", "northrend_3711": "sholazar-basin",
	"northrend_66": "zul-drak",
}

static func continent_name(id: int) -> String:
	return CONTINENTS.get(id, ["Azeroth"])[0]

static func continent_map(id: int) -> String:
	return CONTINENTS.get(id, ["Azeroth", "world"])[1]

static func art_path(map_name: String) -> String:
	if MAPS.has(map_name):
		return "res://assets/expanded-maps/%s.webp" % MAPS[map_name]
	return "res://assets/maps/%s.webp" % map_name
