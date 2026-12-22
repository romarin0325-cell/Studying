extends "res://sim/rules.gd"
## Classic laboratory · historical ad9ba240 simulation only. Excluded from player builds.

var STAGES
var lasers=[]

func distance(v_a = null, v_b = null):
	return _len((v_a.get("x") - v_b.get("x")), (v_a.get("y") - v_b.get("y")))

var BOMB_DURATIONS = [4, 2, 3, 3, 3, 3, 3, 3, 10]
var BOMB_INVULNERABILITY = [4, 2, 3, 3, 3, 3, 3, 3, 2]
var DUNGEON_ENEMY_SCALE = [1.12, 1.16, 1.2, 1.25, 1.3, 1.35, 1.55]
var ABYSS_ENEMY_HP_SCALE = [1.3, 1.26, 1.22, 1.18, 1.14, 1.1]
var ABYSS_SENTINEL_HP_SCALE = [1.4, 1.36, 1.32, 1.28, 1.24, 1.2]
var ABYSS_BOSS_HP_SCALE = [1.6, 1.54, 1.48, 1.42, 1.36, 1.3]
var MIRACLE_BOMBS = 5
var RECOVERY_DROP_RATE = 0.7
var EVENT_TELEPORT_HP_MULTIPLIER = 1.25
var challenge
var pendingArtifacts
var celestialWave
var hero
var heroIndex
var weaponIndex
var weapon
var width
var height
var seed
var mode
var difficulty
var loadout
var artifacts
var maxLife
var maxBombs
var room
var reviveUsed
var reviveAttempts
var fairyFire
var darkFairyFire
var maskUses
var player
var score
var bestCombo
var combo
var comboTime
var graze
var kills
var power
var powerPoints
var bombs
var attackBonus
var bombTime
var bombPulse
var comboDuration
var powerRequirement
var time
var totalTime
var phase
var phaseTime
var finished
var zones
var areaFire
var scoreBonus
var rankBonus
var timeBonus
var bonusesFinalized
var shots
var bullets
var enemies
var particles
var pickups
var effects
var hazards
var stats
var stageIndex
var bossPattern
var dungeon
var level
var stage
var spawnTime
var wave
var boss
var bossDefeated
var bossClock
var bossElapsed
var bossClearTime
var sentinelSpawned
var frostTime
var orbitHits
var orbitPrevious
var roomRecovered
var bombKind
var bombDuration
var bombElapsed
var bombTicks
var bombDamagePool
var bombInvincibility
var bombOrigin

func _init(_args1 = {}):
	var former=JSON.parse_string(FileAccess.get_file_as_string("res://dev/classic.json"))
	HEROES=former.HEROES
	STAGES=former.STAGES
	DUNGEONS=former.DUNGEONS
	LIMITS=former.LIMITS
	DIFFICULTIES=former.DIFFICULTIES
	COLLECTIBLE_ARTIFACTS=former.COLLECTIBLE_ARTIFACTS
	var _t2 = _args1
	var v_hero = _t2.get("hero", 0)
	var v_weapon = _t2.get("weapon", 0)
	var v_stage = _t2.get("stage", 0)
	var v_height = _t2.get("height", 900)
	var v_seed = _t2.get("seed", 41)
	var v_mode = _t2.get("mode", "normal")
	var v_artifacts = _t2.get("artifacts", [])
	var v_challenge = _t2.get("challenge", false)
	self.challenge = v_challenge
	self.pendingArtifacts = null
	self.celestialWave = 0
	self.hero = _lookup(HEROES, v_hero)
	self.heroIndex = v_hero
	self.weaponIndex = v_weapon
	self.weapon = _lookup(self.hero.get("weapons"), v_weapon).get("id")
	self.width = 450
	self.height = v_height
	self.seed = int(v_seed)
	self.mode = v_mode
	var _action3 = func(v_d = null):
		return (v_d.get("id") == v_mode)
	self.difficulty = _either(_find(DIFFICULTIES, _action3), _lookup(DIFFICULTIES, 1))
	self.loadout = loadoutStats(v_artifacts, self.difficulty.get("id"))
	self.artifacts = self.loadout.get("ids").duplicate()
	self.maxLife = (self.loadout.get("maxLife") + _either(self.hero.get("lifeBonus"), 0))
	self.maxBombs = (self.loadout.get("maxBombs") + _either(self.hero.get("bombBonus"), 0))
	self.room = 0
	self.reviveUsed = false
	self.reviveAttempts = 0
	self.fairyFire = 0
	self.darkFairyFire = 0
	self.maskUses = 0
	self.player = {"x": 225, "y": (v_height * 0.78), "targetX": 225, "targetY": (v_height * 0.78), "radius": max(1, (_either(self.hero.get("radius"), 5) + self.loadout.get("radius"))), "lives": (self.loadout.get("lives") + _either(self.hero.get("lifeBonus"), 0)), "barrier": _has(self.artifacts, "clover"), "invincible": 2.5, "fire": 0, "tilt": 0, "recoil": 0}
	self.score = 0
	self.bestCombo = 0
	self.combo = 0
	self.comboTime = 0
	self.graze = 0
	self.kills = 0
	self.power = (2 if _has(self.artifacts, "origin") else 1)
	self.powerPoints = 0
	self.bombs = min(self.maxBombs, (self.loadout.get("bombs") + _either(self.hero.get("bombBonus"), 0)))
	self.attackBonus = self.loadout.get("attack")
	self.bombTime = 0
	self.bombPulse = 0
	self.comboDuration = (5.6 if _has(self.artifacts, "hourglass") else 3.6)
	self.powerRequirement = ((4 if _has([0, 7], self.heroIndex) else 3) - (1 if _has(self.artifacts, "dew") else 0))
	self.time = 0
	self.totalTime = 0
	self.phase = "intro"
	self.phaseTime = 0
	self.finished = false
	self.zones = []
	self.areaFire = 0
	self.scoreBonus = 0
	self.rankBonus = 0
	self.timeBonus = 0
	self.bonusesFinalized = false
	self.shots = []
	self.bullets = []
	self.enemies = []
	self.particles = []
	self.pickups = []
	self.effects = []
	self.hazards = []
	self.stats = {"shots": 0, "hits": 0, "damage": 0, "bombs": 0, "maxBullets": 0, "bossKills": 0, "deaths": 0}
	if v_challenge:
		if _has(self.artifacts, "resurgence"):
			self.player.lives = self.maxLife
		if _has(self.artifacts, "miracle"):
			self.bombs = min(self.maxBombs, (self.bombs + MIRACLE_BOMBS))
		if (_has(self.artifacts, "resurgence") or _has(self.artifacts, "miracle")):
			self.setMaxPower()
	self.startStage((0 if v_challenge else v_stage))

func random():
	self.seed = ((((self.seed * 1664525) + 1013904223)) & 4294967295)
	return (self.seed / float(4294967296))

var isAbyss:
	get: return _read_isAbyss()
func _read_isAbyss():
	return (self.mode == "abyss")

var usesHeroBomb:
	get: return _read_usesHeroBomb()
func _read_usesHeroBomb():
	return ((not _has(self.artifacts, "sun")) and (not _has(self.artifacts, "holyflame")))

var reviveRemaining:
	get: return _read_reviveRemaining()
func _read_reviveRemaining():
	return max(0, (self.loadout.get("revives") - max(self.reviveAttempts, (1 if self.reviveUsed else 0))))

func holySwordBonus(v_enemy = null):
	var v_ratio = clamp((distance(self.player, v_enemy) / float(_len(self.width, self.height))), 0, 1)
	return (0.5 * (1 - (v_ratio * v_ratio)))

func abyssEnemyHpScale(v_enemy = null):
	if (not self.isAbyss):
		return 1
	return (_fallback(_lookup(ABYSS_SENTINEL_HP_SCALE, self.stageIndex), 1.2) if v_enemy.get("miniboss") else _fallback(_lookup(ABYSS_ENEMY_HP_SCALE, self.stageIndex), 1.1))

func abyssBossHpScale():
	return (_fallback(_lookup(ABYSS_BOSS_HP_SCALE, self.stageIndex), 1.3) if self.isAbyss else 1)

func enemyProjectileSpeedScale():
	var _action4 = func(v_d = null):
		return (v_d.get("id") == "hard")
	return (_find(DIFFICULTIES, _action4).get("speed") if (((self.isAbyss and (self.stageIndex == 5)) and (self.bossPattern == 2)) and (self.phase == "boss")) else self.difficulty.get("speed"))

func eventSubpatternInterval(v_phase = null):
	return ((4.5 if (v_phase >= 2) else 5.5) if self.isAbyss else (5 if (v_phase >= 2) else 6))

func emit(v_type = null, v_data = {}):
	feedback.emit({"type": v_type}.merged(v_data, true))

func startStage(v_index = null, v_room = 0):
	self.stageIndex = v_index
	self.room = v_room
	self.dungeon = _lookup(DUNGEONS, v_index)
	self.level = (5.35 if self.dungeon.get("event") else v_index)
	self.stage = _lookup(STAGES, v_index).merged({"name": _lookup(self.dungeon.get("rooms"), v_room), "duration": ((25 + (self.level * 3)) + (v_room * 5))}, true)
	self.time = 0
	self.phase = "intro"
	self.phaseTime = 0
	self.spawnTime = 0
	self.wave = 0
	self.boss = null
	self.bossDefeated = false
	self.bossPattern = (-1)
	self.bossClock = 0
	self.bossElapsed = 0
	self.bossClearTime = INF
	self.sentinelSpawned = false
	self.enemies.clear()
	self.bullets.clear()
	self.shots.clear()
	self.hazards.clear()
	self.pickups.clear()
	var _t5 = 225
	self.player.x = _t5
	self.player.targetX = _t5
	var _t6 = (self.height * 0.79)
	self.player.y = _t6
	self.player.targetY = _t6
	self.zones.resize(int(0))
	self.areaFire = 0
	self.effects.clear()
	self.particles.clear()
	self.player.fire = 0
	self.bombTime = 0
	self.pendingArtifacts = null
	self.celestialWave = 0
	if _has(self.artifacts, "blessing"):
		self.player.barrier = true
	self.frostTime = 0
	self.orbitHits = [[], []]
	self.orbitPrevious = null
	self.roomRecovered = false
	self.player.invincible = 3
	self.emit("stage", {"stage": v_index, "room": v_room})

func nearest(v_x = null, v_y = null, v_range = 1000, v_exclude = null):
	var v_best = null
	var v_bestD = v_range
	for v_enemy in self.enemies:
		if ((((_num(v_enemy.get("hp")) <= 0) or (is_same(v_enemy, v_exclude))) or (_num(v_enemy.get("y")) < 15)) or (_num(v_enemy.get("y")) > (self.height - 75))):
			continue
		var v_d = _len((v_enemy.get("x") - v_x), (v_enemy.get("y") - v_y))
		if (v_d < v_bestD):
			v_bestD = v_d
			v_best = v_enemy
	return v_best

func move(v_x = null, v_y = null):
	self.player.targetX = clamp(v_x, 20, 430)
	self.player.targetY = clamp(v_y, 95, (self.height - 74))

func add(v_list = null, v_object = null, v_cap = null):
	if (self[v_list].size() < v_cap):
		self[v_list].append(v_object)

func particlesAt(v_x = null, v_y = null, v_color = null, v_count = 10, v_force = 1):
	for v_i in range(int(0), ceili(v_count), 1):
		var v_a = (self.random() * TAU)
		var v_s = ((30 + (self.random() * 100)) * v_force)
		self.add("particles", {"x": v_x, "y": v_y, "vx": (cos(v_a) * v_s), "vy": (sin(v_a) * v_s), "color": v_color, "life": (0.25 + (self.random() * 0.45)), "max": 0.7, "r": (1 + (self.random() * 3))}, LIMITS.get("particles"))

func effect(v_type = null, v_data = null):
	self.add("effects", {"type": v_type, "age": 0, "life": 0.35}.merged(v_data, true), LIMITS.get("effects"))

func shot(v_angle = null, v_damage = null, v_type = null, v_extra = {}):
	var v_p = self.player
	self.add("shots", {"x": v_p.get("x"), "y": (v_p.get("y") - 26), "vx": (sin(v_angle) * 540), "vy": ((-cos(v_angle)) * 540), "damage": v_damage, "type": v_type, "r": 8, "life": 2.5, "hit": []}.merged(v_extra, true), LIMITS.get("shots"))
	self.stats.shots += 1

func fire(v_dt = null):
	var v_p = self.player
	v_p.fire -= v_dt
	if (_num(v_p.get("fire")) > 0):
		return
	var v_boost = (1.75 if (((self.heroIndex == 2) and self.usesHeroBomb) and (self.bombTime > 0)) else 1)
	var v_damage = (((10 + (self.power * 2.5)) * v_boost) * (1.1 if (self.heroIndex == 2) else 1))
	v_p.recoil = 1
	if (((self.heroIndex == 8) and self.usesHeroBomb) and (self.bombTime > 0)):
		v_p.fire = 0.16
		for v_side in [(-1), 1]:
			self.shot((v_side * 0.055), ((v_damage * 3.914) * self.loadout.get("bomb")), "darkglass", {"x": (v_p.get("x") + (v_side * 14)), "r": 17, "pierce": true, "vy": (-700), "damageKind": "bomb"})
		self.emit("shot", {"weapon": "darkglass"})
		return
	match self.weapon:
		"homing":
			v_p.fire = 0.14
			for v_i in range(int(0), ceili((2 + floori((self.power / float(2))))), 1):
				self.shot(((v_i - ((1 + floori((self.power / float(2)))) / float(2))) * 0.24), (v_damage * 0.698544), "star", {"homing": true, "r": 7, "speed": 520})
		"laser":
			v_p.fire += 0.075
			var v_width = (13 + (self.power * 3))
			for v_e in self.enemies:
				if ((_num(v_e.get("y")) < _num(v_p.get("y"))) and (abs((v_e.get("x") - v_p.get("x"))) < (v_e.get("r") + (v_width / float(2))))):
					if ((v_e.get("lastLaserHit") == null) or ((self.totalTime - v_e.get("lastLaserHit")) > 0.15)):
						v_e.lock = 0
					v_e.lastLaserHit = self.totalTime
					v_e.lock = min(3.25, (_either(v_e.get("lock"), 0) + 0.075))
					self.damage(v_e, ((v_damage * 1.02925056) * (1 + min(0.65, (v_e.get("lock") * 0.2)))), v_e.get("x"), v_e.get("y"))
		"dagger":
			v_p.fire = 0.095
			for v_x in [(-10), 10]:
				self.shot(0, (v_damage * 0.8926632), "dagger", {"x": (v_p.get("x") + v_x), "pierce": true, "vy": (-730), "r": 8})
		"melee":
			v_p.fire = 0.7
			var v_reach = (156 + (self.power * 8))
			var _t7 = self.stats.shots
			self.stats.shots += 1
			self.effect("slash", {"x": v_p.get("x"), "y": v_p.get("y"), "radius": v_reach, "life": 0.3, "color": self.hero.get("color"), "alternate": fmod(_t7, 2)})
			for v_e in self.enemies:
				if ((_num(v_e.get("y")) < (v_p.get("y") + 20)) and (distance(v_e, v_p) < (v_reach + v_e.get("r")))):
					self.damage(v_e, (v_damage * (14.0454 if (_num(v_e.get("y")) > (v_p.get("y") - 100)) else 9.3636)), v_e.get("x"), v_e.get("y"))
			var _action8 = func(v_b = null):
				if ((_num(v_b.get("y")) < _num(v_p.get("y"))) and (distance(v_b, v_p) < (v_reach * 0.72))):
					self.particlesAt(v_b.get("x"), v_b.get("y"), "#cdb5ff", 2)
					return false
				return true
			self.bullets = self.bullets.filter(_action8)
			self.shot(0, (v_damage * 0.585225), "moon", {"vy": (-430), "r": 15})
		"spread":
			v_p.fire = 0.15
			for v_i in range(int((-1)), floori(1) + 1, 1):
				self.shot((v_i * 0.24), (v_damage * (1.8040536 if (v_i == 0) else 1.061208)), "fire", {"r": 9})
				if (self.power >= 3):
					self.shot(((v_i * 0.24) + 0.065), (v_damage * 0.4775436), "fire", {"r": 5})
		"lance":
			v_p.fire = 0.36
			self.shot(0, (v_damage * 6.3099036), "lance", {"pierce": true, "r": 21, "vy": (-500)})
		"chain":
			v_p.fire = 0.23
			var v_target = self.nearest(v_p.get("x"), (v_p.get("y") - 70), 530)
			if (v_target != null):
				var v_hit = []
				var v_from = {"x": v_p.get("x"), "y": (v_p.get("y") - 24)}
				var v_next = v_target
				for v_i in range(int(0), ceili((3 + floori((self.power / float(2))))), 1):
					if not v_next: break
					_put(v_hit, v_next)
					self.effect("chain", {"x": v_from.get("x"), "y": v_from.get("y"), "tx": v_next.get("x"), "ty": v_next.get("y"), "life": 0.19, "color": "#d3faff"})
					self.damage(v_next, (v_damage * (2.646 if (v_i == 0) else 1.764)), v_next.get("x"), v_next.get("y"))
					v_from = v_next
					var _action9 = func(v_a = null, v_b = null):
						return (distance(v_a, v_from) - distance(v_b, v_from))
					var _action10 = func(v_e = null):
						return (((not _has(v_hit, v_e)) and (_num(v_e.get("hp")) > 0)) and (distance(v_e, v_from) < 210))
					v_next = _lookup(_sort(self.enemies.filter(_action10), _action9), 0)
			else:
				v_p.fire = 0.05
				v_p.recoil = 0
				return
		"petal":
			v_p.fire = 0.16
			for v_i in range(int((-1)), floori(1) + 1, 1):
				self.shot((v_i * 0.2), (v_damage * (1.498941 if (v_i == 0) else 0.8993646)), "petal", {"wave": (v_i * 1.6), "baseX": v_p.get("x"), "homing": (self.power >= 5), "r": 10})
		"frost":
			v_p.fire = 0.19
			for v_x in [(-12), 12]:
				self.shot(0, (v_damage * 1.4041269), "ice", {"x": (v_p.get("x") + v_x), "vy": (-610), "pierce": true, "slow": (2 if (self.power == 5) else 1.6)})
		"snowflake":
			v_p.fire = 0.24
			self.shot(0, (v_damage * 2.3814), "snow", {"homing": true, "bounce": (4 if (self.power == 5) else 3), "r": 13})
		"glass":
			v_p.fire = 0.23
			for v_i in [(-1), 1]:
				self.shot((v_i * 0.07), (v_damage * 2.9295981), "glass", {"x": (v_p.get("x") + (v_i * (16 if (self.power == 5) else 13))), "pierce": true, "vy": (-650), "r": (12 * (1.1 if (self.power == 5) else 1))})
		"midnight":
			v_p.fire = 0.14
			self.shot((sin((self.totalTime * 5)) * 0.18), (v_damage * 1.8326), "clock", {"homing": true, "mark": true, "markRadius": (120 if (self.power == 5) else 100), "r": 10})
		"nightfall":
			v_p.fire = 0.48
			self.shot(0, (v_damage * 7.8414336), "nightmoon", {"r": (28.8 + (10 if (self.power == 5) else 0)), "vy": (-360)})
		"dreamfield":
			v_p.fire = 0.18
			self.shot(0, (v_damage * 0.94031), "nightstar", {"r": 7, "vy": (-620)})
			if (self.totalTime >= self.areaFire):
				self.areaFire = (self.totalTime + 1.15)
				self.shot(0, (v_damage * 0.89082), "seed", {"r": 14, "vy": (-400), "homing": true, "zone": true, "zoneDamage": (v_damage * 0.69286), "zoneRadius": (100 if (self.power == 5) else 90), "fuse": 1.45})
		"promise":
			v_p.fire = 0.2
			for v_side in [(-1), 1]:
				self.shot((v_side * 0.12), (v_damage * 2.06388), "promise", {"x": (v_p.get("x") + (v_side * 20)), "homing": true, "r": 10, "echo": true, "echoRadius": (96 if (self.power == 5) else 80)})
		"haven":
			v_p.fire = 0.42
			self.shot(0, (v_damage * 1.90512), "promise", {"r": 16, "homing": true, "zone": true, "zoneDamage": (v_damage * 2.22264), "zoneRadius": (110 if (self.power == 5) else 100), "fuse": 1, "zoneKind": "haven"})
		"rewind":
			v_p.fire = 0.25
			for v_side in [(-1), 1]:
				self.shot((v_side * 0.045), (v_damage * 2.26141344), "timehand", {"x": (v_p.get("x") + (v_side * 12)), "pierce": true, "r": 11, "vy": (-650)})
		"orbit":
			v_p.fire = 0.12
	self.emit("shot", {"weapon": self.weapon})

func orbitCenters():
	var _action11 = func(v_offset = null):
		var v_a = ((self.totalTime * 2.8) + v_offset)
		return {"x": (self.player.get("x") + (cos(v_a) * 115)), "y": ((self.player.get("y") - 68) + (sin(v_a) * 85.1))}
	return [0, PI].map(_action11)

func updateOrbit(v_previous = null):
	if (((self.weapon != "orbit") or (not _has(["wave", "boss"], self.phase))) or ((self.bombTime > 0) and self.usesHeroBomb)):
		return
	var v_centers = self.orbitCenters()
	var _action12 = func(v_orb = null, v_i = null):
		var v_from = _lookup(v_previous, v_i)
		var v_hits = _lookup(self.orbitHits, v_i)
		for v_e in ([] + self.enemies):
			if ((_num(v_e.get("hp")) <= 0) or (_either(_pair_get(v_hits, v_e), 0) > (self.totalTime + 1e-9))):
				continue
			var v_ax = (v_from.get("x") - _fallback(v_e.get("prevX"), v_e.get("x")))
			var v_ay = (v_from.get("y") - _fallback(v_e.get("prevY"), v_e.get("y")))
			var v_bx = (v_orb.get("x") - v_e.get("x"))
			var v_by = (v_orb.get("y") - v_e.get("y"))
			var v_dx = (v_bx - v_ax)
			var v_dy = (v_by - v_ay)
			var v_q = clamp(((-((v_ax * v_dx) + (v_ay * v_dy))) / float(_either(((v_dx * v_dx) + (v_dy * v_dy)), 1))), 0, 1)
			if (_len((v_ax + (v_dx * v_q)), (v_ay + (v_dy * v_q))) < (v_e.get("r") + 50.4)):
				_pair_set(v_hits, v_e, (self.totalTime + 0.12))
				self.damage(v_e, ((10 + (self.power * 2.5)) * 7.44), v_e.get("x"), v_e.get("y"))
	_each(v_centers, _action12)

func plantZone(v_s = null):
	if (not v_s.get("zone")):
		return
	v_s.zone = false
	var v_kind = _either(v_s.get("zoneKind"), "night")
	var _action13 = func(v_z = null):
		return ((v_z.get("kind") == v_kind) and (distance(v_z, v_s) < 60))
	var v_existing = _find(self.zones, _action13)
	var v_radius = _fallback(v_s.get("zoneRadius"), (100 if (v_kind == "haven") else 90))
	if v_existing:
		v_existing.life = 3
		v_existing.x = v_s.get("x")
		v_existing.y = v_s.get("y")
		v_existing.r = v_radius
		v_existing.damage = v_s.get("zoneDamage")
		return
	self.add("zones", {"x": v_s.get("x"), "y": v_s.get("y"), "r": v_radius, "damage": v_s.get("zoneDamage"), "kind": v_kind, "life": 3, "tick": 0}, 8)
	self.effect("burst", {"x": v_s.get("x"), "y": v_s.get("y"), "radius": v_radius, "life": 0.5, "color": self.hero.get("color")})

func damage(v_enemy = null, v_amount = null, v_x = null, v_y = null, v_kind = "attack"):
	if (((_num(v_enemy.get("hp")) <= 0) or (_num(v_enemy.get("spawnInvincible")) > 0)) or (v_enemy.get("boss") and (self.phase != "boss"))):
		return
	var v_artifactAttack = (((((((((((self.attackBonus - 1) + (0.2 if (_has(self.artifacts, "pendant") and (self.power == 5)) else 0)) + (0.5 if (_has(self.artifacts, "dragon") and (self.player.get("lives") == 1)) else 0)) + (0.5 if (_has(self.artifacts, "chocolate") and (v_enemy.get("boss") or v_enemy.get("miniboss"))) else 0)) + (0.2 if (((_has(self.artifacts, "witch") and (not v_enemy.get("boss"))) and (not v_enemy.get("miniboss"))) and (not v_enemy.get("elite"))) else 0)) + (0.3 if (_has(self.artifacts, "silver") and (v_enemy.get("elite") or v_enemy.get("miniboss"))) else 0)) + (0.3 if (_has(self.artifacts, "eye") and (self.bombs == 0)) else 0)) + (0.5 if (_has(self.artifacts, "startboost") and (self.power == 1)) else 0)) + (0.2 if (_has(self.artifacts, "starpowder") and self.player.get("barrier")) else 0)) + (self.holySwordBonus(v_enemy) if _has(self.artifacts, "holysword") else 0)) + (self.loadout.get("normalAttack") if (v_kind == "attack") else 0))
	v_amount *= (1 + v_artifactAttack)
	v_enemy.hp -= v_amount
	v_enemy.flash = 0.07
	self.stats.damage += v_amount
	self.stats.hits += 1
	if (self.random() < 0.2):
		self.particlesAt(v_x, v_y, self.hero.get("color"), 2)
	if (_num(v_enemy.get("hp")) > 0):
		return
	self.kills += 1
	if (not v_enemy.get("boss")):
		self.combo += 1
		self.comboTime = self.comboDuration
		self.bestCombo = max(self.bestCombo, self.combo)
	var v_points = (15000 if v_enemy.get("boss") else ((600 if v_enemy.get("elite") else 100) * self.multiplier))
	self.score += floori(v_points + 0.5)
	self.particlesAt(v_x, v_y, ("#fff3cf" if v_enemy.get("boss") else self.stage.get("color")), (70 if v_enemy.get("boss") else 15), (2.5 if v_enemy.get("boss") else 1))
	self.effect("burst", {"x": v_x, "y": v_y, "radius": (180 if v_enemy.get("boss") else 38), "life": (1.6 if v_enemy.get("boss") else 0.4), "color": self.stage.get("color")})
	self.emit("kill", {"boss": (not (not v_enemy.get("boss"))), "x": v_x, "y": v_y, "points": v_points})
	if v_enemy.get("boss"):
		self.recoverRoom()
		self.stats.bossKills += 1
		self.bossDefeated = true
		self.bossClearTime = self.bossElapsed
		self.phase = "clear"
		self.phaseTime = 0
		if self.challenge:
			self.awardBossTimeBonus()
		self.clearBullets()
		self.hazards.resize(int(0))
		for v_e in self.enemies:
			v_e.hp = 0
		self.emit("bossDefeated", {"stage": self.stageIndex})
	else:
		self.specialDeath(v_enemy)
		if v_enemy.get("miniboss"):
			self.emit("sentinelDefeated")
		self.drop(v_x, v_y, "score")
		var v_ordinary = ((not v_enemy.get("elite")) and (not v_enemy.get("miniboss")))
		if ((self.random() < 0.2) if (self.challenge and v_ordinary) else (_either((fmod(self.kills, 4) == 0), v_enemy.get("elite")) and (self.random() < 0.9))):
			self.drop((v_x + 12), v_y, "power")
		if ((fmod(self.kills, 37) == 0) and (not _has(self.artifacts, "cursedsword"))):
			self.drop((v_x - 12), v_y, "life")

var multiplier:
	get: return _read_multiplier()
func _read_multiplier():
	return (1 if _has(["warning", "boss"], self.phase) else (1 + min(4, floori((self.combo / float(10))))))

var rank:
	get: return _read_rank()
func _read_rank():
	return (("S" if (_num(self.stats.get("deaths")) <= 5) else ("A" if (_num(self.stats.get("deaths")) <= 15) else "B")) if self.challenge else ("S" if (self.stats.get("deaths") == 0) else ("A" if (_num(self.stats.get("deaths")) < 4) else "B")))

func bossTimeScore(v_seconds = null):
	return (15000 if (v_seconds <= 20) else (10000 if (v_seconds <= 30) else (5000 if (v_seconds <= 40) else 0)))

func awardBossTimeBonus():
	var v_bonus = self.bossTimeScore(self.bossClearTime)
	self.timeBonus += v_bonus
	self.score += v_bonus

func drop(v_x = null, v_y = null, v_type = null):
	if ((v_type == "life") and (_has(self.artifacts, "cursedsword") or (self.random() >= RECOVERY_DROP_RATE))):
		return
	self.add("pickups", {"x": v_x, "y": v_y, "type": v_type, "age": 0, "vx": ((self.random() - 0.5) * 45)}, LIMITS.get("pickups"))

func clearBullets():
	for v_i in range(int(0), ceili(self.bullets.size()), 5):
		self.particlesAt(_lookup(self.bullets, v_i).get("x"), _lookup(self.bullets, v_i).get("y"), self.hero.get("color"), 2)
	self.bullets.resize(int(0))

func bomb():
	if ((not _has(["wave", "boss", "warning"], self.phase)) or (self.bombTime > 0)):
		return false
	var v_paidWithLife = false
	if (self.bombs > 0):
		self.bombs -= 1
	else:
		if ((_has(self.artifacts, "mask") and (_num(self.player.get("lives")) > 1)) and (self.maskUses < 3)):
			self.player.lives -= 1
			self.maskUses += 1
			v_paidWithLife = true
		else:
			return false
	if _has(self.artifacts, "holyflame"):
		self.bombs = 0
		self.power = 1
		self.powerPoints = 0
		self.stats.bombs += 1
		self.bombKind = "holyflame"
		var _t14 = 2
		self.bombTime = _t14
		self.bombDuration = _t14
		var _t15 = 0
		self.bombElapsed = _t15
		self.bombTicks = _t15
		self.bombDamagePool = _t15
		self.bombInvincibility = 2
		self.bombOrigin = {"x": self.player.get("x"), "y": self.player.get("y")}
		self.player.invincible = max(self.player.get("invincible"), 2)
		self.clearBullets()
		self.hazards.resize(int(0))
		self.dropEventSubpatterns(true)
		for v_enemy in ([] + self.enemies):
			self.damage(v_enemy, (5800 * self.loadout.get("bomb")), v_enemy.get("x"), v_enemy.get("y"), "bomb")
		self.emit("bomb", {"hero": self.heroIndex, "holyflame": true})
		return true
	var v_corona = _has(self.artifacts, "sun")
	self.bombKind = ("corona" if v_corona else "hero")
	self.stats.bombs += 1
	self.bombTime = (1 if v_corona else _lookup(BOMB_DURATIONS, self.heroIndex))
	self.bombDuration = self.bombTime
	self.bombElapsed = 0
	self.bombTicks = 0
	self.bombInvincibility = (1 if v_corona else _lookup(BOMB_INVULNERABILITY, self.heroIndex))
	var v_pulse = (65 if (self.heroIndex == 1) else (27 if (self.heroIndex == 3) else (55 if (self.heroIndex == 5) else 42)))
	self.bombDamagePool = (0 if (v_corona or (self.heroIndex == 8)) else (1640 if (self.heroIndex == 6) else (v_pulse * (16 if (self.heroIndex == 1) else 19))))
	self.player.invincible = max(self.player.get("invincible"), self.bombInvincibility)
	self.clearBullets()
	self.hazards.resize(int(0))
	if (((not v_corona) and (self.heroIndex == 3)) and (not v_paidWithLife)):
		self.player.lives = min(self.maxLife, (self.player.get("lives") + 1))
	if ((not v_corona) and (self.heroIndex == 4)):
		self.frostTime = (self.bombDuration + 5)
	if ((not v_corona) and (self.heroIndex == 6)):
		self.power = max(1, (self.power - 1))
		self.powerPoints = 0
	for v_e in ([] + self.enemies):
		self.damage(v_e, ((2000 if v_corona else (82.4 if (self.heroIndex == 8) else (450 if (self.heroIndex == 2) else 260))) * self.loadout.get("bomb")), v_e.get("x"), v_e.get("y"), "bomb")
	self.emit("bomb", {"hero": self.heroIndex, "corona": v_corona})
	return true

func grantBarrier():
	if self.player.get("barrier"):
		return false
	self.player.barrier = true
	self.emit("barrier")
	return true

func hitPlayer():
	var v_p = self.player
	if (((_num(v_p.get("invincible")) > 0) or self.finished) or (not _has(["wave", "boss"], self.phase))):
		return false
	if v_p.get("barrier"):
		v_p.barrier = false
		v_p.invincible = (4 if _has(self.artifacts, "cloak") else 2.5)
		self.effect("barrierBreak", {"x": v_p.get("x"), "y": v_p.get("y"), "radius": 48, "life": 0.45, "color": "#8cefff"})
		self.particlesAt(v_p.get("x"), v_p.get("y"), "#a9f5ff", 12)
		self.emit("barrierBreak")
		return true
	if (_has(self.artifacts, "shield") and (self.bombs > 0)):
		self.bombs -= 1
	else:
		v_p.lives -= 1
	if _has(self.artifacts, "supernova"):
		self.bombs = max(0, (self.bombs - 1))
	self.stats.deaths += 1
	v_p.invincible = (4 if _has(self.artifacts, "cloak") else 2.5)
	self.combo = 0
	self.comboTime = 0
	if (not _has(self.artifacts, "steelshield")):
		self.power = (1 if _has(self.artifacts, "burningcore") else max(1, (self.power - 1)))
		if _has(self.artifacts, "burningcore"):
			self.powerPoints = 0
	self.clearBullets()
	self.particlesAt(v_p.get("x"), v_p.get("y"), "#fff", 30)
	self.emit("hurt")
	if (_num(v_p.get("lives")) <= 0):
		self.dropEventSubpatterns(false)
		self.phase = "defeat"
		self.finished = true
		self.emit("defeat")
	return true

func enemyBullet(v_x = null, v_y = null, v_angle = null, v_speed = null, v_options = {}):
	var v_relaxed = self.enemyProjectileSpeedScale()
	self.add("bullets", {"x": v_x, "y": v_y, "vx": ((cos(v_angle) * v_speed) * v_relaxed), "vy": ((sin(v_angle) * v_speed) * v_relaxed), "r": 5, "age": 0, "color": self.stage.get("color"), "shape": "orb"}.merged(v_options, true), LIMITS.get("bullets"))

func fan(v_x = null, v_y = null, v_count = null, v_speed = null, v_spread = null, v_aim = null, v_opts = {}):
	if v_aim == null: v_aim = (PI / float(2))
	for v_i in range(int(0), ceili(v_count), 1):
		self.enemyBullet(v_x, v_y, (v_aim + ((v_i - ((v_count - 1) / float(2))) * v_spread)), v_speed, v_opts)

func spawnWave():
	var _t16 = self.wave
	self.wave += 1
	var v_n = _t16
	var v_type = fmod(v_n, 5)
	var v_stage = self.level
	var v_image = _fallback(self.dungeon.get("specialType"), self.stageIndex)
	if (v_type == 4):
		self.spawnEnemy(225, (-55), {"elite": true, "r": 29, "hp": (220 + (v_stage * 65)), "speed": 42, "move": "sentry", "fire": 1.7, "image": v_image})
	else:
		var v_count = (4 if (v_type == 2) else 5)
		for v_i in range(int(0), ceili(v_count), 1):
			var v_left = (fmod(v_n, 2) == 0)
			self.spawnEnemy(((55 + (v_i * 85)) if (v_type == 0) else ((65 + (v_i * 20)) if v_left else (385 - (v_i * 20)))), ((-40) - (v_i * 38)), {"hp": (38 + (v_stage * 10)), "speed": ((68 + (v_stage * 8)) + (25 if (v_type == 3) else 0)), "move": ("drift" if (v_type == 0) else ("curve" if (v_type == 1) else ("zigzag" if (v_type == 2) else "dive"))), "side": (1 if v_left else (-1)), "fire": (1.8 + (v_i * 0.25)), "image": v_image, "r": 19})
	if (fmod(v_n, 3) == 1):
		self.spawnEnemy((70 + (self.random() * 310)), (-65), {"special": v_image, "elite": (v_image == 4), "r": 25, "hp": (115 + (v_stage * 35)), "speed": 53, "move": "sentry", "fire": 2, "image": v_image, "countdown": 3})
	self.emit("wave", {"wave": v_n})

func spawnEnemy(v_x = null, v_y = null, v_data = null):
	if (((self.stageIndex == 6) and (not v_data.get("offspring"))) and (v_data.get("elite") or (v_data.get("special") != null))):
		var v_patterns = ([3, 0] if (self.room == 0) else [1, 5])
		var _t17 = self.celestialWave
		self.celestialWave += 1
		v_data = v_data.merged({"elite": true, "special": _lookup(v_patterns, fmod(_t17, 2))}, true)
	var v_specialHp = ((EVENT_TELEPORT_HP_MULTIPLIER if self.dungeon.get("event") else (1.65 if (self.stageIndex == 3) else 1)) if (v_data.get("special") == 3) else (0.9167 if ((v_data.get("special") == 4) and (self.stageIndex == 4)) else 1))
	var v_hp = ((((((v_data.get("hp") * self.difficulty.get("hp")) * (1.4 if self.dungeon.get("event") else _lookup(DUNGEON_ENEMY_SCALE, self.stageIndex))) * (1 + (self.room * 0.12))) * (1.2 if (v_data.get("elite") or v_data.get("miniboss")) else 1)) * v_specialHp) * self.abyssEnemyHpScale(v_data))
	self.add("enemies", {"x": v_x, "y": v_y, "ox": v_x, "age": 0, "flash": 0}.merged(v_data, true).merged({"hp": v_hp, "maxHp": v_hp}, true), LIMITS.get("enemies"))

func specialDeath(v_e = null):
	var v_sealed = (self.dungeon.get("asset") == "behemoth")
	if (v_e.get("special") == 0):
		self.effect("detonation", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": (120 if v_sealed else 82), "wait": (1 if v_sealed else 0.75), "life": (1.3 if v_sealed else 1.05), "fired": false, "color": self.stage.get("color")})
	if (v_e.get("special") == 1):
		for v_side in [(-1), 0, 1]:
			self.spawnEnemy(clamp((v_e.get("x") + (v_side * 22)), 25, 425), v_e.get("y"), {"hp": 16, "r": 12, "speed": 170, "move": "curve", "side": v_side, "fire": 0.65, "image": 1, "offspring": true, "spawnInvincible": (0.5 if (self.dungeon.get("asset") == "harmonious") else 0)})

func spawnSentinel():
	self.sentinelSpawned = true
	self.clearBullets()
	self.spawnEnemy(225, (-80), {"miniboss": true, "elite": true, "hp": (1150 + (self.level * 340)), "r": 38, "speed": 65, "move": "sentry", "fire": 1.8, "image": _fallback(self.dungeon.get("specialType"), self.stageIndex)})
	self.emit("sentinel", {"name": self.dungeon.get("sentinel")})

func sentinelAttack(v_e = null):
	var v_aim = atan2((self.player.get("y") - v_e.get("y")), (self.player.get("x") - v_e.get("x")))
	if self.dungeon.get("event"):
		self.fan(v_e.get("x"), v_e.get("y"), 7, 145, 0.23, v_aim, {"shape": "diamond", "color": self.stage.get("color")})
		return
	if (self.stageIndex == 0):
		self.fan(v_e.get("x"), v_e.get("y"), 7, 120, 0.18, v_aim)
		self.addHazard(clamp(self.player.get("x"), 45, 405), 24)
	if (self.stageIndex == 1):
		for v_side in [(-1), 1]:
			self.fan((v_e.get("x") + (v_side * 40)), v_e.get("y"), 5, 112, 0.2, ((PI / float(2)) + ((v_side * sin(v_e.get("age"))) * 0.6)), {"shape": "heart"})
	if (self.stageIndex == 2):
		for v_i in range(int(0), ceili(16), 1):
			self.enemyBullet(v_e.get("x"), v_e.get("y"), (((v_i * TAU) / float(16)) + (v_e.get("age") * 0.3)), 118, {"shape": "diamond"})
	if (self.stageIndex == 3):
		self.fan(v_e.get("x"), v_e.get("y"), 9, 130, 0.19, v_aim, {"shape": "petal"})
	if (self.stageIndex == 4):
		self.fan(v_e.get("x"), v_e.get("y"), 5, 150, 0.3, v_aim, {"r": 7, "ricochet": 5})
	if (self.stageIndex == 5):
		self.fan(v_e.get("x"), v_e.get("y"), 3, 75, 0.45, v_aim, {"r": 16, "split": true, "shape": "diamond"})
		self.addHazard(clamp(self.player.get("x"), 40, 410), 28)
	if (self.stageIndex == 6):
		self.fan(v_e.get("x"), v_e.get("y"), 5, 150, 0.22, v_aim, {"shape": "diamond"})
		if (v_e.get("special") == 5):
			self.enemyBullet(v_e.get("x"), v_e.get("y"), v_aim, 65, {"r": 16, "split": true})

func recoverRoom():
	if self.roomRecovered:
		return
	self.roomRecovered = true
	if _has(self.artifacts, "will"):
		self.player.lives = min(self.maxLife, (self.player.get("lives") + 1))
	if _has(self.artifacts, "moonlight"):
		self.bombs = min(self.maxBombs, (self.bombs + 1))

func clearRoom():
	if (self.phase != "wave"):
		return
	self.recoverRoom()
	self.phase = "clear"
	self.phaseTime = 0
	self.clearBullets()
	self.hazards.clear()
	self.enemies.clear()
	self.effects.clear()
	self.emit("roomClear", {"room": self.room})

func spawnBoss():
	self.enemies.resize(int(0))
	self.clearBullets()
	self.hazards.resize(int(0))
	self.combo = 0
	self.comboTime = 0
	self.bossElapsed = 0
	var v_hp = (((self.stage.get("hp") * self.difficulty.get("hp")) * 0.936) * self.abyssBossHpScale())
	self.boss = {"boss": true, "x": 225, "y": (-100), "age": 0, "hp": v_hp, "maxHp": v_hp, "r": 42, "flash": 0, "fire": 1.5, "image": self.stageIndex}
	self.enemies.append(self.boss)
	self.phase = "warning"
	self.phaseTime = 0
	self.emit("warning")

func bossAttack(v_dt = null):
	var v_b = self.boss
	if ((not (v_b != null)) or (_num(v_b.get("hp")) <= 0)):
		return
	var v_phase = (0 if ((v_b.get("hp") / float(v_b.get("maxHp"))) > 0.67) else (1 if ((v_b.get("hp") / float(v_b.get("maxHp"))) > 0.34) else 2))
	var v_entered = (v_phase != self.bossPattern)
	if v_entered:
		self.bossPattern = v_phase
		self.clearBullets()
		self.hazards.resize(int(0))
		var _action18 = func(v_f = null):
			return (not _has(["celestialWarning", "eventWave"], v_f.get("type")))
		self.effects = self.effects.filter(_action18)
		v_b.fire = 1.2
		v_b.subpatternNext = null
		if (self.stageIndex == 6):
			v_b.nextLight = (self.bossClock + (3.2 if self.isAbyss else 4))
			v_b.nextBlade = (self.bossClock + 1.5)
			v_b.nextJudgmentCross = (self.bossClock + (2 if self.isAbyss else 3))
			v_b.asteaCrossCount = 0
		self.emit("pattern", {"phase": v_phase, "name": _lookup(self.stage.get("pattern"), v_phase)})
	self.bossClock += v_dt
	v_b.fire -= v_dt
	if v_entered:
		self.armEventSubpattern(v_phase)
	self.tickEventSubpattern(v_phase)
	var v_aim = atan2((self.player.get("y") - v_b.get("y")), (self.player.get("x") - v_b.get("x")))
	var v_speed = ((102 + (self.stageIndex * 10)) + (v_phase * 12))
	var v_t = self.bossClock
	if (((self.stageIndex == 6) and (v_phase == 0)) and (v_t >= _num(v_b.get("nextLight")))):
		v_b.nextLight = (v_t + (3.2 if self.isAbyss else 4))
		var v_gap = clamp(self.player.get("x"), 85, 365)
		self.effect("celestialWarning", {"x": v_gap, "y": (self.height - 28), "life": 1.5, "wait": 1.2, "gap": v_gap, "bottom": true, "color": "#ffe1a3"}.merged(({"corridor": 55.8} if self.isAbyss else {}), true))
	if (((self.stageIndex == 6) and (v_phase == 1)) and (v_t >= _num(v_b.get("nextBlade")))):
		v_b.nextBlade = (v_t + 1.5)
		var _t19 = v_b.asteaCrossCount
		v_b.asteaCrossCount += 1
		var v_aimed = (fmod(_t19, 2) == 0)
		var v_x = (clamp(self.player.get("x"), 70, 380) if v_aimed else (70 + (self.random() * 310)))
		var v_y = (clamp(self.player.get("y"), 240, (self.height - 120)) if v_aimed else (240 + (self.random() * max(1, (self.height - 360)))))
		self.addHazard(v_x, 28)
		self.addHazard(v_y, 28, "horizontal")
	if (((self.stageIndex == 6) and (v_phase == 2)) and (v_t >= _num(v_b.get("nextJudgmentCross")))):
		v_b.nextJudgmentCross = (v_t + (2 if self.isAbyss else 3))
		self.addHazard(clamp(self.player.get("x"), 70, 380), 28)
		self.addHazard(clamp(self.player.get("y"), 240, (self.height - 120)), 28, "horizontal")
	if (_num(v_b.get("fire")) > 0):
		return
	if self.dungeon.get("event"):
		self.eventBossAttack(v_phase, v_b, v_aim)
		self.emit("enemyShot", {"boss": true})
		return
	match self.stageIndex:
		0:
			v_b.fire = (_lookup([0.8, 0.7, 0.6], v_phase) if self.isAbyss else (1.05 if (v_phase == 0) else 0.8))
			if (v_phase == 0):
				self.fan(v_b.get("x"), (v_b.get("y") + 25), (9 if self.isAbyss else 5), (v_speed + 12), 0.18, v_aim)
			else:
				if (v_phase == 1):
					var v_count = (20 if self.isAbyss else 14)
					for v_i in range(int(0), ceili(v_count), 1):
						self.enemyBullet(v_b.get("x"), v_b.get("y"), (((v_i * TAU) / float(v_count)) + (v_t * 0.28)), v_speed, {"shape": "diamond"})
				else:
					self.fan(v_b.get("x"), v_b.get("y"), (11 if self.isAbyss else 7), v_speed, 0.16, v_aim)
					self.addHazard((65 + (fmod(floori(v_t), 4) * 105)), 28)
		1:
			v_b.fire = ((0.86 if (v_phase == 0) else 0.55) if self.isAbyss else (0.95 if (v_phase == 0) else 0.62))
			for v_side in [(-1), 1]:
				self.fan((v_b.get("x") + (v_side * 43)), (v_b.get("y") + 15), (_lookup([6, 7, 9], v_phase) if self.isAbyss else (3 + v_phase)), v_speed, 0.19, ((PI / float(2)) + ((sin((v_t * 0.8)) * v_side) * 0.55)), {"shape": "heart", "color": "#ffa7cf", "turn": (v_side * 0.12)})
			if (v_phase == 2):
				self.fan(v_b.get("x"), v_b.get("y"), (5 if self.isAbyss else 3), (v_speed + 35), 0.13, v_aim, {"color": "#ffe9b4"})
		2:
			v_b.fire = (0.95 if (v_phase == 0) else 0.72)
			if (v_phase == 1):
				var v_gap = (50 + (fmod(floori((v_t * 0.65)), 4) * 105))
				for v_x in range(int(25), ceili(450), (24 if self.isAbyss else 32)):
					if (abs((v_x - v_gap)) > 43):
						self.enemyBullet(v_x, 76, (PI / float(2)), v_speed, {"shape": "diamond", "color": "#d6adff"})
			else:
				var v_count = ((18 if (v_phase == 0) else 24) if self.isAbyss else (12 + (v_phase * 3)))
				for v_i in range(int(0), ceili(v_count), 1):
					self.enemyBullet(v_b.get("x"), v_b.get("y"), (((v_i * TAU) / float(v_count)) - (v_t * 0.27)), v_speed, {"turn": (0.24 if (v_phase == 2) else 0), "shape": "diamond", "color": _lookup(["#e8a9ff", "#93d9ff", "#ffbfcf"], fmod(v_i, 3))})
			if ((v_phase == 2) and (fmod(floori(v_t), 3) == 0)):
				self.addHazard(clamp(self.player.get("x"), 40, 410), 30)
		3:
			v_b.fire = (_lookup([0.945, 0.72, 0.72], v_phase) if self.isAbyss else (1.05 if (v_phase == 0) else 0.8))
			var v_count = (_lookup([20, 28, 36], v_phase) if self.isAbyss else (12 + (v_phase * 4)))
			for v_i in range(int(0), ceili(v_count), 1):
				self.enemyBullet(v_b.get("x"), v_b.get("y"), (((v_i * TAU) / float(v_count)) + (v_t * 0.24)), v_speed, {"shape": "petal", "turn": ((1 if fmod(v_i, 2) else (-1)) * 0.16)})
			if (v_phase == 2):
				self.fan(v_b.get("x"), v_b.get("y"), (7 if self.isAbyss else 3), (v_speed + 30), 0.15, v_aim)
		4:
			v_b.fire = (1 if (v_phase == 0) else 0.85)
			self.fan(v_b.get("x"), v_b.get("y"), ((5 + v_phase) + (1 if self.isAbyss else 0)), v_speed, 0.2, v_aim, {"r": 6, "ricochet": (3 if (v_phase == 2) else 0)})
			if ((v_phase > 0) and (v_t >= _either(v_b.get("nextCross"), 0))):
				v_b.nextCross = (v_t + (4 if self.isAbyss else 4.5))
				self.addHazard(clamp(self.player.get("x"), 65, 385), 30)
				self.addHazard(clamp(self.player.get("y"), 200, (self.height - 100)), 30, "horizontal")
		5:
			v_b.fire = ((0.81 if (v_phase == 0) else 0.54) if (self.isAbyss and (v_phase < 2)) else (0.9 if (v_phase == 0) else 0.6))
			for v_side in [(-1), 1]:
				self.fan((v_b.get("x") + (v_side * 55)), (v_b.get("y") + 10), ((4 + v_phase) + (1 if (self.isAbyss and (v_phase < 2)) else 0)), v_speed, 0.18, ((PI / float(2)) + ((v_side * sin(v_t)) * 0.5)), {"color": ("#e2a3ff" if (v_side == 1) else "#ffb882"), "shape": "diamond"})
			if ((v_phase > 0) and (fmod(floori((v_t * 2)), 3) == 0)):
				self.addHazard((60 + (floori((self.random() * 4)) * 110)), (34 if (v_phase == 2) else 26))
			if (v_phase == 2):
				self.fan(v_b.get("x"), v_b.get("y"), 3, (v_speed + 35), 0.16, v_aim)
		6:
			v_b.fire = (_lookup([1.02, 1.02, 2.2], v_phase) if self.isAbyss else (2.6 if (v_phase == 2) else 1.25))
			if (v_phase == 0):
				self.fan(v_b.get("x"), v_b.get("y"), (10 if self.isAbyss else 7), 150, 0.19, v_aim, {"shape": "diamond"})
			else:
				if (v_phase == 1):
					self.fan(v_b.get("x"), v_b.get("y"), (14 if self.isAbyss else 7), 155, 0.22, (PI / float(2)), {"shape": "diamond"})
				else:
					var v_gap = _lookup([90, 225, 360], fmod(_either(v_b.get("judgmentCount"), 0), 3))
					v_b.judgmentCount = (_either(v_b.get("judgmentCount"), 0) + 1)
					self.effect("celestialWarning", {"x": v_gap, "y": 80, "life": 1.5, "wait": 1.2, "gap": v_gap, "bottom": false, "color": "#ffe1a3"}.merged(({"corridor": 55.8} if self.isAbyss else {}), true))
					self.fan(v_b.get("x"), v_b.get("y"), (10 if self.isAbyss else 5), 175, 0.17, v_aim, {"shape": "diamond"})
	if (self.stageIndex == 5):
		v_b.fire *= 0.943
		if (v_phase == 2):
			self.fan(v_b.get("x"), v_b.get("y"), 2, (v_speed + 45), 0.24, v_aim, {"split": true, "r": 12})
	self.emit("enemyShot", {"boss": true})

func addHazard(v_x = null, v_width = null, v_axis = "vertical"):
	if (self.hazards.size() < 6):
		self.hazards.append({"x": v_x, "width": v_width, "axis": v_axis, "age": 0, "warn": 1.4, "life": 2.25})

func eventSubpatternKind():
	var v_asset = _lookup(self.dungeon, "asset")
	if (((v_asset == "behemoth") or (v_asset == "time-ruler")) or (v_asset == "gold-dragon")):
		return "blast"
	if ((v_asset == "harmonious") or (v_asset == "ancient-soul")):
		return "laser"
	return null

func armEventSubpattern(v_phase = null):
	var v_b = self.boss
	if (not (v_b != null)):
		return
	v_b.subpatternNext = ((self.bossClock + 3) if ((_lookup(self.dungeon, "event") and (v_phase >= 1)) and self.eventSubpatternKind()) else null)

func tickEventSubpattern(v_phase = null):
	var v_b = self.boss
	if ((((not (v_b != null)) or (v_b.get("subpatternNext") == null)) or (v_phase < 1)) or ((self.bossClock + 1e-9) < _num(v_b.get("subpatternNext")))):
		return
	self.spawnEventSubpattern()
	v_b.subpatternNext = (self.bossClock + self.eventSubpatternInterval(v_phase))

func spawnEventSubpattern():
	var v_kind = self.eventSubpatternKind()
	var _action20 = func(v_h = null):
		return (v_h.get("source") == "eventSubpattern")
	if (((not v_kind) or (self.hazards.size() >= 6)) or self.hazards.any(_action20)):
		return false
	if (v_kind == "blast"):
		var v_radius = 36
		var v_pad = (v_radius + 8)
		self.hazards.append({"kind": "targetBlast", "source": "eventSubpattern", "x": clamp(self.player.get("x"), v_pad, (self.width - v_pad)), "y": clamp(self.player.get("y"), v_pad, max(v_pad, (self.height - v_pad))), "radius": v_radius, "age": 0, "warn": 1, "activeDuration": 0.2, "life": 1.2, "hit": false})
	else:
		self.hazards.append({"source": "eventSubpattern", "x": clamp(self.player.get("x"), 40, 410), "width": 24, "axis": "vertical", "age": 0, "warn": 1.4, "life": 2.25})
	return true

func dropEventSubpatterns(v_reschedule = false):
	var _action21 = func(v_h = null):
		return (v_h.get("source") != "eventSubpattern")
	self.hazards = self.hazards.filter(_action21)
	if (((((not v_reschedule) or (not (self.boss != null))) or (not _lookup(self.dungeon, "event"))) or (self.bossPattern < 1)) or (not self.eventSubpatternKind())):
		return
	self.boss.subpatternNext = (self.bossClock + self.eventSubpatternInterval(self.bossPattern))

func setMaxPower():
	self.powerPoints = 0
	if (self.power >= 5):
		return false
	self.power = 5
	self.emit("powerup")
	return true

func eventBossAttack(v_phase = null, v_b = null, v_aim = null):
	var v_t = self.bossClock
	var v_color = self.stage.get("color")
	v_b.fire = _lookup([1.25, 1.08, 0.92], v_phase)
	var _action22 = func(v_count = null, v_speed = null, v_rotation = null, v_shape = null, v_extra = {}):
		for v_i in range(int(0), ceili(v_count), 1):
			var v_angle = (((v_i * TAU) / float(v_count)) + v_rotation)
			if (abs(atan2(sin((v_angle - (PI / float(2)))), cos((v_angle - (PI / float(2)))))) < 0.27):
				continue
			self.enemyBullet(v_b.get("x"), v_b.get("y"), v_angle, v_speed, {"color": v_color, "shape": v_shape, "r": 5}.merged(v_extra, true))
	var v_ring = _action22
	match self.dungeon.get("asset"):
		"harmonious":
			if self.isAbyss:
				v_b.fire = _lookup([1.15, 1, 0.85], v_phase)
			for v_side in [(-1), 1]:
				self.fan((v_b.get("x") + (v_side * 48)), (v_b.get("y") + 12), (_lookup([8, 9, 10], v_phase) if self.isAbyss else (5 + v_phase)), 128, 0.2, ((PI / float(2)) + (v_side * (0.62 + (sin((v_t * 0.45)) * 0.2)))), {"shape": "heart", "color": ("#ffacd0" if (v_side < 0) else "#a7edd4"), "r": 5})
			if (v_phase > 0):
				_invoke(v_ring, [(22 if self.isAbyss else 18), 110, (v_t * 0.1), "petal"])
		"gold-dragon":
			if self.isAbyss:
				v_b.fire = _lookup([1.035, 0.9, 0.765], v_phase)
			for v_side in [(-1), 1]:
				self.fan((v_b.get("x") + (v_side * 55)), v_b.get("y"), (_lookup([9, 10, 11], v_phase) if self.isAbyss else (6 + v_phase)), 132, 0.15, ((PI / float(2)) + (v_side * 0.72)), {"shape": "diamond", "color": ("#ffe6a1" if (v_side < 0) else "#8ee7df"), "r": 5})
			if (v_phase == 2):
				_invoke(v_ring, [(32 if self.isAbyss else 24), 112, (v_t * 0.14), "diamond"])
		"ancient-soul":
			if self.isAbyss:
				v_b.fire = _lookup([1.125, 0.972, 0.828], v_phase)
			_invoke(v_ring, [(_lookup([30, 35, 40], v_phase) if self.isAbyss else (20 + (v_phase * 5))), 126, (v_t * 0.19), "petal", {"turn": 0.09}])
			if (v_phase > 0):
				self.fan(v_b.get("x"), v_b.get("y"), (7 if (self.isAbyss and (v_phase == 2)) else 4), 142, 0.22, v_aim, {"shape": "diamond", "color": "#fff1ba", "r": 4})
		"behemoth":
			v_b.fire = (_lookup([1.3, 1.45, 1.02], v_phase) if self.isAbyss else (1.2 if (v_phase == 2) else 1.55))
			var v_gap = _lookup([100, 225, 350], fmod(_either(v_b.get("earthWave"), 0), 3))
			v_b.earthWave = (_either(v_b.get("earthWave"), 0) + 1)
			self.effect("eventWave", {"x": v_gap, "y": 90, "gap": v_gap, "wait": 1, "life": 1.3, "color": v_color, "phase": v_phase, "spacing": (30 if (self.isAbyss and (v_phase < 2)) else 26), "corridor": (62 if (self.isAbyss and (v_phase == 2)) else 72), "projectileSpeed": 140})
			if (v_phase > 0):
				_invoke(v_ring, [((24 if (v_phase == 2) else 22) if self.isAbyss else 18), 118, 0, "diamond", {"r": 7}])
		"time-ruler":
			v_b.fire = (1.9 if self.isAbyss else 2.05)
			_invoke(v_ring, [((22 + (v_phase * 6)) if self.isAbyss else (16 + (v_phase * 6))), 128, (v_t * 0.12), "diamond", {"stopAt": 0.55, "releaseAt": 1.65, "stopped": false}])
			if (v_phase == 2):
				self.fan(v_b.get("x"), v_b.get("y"), (8 if self.isAbyss else 5), 140, 0.26, v_aim, {"shape": "diamond", "color": "#fff1c2", "r": 4})

func completeQuiz(v_reward = null):
	if ((self.phase != "quiz") or (not _has(([null, "score"] if (self.room == 2) else [null, "life", "bomb"]), v_reward))):
		return false
	if ((self.challenge and (self.room == 2)) and (self.stageIndex < 6)):
		if (v_reward != null):
			return false
		self.startStage((self.stageIndex + 1))
		return true
	if (v_reward == "score"):
		self.scoreBonus = floori((self.score * 0.1) + 0.5)
		self.score += self.scoreBonus
	if (v_reward == "life"):
		self.player.lives = min(self.maxLife, (self.player.get("lives") + 1))
	if (v_reward == "bomb"):
		self.bombs = min(self.maxBombs, (self.bombs + 1))
	if (self.room == 2):
		self.finalizeClearBonuses()
		self.phase = "victory"
		self.finished = true
		self.emit("victory")
		return true
	self.startStage(self.stageIndex, (self.room + 1))
	return true

func challengeChoices():
	if (((((not self.challenge) or (self.phase != "quiz")) or (self.room != 2)) or (self.stageIndex >= 6)) or (_num(self.artifacts.size()) >= 9)):
		return []
	if (not (self.pendingArtifacts != null)):
		var _action23 = func(v_a = null):
			return (not _has(self.artifacts, v_a.get("id")))
		var v_pool = COLLECTIBLE_ARTIFACTS.filter(_action23)
		self.pendingArtifacts = []
		while (v_pool.size() and (self.pendingArtifacts.size() < 3)):
			self.pendingArtifacts.append(_lookup([v_pool.pop_at(floori((self.random() * v_pool.size())))], 0).get("id"))
	return ([] + self.pendingArtifacts)

func chooseChallengeArtifact(v_id = null):
	if (((((((not self.challenge) or (self.phase != "quiz")) or (self.room != 2)) or (self.stageIndex >= 6)) or (_num(self.artifacts.size()) >= 9)) or (not _has(self.pendingArtifacts, v_id))) or _has(self.artifacts, v_id)):
		return false
	var v_old = self.loadout
	var v_oldMax = self.maxLife
	_put(self.artifacts, v_id)
	self.loadout = loadoutStats(([] + self.artifacts), self.mode, 9)
	self.maxLife = (self.loadout.get("maxLife") + _either(self.hero.get("lifeBonus"), 0))
	self.maxBombs = (self.loadout.get("maxBombs") + _either(self.hero.get("bombBonus"), 0))
	self.player.lives = clamp(((self.player.get("lives") + self.maxLife) - v_oldMax), 1, self.maxLife)
	self.player.radius = max(1, (_either(self.hero.get("radius"), 5) + self.loadout.get("radius")))
	self.bombs = clamp(((self.bombs + self.loadout.get("bombs")) - v_old.get("bombs")), 0, self.maxBombs)
	self.attackBonus = self.loadout.get("attack")
	self.comboDuration = (5.6 if _has(self.artifacts, "hourglass") else 3.6)
	self.powerRequirement = ((4 if _has([0, 7], self.heroIndex) else 3) - (1 if _has(self.artifacts, "dew") else 0))
	if (v_id == "origin"):
		self.power = min(5, (self.power + 1))
	while ((self.powerPoints >= self.powerRequirement) and (self.power < 5)):
		self.powerPoints -= self.powerRequirement
		self.power += 1
	if (v_id == "resurgence"):
		self.player.lives = self.maxLife
		self.setMaxPower()
	if (v_id == "miracle"):
		self.bombs = min(self.maxBombs, (self.bombs + MIRACLE_BOMBS))
		self.setMaxPower()
	if (v_id == "clover"):
		self.player.barrier = true
	self.pendingArtifacts = null
	return self.completeQuiz()

func finalizeClearBonuses():
	if self.bonusesFinalized:
		return
	if (not self.challenge):
		self.timeBonus = self.bossTimeScore(self.bossClearTime)
		self.score += self.timeBonus
	self.rankBonus = ((10000 if (self.rank == "S") else (5000 if (self.rank == "A") else 0)) if self.challenge else (4000 if (self.rank == "S") else (2000 if (self.rank == "A") else 0)))
	self.score += self.rankBonus
	self.bonusesFinalized = true

func revive(v_correct = null):
	if ((self.phase != "defeat") or (self.reviveRemaining <= 0)):
		return false
	self.reviveUsed = true
	self.reviveAttempts += 1
	if (not v_correct):
		return false
	self.finished = false
	self.player.lives = (self.maxLife if ((not self.challenge) and _has(self.artifacts, "resurgence")) else min(2, self.maxLife))
	self.player.invincible = 4
	if ((not self.challenge) and _has(self.artifacts, "miracle")):
		self.bombs = min(self.maxBombs, (self.bombs + MIRACLE_BOMBS))
	if ((not self.challenge) and (_has(self.artifacts, "resurgence") or _has(self.artifacts, "miracle"))):
		self.setMaxPower()
	self.phase = ("boss" if ((self.boss != null) and (_num(self.boss.get("hp")) > 0)) else "wave")
	self.clearBullets()
	self.hazards.resize(int(0))
	if ((self.boss != null) and (_num(self.boss.get("hp")) > 0)):
		self.dropEventSubpatterns(true)
	self.emit("revived")
	return true

func update(v_dt = null):
	if ((self.finished or (self.phase == "quiz")) or (v_dt <= 0)):
		return
	var v_previousOrbit = (self.orbitCenters() if (self.weapon == "orbit") else null)
	v_dt = min(v_dt, 0.05)
	self.frostTime = max(0, (self.frostTime - v_dt))
	self.totalTime += v_dt
	self.phaseTime += v_dt
	var v_p = self.player
	v_p.invincible = max(0, (v_p.get("invincible") - v_dt))
	v_p.recoil = max(0, (v_p.get("recoil") - (v_dt * 8)))
	var v_dx = (v_p.get("targetX") - v_p.get("x"))
	var v_dy = (v_p.get("targetY") - v_p.get("y"))
	var v_len = _len(v_dx, v_dy)
	var v_step = min(1, ((max(200, (_either(self.hero.get("speed"), 1250) + self.loadout.get("speed"))) * v_dt) / float(max(1, v_len))))
	v_p.x += (v_dx * v_step)
	v_p.y += (v_dy * v_step)
	v_p.tilt += ((clamp((v_dx * 0.008), (-0.25), 0.25) - v_p.get("tilt")) * min(1, (v_dt * 14)))
	var _action24 = func(v_e = null):
		return (((_num(v_e.get("hp")) > 0) and (_num(v_e.get("y")) >= 0)) and (_num(v_e.get("y")) <= self.height))
	if (_has(["wave", "boss"], self.phase) and self.enemies.any(_action24)):
		self.comboTime = max(0, (self.comboTime - v_dt))
		if (not self.comboTime):
			self.combo = 0
	if ((self.phase == "intro") and (self.phaseTime > 2.4)):
		self.phase = "wave"
		self.phaseTime = 0
	if (self.phase == "wave"):
		self.time += v_dt
		self.spawnTime -= v_dt
		if (((self.room == 1) and (self.time > (self.stage.get("duration") * 0.55))) and (not self.sentinelSpawned)):
			self.spawnSentinel()
		if (self.time >= _num(self.stage.get("duration"))):
			if (self.room == 2):
				self.spawnBoss()
			else:
				if (self.room == 0):
					var _action25 = func(v_e = null):
						return (((_num(v_e.get("hp")) > 0) and (not v_e.get("boss"))) and _either(v_e.get("elite"), v_e.get("miniboss")))
					if (not self.enemies.any(_action25)):
						self.clearRoom()
				else:
					var _action26 = func(v_e = null):
						return (v_e.get("miniboss") and (_num(v_e.get("hp")) > 0))
					if (not self.enemies.any(_action26)):
						self.clearRoom()
		else:
			if (self.spawnTime <= 0):
				self.spawnWave()
				self.spawnTime = (max(2.5, (3.8 - (self.level * 0.2))) * self.difficulty.get("interval"))
	if ((self.phase == "warning") and (self.phaseTime > 3)):
		self.phase = "boss"
		self.phaseTime = 0
		self.emit("bossStart")
	if (self.phase == "boss"):
		self.bossElapsed += v_dt
	if _has(["wave", "boss"], self.phase):
		self.fire(v_dt)
	for v_e in self.enemies:
		if (_num(v_e.get("hp")) <= 0):
			continue
		v_e.prevX = v_e.get("x")
		v_e.prevY = v_e.get("y")
		v_e.slow = max(0, (_either(v_e.get("slow"), 0) - v_dt))
		v_e.spawnInvincible = max(0, (_either(v_e.get("spawnInvincible"), 0) - v_dt))
		var v_chilled = _either((_num(v_e.get("slow")) > 0), (self.frostTime > 0))
		v_e.age += (v_dt * (0.6 if v_chilled else 1))
		v_e.flash = max(0, (v_e.get("flash") - v_dt))
		if v_e.get("boss"):
			var v_targetY = (150 if (self.phase == "warning") else (155 + (sin((v_e.get("age") * 0.65)) * 26)))
			v_e.y += ((v_targetY - v_e.get("y")) * min(1, (v_dt * 2)))
			v_e.x = (225 + (sin((v_e.get("age") * 0.6)) * (95 if (self.stageIndex == 5) else 105)))
			if (self.phase == "boss"):
				self.bossAttack((v_dt * (0.7 if v_chilled else 1)))
		else:
			var v_slow = (0.48 if ((_num(v_e.get("slow")) > 0) or (self.frostTime > 0)) else 1)
			v_e.y += ((v_e.get("speed") * v_dt) * v_slow)
			if (v_e.get("move") == "curve"):
				v_e.x = clamp((v_e.get("ox") + ((sin((v_e.get("age") * 1.4)) * 95) * v_e.get("side"))), 25, 425)
			if (v_e.get("move") == "zigzag"):
				v_e.x = clamp((v_e.get("ox") + (sin((v_e.get("age") * 2.3)) * 55)), 25, 425)
			if (v_e.get("move") == "drift"):
				v_e.x = (v_e.get("ox") + (sin(v_e.get("age")) * 18))
			if ((v_e.get("move") == "sentry") and (_num(v_e.get("y")) > 155)):
				v_e.y -= (((v_e.get("speed") * v_dt) * v_slow) * (1 if v_e.get("miniboss") else 0.85))
			if (((v_e.get("special") == 3) and (_num(v_e.get("y")) > 35)) and _has(["wave", "boss"], self.phase)):
				v_e.teleportClock = (_either(v_e.get("teleportClock"), 0) + v_dt)
				if ((_num(v_e.get("teleportClock")) >= 2.3) and (not v_e.get("teleportTarget"))):
					v_e.teleportTarget = {"x": (55 + (self.random() * 340)), "y": (70 + (self.random() * min(260, (self.height * 0.35))))}
					self.effect("teleport", v_e.get("teleportTarget").merged({"radius": 32, "life": 0.75, "color": self.stage.get("color")}, true))
				if (_num(v_e.get("teleportClock")) >= 3):
					var _t27 = v_e.get("teleportTarget").get("x")
					v_e.x = _t27
					v_e.ox = _t27
					v_e.y = v_e.get("teleportTarget").get("y")
					v_e.prevX = v_e.get("x")
					v_e.prevY = v_e.get("y")
					v_e.teleportClock = 0
					v_e.teleportTarget = null
					self.effect("burst", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": 40, "life": 0.35, "color": self.stage.get("color")})
			if ((((self.phase == "wave") and (self.room == 0)) and (self.time >= _num(self.stage.get("duration")))) and (v_e.get("elite") or v_e.get("miniboss"))):
				var v_holdY = min(280, (self.height * 0.42))
				if (_num(v_e.get("y")) > v_holdY):
					v_e.y = v_holdY
			if ((v_e.get("special") == 2) and (_num(v_e.get("y")) > 0)):
				v_e.countdown -= v_dt
				if (_num(v_e.get("countdown")) <= 0):
					for v_i in range(int(0), ceili(20), 1):
						self.enemyBullet(v_e.get("x"), v_e.get("y"), ((v_i * TAU) / float(20)), 145, {"shape": "diamond"})
					v_e.countdown = 3
					self.emit("curseBurst")
			v_e.fire -= v_dt
			if ((((_num(v_e.get("fire")) <= 0) and (_num(v_e.get("y")) > 30)) and (_num(v_e.get("y")) < (self.height * 0.62))) and _has(["wave", "boss"], self.phase)):
				var v_aim = atan2((v_p.get("y") - v_e.get("y")), (v_p.get("x") - v_e.get("x")))
				if v_e.get("miniboss"):
					self.sentinelAttack(v_e)
				else:
					if (v_e.get("special") == 4):
						self.fan(v_e.get("x"), v_e.get("y"), 4, 130, 0.3, v_aim, {"r": 6, "ricochet": 5})
					else:
						if (v_e.get("special") == 5):
							self.enemyBullet(v_e.get("x"), v_e.get("y"), v_aim, 58, {"r": 17, "split": true, "shape": "diamond"})
						else:
							self.fan(v_e.get("x"), (v_e.get("y") + 10), (5 if v_e.get("elite") else (1 + (2 if (self.level >= 2) else 0))), (105 + (self.level * 14)), 0.17, v_aim, {"color": ("#ffc184" if v_e.get("elite") else self.stage.get("color"))})
				v_e.fire = ((1.83 if v_e.get("miniboss") else (1.5 if (v_e.get("elite") and (v_e.get("special") != 4)) else 2.9)) * self.difficulty.get("interval"))
		if (distance(v_e, v_p) < (v_e.get("r") + v_p.get("radius"))):
			self.hitPlayer()
		if self.finished:
			return
	self.updateOrbit(v_previousOrbit)
	var _action28 = func(v_e = null):
		return ((_num(v_e.get("hp")) > 0) and (_num(v_e.get("y")) < (self.height + 70)))
	self.enemies = self.enemies.filter(_action28)
	for v_s in self.shots:
		v_s.life -= v_dt
		if (v_s.get("fuse") != null):
			v_s.fuse -= v_dt
			if (_num(v_s.get("fuse")) <= 0):
				self.plantZone(v_s)
				v_s.life = 0
				continue
		if v_s.get("homing"):
			var v_e = self.nearest(v_s.get("x"), v_s.get("y"), 700)
			if (v_e != null):
				var v_d = max(1, distance(v_e, v_s))
				var v_turn = min(1, (v_dt * 6))
				v_s.vx += (((((v_e.get("x") - v_s.get("x")) / float(v_d)) * 520) - v_s.get("vx")) * v_turn)
				v_s.vy += (((((v_e.get("y") - v_s.get("y")) / float(v_d)) * 520) - v_s.get("vy")) * v_turn)
		v_s.x += (v_s.get("vx") * v_dt)
		v_s.y += (v_s.get("vy") * v_dt)
		if v_s.get("wave"):
			v_s.x += (sin((v_s.get("life") * 10)) * v_s.get("wave"))
		for v_e in self.enemies:
			if ((((_num(v_e.get("hp")) <= 0) or (_num(v_e.get("spawnInvincible")) > 0)) or _has(v_s.get("hit"), v_e)) or (v_e.get("boss") and (self.phase != "boss"))):
				continue
			if (distance(v_s, v_e) < (v_e.get("r") + v_s.get("r"))):
				_put(v_s.get("hit"), v_e)
				self.damage(v_e, v_s.get("damage"), v_s.get("x"), v_s.get("y"), v_s.get("damageKind"))
				if v_s.get("zone"):
					self.plantZone(v_s)
				if v_s.get("echo"):
					self.effect("burst", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": v_s.get("echoRadius"), "life": 0.3, "color": "#f8dfef"})
					for v_other in ([] + self.enemies):
						if ((not is_same(v_other, v_e)) and (distance(v_e, v_other) < _num(v_s.get("echoRadius")))):
							self.damage(v_other, (v_s.get("damage") * 0.3), v_other.get("x"), v_other.get("y"))
				if v_s.get("slow"):
					v_e.slow = v_s.get("slow")
				if (v_s.get("mark") and (_num(v_e.get("hp")) > 0)):
					v_e.marks = (_either(v_e.get("marks"), 0) + 1)
					if (_num(v_e.get("marks")) >= 3):
						v_e.marks = 0
						self.effect("burst", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": v_s.get("markRadius"), "life": 0.45, "color": "#ffc4e3"})
						for v_target in ([] + self.enemies):
							if (distance(v_e, v_target) < _num(v_s.get("markRadius"))):
								self.damage(v_target, (v_s.get("damage") * 2.5), v_target.get("x"), v_target.get("y"))
				if (_num(v_s.get("bounce")) > 0):
					var _action29 = func(v_t = null):
						return (((_num(v_t.get("hp")) > 0) and (not _has(v_s.get("hit"), v_t))) and (distance(v_e, v_t) < 300))
					var v_next = _find(self.enemies, _action29)
					if v_next:
						v_s.bounce -= 1
						var v_d = max(1, distance(v_s, v_next))
						v_s.vx = (((v_next.get("x") - v_s.get("x")) / float(v_d)) * 560)
						v_s.vy = (((v_next.get("y") - v_s.get("y")) / float(v_d)) * 560)
						v_s.homing = false
						break
				if (not v_s.get("pierce")):
					v_s.life = 0
					break
				if (v_s.get("type") == "lance"):
					self.effect("burst", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": 40, "life": 0.3, "color": "#ffb66a"})
	var _action30 = func(v_s = null):
		return (((((_num(v_s.get("life")) > 0) and (_num(v_s.get("y")) > (-70))) and (_num(v_s.get("y")) < (self.height + 30))) and (_num(v_s.get("x")) > (-80))) and (_num(v_s.get("x")) < 530))
	self.shots = self.shots.filter(_action30)
	for v_z in self.zones:
		v_z.life -= v_dt
		v_z.tick -= v_dt
		if ((_num(v_z.get("tick")) <= 0) and _has(["wave", "boss"], self.phase)):
			v_z.tick += 0.15
			for v_e in ([] + self.enemies):
				if (distance(v_z, v_e) < (v_z.get("r") + v_e.get("r"))):
					self.damage(v_e, v_z.get("damage"), v_e.get("x"), v_e.get("y"))
	var _action31 = func(v_z = null):
		return (_num(v_z.get("life")) > 0)
	self.zones = self.zones.filter(_action31)
	for v_b in self.bullets:
		v_b.age += v_dt
		if v_b.get("turn"):
			var v_a = (v_b.get("turn") * v_dt)
			var v_c = cos(v_a)
			var v_s = sin(v_a)
			var v_vx = v_b.get("vx")
			v_b.vx = ((v_vx * v_c) - (v_b.get("vy") * v_s))
			v_b.vy = ((v_vx * v_s) + (v_b.get("vy") * v_c))
		v_b.stopped = (((v_b.get("stopAt") != null) and (_num(v_b.get("age")) >= _num(v_b.get("stopAt")))) and (_num(v_b.get("age")) < _num(v_b.get("releaseAt"))))
		var v_bulletSlow = (0 if v_b.get("stopped") else (0.35 if (self.frostTime > 0) else 1))
		v_b.x += ((v_b.get("vx") * v_dt) * v_bulletSlow)
		v_b.y += ((v_b.get("vy") * v_dt) * v_bulletSlow)
		var v_d = distance(v_b, v_p)
		if (v_b.get("ricochet") and (_num(v_b.get("age")) < _num(v_b.get("ricochet")))):
			if (((_num(v_b.get("x")) < _num(v_b.get("r"))) and (_num(v_b.get("vx")) < 0)) or ((_num(v_b.get("x")) > (450 - v_b.get("r"))) and (_num(v_b.get("vx")) > 0))):
				v_b.vx = (-v_b.get("vx"))
				v_b.x = clamp(v_b.get("x"), v_b.get("r"), (450 - v_b.get("r")))
			if (((_num(v_b.get("y")) < _num(v_b.get("r"))) and (_num(v_b.get("vy")) < 0)) or ((_num(v_b.get("y")) > (self.height - v_b.get("r"))) and (_num(v_b.get("vy")) > 0))):
				v_b.vy = (-v_b.get("vy"))
				v_b.y = clamp(v_b.get("y"), v_b.get("r"), (self.height - v_b.get("r")))
		if (v_b.get("split") and ((v_d < 178) or (_num(v_b.get("age")) > 3.7))):
			v_b.dead = true
			v_b.split = false
			self.fan(v_b.get("x"), v_b.get("y"), 9, 125, (TAU / float(9)), (PI / float(2)), {"r": 4})
			self.effect("burst", {"x": v_b.get("x"), "y": v_b.get("y"), "radius": 35, "life": 0.3, "color": self.stage.get("color")})
			continue
		if ((v_d < (v_b.get("r") + v_p.get("radius"))) and (_num(v_p.get("invincible")) <= 0)):
			v_b.dead = (not v_p.get("barrier"))
			self.hitPlayer()
		else:
			if (((v_d < 24) and (not v_b.get("grazed"))) and (_num(v_p.get("invincible")) <= 0)):
				v_b.grazed = true
				self.graze += 1
				self.score += (25 * self.multiplier)
				if (_has(self.artifacts, "slipper") and (fmod(self.graze, 20) == 0)):
					self.grantBarrier()
				self.emit("graze")
		if self.finished:
			return
		if (((self.weapon == "petal") and (v_d < 28)) and (sin((self.totalTime * 2)) > 0.97)):
			v_b.dead = true
			self.particlesAt(v_b.get("x"), v_b.get("y"), "#f7dfaa", 2)
	var _action32 = func(v_b = null):
		return ((((((not v_b.get("dead")) and (_num(v_b.get("age")) < 14)) and (_num(v_b.get("y")) < (self.height + 25))) and (_num(v_b.get("y")) > (-150))) and (_num(v_b.get("x")) > (-80))) and (_num(v_b.get("x")) < 530))
	self.bullets = self.bullets.filter(_action32)
	self.stats.maxBullets = max(self.stats.get("maxBullets"), self.bullets.size())
	for v_h in self.hazards:
		v_h.age += v_dt
		if (_num(v_h.get("age")) <= _num(v_h.get("warn"))):
			continue
		if (v_h.get("kind") == "targetBlast"):
			if ((((not v_h.get("hit")) and (_num(v_h.get("age")) <= (v_h.get("warn") + v_h.get("activeDuration")))) and (distance(v_h, v_p) < (v_h.get("radius") + v_p.get("radius")))) and self.hitPlayer()):
				v_h.hit = true
		else:
			if (abs(((v_p.get("y") if (v_h.get("axis") == "horizontal") else v_p.get("x")) - v_h.get("x"))) < ((v_h.get("width") / float(2)) + v_p.get("radius"))):
				self.hitPlayer()
	if self.finished:
		return
	var _action33 = func(v_h = null):
		return (_num(v_h.get("age")) < _num(v_h.get("life")))
	self.hazards = self.hazards.filter(_action33)
	for v_d in self.pickups:
		v_d.age += v_dt
		var v_dist = distance(v_d, v_p)
		var v_magnet = _either(_either((v_dist < max(0, (125 + self.loadout.get("attraction")))), ((not _has(self.artifacts, "chaoscarnival")) and (_num(v_p.get("y")) < (self.height * 0.32)))), (self.phase == "clear"))
		if v_magnet:
			var v_speed = min(1, ((420 * v_dt) / float(max(1, v_dist))))
			v_d.x += ((v_p.get("x") - v_d.get("x")) * v_speed)
			v_d.y += ((v_p.get("y") - v_d.get("y")) * v_speed)
		else:
			v_d.y += (48 * v_dt)
			v_d.x += ((v_d.get("vx") * v_dt) * exp((-v_d.get("age"))))
		if (distance(v_d, v_p) < 24):
			v_d.dead = true
			self.collect(v_d.get("type"))
	var _action34 = func(v_d = null):
		return ((not v_d.get("dead")) and (_num(v_d.get("y")) < (self.height + 20)))
	self.pickups = self.pickups.filter(_action34)
	if (self.bombTime > 0):
		self.bombElapsed = min(self.bombDuration, (self.bombElapsed + v_dt))
		self.bombTime = max(0, (self.bombDuration - self.bombElapsed))
		var v_ticks = floori(((self.bombElapsed + 1e-9) / float(0.25)))
		var v_count = (v_ticks - self.bombTicks)
		if (v_count > 0):
			self.bombTicks = v_ticks
			if ((self.heroIndex != 8) or (not self.usesHeroBomb)):
				self.clearBullets()
			var v_amount = (((self.bombDamagePool / float((self.bombDuration / float(0.25)))) * v_count) * self.loadout.get("bomb"))
			if (v_amount > 0):
				for v_e in ([] + self.enemies):
					self.damage(v_e, v_amount, v_e.get("x"), v_e.get("y"), "bomb")
					self.effect("burst", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": 44, "life": 0.2, "color": self.hero.get("color")})
	for _t35 in [["leaf", "fairyFire", 1], ["mirror", "darkFairyFire", (-1)]]:
		var _t36 = _t35
		var v_artifact = _lookup(_t36, 0)
		var v_timer = _lookup(_t36, 1)
		var v_side = _lookup(_t36, 2)
		if (_has(self.artifacts, v_artifact) and _has(["wave", "boss"], self.phase)):
			self[v_timer] -= v_dt
			if (self[v_timer] <= 0):
				self[v_timer] = 0.3
				self.shot(0, (30 if _has(self.artifacts, "forgetmenot") else 15), ("star" if (v_side == 1) else "nightstar"), {"x": (v_p.get("x") + (v_side * 44)), "y": (v_p.get("y") - 20), "homing": true, "r": 5})
	for v_q in self.particles:
		v_q.life -= v_dt
		v_q.x += (v_q.get("vx") * v_dt)
		v_q.y += (v_q.get("vy") * v_dt)
		v_q.vx *= 0.97
		v_q.vy *= 0.97
	var _action37 = func(v_q = null):
		return (_num(v_q.get("life")) > 0)
	self.particles = self.particles.filter(_action37)
	for v_f in self.effects:
		v_f.age += v_dt
		if ((((v_f.get("type") == "celestialWarning") and (not v_f.get("fired"))) and (_num(v_f.get("age")) >= _num(v_f.get("wait")))) and (self.phase == "boss")):
			v_f.fired = true
			for v_x in range(int(25), ceili(450), 32):
				if (abs((v_x - v_f.get("gap"))) > _fallback(v_f.get("corridor"), 62)):
					self.enemyBullet(v_x, ((self.height + 8) if v_f.get("bottom") else 75), (((-PI) / float(2)) if v_f.get("bottom") else (PI / float(2))), (110 if v_f.get("bottom") else 165), {"shape": "diamond", "color": "#ffe1a3", "r": 6})
					if (not v_f.get("bottom")):
						self.enemyBullet(v_x, 28, (PI / float(2)), 165, {"shape": "diamond", "color": "#eacbff", "r": 6})
		if ((((v_f.get("type") == "eventWave") and (not v_f.get("fired"))) and (_num(v_f.get("age")) >= _num(v_f.get("wait")))) and (self.phase == "boss")):
			v_f.fired = true
			for v_x in range(int(20), ceili(450), _either(v_f.get("spacing"), 28)):
				if (abs((v_x - v_f.get("gap"))) >= _either(v_f.get("corridor"), 62)):
					self.enemyBullet(v_x, 90, (PI / float(2)), _either(v_f.get("projectileSpeed"), 118), {"shape": "diamond", "color": v_f.get("color"), "r": 6})
		if (((v_f.get("type") == "detonation") and (not v_f.get("fired"))) and (_num(v_f.get("age")) > _fallback(v_f.get("wait"), 0.75))):
			v_f.fired = true
			self.fan(v_f.get("x"), v_f.get("y"), 10, 115, (TAU / float(10)))
			if (distance(v_f, v_p) < _num(v_f.get("radius"))):
				self.hitPlayer()
	var _action38 = func(v_f = null):
		return (_num(v_f.get("age")) < _num(v_f.get("life")))
	self.effects = self.effects.filter(_action38)
	if ((self.phase == "clear") and (self.phaseTime > 3.4)):
		self.phase = "quiz"
		self.emit("quiz", {"kind": _lookup(["vocab", "collocation", "grammar"], self.room)})

func collect(v_type = null):
	if (v_type == "power"):
		var _guard39 = not not ((self.power < 5))
		if _guard39:
			self.powerPoints += 1
			_guard39 = not not ((self.powerPoints >= self.powerRequirement))
		if _guard39:
			self.power += 1
			self.powerPoints = 0
			self.emit("powerup")
		else:
			if (self.power >= 5):
				self.score += 250
	if (v_type == "life"):
		self.player.lives = min(self.maxLife, (self.player.get("lives") + 1))
		self.emit("heal")
	if (v_type == "score"):
		self.score += ((50 * self.multiplier) * (2 if _has(self.artifacts, "goldcoin") else 1))
	self.emit("pickup", {"item": v_type})

