class_name Catalog
extends RefCounted
## Every relic, price and reward. Numbers come from version 1.0 unless a comment says otherwise.

const SIZE := 6
const TIERS := 68
const WILD := 0

# name, one line about it. The order is 1.0's: a tier number never changes meaning in a save.
const RELICS: Array[Array] = [
	["Spark", "The smallest bit of magic there is."], ["Glow", "Three sparks, finally getting along."], ["Shimmer", "A star that fits in your palm."], ["Crystal", "It hums when nobody's listening."], ["Gem", "Cut by moonlight, set by hand."], ["Orb", "Look in. Something looks back."],
	["Rune", "Nobody remembers what it says. It does."], ["Amulet", "Warm on cold mornings."], ["Wand", "Point it away from the curtains."], ["Staff", "Caught lightning once. Kept it."], ["Crown", "Heavier than it looks."], ["Scepter", "For pointing at things with authority."],
	["Dragon", "Small, proud and always hungry."], ["Phoenix", "It has done this before."], ["Unicorn", "Only shows up when you aren't looking."], ["Portal", "Mind the step."], ["Galaxy", "Some assembly required."], ["Infinity", "Goes on a bit."],
	["Ore", "Gold, with a little convincing."], ["Herb", "Good for potions. Better in soup."], ["Droplet", "The first ingredient of everything."], ["Ember", "It wants to be a bonfire."], ["Gust", "Caught in a jar, briefly."], ["Alembic", "Drip by patient drip."], ["Vial", "Label's missing. Probably fine."], ["Coin", "Lucky on both sides."], ["Shield", "Has never lost an argument."], ["Dagger", "Quick, quiet, sharp-tongued."],
	["Satellite", "Always knows where you left it."], ["Saucer", "Borrowed. Do not ask from whom."], ["Compass", "Points to what you're looking for."], ["Telescope", "Brings far things home."], ["Gear", "The world turns on small teeth."], ["Memory", "Every song ever hummed here."], ["Helix", "The recipe for you."], ["Magnet", "Very attractive."], ["Power Cell", "A thunderstorm on standby."], ["Beacon", "Someone out there is waving."],
	["Leaf", "It kept a little of the rain."], ["Moon", "Tonight's, on loan."], ["Butterfly", "Somewhere, a storm begins."], ["Rainbow", "Both ends included."], ["Lotus", "Opens when you breathe out."], ["Eagle", "Sees the crumb from the clouds."], ["Wolf", "Loyal to whoever has the snacks."], ["Crab", "Forward is overrated."], ["Wave", "It always comes back."], ["Mountain", "In no hurry."],
	["Scroll", "Sealed for a good reason."], ["Seer's Eye", "Blinks when you lie."], ["Heartwood Wand", "Two branches that grew together."], ["Watcher", "Keeps bad luck at the door."], ["Balance", "A little of each in the other."], ["Candle", "Burns down, never out."], ["Lattice", "Four gems, one thought."], ["Gauntlet", "For handling hot ideas."], ["Grimoire", "It turns its own pages."], ["Hourglass", "Every grain is a second chance."],
	["Star", "Pleased to meet you."], ["Bright Star", "Shows off, and has earned it."], ["Stardust", "Swept up after the party."], ["Shooting Star", "Make it count."], ["Comet", "Back in seventy-six years."], ["Sun", "Good morning."], ["New Moon", "Good night."], ["Ringed World", "Dressed for the occasion."], ["Nebula", "Where stars are baked."], ["Dawn", "Everything, starting again."],
]

# a chapter for every shelf in the collection; its light colors the workshop
const CHAPTERS: Array[Dictionary] = [
	{"name": "First Sparks", "from": 1, "to": 18, "a": "7b4dff", "b": "ffb35c"},
	{"name": "The Alchemist's Shelf", "from": 19, "to": 28, "a": "2fbf83", "b": "ffb46a"},
	{"name": "The Tinkerer's Bench", "from": 29, "to": 38, "a": "2f8dff", "b": "ff9d4d"},
	{"name": "The Wild", "from": 39, "to": 48, "a": "21b7a4", "b": "ffd37a"},
	{"name": "The Arcane Study", "from": 49, "to": 58, "a": "d13fb0", "b": "ffa25c"},
	{"name": "The Observatory", "from": 59, "to": 68, "a": "4a5bff", "b": "ffe0a0"},
]

const ENERGY_SECS := 300            # one energy every five minutes
const START := {"energy": 50, "max_energy": 100}

# what the buttons on the board cost, in coins
const COST := {"summon": 80, "dup": 120, "clear": 100, "shuffle": 150, "power": 200}
const HINT_GEMS := 10
const SPIN_GEMS := 30
const SUMMON_COUNT := 4

# real money. ids are the live App Store products and must never change
const PACKS: Array[Dictionary] = [
	{"id": "consumable.gems.100", "name": "100 gems", "gems": 100, "usd": "$0.99", "icon": "i_gem"},
	{"id": "consumable.gems.500", "name": "500 gems", "gems": 500, "usd": "$3.99", "icon": "i_gem"},
	{"id": "consumable.gems.1200", "name": "1,200 gems", "gems": 1200, "usd": "$9.99", "icon": "i_chest"},
	{"id": "consumable.energy.100", "name": "100 energy", "energy": 100, "usd": "$1.99", "icon": "i_energy"},
	{"id": "consumable.energy.500", "name": "500 energy", "energy": 500, "usd": "$3.99", "icon": "i_energy"},
]
## 1.0 sold this on iPhone although it never showed ads there. 2.0 has no ads anywhere, so it isn't
## sold any more. Whoever bought it keeps a gold rim on the board (Save.d.patron).
const REMOVE_ADS := "nonconsumable.remove_adsAll"

const SPECIALS: Array[Dictionary] = [
	{"id": "wild", "name": "Wildcard prism", "text": "Merges with anything. One use.", "gems": 200, "level": 1, "icon": "wild"},
	{"id": "warp", "name": "Time warp", "text": "100 energy right now, even above your limit.", "gems": 120, "level": 1, "icon": "i_clock"},
	{"id": "booster", "name": "Energy booster", "text": "+50 to your energy limit for good, and 50 energy now.", "gems": 300, "level": 1, "icon": "i_max"},
	{"id": "power", "name": "Pair merges", "text": "Merge just two alike, three times.", "gems": 150, "level": 2, "icon": "i_power"},
	{"id": "bomb", "name": "Bomb rune", "text": "Clears a 3 by 3 patch. One use.", "gems": 180, "level": 2, "icon": "i_bomb"},
	{"id": "auto", "name": "Quick hand", "text": "Hold a relic to gather and merge its neighbors.", "gems": 160, "level": 2, "icon": "i_auto"},
	{"id": "up", "name": "Ascension shard", "text": "Lifts any relic one tier. One use.", "gems": 250, "level": 3, "icon": "i_up"},
]

const SPIN: Array[Dictionary] = [
	{"gems": 10, "odds": 30}, {"coins": 25, "odds": 30}, {"energy": 20, "odds": 20},
	{"coins": 60, "odds": 10}, {"gems": 50, "odds": 7}, {"energy": 100, "odds": 3},
]

# id, title, text, kind, target, gems. The first ten are 1.0's; the rest are new
const FEATS: Array[Array] = [
	["first_merge", "First merge", "Merge something. Anything.", "merges", 1, 10], ["merge_master", "Merge master", "Make 50 merges", "merges", 50, 50], ["merge_legend", "Merge legend", "Make 200 merges", "merges", 200, 100],
	["tier_5", "Rising star", "Make a tier 5 relic", "highest", 5, 25], ["tier_10", "Master mergeician", "Make a tier 10 relic", "highest", 10, 75], ["tier_15", "Legendary", "Make a tier 15 relic", "highest", 15, 150],
	["collector", "Collector", "Find 8 relics", "found", 8, 40], ["completionist", "First shelf full", "Find 18 relics", "found", 18, 200],
	["daily_1", "Dedication", "Play 7 days in a row", "streak", 7, 30], ["daily_2", "Devotion", "Play 30 days in a row", "streak", 30, 100],
	["merge_1000", "Workshop hero", "Make 1,000 merges", "merges", 1000, 150], ["tier_28", "Alchemist", "Make a tier 28 relic", "highest", 28, 150], ["tier_38", "Tinkerer", "Make a tier 38 relic", "highest", 38, 175], ["tier_48", "Wildkeeper", "Make a tier 48 relic", "highest", 48, 200],
	["tier_58", "Archmage", "Make a tier 58 relic", "highest", 58, 225], ["tier_68", "Dawnbringer", "Make the last relic", "highest", 68, 500], ["daily_win_7", "Recipe book", "Win 7 daily recipes", "recipes", 7, 100],
]

# Game Center, as set up for the live app
const GC := "com.mergeworks.mergeworks."
const BOARDS := {"merges": GC + "leaderboard.total_merges", "highest": GC + "leaderboard.highest_tier", "level": GC + "leaderboard.player_level"}
const GC_FEATS := {"first": GC + "achievement.first_merge", "tier5": GC + "achievement.reach_tier_5", "tier10": GC + "achievement.reach_tier_10", "tier15": GC + "achievement.reach_tier_15", "level5": GC + "achievement.reach_level_5", "level10": GC + "achievement.reach_level_10"}


## A second spin costs gems, and gems can be bought. European ratings call that a paid random item and
## give the game a 16, so on Google Play the wheel is one free spin a day.
static func paid_spins() -> bool:
	return OS.get_name() != "Android"


static func relic(t: int) -> String:
	return RELICS[clampi(t, 1, TIERS) - 1][0]


static func about(t: int) -> String:
	return RELICS[clampi(t, 1, TIERS) - 1][1]


static func chapter(t: int) -> int:
	for i in CHAPTERS.size():
		if t <= int(CHAPTERS[i].to):
			return i
	return CHAPTERS.size() - 1


# ------------------------------------------------------------------ levels: from how many relics you have found
static func level_top(level: int) -> int:
	var early := [1, 3, 5, 8]
	if level <= 4:
		return early[maxi(level, 1) - 1]
	var n := 8
	for l in range(5, level + 1):
		n += l - 1
	return n


static func level_for(found: int) -> int:
	var l := 1
	while maxi(found, 1) > level_top(l) and l < 99:
		l += 1
	return l


# ------------------------------------------------------------------ what a merge pays
static func merge_coins(tier: int, count: int, mastery: int, town: int) -> int:
	var bonus := clampf(1.0 + clampi(mastery - 1, 0, 50) * 0.01 + clampi(town, 0, 20) * 0.03, 1.0, 2.5)
	return roundi((4 + tier * 2 + clampi(count - 3, 0, 6) * 2) * bonus)


static func merge_mastery(tier: int, count: int) -> int:
	return clampi(3 + tier + clampi(count - 3, 0, 8), 1, 40)


static func merge_season(tier: int, count: int) -> int:
	return clampi(2 + tier / 2 + clampi(count - 3, 0, 8), 1, 25)


static func season_need(l: int) -> int:
	return 60 + l * 20 if l <= 5 else 160 + (l - 5) * 35


static func season_coins(l: int) -> int:
	if l <= 10:
		return 20 + l * 4
	return 60 + (l - 10) * 3 if l <= 25 else 105 + (l - 25) * 2


static func mastery_need(l: int) -> int:
	return 80 + l * 40 if l <= 3 else 200 + (l - 3) * 70


static func town_cost(kind: String, next: int) -> int:
	return 250 + clampi(next, 0, 20) * 180 if kind == "coins" else 300 + clampi(next, 0, 20) * 220
