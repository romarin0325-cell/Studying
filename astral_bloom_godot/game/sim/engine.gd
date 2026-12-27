extends "res://sim/spells.gd"
## Astral Bloom · engine rules. GDScript port from 9f748e4a.

func retain(items:Array,keep:Callable,pool=null):
	var n=0
	for i in items.size():
		var item=items[i]
		if keep.call(item):
			if n!=i:items[n]=item
			n+=1
		elif pool!=null:pool.append(item)
	if n<items.size():items.resize(n)


func alive(v_item = null):
	return (_num(v_item.get("life")) > 0)

func unexpired(v_item = null):
	return (_num(v_item.get("age")) < _num(v_item.get("life")))

var SUPPORT = [["leaf", "fairyFire", 1], ["mirror", "darkFairyFire", (-1)]]
func distance(v_a = null, v_b = null):
	return _len((v_a.get("x") - v_b.get("x")), (v_a.get("y") - v_b.get("y")))

var DUNGEON_ENEMY_SCALE = [1.12, 1.16, 1.2, 1.25, 1.3, 1.35, 1.55]
var ABYSS_ENEMY_HP_SCALE = [1.3, 1.26, 1.22, 1.18, 1.14, 1.1]
var ABYSS_SENTINEL_HP_SCALE = [1.4, 1.36, 1.32, 1.28, 1.24, 1.2]
var ABYSS_BOSS_HP_SCALE = [1.6, 1.54, 1.48, 1.42, 1.36, 1.3]
var MIRACLE_BOMBS = 5
var RECOVERY_DROP_RATE = 0.7
var EVENT_TELEPORT_HP_MULTIPLIER = 1.25
var POWER_DROP_VALUE = 7
var CORONA_DAMAGE = 7000
var HOLYFLAME_DAMAGE = 20000
func powerNeeded(v_hero = null, v_dew = null):
	return ((4 if ((v_hero == 0) or (v_hero == 7)) else 3) - int(v_dew))

func spellBonus(v_stage = null, v_remaining = null):
	return (floori((((4000 + (v_stage * 700)) + (v_remaining * 160)) / float(10)) + 0.5) * 10)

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
var fxSeed
var mode
var difficulty
var reserve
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
var dropValue
var power
var powerPoints
var bombs
var attackBonus
var bombTime
var time
var totalTime
var realTime
var phase
var phaseTime
var finished
var zones
var areaFire
var scoreBonus
var rankBonus
var timeBonus
var spellBonusTotal
var bonusesFinalized
var shots
var bullets
var enemies
var particles
var pickups
var effects
var hazards
var lasers
var cancels
var timers
var fx
var cam
var hitstop
var slowTime
var slowScale
var timeStop
var frostTime
var ws
var bombKind
var passive
var stats
var comboDuration
var powerRequirement
var boss
var stageSpells
var stageIndex
var dungeon
var level
var stage
var wave
var bossDefeated
var bossPattern
var bossClock
var bossElapsed
var bossClearTime
var sentinelSpawned
var plan
var planIndex
var scriptClock
var lull
var bombState
var orbitHits
var roomRecovered
var orbitBeat
var hitTick
var bombDuration
var bombElapsed
var bombTicks
var bombDamagePool
var bombInvincibility
var bombOrigin

func _init(_args350 = {}):
	var _t351 = _args350
	var v_hero = _t351.get("hero", 0)
	var v_weapon = _t351.get("weapon", 0)
	var v_stage = _t351.get("stage", 0)
	var v_height = _t351.get("height", 900)
	var v_seed = _t351.get("seed", 41)
	var v_mode = _t351.get("mode", "normal")
	var v_artifacts = _t351.get("artifacts", [])
	var v_challenge = _t351.get("challenge", false)
	self.challenge = v_challenge
	self.pendingArtifacts = null
	self.celestialWave = 0
	self.hero = _lookup(HEROES, v_hero)
	self.heroIndex = v_hero
	self.kit = int(self.hero.get("kit", v_hero))
	self.weaponIndex = v_weapon
	self.weapon = _lookup(self.hero.get("weapons"), v_weapon).get("id")
	self.width = 450
	self.height = v_height
	self.seed = v_seed
	self.fxSeed = ((((v_seed * 7919) + 17)) & 4294967295)
	self.mode = v_mode
	var _action352 = func(v_d = null):
		return (v_d.get("id") == v_mode)
	self.difficulty = _either(_find(DIFFICULTIES, _action352), _lookup(DIFFICULTIES, 1))
	self.reserve = {"sparks": [], "particles": [], "debris": [], "stars": []}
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
	self.player = {"x": 225, "y": (v_height * 0.78), "targetX": 225, "targetY": (v_height * 0.78), "radius": max(1, (_either(self.hero.get("radius"), 5) + self.loadout.get("radius"))), "lives": (self.loadout.get("lives") + _either(self.hero.get("lifeBonus"), 0)), "barrier": _has(self.artifacts, "clover"), "invincible": 2.5, "fire": 0, "tilt": 0, "recoil": 0, "muzzle": 0, "vx": 0}
	self.score = 0
	self.bestCombo = 0
	self.combo = 0
	self.comboTime = 0
	self.graze = 0
	self.kills = 0
	self.dropValue = 0
	self.power = (2 if _has(self.artifacts, "origin") else 1)
	self.powerPoints = 0
	self.bombs = min(self.maxBombs, (self.loadout.get("bombs") + _either(self.hero.get("bombBonus"), 0)))
	self.attackBonus = self.loadout.get("attack")
	self.bombTime = 0
	self.refreshRequirements()
	self.time = 0
	self.totalTime = 0
	self.realTime = 0
	self.phase = "intro"
	self.phaseTime = 0
	self.finished = false
	self.zones = []
	self.areaFire = 0
	self.scoreBonus = 0
	self.rankBonus = 0
	self.timeBonus = 0
	self.spellBonusTotal = 0
	self.bonusesFinalized = false
	self.shots = []
	self.bullets = []
	self.enemies = []
	self.particles = []
	self.pickups = []
	self.effects = []
	self.hazards = []
	self.lasers = []
	self.cancels = []
	self.timers = []
	self.fx = {"sparks": [], "rings": [], "debris": [], "popups": [], "blasts": [], "ghosts": [], "beams": []}
	self.cam = {"shake": 0, "flash": 0, "flashColor": "#ffffff", "kick": 0}
	self.hitstop = 0
	self.slowTime = 0
	self.slowScale = 1
	self.timeStop = 0
	self.frostTime = 0
	self.ws = {}
	self.bombKind = null
	self.passive = newTrait()
	self.stats = {"shots": 0, "hits": 0, "damage": 0, "bombs": 0, "maxBullets": 0, "bossKills": 0, "deaths": 0, "spellsCaptured": 0, "cancelled": 0}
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

func fxRandom():
	self.fxSeed = ((((self.fxSeed * 22695477) + 1)) & 4294967295)
	return (self.fxSeed / float(4294967296))

func refreshRequirements():
	self.comboDuration = (5.6 if _has(self.artifacts, "hourglass") else 3.6)
	self.powerRequirement = powerNeeded(self.kit, _has(self.artifacts, "dew"))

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

var spell:
	get: return _read_spell()
func _read_spell():
	return (_either(_lookup(self.stageSpells, self.boss.get("card")), null) if ((self.boss != null) and (_num(self.boss.get("card")) >= 0)) else null)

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
	return self.difficulty.get("speed")

func emit(v_type = null, v_data = {}):
	feedback.emit({"type": v_type}.merged(v_data, true))

func shake(v_amount = null):
	self.cam.shake = max(self.cam.get("shake"), v_amount)

func flashScreen(v_color = "#ffffff", v_alpha = 0.5):
	self.cam.flash = max(self.cam.get("flash"), v_alpha)
	self.cam.flashColor = v_color

func hitStop(v_seconds = null):
	self.hitstop = max(self.hitstop, v_seconds)

func slowMo(v_seconds = null, v_scale = 0.35):
	self.slowTime = max(self.slowTime, v_seconds)
	self.slowScale = v_scale

func fxSpark(v_x = null, v_y = null, v_color = null, v_count = 4, v_speed = 1, v_dir = null):
	var v_list = self.fx.get("sparks")
	for v_i in range(int(0), ceili(v_count), 1):
		if not (v_list.size() < 260): break
		var v_a = ((self.fxRandom() * TAU) if (v_dir == null) else (v_dir + ((self.fxRandom() - 0.5) * 1.4)))
		var v_s = ((90 + (self.fxRandom() * 260)) * v_speed)
		self.addSpark(v_x, v_y, (cos(v_a) * v_s), (sin(v_a) * v_s), (0.16 + (self.fxRandom() * 0.22)), 0.38, v_color, (1 + (self.fxRandom() * 1.6)))

func addSpark(v_x = null, v_y = null, v_vx = null, v_vy = null, v_life = null, v_max = null, v_color = null, v_w = null):
	var v_spark = _either(self.reserve.get("sparks").pop_back(), {})
	v_spark.x = v_x
	v_spark.y = v_y
	v_spark.vx = v_vx
	v_spark.vy = v_vy
	v_spark.life = v_life
	v_spark.max = v_max
	v_spark.color = v_color
	v_spark.w = v_w
	self.fx.get("sparks").append(v_spark)

func fxRing(v_x = null, v_y = null, v_color = null, v_radius = 40, v_life = 0.35, v_width = 4, v_style = ""):
	if (self.fx.get("rings").size() < 60):
		self.fx.get("rings").append({"x": v_x, "y": v_y, "color": v_color, "radius": v_radius, "life": v_life, "max": v_life, "width": v_width, "style": v_style})

func fxBurst(v_x = null, v_y = null, v_color = null, v_radius = 30):
	self.fxRing(v_x, v_y, v_color, v_radius, 0.3, 3)
	self.fxSpark(v_x, v_y, v_color, 6, 0.8)

func fxExplosion(v_x = null, v_y = null, v_size = 60, v_color = "#ffd29a", v_delay = 0):
	if (self.fx.get("blasts").size() < 48):
		self.fx.get("blasts").append({"x": v_x, "y": v_y, "size": v_size, "color": v_color, "age": (-v_delay), "life": (0.55 + (v_size / float(400))), "rot": (self.fxRandom() * TAU)})
	if (v_delay <= 0):
		self.fxSpark(v_x, v_y, v_color, min(14, (4 + (v_size / float(10)))), (1 + (v_size / float(140))))
		for v_i in range(int(0), ceili(min(8, (v_size / float(18)))), 1):
			if not (self.fx.get("debris").size() < 90): break
			var v_a = (self.fxRandom() * TAU)
			var v_s = (80 + ((self.fxRandom() * 200) * (v_size / float(80))))
			var v_d = _either(self.reserve.get("debris").pop_back(), {})
			v_d.x = v_x
			v_d.y = v_y
			v_d.vx = (cos(v_a) * v_s)
			v_d.vy = ((sin(v_a) * v_s) - 60)
			v_d.life = (0.5 + (self.fxRandom() * 0.5))
			v_d.max = 1
			v_d.rot = (self.fxRandom() * TAU)
			v_d.spin = ((self.fxRandom() - 0.5) * 14)
			v_d.size = (2 + (self.fxRandom() * 3.5))
			v_d.color = v_color
			self.fx.get("debris").append(v_d)

func fxPopup(v_x = null, v_y = null, v_text = null, v_color = "#fff3c4", v_big = false):
	if (self.fx.get("popups").size() < 40):
		self.fx.get("popups").append({"x": v_x, "y": v_y, "text": v_text, "color": v_color, "big": v_big, "life": (1.1 if v_big else 0.7), "max": (1.1 if v_big else 0.7)})

func fxGhost(v_x = null, v_y = null, v_image = null, v_alpha = 0.5, v_life = 0.25, v_size = 82, v_tint = null):
	if (self.fx.get("ghosts").size() < 40):
		self.fx.get("ghosts").append({"x": v_x, "y": v_y, "image": v_image, "alpha": v_alpha, "life": v_life, "max": v_life, "size": v_size, "tint": v_tint})

func fxBeam(v_x = null, v_y = null, v_tx = null, v_ty = null, v_color = null, v_width = 8, v_life = 0.2, v_kind = "bolt"):
	if (self.fx.get("beams").size() < 50):
		self.fx.get("beams").append({"x": v_x, "y": v_y, "tx": v_tx, "ty": v_ty, "color": v_color, "width": v_width, "life": v_life, "max": v_life, "kind": v_kind, "seed": (self.fxRandom() * 100)})

func charge(v_x = null, v_y = null, v_color = null, v_seconds = 0.7, v_radius = 90, v_follow = null):
	self.effect("charge", {"x": v_x, "y": v_y, "color": v_color, "life": v_seconds, "radius": v_radius, "follow": v_follow})
	self.emit("charge")

func later(v_seconds = null, v_fn = null):
	self.timers.append({"at": (self.totalTime + v_seconds), "fn": v_fn})

func sfx(v_name = null, v_data = {}):
	self.emit("sfx", {"name": v_name}.merged(v_data, true))

func startStage(v_index = null, v_room = 0):
	self.stageIndex = v_index
	self.room = v_room
	self.dungeon = _lookup(DUNGEONS, v_index)
	self.level = (5.35 if self.dungeon.get("event") else v_index)
	var v_duration = (_lookup([34, 30, 24], v_room) + floori((min(6, self.level) * 1.2) + 0.5))
	self.stage = self.dungeon.merged({"name": _lookup(self.dungeon.get("rooms"), v_room), "duration": v_duration}, true)
	self.stageSpells = _lookup(SPELLS, v_index)
	self.time = 0
	self.phase = "intro"
	self.phaseTime = 0
	self.wave = 0
	self.boss = null
	self.bossDefeated = false
	self.bossPattern = (-1)
	self.bossClock = 0
	self.bossElapsed = 0
	self.bossClearTime = INF
	self.sentinelSpawned = false
	self.plan = roomPlan(self)
	self.planIndex = 0
	self.scriptClock = 0
	self.enemies.clear()
	self.bullets.clear()
	self.shots.clear()
	self.hazards.clear()
	self.pickups.clear()
	self.lasers.clear()
	self.cancels.clear()
	self.timers.clear()
	var _t353 = 225
	self.player.x = _t353
	self.player.targetX = _t353
	var _t354 = (self.height * 0.79)
	self.player.y = _t354
	self.player.targetY = _t354
	self.zones.resize(int(0))
	self.areaFire = 0
	self.effects.clear()
	self.particles.clear()
	self.player.fire = 0
	self.bombTime = 0
	self.bombKind = null
	for v_list in self.fx.values():
		v_list.resize(int(0))
	self.pendingArtifacts = null
	self.celestialWave = 0
	self.timeStop = 0
	self.lull = 0
	self.bombState = null
	if _has(self.artifacts, "blessing"):
		self.player.barrier = true
	self.frostTime = 0
	self.orbitHits = [[], []]
	self.roomRecovered = false
	self.ws = {}
	traitRoom(self)
	self.player.invincible = 3
	self.emit("stage", {"stage": v_index, "room": v_room})

func nearest(v_x = null, v_y = null, v_range = 1000, v_exclude = null):
	var v_best = null
	var v_bestD = v_range
	for v_enemy in self.enemies:
		if (((((_num(v_enemy.get("hp")) <= 0) or (is_same(v_enemy, v_exclude))) or (_num(v_enemy.get("y")) < 15)) or (_num(v_enemy.get("y")) > (self.height - 75))) or v_enemy.get("retreating")):
			continue
		if (v_enemy.get("boss") and ((self.phase != "boss") or (_num(v_enemy.get("invuln")) > 0))):
			continue
		var v_dx = (v_enemy.get("x") - v_x)
		var v_dy = (v_enemy.get("y") - v_y)
		if ((abs(v_dx) >= v_bestD) or (abs(v_dy) >= v_bestD)):
			continue
		var v_d = _len(v_dx, v_dy)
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
		var v_a = (self.fxRandom() * TAU)
		var v_s = ((30 + (self.fxRandom() * 100)) * v_force)
		var v_life = (0.25 + (self.fxRandom() * 0.45))
		var v_r = (1 + (self.fxRandom() * 3))
		if (self.particles.size() >= _num(LIMITS.get("particles"))):
			continue
		var v_q = _either(self.reserve.get("particles").pop_back(), {})
		v_q.x = v_x
		v_q.y = v_y
		v_q.vx = (cos(v_a) * v_s)
		v_q.vy = (sin(v_a) * v_s)
		v_q.color = v_color
		v_q.life = v_life
		v_q.max = 0.7
		v_q.r = v_r
		self.particles.append(v_q)

func effect(v_type = null, v_data = null):
	self.add("effects", {"type": v_type, "age": 0, "life": 0.35}.merged(v_data, true), LIMITS.get("effects"))

func shot(v_angle = null, v_damage = null, v_type = null, v_extra = {}):
	var v_p = self.player
	var v_speed = _fallback(v_extra.get("speed"), 760)
	if (self.shots.size() >= _num(LIMITS.get("shots"))):
		return null
	var v_s = {"x": v_p.get("x"), "y": (v_p.get("y") - 26), "vx": (sin(v_angle) * v_speed), "vy": ((-cos(v_angle)) * v_speed), "damage": v_damage, "type": v_type, "r": 8, "life": 2.5, "age": 0, "hit": null}.merged(v_extra, true)
	self.shots.append(v_s)
	self.stats.shots += 1
	return v_s

func fire(v_dt = null):
	fireWeapon(self, v_dt)

func orbitAngle(v_t = null):
	if v_t == null: v_t = self.totalTime
	var v_beat = (v_t * 2.4)
	var v_whole = floori(v_beat)
	var v_f = (v_beat - v_whole)
	var v_eased = ((1 - pow((1 - (v_f / float(0.32))), 3)) if (v_f < 0.32) else 1)
	return ((v_whole + v_eased) * 1.18)

func orbitCenters():
	var v_base = self.orbitAngle()
	var _action355 = func(v_offset = null):
		var v_a = (v_base + v_offset)
		return {"x": (self.player.get("x") + (cos(v_a) * 115)), "y": ((self.player.get("y") - 68) + (sin(v_a) * 85.1))}
	return [0, PI].map(_action355)

func updateOrbit(v_previous = null):
	if ((((self.weapon != "orbit") or (not _has(["wave", "boss"], self.phase))) or ((self.bombTime > 0) and self.usesHeroBomb)) or (not v_previous)):
		return
	var v_centers = self.orbitCenters()
	var v_beat = floori((self.totalTime * 2.4))
	var v_ticked = (v_beat != self.orbitBeat)
	self.orbitBeat = v_beat
	var _action356 = func(v_orb = null, v_i = null):
		if (v_ticked and cutBullets(self, v_orb.get("x"), v_orb.get("y"), 52, "#f6c2f2")):
			self.fxRing(v_orb.get("x"), v_orb.get("y"), "#f6c2f2", 52, 0.22, 2)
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
				self.damage(v_e, (weaponDamageBase(self) * BOMB_SPECS.get("orbitCoefficient")), v_e.get("x"), v_e.get("y"), "attack", {"spark": "#f6c2f2"})
	_each(v_centers, _action356)

func plantZone(v_s = null):
	if (not v_s.get("zone")):
		return
	v_s.zone = false
	var v_kind = _either(v_s.get("zoneKind"), "night")
	var _action357 = func(v_z = null):
		return ((v_z.get("kind") == v_kind) and (distance(v_z, v_s) < 60))
	var v_existing = _find(self.zones, _action357)
	var v_radius = _fallback(v_s.get("zoneRadius"), (100 if (v_kind == "haven") else 90))
	var v_anchor = (_either(v_s.get("anchor"), null) if (v_kind == "haven") else null)
	if v_existing:
		v_existing.life = 3
		v_existing.x = v_s.get("x")
		v_existing.y = v_s.get("y")
		v_existing.r = v_radius
		v_existing.damage = v_s.get("zoneDamage")
		v_existing.anchor = _either(v_anchor, v_existing.get("anchor"))
		return
	self.add("zones", {"x": v_s.get("x"), "y": v_s.get("y"), "r": v_radius, "damage": v_s.get("zoneDamage"), "kind": v_kind, "life": 3, "tick": 0, "anchor": v_anchor, "age": 0}, 8)
	self.fxRing(v_s.get("x"), v_s.get("y"), self.hero.get("color"), v_radius, 0.5, 3)
	self.emit("zone")

func damage(v_enemy = null, v_amount = null, v_x = null, v_y = null, v_kind = "attack", v_opts = {}):
	if v_kind == null: v_kind = "attack"
	if (((_num(v_enemy.get("hp")) <= 0) or (_num(v_enemy.get("spawnInvincible")) > 0)) or (v_enemy.get("boss") and (self.phase != "boss"))):
		return 0
	if (_num(v_enemy.get("invuln")) > 0):
		if (self.fxRandom() < 0.15):
			self.fxSpark(v_x, v_y, "#c8d6ff", 1, 0.6)
		return 0
	var v_artifactAttack = (((((((((((self.attackBonus - 1) + (0.2 if (_has(self.artifacts, "pendant") and (self.power == 5)) else 0)) + (0.5 if (_has(self.artifacts, "dragon") and (self.player.get("lives") == 1)) else 0)) + (0.5 if (_has(self.artifacts, "chocolate") and (v_enemy.get("boss") or v_enemy.get("miniboss"))) else 0)) + (0.2 if (((_has(self.artifacts, "witch") and (not v_enemy.get("boss"))) and (not v_enemy.get("miniboss"))) and (not v_enemy.get("elite"))) else 0)) + (0.3 if (_has(self.artifacts, "silver") and (v_enemy.get("elite") or v_enemy.get("miniboss"))) else 0)) + (0.3 if (_has(self.artifacts, "eye") and (self.bombs == 0)) else 0)) + (0.5 if (_has(self.artifacts, "startboost") and (self.power == 1)) else 0)) + (0.2 if (_has(self.artifacts, "starpowder") and self.player.get("barrier")) else 0)) + (self.holySwordBonus(v_enemy) if _has(self.artifacts, "holysword") else 0)) + (self.loadout.get("normalAttack") if (v_kind == "attack") else 0))
	v_amount *= (1 + v_artifactAttack)
	if ((self.kit == 2) and (self.player.get("lives") == 1)):
		v_amount *= 1.2
	v_enemy.hp -= v_amount
	v_enemy.flash = 0.065
	self.stats.damage += v_amount
	self.stats.hits += 1
	v_enemy.hitPush = min((3 if v_enemy.get("boss") else 7), (_either(v_enemy.get("hitPush"), 0) + ((0.5 if v_enemy.get("boss") else 1.8) * _fallback(v_opts.get("push"), 1))))
	if ((_either(v_enemy.get("sparkCd"), 0) <= 0) or v_opts.get("heavy")):
		v_enemy.sparkCd = 0.045
		self.fxSpark(v_x, v_y, _either(v_opts.get("spark"), self.hero.get("color")), (7 if v_opts.get("heavy") else 2), (1.2 if v_opts.get("heavy") else 0.7), _fallback(v_opts.get("dir"), ((-PI) / float(2))))
	if v_opts.get("heavy"):
		self.fxPopup((v_x + ((self.fxRandom() - 0.5) * 20)), (v_y - 14), _fmt(floori(v_amount + 0.5)), _either(v_opts.get("spark"), "#ffe7b0"), (v_amount > 600))
		self.shake(min(5, (1.5 + (v_amount / float(400)))))
	if v_enemy.get("boss"):
		self.emit("bossHit")
	else:
		if (_either(self.hitTick, 0) <= self.totalTime):
			self.hitTick = (self.totalTime + 0.055)
			self.emit("hit", {"heavy": (not (not v_opts.get("heavy")))})
	traitStrike(self, v_enemy, v_kind)
	if (_num(v_enemy.get("hp")) > 0):
		return v_amount
	if (v_enemy.get("boss") and (_num(v_enemy.get("card")) < (self.stageSpells.size() - 1))):
		self.breakCard("damage")
		return v_amount
	self.kills += 1
	if (not v_enemy.get("boss")):
		self.combo += 1
		self.comboTime = self.comboDuration
		self.bestCombo = max(self.bestCombo, self.combo)
	var v_base = (15000 if v_enemy.get("boss") else (5000 if v_enemy.get("miniboss") else (1000 if v_enemy.get("elite") else _fallback(_lookup(ENEMY_SCORE, v_enemy.get("kind")), 100))))
	var v_points = (v_base if v_enemy.get("boss") else (v_base * self.multiplier))
	self.score += floori(v_points + 0.5)
	self.killFeedback(v_enemy, v_x, v_y, floori(v_points + 0.5))
	self.emit("kill", {"boss": (not (not v_enemy.get("boss"))), "elite": (not (not v_enemy.get("elite"))), "miniboss": (not (not v_enemy.get("miniboss"))), "x": v_x, "y": v_y, "points": v_points, "size": v_enemy.get("r")})
	if v_enemy.get("boss"):
		self.recoverRoom()
		self.stats.bossKills += 1
		self.bossDefeated = true
		self.bossClearTime = self.bossElapsed
		self.phase = "clear"
		self.phaseTime = 0
		if self.challenge:
			self.awardBossTimeBonus()
		self.captureCard(v_enemy, "damage")
		self.cancelBullets(true)
		self.hazards.resize(int(0))
		self.lasers.resize(int(0))
		for v_e in self.enemies:
			if (not is_same(v_e, v_enemy)):
				v_e.hp = 0
		self.emit("bossDefeated", {"stage": self.stageIndex})
	else:
		self.specialDeath(v_enemy)
		enemyDeath(self, v_enemy)
		traitKill(self, v_enemy)
		if v_enemy.get("miniboss"):
			self.emit("sentinelDefeated")
		self.drop(v_x, v_y, "score")
		var v_ordinary = ((not v_enemy.get("elite")) and (not v_enemy.get("miniboss")))
		if (self.challenge and v_ordinary):
			if (self.random() < 0.2):
				self.drop((v_x + 12), v_y, "power")
		else:
			if (not v_ordinary):
				if (self.random() < 0.9):
					self.drop((v_x + 12), v_y, "power")
			else:
				self.dropValue += _fallback(v_enemy.get("dropValue"), 1)
				if (self.dropValue >= POWER_DROP_VALUE):
					self.dropValue -= POWER_DROP_VALUE
					if (self.random() < 0.9):
						self.drop((v_x + 12), v_y, "power")
		if ((fmod(self.kills, 37) == 0) and (not _has(self.artifacts, "cursedsword"))):
			self.drop((v_x - 12), v_y, "life")
	return v_amount

func killFeedback(v_enemy = null, v_x = null, v_y = null, v_points = null):
	var v_color = _either(v_enemy.get("color"), self.stage.get("color"))
	if v_enemy.get("boss"):
		self.slowMo(1.5, 0.22)
		self.hitStop(0.14)
		self.shake(18)
		self.flashScreen("#ffffff", 0.85)
		for v_i in range(int(0), ceili(9), 1):
			var v_a = (v_i * 2.4)
			var v_r = (20 + (v_i * 9))
			self.fxExplosion((v_enemy.get("x") + (cos(v_a) * v_r)), (v_enemy.get("y") + ((sin(v_a) * v_r) * 0.8)), (70 + (v_i * 14)), ("#ffffff" if fmod(v_i, 2) else v_color), (v_i * 0.14))
		self.fxRing(v_enemy.get("x"), v_enemy.get("y"), "#ffffff", 420, 1.2, 10)
		self.fxPopup(v_enemy.get("x"), (v_enemy.get("y") - 70), ("+" + _fmt(_fmt(v_points)) + ""), "#fff3c4", true)
		return
	if v_enemy.get("miniboss"):
		self.hitStop(0.11)
		self.slowMo(0.7, 0.3)
		self.shake(12)
		self.flashScreen(v_color, 0.45)
		for v_i in range(int(0), ceili(5), 1):
			self.fxExplosion((v_enemy.get("x") + ((v_i - 2) * 16)), (v_enemy.get("y") + (sin((v_i * 2)) * 14)), (80 + (v_i * 16)), ("#ffffff" if fmod(v_i, 2) else v_color), (v_i * 0.1))
		self.fxRing(v_enemy.get("x"), v_enemy.get("y"), v_color, 260, 0.8, 7)
		self.cancelBullets(true)
	else:
		if v_enemy.get("elite"):
			self.hitStop(0.06)
			self.shake(7)
			self.fxExplosion(v_x, v_y, 110, v_color)
			self.fxExplosion((v_x + 18), (v_y - 10), 70, "#ffffff", 0.12)
			self.fxRing(v_x, v_y, v_color, 120, 0.45, 5)
			self.cancelBullets(true, {"x": v_x, "y": v_y, "radius": 210})
		else:
			self.fxExplosion(v_x, v_y, (34 + (v_enemy.get("r") * 1.2)), v_color)
			if (_num(v_enemy.get("r")) > 22):
				self.shake(2.5)
	self.fxPopup(v_x, (v_y - 10), _fmt(v_points), ("#ffd36e" if (self.multiplier >= 3) else "#fff3c4"), false)

var multiplier:
	get: return _read_multiplier()
func _read_multiplier():
	return (1 if _has(["warning", "boss"], self.phase) else (1 + min(4, floori((self.combo / float(10))))))

var rank:
	get: return _read_rank()
func _read_rank():
	return (("S" if (_num(self.stats.get("deaths")) <= 5) else ("A" if (_num(self.stats.get("deaths")) <= 15) else "B")) if self.challenge else ("S" if (self.stats.get("deaths") == 0) else ("A" if (_num(self.stats.get("deaths")) < 4) else "B")))

func bossTimeScore(v_seconds = null):
	return (15000 if (v_seconds <= 60) else (10000 if (v_seconds <= 80) else (5000 if (v_seconds <= 100) else 0)))

func awardBossTimeBonus():
	var v_bonus = self.bossTimeScore(self.bossClearTime)
	self.timeBonus += v_bonus
	self.score += v_bonus

func drop(v_x = null, v_y = null, v_type = null):
	if ((v_type == "life") and (_has(self.artifacts, "cursedsword") or (self.random() >= RECOVERY_DROP_RATE))):
		return
	self.add("pickups", {"x": v_x, "y": v_y, "type": v_type, "age": 0, "vx": ((self.random() - 0.5) * 45)}, LIMITS.get("pickups"))

func turnToStar(v_b = null, v_color = null, v_vx = null, v_vy = null):
	if v_color == null: v_color = v_b.get("color")
	if v_vx == null: v_vx = ((self.fxRandom() - 0.5) * 60)
	if v_vy == null: v_vy = ((-40) - (self.fxRandom() * 60))
	if (self.cancels.size() >= 320):
		return false
	var v_star = _either(self.reserve.get("stars").pop_back(), {})
	v_star.x = v_b.get("x")
	v_star.y = v_b.get("y")
	v_star.vx = v_vx
	v_star.vy = v_vy
	v_star.age = 0
	v_star.color = v_color
	v_star.value = (0 if self.overtime else 10)
	v_star.dead = false
	self.cancels.append(v_star)
	return true

func cancelBullets(v_toStars = true, v_area = null):
	var v_keep = []
	var v_removed = 0
	for v_b in self.bullets:
		if v_b.get("dead"):
			continue
		if (v_area and (_len((v_b.get("x") - v_area.get("x")), (v_b.get("y") - v_area.get("y"))) > _num(v_area.get("radius")))):
			v_keep.append(v_b)
			continue
		v_b.dead = true
		v_removed += 1
		if (v_toStars and self.turnToStar(v_b)):
			continue
		if (self.fxRandom() < 0.3):
			self.fxSpark(v_b.get("x"), v_b.get("y"), v_b.get("color"), 1, 0.5)
	self.bullets = v_keep
	self.stats.cancelled += (v_removed if v_toStars else 0)
	if (v_toStars and v_removed):
		self.emit("cancel", {"count": v_removed})
	return v_removed

func clearBullets(v_toStars = false):
	self.cancelBullets(v_toStars)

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
	var _action358 = func(v_t = null):
		return (not v_t.get("bomb"))
	self.timers = self.timers.filter(_action358)
	if _has(self.artifacts, "holyflame"):
		self.bombs = 0
		self.power = 1
		self.powerPoints = 0
		self.stats.bombs += 1
		self.bombKind = "holyflame"
		var _t359 = 2
		self.bombTime = _t359
		self.bombDuration = _t359
		var _t360 = 0
		self.bombElapsed = _t360
		self.bombTicks = _t360
		self.bombDamagePool = _t360
		self.bombInvincibility = 2
		self.bombOrigin = {"x": self.player.get("x"), "y": self.player.get("y")}
		self.player.invincible = max(self.player.get("invincible"), 2)
		self.cancelBullets(true)
		self.hazards.resize(int(0))
		self.lasers.resize(int(0))
		self.shake(14)
		self.flashScreen("#ffb070", 0.6)
		self.hitStop(0.08)
		for v_enemy in ([] + self.enemies):
			self.damage(v_enemy, (HOLYFLAME_DAMAGE * self.loadout.get("bomb")), v_enemy.get("x"), v_enemy.get("y"), "bomb", {"heavy": true, "spark": "#ffb070"})
			self.fxExplosion(v_enemy.get("x"), v_enemy.get("y"), 120, "#ffb070")
		self.emit("bomb", {"hero": self.heroIndex, "holyflame": true})
		return true
	var v_corona = _has(self.artifacts, "sun")
	self.bombKind = ("corona" if v_corona else "hero")
	self.stats.bombs += 1
	self.bombOrigin = {"x": self.player.get("x"), "y": self.player.get("y")}
	if v_corona:
		self.cancelBullets(true)
		self.hazards.resize(int(0))
		self.lasers.resize(int(0))
		var _t361 = 1
		self.bombTime = _t361
		self.bombDuration = _t361
		self.bombElapsed = 0
		self.bombTicks = 0
		self.bombInvincibility = 1
		self.bombDamagePool = 0
		self.player.invincible = max(self.player.get("invincible"), 1)
		self.shake(10)
		self.flashScreen("#ffe08a", 0.55)
		for v_e in ([] + self.enemies):
			self.damage(v_e, (CORONA_DAMAGE * self.loadout.get("bomb")), v_e.get("x"), v_e.get("y"), "bomb", {"heavy": true, "spark": "#ffe08a"})
		self.emit("bomb", {"hero": self.heroIndex, "corona": v_corona})
		return true
	startHeroBomb(self, {"paidWithLife": v_paidWithLife})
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
	if traitRewind(self):
		return true
	if ((self.boss != null) and (self.phase == "boss")):
		self.failCard("hit")
	if v_p.get("barrier"):
		v_p.barrier = false
		v_p.invincible = (4 if _has(self.artifacts, "cloak") else 2.5)
		self.effect("barrierBreak", {"x": v_p.get("x"), "y": v_p.get("y"), "radius": 48, "life": 0.45, "color": "#8cefff"})
		self.fxSpark(v_p.get("x"), v_p.get("y"), "#a9f5ff", 14, 1.2)
		self.shake(6)
		self.hitStop(0.06)
		self.cancelBullets(false, {"x": v_p.get("x"), "y": v_p.get("y"), "radius": 120})
		self.emit("barrierBreak")
		traitHurt(self)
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
	self.cancelBullets(false)
	var _action362 = func(v_l = null):
		return (_num(v_l.get("age")) < _num(v_l.get("warn")))
	retain(self.lasers, _action362)
	self.hitStop(0.2)
	self.shake(16)
	self.flashScreen("#ff5a7a", 0.6)
	self.fxExplosion(v_p.get("x"), v_p.get("y"), 90, self.hero.get("color"))
	self.fxRing(v_p.get("x"), v_p.get("y"), "#ffffff", 160, 0.6, 6)
	self.fxSpark(v_p.get("x"), v_p.get("y"), "#ffffff", 18, 1.6)
	self.emit("hurt", {"lives": v_p.get("lives")})
	if (_num(v_p.get("lives")) > 0):
		traitHurt(self)
	if (_num(v_p.get("lives")) <= 0):
		self.phase = "defeat"
		self.finished = true
		self.emit("defeat")
	return true

func spawnEnemy(v_x = null, v_y = null, v_data = null):
	if ((((self.stageIndex == 6) and (not v_data.get("offspring"))) and (not v_data.get("miniboss"))) and (v_data.get("elite") or (v_data.get("special") != null))):
		var v_patterns = ([3, 0] if (self.room == 0) else [1, 5])
		var _t363 = self.celestialWave
		self.celestialWave += 1
		v_data = v_data.merged({"elite": true, "special": _lookup(v_patterns, fmod(_t363, 2))}, true)
		if (v_data.get("kind") == "special"):
			v_data.fireKind = ("embryo" if (v_data.get("special") == 5) else "aim3")
	var v_specialHp = ((EVENT_TELEPORT_HP_MULTIPLIER if self.dungeon.get("event") else (1.65 if (self.stageIndex == 3) else 1)) if (v_data.get("special") == 3) else (0.9167 if ((v_data.get("special") == 4) and (self.stageIndex == 4)) else 1))
	var v_hp = ((((((v_data.get("hp") * self.difficulty.get("hp")) * (1.4 if self.dungeon.get("event") else _lookup(DUNGEON_ENEMY_SCALE, self.stageIndex))) * (1 + (self.room * 0.12))) * (1.2 if (v_data.get("elite") or v_data.get("miniboss")) else 1)) * v_specialHp) * self.abyssEnemyHpScale(v_data))
	var v_enemy = {"x": v_x, "y": v_y, "ox": v_x, "oy": v_y, "age": 0, "flash": 0, "hitPush": 0, "kind": "pop"}.merged(v_data, true).merged({"hp": v_hp, "maxHp": v_hp}, true)
	self.add("enemies", v_enemy, LIMITS.get("enemies"))
	return v_enemy

func specialDeath(v_e = null):
	var v_sealed = (self.dungeon.get("asset") == "behemoth")
	if (v_e.get("special") == 0):
		self.effect("detonation", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": (120 if v_sealed else 82), "wait": (1 if v_sealed else 0.75), "life": (1.3 if v_sealed else 1.05), "fired": false, "color": self.stage.get("color")})
		self.emit("danger")
	if (v_e.get("special") == 1):
		for v_side in [(-1), 0, 1]:
			self.spawnEnemy(clamp((v_e.get("x") + (v_side * 22)), 25, 425), v_e.get("y"), {"hp": 16, "r": 12, "speed": 170, "move": "curve", "side": v_side, "fire": 0.65, "image": 1, "offspring": true, "kind": "pop", "spawnInvincible": (0.5 if (self.dungeon.get("asset") == "harmonious") else 0)})

func spawnSentinel():
	self.sentinelSpawned = true
	self.cancelBullets(true)
	var v_e = self.spawnEnemy(225, (-80), {"miniboss": true, "elite": true, "hp": (2400 + (self.level * 380)), "r": 38, "speed": 65, "move": "sentinel", "fire": 1.8, "kind": "sentinel", "image": _fallback(self.dungeon.get("specialType"), self.stageIndex)})
	v_e.card = _lookup(SENTINEL_SPELLS, self.stageIndex)
	v_e.cardState = {}
	v_e.cardTime = (-1.6)
	self.emit("sentinel", {"name": self.dungeon.get("sentinel"), "attack": v_e.get("card").get("name"), "declare": v_e.get("card").get("declare")})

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
	self.cancelBullets(true)
	self.hazards.clear()
	self.enemies.clear()
	self.effects.clear()
	self.lasers.clear()
	self.emit("roomClear", {"room": self.room})

func spawnBoss():
	self.enemies.resize(int(0))
	self.cancelBullets(true)
	self.hazards.resize(int(0))
	self.lasers.resize(int(0))
	self.combo = 0
	self.comboTime = 0
	self.bossElapsed = 0
	self.timers.resize(int(0))
	var v_scale = (self.difficulty.get("hp") * self.abyssBossHpScale())
	var _action364 = func(v__ = null, v_i = null):
		return (bossCardHp(self.stageIndex, v_i) * v_scale)
	var v_cards = _indexed(self.stageSpells, _action364)
	var v_hp = _lookup(v_cards, 0)
	var _action365 = func(v_a = null, v_b = null):
		return (v_a + v_b)
	self.boss = {"boss": true, "x": 225, "y": (-120), "age": 0, "hp": v_hp, "maxHp": v_hp, "cardHp": v_cards, "totalHp": v_cards.reduce(_action365, 0), "r": 42, "flash": 0, "hitPush": 0, "fire": 1.5, "image": self.stageIndex, "card": (-1), "cardTime": 0, "cardState": {}, "invuln": 0, "spellFailed": false, "move": null, "wander": 0, "nextCard": 0, "startAt": INF}
	self.enemies.append(self.boss)
	self.phase = "warning"
	self.phaseTime = 0
	self.emit("warning")

func bossMove(v_x = null, v_y = null, v_seconds = 1.1):
	var v_b = self.boss
	if (not (v_b != null)):
		return
	v_b.move = {"fx": v_b.get("x"), "fy": v_b.get("y"), "tx": clamp(v_x, 60, 390), "ty": clamp(v_y, 90, min(330, (self.height * 0.4))), "t": 0, "d": max(0.05, v_seconds)}

func declareCard(v_index = null):
	var v_b = self.boss
	var v_spell = _lookup(self.stageSpells, v_index)
	v_b.card = v_index
	var _t366 = _lookup(v_b.get("cardHp"), v_index)
	v_b.maxHp = _t366
	v_b.hp = _t366
	v_b.cardTime = 0
	v_b.cardState = {}
	v_b.spellFailed = false
	v_b.invuln = 1.7
	v_b.startAt = (self.bossClock + 1.5)
	v_b.started = false
	self.bossPattern = v_index
	self.bossMove(225, 150, 0.9)
	self.emit("pattern", {"phase": v_index, "name": v_spell.get("name")})
	self.emit("spellDeclare", {"phase": v_index, "total": self.stageSpells.size(), "name": v_spell.get("name"), "declare": v_spell.get("declare"), "color": self.stage.get("color")})

func failCard(v_reason = null):
	var v_b = self.boss
	if (((not (v_b != null)) or v_b.get("spellFailed")) or (_num(v_b.get("card")) < 0)):
		return
	v_b.spellFailed = true
	self.emit("bonusFailed", {"reason": v_reason})

func captureCard(v_b = null, v_reason = null):
	var v_spell = _lookup(self.stageSpells, v_b.get("card"))
	if (not v_spell):
		return 0
	var v_remaining = max(0, (_fallback(v_spell.get("time"), SPELL_TIME) - v_b.get("cardTime")))
	var v_bonus = 0
	if ((v_reason == "damage") and (not v_b.get("spellFailed"))):
		v_bonus = spellBonus(self.stageIndex, v_remaining)
		self.score += v_bonus
		self.spellBonusTotal += v_bonus
		self.stats.spellsCaptured += 1
	self.emit("spellBreak", {"phase": v_b.get("card"), "name": v_spell.get("name"), "bonus": v_bonus, "timeout": (v_reason == "timeout"), "failed": v_b.get("spellFailed")})
	return v_bonus

func breakCard(v_reason = null):
	var v_b = self.boss
	self.captureCard(v_b, v_reason)
	self.cancelBullets(true)
	self.hazards.resize(int(0))
	self.lasers.resize(int(0))
	self.timeStop = 0
	var _action367 = func(v_t = null):
		return v_t.get("bomb")
	self.timers = self.timers.filter(_action367)
	self.hitStop(0.12)
	self.slowMo(0.55, 0.35)
	self.shake(10)
	self.flashScreen(self.stage.get("color"), 0.5)
	self.fxExplosion(v_b.get("x"), v_b.get("y"), 150, "#ffffff")
	self.fxRing(v_b.get("x"), v_b.get("y"), self.stage.get("color"), 300, 0.7, 8)
	v_b.hp = max(1, v_b.get("hp"))
	v_b.invuln = 9
	v_b.nextCard = (v_b.get("card") + 1)
	v_b.declareAt = (self.bossClock + 0.75)
	v_b.card = (-1)
	v_b.started = false

func bossAttack(v_dt = null):
	var v_b = self.boss
	if ((not (v_b != null)) or (_num(v_b.get("hp")) <= 0)):
		return
	self.bossClock += v_dt
	if (not v_b.get("started")):
		v_b.invuln = max(v_b.get("invuln"), 0.1)
	if (_num(v_b.get("card")) < 0):
		if (self.bossClock >= _fallback(v_b.get("declareAt"), 0)):
			self.declareCard(_either(v_b.get("nextCard"), 0))
		return
	var v_spell = _lookup(self.stageSpells, v_b.get("card"))
	if (not v_b.get("started")):
		if (self.bossClock < _num(v_b.get("startAt"))):
			return
		v_b.started = true
		v_b.cardTime = 0
		v_b.invuln = 0
		_invoke(v_spell.get("start"), [self, v_b, v_b.get("cardState")])
	v_b.cardTime += v_dt
	if (_num(v_b.get("cardTime")) >= _fallback(v_spell.get("time"), SPELL_TIME)):
		if (_num(v_b.get("card")) < (self.stageSpells.size() - 1)):
			self.breakCard("timeout")
			return
		if (not v_b.get("spellFailed")):
			self.failCard("timeout")
	var _action368 = func(v_l = null):
		return (is_same(v_l.get("follow"), v_b))
	var v_aiming = self.lasers.any(_action368)
	if v_aiming:
		v_b.move = null
	if (((not v_b.get("move")) and (not v_spell.get("anchored"))) and (not v_aiming)):
		v_b.wander -= v_dt
		if (_num(v_b.get("wander")) <= 0):
			v_b.wander = (2.6 + (self.random() * 1.4))
			self.bossMove((110 + (self.random() * 230)), (120 + (self.random() * 70)), 1.2)
	if (self.lull > 0):
		return
	_invoke(v_spell.get("tick"), [self, v_b, v_b.get("cardState"), v_b.get("cardTime"), v_dt])
	self.emit("enemyShot", {"boss": true})

func setMaxPower():
	self.powerPoints = 0
	if (self.power >= 5):
		return false
	self.power = 5
	self.emit("powerup", {"power": 5})
	return true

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
		var _action369 = func(v_a = null):
			return (not _has(self.artifacts, v_a.get("id")))
		var v_pool = COLLECTIBLE_ARTIFACTS.filter(_action369)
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
	self.refreshRequirements()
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
	self.cancelBullets(false)
	self.hazards.resize(int(0))
	self.lasers.resize(int(0))
	self.emit("revived")
	return true

func advancePlan(v_dt = null):
	var _action370 = func(v_e = null):
		return (v_e.get("miniboss") and (_num(v_e.get("hp")) > 0))
	var v_blocked = self.enemies.any(_action370)
	if (not v_blocked):
		self.scriptClock += v_dt
	while ((self.planIndex < self.plan.size()) and (_num(_lookup(self.plan, self.planIndex).get("t")) <= self.scriptClock)):
		var _t371 = self.planIndex
		self.planIndex += 1
		var v_step = _lookup(self.plan, _t371)
		if v_step.get("sentinel"):
			if (not self.sentinelSpawned):
				self.spawnSentinel()
		else:
			spawnFormation(self, v_step)
		self.wave += 1

func update(v_dt = null):
	if ((self.finished or (self.phase == "quiz")) or (v_dt <= 0)):
		return
	v_dt = min(v_dt, 0.05)
	self.realTime += v_dt
	var v_c = self.cam
	v_c.shake = max(0, (v_c.get("shake") - (v_dt * 38)))
	v_c.flash = max(0, (v_c.get("flash") - (v_dt * 2.2)))
	v_c.kick = max(0, (v_c.get("kick") - (v_dt * 30)))
	if (self.hitstop > 0):
		self.hitstop = max(0, (self.hitstop - v_dt))
		return
	if (self.slowTime > 0):
		self.slowTime = max(0, (self.slowTime - v_dt))
		v_dt *= self.slowScale
	var v_previousOrbit = (self.orbitCenters() if (self.weapon == "orbit") else null)
	self.frostTime = max(0, (self.frostTime - v_dt))
	self.timeStop = max(0, (self.timeStop - v_dt))
	self.lull = max(0, (_either(self.lull, 0) - v_dt))
	self.totalTime += v_dt
	self.phaseTime += v_dt
	var v_p = self.player
	v_p.invincible = max(0, (v_p.get("invincible") - v_dt))
	v_p.recoil = max(0, (v_p.get("recoil") - (v_dt * 8)))
	v_p.muzzle = max(0, (v_p.get("muzzle") - v_dt))
	var v_dx = (v_p.get("targetX") - v_p.get("x"))
	var v_dy = (v_p.get("targetY") - v_p.get("y"))
	var v_len = motion_length(v_dx, v_dy)
	var v_step = min(1, ((max(200, (_either(self.hero.get("speed"), 1250) + self.loadout.get("speed"))) * v_dt) / float(max(1, v_len))))
	var v_beforeX = v_p.get("x")
	v_p.x += (v_dx * v_step)
	v_p.y += (v_dy * v_step)
	v_p.tilt += ((clamp((v_dx * 0.008), (-0.25), 0.25) - v_p.get("tilt")) * min(1, (v_dt * 14)))
	v_p.vx = ((v_p.get("x") - v_beforeX) / float(v_dt))
	traitTick(self, v_dt)
	var _action372 = func(v_e = null):
		return (((_num(v_e.get("hp")) > 0) and (_num(v_e.get("y")) >= 0)) and (_num(v_e.get("y")) <= self.height))
	if (_has(["wave", "boss"], self.phase) and self.enemies.any(_action372)):
		self.comboTime = max(0, (self.comboTime - v_dt))
		if (not self.comboTime):
			self.combo = 0
	if ((self.phase == "intro") and (self.phaseTime > 2)):
		self.phase = "wave"
		self.phaseTime = 0
	if (self.phase == "wave"):
		self.time += v_dt
		self.advancePlan(v_dt)
		if ((self.scriptClock >= _num(self.stage.get("duration"))) and (self.planIndex >= self.plan.size())):
			if (self.room == 2):
				self.spawnBoss()
			else:
				if (self.room == 0):
					var _action373 = func(v_e = null):
						return (((_num(v_e.get("hp")) > 0) and (not v_e.get("boss"))) and _either(v_e.get("elite"), v_e.get("miniboss")))
					if (not self.enemies.any(_action373)):
						self.clearRoom()
				else:
					var _action374 = func(v_e = null):
						return (v_e.get("miniboss") and (_num(v_e.get("hp")) > 0))
					if (not self.enemies.any(_action374)):
						self.clearRoom()
	if ((self.phase == "warning") and (self.phaseTime > 3)):
		self.phase = "boss"
		self.phaseTime = 0
		self.boss.declareAt = self.bossClock
		self.boss.invuln = 0.1
		self.emit("bossStart")
	if (self.phase == "boss"):
		self.bossElapsed += v_dt
	if _has(["wave", "boss"], self.phase):
		self.fire(v_dt)
	var v_frozen = (self.timeStop > 0)
	for v_e in self.enemies:
		if (_num(v_e.get("hp")) <= 0):
			continue
		v_e.prevX = v_e.get("x")
		v_e.prevY = v_e.get("y")
		v_e.slow = max(0, (_either(v_e.get("slow"), 0) - v_dt))
		v_e.spawnInvincible = max(0, (_either(v_e.get("spawnInvincible"), 0) - v_dt))
		v_e.invuln = max(0, (_either(v_e.get("invuln"), 0) - v_dt))
		v_e.hitPush = max(0, (_either(v_e.get("hitPush"), 0) - (v_dt * 40)))
		v_e.sparkCd = (_either(v_e.get("sparkCd"), 0) - v_dt)
		v_e.flash = max(0, (v_e.get("flash") - v_dt))
		if (v_frozen and (not v_e.get("boss"))):
			continue
		var v_chilled = _either((_num(v_e.get("slow")) > 0), (self.frostTime > 0))
		v_e.age += (v_dt * (0.6 if v_chilled else 1))
		if v_e.get("boss"):
			if (self.phase == "warning"):
				v_e.y += ((150 - v_e.get("y")) * min(1, (v_dt * 1.6)))
			else:
				if v_e.get("move"):
					var v_m = v_e.get("move")
					v_m.t += (v_dt * (0.7 if v_chilled else 1))
					var v_q = min(1, (v_m.get("t") / float(v_m.get("d"))))
					var v_s = (((2 * v_q) * v_q) if (v_q < 0.5) else (1 - (pow((((-2) * v_q) + 2), 2) / float(2))))
					v_e.x = (v_m.get("fx") + ((v_m.get("tx") - v_m.get("fx")) * v_s))
					v_e.y = (v_m.get("fy") + ((v_m.get("ty") - v_m.get("fy")) * v_s))
					if (v_q >= 1):
						v_e.move = null
			if (self.phase == "boss"):
				self.bossAttack((v_dt * (0.7 if v_chilled else 1)))
		else:
			stepEnemy(self, v_e, (v_dt * (0.55 if v_chilled else 1)))
			if ((v_e.get("miniboss") and v_e.get("card")) and _has(["wave", "boss"], self.phase)):
				v_e.cardTime += (v_dt * (0.7 if v_chilled else 1))
				if (_num(v_e.get("cardTime")) >= 0):
					if (not v_e.get("cardStarted")):
						v_e.cardStarted = true
						_invoke(v_e.get("card").get("start"), [self, v_e, v_e.get("cardState")])
					_invoke(v_e.get("card").get("tick"), [self, v_e, v_e.get("cardState"), v_e.get("cardTime"), (v_dt * (0.7 if v_chilled else 1))])
			if ((((self.phase == "wave") and (self.room == 0)) and (self.scriptClock >= _num(self.stage.get("duration")))) and (v_e.get("elite") or v_e.get("miniboss"))):
				var v_holdY = min(280, (self.height * 0.42))
				if (_num(v_e.get("y")) > v_holdY):
					v_e.y = v_holdY
		if (distance(v_e, v_p) < ((v_e.get("r") * (0.7 if v_e.get("boss") else 0.8)) + v_p.get("radius"))):
			self.hitPlayer()
		if self.finished:
			return
	self.updateOrbit(v_previousOrbit)
	var _action375 = func(v_e = null):
		return (((((_num(v_e.get("hp")) > 0) and (_num(v_e.get("y")) < (self.height + 90))) and (_num(v_e.get("y")) > (-260))) and (_num(v_e.get("x")) > (-160))) and (_num(v_e.get("x")) < 610))
	retain(self.enemies, _action375)
	self.updateShots(v_dt)
	for v_z in self.zones:
		v_z.life -= v_dt
		v_z.tick -= v_dt
		v_z.age = (_either(v_z.get("age"), 0) + v_dt)
		if v_z.get("anchor"):
			if (_num(v_z.get("anchor").get("hp")) > 0):
				v_z.x = v_z.get("anchor").get("x")
				v_z.y = v_z.get("anchor").get("y")
			else:
				v_z.anchor = null
		if ((_num(v_z.get("tick")) <= 0) and _has(["wave", "boss"], self.phase)):
			v_z.tick += 0.15
			for v_e in ([] + self.enemies):
				if (distance(v_z, v_e) < (v_z.get("r") + v_e.get("r"))):
					self.damage(v_e, v_z.get("damage"), v_e.get("x"), v_e.get("y"), "attack", {"spark": ("#ffe4f0" if (v_z.get("kind") == "haven") else "#c9a2ff"), "push": 0.3})
	retain(self.zones, alive)
	self.updateBullets(v_dt)
	if self.finished:
		return
	self.updateHazards(v_dt)
	if self.finished:
		return
	self.updatePickups(v_dt)
	if (self.bombTime > 0):
		self.bombElapsed = min(self.bombDuration, (self.bombElapsed + v_dt))
		self.bombTime = max(0, (self.bombDuration - self.bombElapsed))
		if (self.bombKind == "hero"):
			updateHeroBomb(self, v_dt)
	var v_i = -1
	while v_i + 1 < self.timers.size():
		v_i += 1
		var v_t = _lookup(self.timers, v_i)
		if (_num(v_t.get("at")) <= self.totalTime):
			var _t376 = v_i
			v_i -= 1
			[self.timers.pop_at(_t376)]
			_invoke(v_t.get("fn"), [])
			if self.finished:
				return
	for _t377 in SUPPORT:
		var _t378 = _t377
		var v_artifact = _lookup(_t378, 0)
		var v_timer = _lookup(_t378, 1)
		var v_side = _lookup(_t378, 2)
		if (_has(self.artifacts, v_artifact) and _has(["wave", "boss"], self.phase)):
			self[v_timer] -= v_dt
			if (self[v_timer] <= 0):
				self[v_timer] = 0.3
				self.shot(0, (30 if _has(self.artifacts, "forgetmenot") else 15), ("star" if (v_side == 1) else "nightstar"), {"x": (v_p.get("x") + (v_side * 44)), "y": (v_p.get("y") - 20), "homing": true, "r": 5})
	self.updateFx(v_dt)
	for v_f in self.effects:
		v_f.age += v_dt
		if v_f.get("follow"):
			v_f.x = v_f.get("follow").get("x")
			v_f.y = v_f.get("follow").get("y")
		if (((v_f.get("type") == "detonation") and (not v_f.get("fired"))) and (_num(v_f.get("age")) > _fallback(v_f.get("wait"), 0.75))):
			v_f.fired = true
			fan(self, v_f.get("x"), v_f.get("y"), 10, 115, (TAU / float(10)))
			self.shake((9 if (_num(v_f.get("radius")) > 100) else 5))
			self.fxExplosion(v_f.get("x"), v_f.get("y"), (v_f.get("radius") * 1.4), v_f.get("color"))
			self.fxRing(v_f.get("x"), v_f.get("y"), "#ffffff", (v_f.get("radius") * 1.3), 0.4, 6)
			self.emit("boom", {"size": v_f.get("radius")})
			if (distance(v_f, v_p) < _num(v_f.get("radius"))):
				self.hitPlayer()
	retain(self.effects, unexpired)
	if ((self.phase == "clear") and (self.phaseTime > 3.4)):
		self.phase = "quiz"
		self.emit("quiz", {"kind": _lookup(["vocab", "collocation", "grammar"], self.room)})

func updateShots(v_dt = null):
	for v_s in self.shots:
		v_s.life -= v_dt
		v_s.age = (_either(v_s.get("age"), 0) + v_dt)
		if (v_s.get("fuse") != null):
			v_s.fuse -= v_dt
			if (_num(v_s.get("fuse")) <= 0):
				self.plantZone(v_s)
				v_s.life = 0
				continue
		if (v_s.get("launch") and (_num(v_s.get("age")) < _num(v_s.get("launch")))):
			v_s.vx *= pow(0.02, v_dt)
			v_s.vy *= pow(0.02, v_dt)
		else:
			if v_s.get("homing"):
				var v_e = self.nearest(v_s.get("x"), v_s.get("y"), 760)
				if (v_e != null):
					var v_speed = _fallback(v_s.get("speed"), 760)
					var v_d = max(1, distance(v_e, v_s))
					var v_turn = min(1, (v_dt * _fallback(v_s.get("turnRate"), 6)))
					v_s.vx += (((((v_e.get("x") - v_s.get("x")) / float(v_d)) * v_speed) - v_s.get("vx")) * v_turn)
					v_s.vy += (((((v_e.get("y") - v_s.get("y")) / float(v_d)) * v_speed) - v_s.get("vy")) * v_turn)
				else:
					if v_s.get("launch"):
						v_s.vy -= (1400 * v_dt)
		if v_s.get("accel"):
			var v_speed = _either(_len(v_s.get("vx"), v_s.get("vy")), 1)
			var v_next = min(_fallback(v_s.get("maxSpeed"), 1200), (v_speed + (v_s.get("accel") * v_dt)))
			v_s.vx *= (v_next / float(v_speed))
			v_s.vy *= (v_next / float(v_speed))
		if v_s.get("curve"):
			var v_a = (v_s.get("curve") * v_dt)
			var v_cs = cos(v_a)
			var v_sn = sin(v_a)
			var v_vx = v_s.get("vx")
			v_s.vx = ((v_vx * v_cs) - (v_s.get("vy") * v_sn))
			v_s.vy = ((v_vx * v_sn) + (v_s.get("vy") * v_cs))
		if ((((v_s.get("stopY") != null) and (not v_s.get("frozen"))) and (not v_s.get("released"))) and ((v_s.get("y") + (v_s.get("vy") * v_dt)) <= _num(v_s.get("stopY")))):
			v_s.y = v_s.get("stopY")
			var _t379 = 0
			v_s.vx = _t379
			v_s.vy = _t379
			v_s.frozen = true
			self.fxRing(v_s.get("x"), v_s.get("y"), "#f6c2f2", 16, 0.2, 2)
		v_s.x += (v_s.get("vx") * v_dt)
		v_s.y += (v_s.get("vy") * v_dt)
		if v_s.get("wave"):
			v_s.x += (sin((v_s.get("life") * 10)) * v_s.get("wave"))
		var _guard380 = not not (v_s.get("trail"))
		if _guard380:
			v_s.trailCd = (_either(v_s.get("trailCd"), 0) - v_dt)
			_guard380 = not not ((v_s.trailCd <= 0))
		if _guard380:
			v_s.trailCd = 0.03
			if (self.fx.get("sparks").size() < 240):
				self.addSpark(v_s.get("x"), v_s.get("y"), ((self.fxRandom() - 0.5) * 30), 40, 0.22, 0.22, v_s.get("trail"), 1.4)
		if ((v_s.get("stopY") != null) and (not v_s.get("released"))):
			continue
		for v_e in self.enemies:
			if (((_num(v_e.get("hp")) <= 0) or (_num(v_e.get("spawnInvincible")) > 0)) or (v_e.get("boss") and (self.phase != "boss"))):
				continue
			var v_reach = (v_e.get("r") + v_s.get("r"))
			if (((abs((v_s.get("y") - v_e.get("y"))) >= v_reach) or (abs((v_s.get("x") - v_e.get("x"))) >= v_reach)) or _has(v_s.get("hit"), v_e)):
				continue
			if (distance(v_s, v_e) < v_reach):
				if (v_s.get("pierce") or (_num(v_s.get("bounce")) > 0)):
					if v_s.get("hit") == null: v_s.hit = []
					_put(v_s.hit, v_e)
				self.damage(v_e, v_s.get("damage"), v_s.get("x"), v_s.get("y"), v_s.get("damageKind"), {"spark": v_s.get("spark"), "heavy": v_s.get("heavy"), "dir": atan2((-v_s.get("vy")), (-v_s.get("vx")))})
				_invoke(v_s.get("onHit"), [self, v_s, v_e])
				if v_s.get("zone"):
					v_s.anchor = v_e
					self.plantZone(v_s)
				if v_s.get("echo"):
					self.fxRing(v_e.get("x"), v_e.get("y"), "#f8dfef", v_s.get("echoRadius"), 0.3, 3)
					for v_other in ([] + self.enemies):
						if ((not is_same(v_other, v_e)) and (distance(v_e, v_other) < _num(v_s.get("echoRadius")))):
							self.damage(v_other, (v_s.get("damage") * 0.3), v_other.get("x"), v_other.get("y"))
				if v_s.get("slow"):
					v_e.slow = v_s.get("slow")
				if (v_s.get("mark") and (_num(v_e.get("hp")) > 0)):
					v_e.marks = (_either(v_e.get("marks"), 0) + 1)
					if (_num(v_e.get("marks")) >= 3):
						v_e.marks = 0
						var v_radius = v_s.get("markRadius")
						var v_amount = (v_s.get("damage") * 2.5)
						var v_target = v_e
						self.effect("clockmark", {"x": v_e.get("x"), "y": v_e.get("y"), "radius": v_radius, "life": 0.42, "follow": v_e, "color": "#ffc4e3"})
						self.emit("chime")
						var _action381 = func():
							var v_cx = v_target.get("x")
							var v_cy = v_target.get("y")
							self.fxExplosion(v_cx, v_cy, (v_radius * 1.1), "#ffc4e3")
							self.fxRing(v_cx, v_cy, "#ffffff", v_radius, 0.35, 4)
							self.shake(3)
							for v_other in ([] + self.enemies):
								if (_len((v_cx - v_other.get("x")), (v_cy - v_other.get("y"))) < v_radius):
									self.damage(v_other, v_amount, v_other.get("x"), v_other.get("y"), "attack", {"heavy": (is_same(v_other, v_target)), "spark": "#ffc4e3"})
						self.later(0.32, _action381)
				if (_num(v_s.get("bounce")) > 0):
					var _action382 = func(v_t = null):
						return ((((_num(v_t.get("hp")) > 0) and (not _has(v_s.get("hit"), v_t))) and (distance(v_e, v_t) < 300)) and (not (v_t.get("boss") and (self.phase != "boss"))))
					var v_next = _find(self.enemies, _action382)
					if v_next:
						v_s.bounce -= 1
						var v_d = max(1, distance(v_s, v_next))
						v_s.vx = (((v_next.get("x") - v_s.get("x")) / float(v_d)) * 620)
						v_s.vy = (((v_next.get("y") - v_s.get("y")) / float(v_d)) * 620)
						v_s.homing = false
						self.fxRing(v_s.get("x"), v_s.get("y"), "#dff7ff", 26, 0.25, 2)
						self.emit("bounce")
						break
				if (not v_s.get("pierce")):
					v_s.life = 0
					break
	var _action383 = func(v_s = null):
		return (((((_num(v_s.get("life")) > 0) and (_num(v_s.get("y")) > (-90))) and (_num(v_s.get("y")) < (self.height + 40))) and (_num(v_s.get("x")) > (-90))) and (_num(v_s.get("x")) < 540))
	retain(self.shots, _action383)

var overtime:
	get: return _read_overtime()
func _read_overtime():
	var v_b = self.boss
	if ((v_b != null) and (_num(v_b.get("card")) >= 0)):
		return (_num(v_b.get("cardTime")) >= _fallback(_lookup(_lookup(self.stageSpells, v_b.get("card")), "time"), SPELL_TIME))
	var _action384 = func(v_e = null):
		return (v_e.get("miniboss") and (_num(v_e.get("age")) > 45))
	return ((self.phase == "wave") and self.enemies.any(_action384))

func brush():
	self.graze += 1
	if (not self.overtime):
		self.score += (25 * self.multiplier)
	if (_has(self.artifacts, "slipper") and (fmod(self.graze, 20) == 0)):
		self.grantBarrier()

func updateBullets(dt:float):
	# Preserve insertion order, including bullets emitted by another bullet during this step.
	# Do not compact during collisions: a ward/barrier may cancel the rest of the volley.
	var p:Dictionary=player
	var ward:float=ws.get("wardRadius",0.) if weapon=="petal" and ws.get("ward",0.)>0 else 0.
	var aura:float=passive.aura
	var invulnerable:bool=p.invincible>0
	var base_speed:float=0. if timeStop>0 else (.35 if frostTime>0 else 1.)
	var px:float=p.x
	var py:float=p.y
	var radius:float=p.radius
	var write:int=0
	for b:Dictionary in bullets:
		if b.get("dead"):continue
		if b.get("_plain",false):
			b.age+=dt
			var rate:float=base_speed
			if aura>0 and rate==1.:
				var delta_x:float=b.x-px
				var delta_y:float=b.y-py
				if delta_x*delta_x+delta_y*delta_y<aura*aura:rate=.55
			b.x+=b.vx*dt*rate
			b.y+=b.vy*dt*rate
		elif not stepBullet(self,b,dt) or b.get("dead"):continue
		if invulnerable and ward<=0:continue
		var reach:float=ward if invulnerable else maxf(ward,maxf(22.,b.r)+radius)
		var dy:float=b.y-py
		if absf(dy)>=reach:continue
		var dx:float=b.x-px
		if absf(dx)>=reach:continue
		var d:float=sqrt(dx*dx+dy*dy)
		if d<b.r+radius and not invulnerable:
			b.dead=not p.barrier
			hitPlayer()
			invulnerable=p.invincible>0
			px=p.x
			py=p.y
		elif d<22+radius and not b.get("grazed") and not invulnerable:
			b.grazed=true
			brush()
			fxSpark((b.x+px)*.5,(b.y+py)*.5,"#ffffff",2,.7,atan2(-dy,-dx))
			traitGraze(self)
			emit("graze")
		if finished:return
		if d<ward:
			b.dead=true
			turnToStar(b,"#f7dfaa",0,-30)
	var floor_limit:float=height+40.
	for j in bullets.size():
		var b:Dictionary=bullets[j]
		if b.get("dead") or b.age>=b.get("life",14) or b.y>=floor_limit or b.y<=-160 or b.x<=-90 or b.x>=540:continue
		if write!=j:bullets[write]=b
		write+=1
	if write<bullets.size():bullets.resize(write)
	stats.maxBullets=maxi(stats.maxBullets,write)


func updateHazards(v_dt = null):
	var v_p = self.player
	for v_h in self.hazards:
		v_h.age += (v_dt * (0 if ((self.timeStop > 0) and (v_h.get("source") != "timestop")) else 1))
		if (_num(v_h.get("age")) <= _num(v_h.get("warn"))):
			continue
		if (not v_h.get("announced")):
			v_h.announced = true
			self.emit("hazardFire", {"kind": v_h.get("kind"), "style": v_h.get("style")})
			if (v_h.get("kind") == "circle"):
				self.shake((10 if (_num(v_h.get("radius")) > 70) else 5))
				self.fxExplosion(v_h.get("x"), v_h.get("y"), (v_h.get("radius") * 1.5), v_h.get("color"))
				self.fxRing(v_h.get("x"), v_h.get("y"), "#ffffff", (v_h.get("radius") * 1.5), 0.45, 6)
				_invoke(v_h.get("onHit"), [self, v_h])
			else:
				if (v_h.get("kind") == "rect"):
					self.shake(4)
					self.fxSpark((v_h.get("x") + (v_h.get("w") / float(2))), (v_h.get("y") + v_h.get("h")), v_h.get("color"), 8, 1.2)
				else:
					self.shake(4)
		var v_active = (_num(v_h.get("age")) <= (v_h.get("warn") + _fallback(v_h.get("activeDuration"), 0.85)))
		if ((not v_active) or (_num(v_p.get("invincible")) > 0)):
			continue
		if ((v_h.get("kind") == "circle") or (v_h.get("kind") == "targetBlast")):
			if (((not v_h.get("hit")) and (distance(v_h, v_p) < (v_h.get("radius") + v_p.get("radius")))) and self.hitPlayer()):
				v_h.hit = true
		else:
			if (v_h.get("kind") == "rect"):
				if ((((_num(v_p.get("x")) > (v_h.get("x") - v_p.get("radius"))) and (_num(v_p.get("x")) < ((v_h.get("x") + v_h.get("w")) + v_p.get("radius")))) and (_num(v_p.get("y")) > (v_h.get("y") - v_p.get("radius")))) and (_num(v_p.get("y")) < ((v_h.get("y") + v_h.get("h")) + v_p.get("radius")))):
					self.hitPlayer()
			else:
				if (abs(((v_p.get("y") if (v_h.get("axis") == "horizontal") else v_p.get("x")) - v_h.get("x"))) < ((v_h.get("width") / float(2)) + v_p.get("radius"))):
					self.hitPlayer()
		if self.finished:
			return
	retain(self.hazards, unexpired)
	for v_l in self.lasers:
		var v_active = stepLaser(self, v_l, v_dt)
		if (((not v_active) or (_num(v_p.get("invincible")) > 0)) or v_l.get("harmless")):
			continue
		var v_d = pointSegmentDistance(v_p.get("x"), v_p.get("y"), laserSegment(v_l))
		var v_w = laserHitWidth(v_l)
		if (v_w < 2):
			continue
		if (v_d < ((v_w * 0.42) + v_p.get("radius"))):
			self.hitPlayer()
		else:
			var _guard386 = not not ((v_d < (((v_w * 0.42) + v_p.get("radius")) + 18)))
			if _guard386:
				v_l.grazeCd = (_either(v_l.get("grazeCd"), 0) - v_dt)
				_guard386 = not not ((v_l.grazeCd <= 0))
			if _guard386:
				v_l.grazeCd = 0.2
				self.brush()
				self.emit("graze")
		if self.finished:
			return
	var _action387 = func(v_l = null):
		return (_num(v_l.get("age")) < ((v_l.get("warn") + v_l.get("active")) + 0.25))
	retain(self.lasers, _action387)

func updatePickups(v_dt = null):
	var v_p = self.player
	for v_d in self.pickups:
		v_d.age += v_dt
		var v_dist = distance(v_d, v_p)
		var v_magnet = _either(_either((v_dist < max(0, (125 + self.loadout.get("attraction")))), ((not _has(self.artifacts, "chaoscarnival")) and (_num(v_p.get("y")) < (self.height * 0.32)))), (self.phase == "clear"))
		if v_magnet:
			var v_speed = min(1, ((520 * v_dt) / float(max(1, v_dist))))
			v_d.x += ((v_p.get("x") - v_d.get("x")) * v_speed)
			v_d.y += ((v_p.get("y") - v_d.get("y")) * v_speed)
		else:
			v_d.y += (52 * v_dt)
			v_d.x += ((v_d.get("vx") * v_dt) * exp((-v_d.get("age"))))
		if (distance(v_d, v_p) < 24):
			v_d.dead = true
			self.collect(v_d.get("type"))
	var _action388 = func(v_d = null):
		return ((not v_d.get("dead")) and (_num(v_d.get("y")) < (self.height + 20)))
	retain(self.pickups, _action388)
	var v_collected = 0
	for v_s in self.cancels:
		v_s.age += v_dt
		if (_num(v_s.get("age")) < 0.28):
			v_s.x += (v_s.get("vx") * v_dt)
			v_s.y += (v_s.get("vy") * v_dt)
			v_s.vy += (120 * v_dt)
			continue
		var v_dx = (v_p.get("x") - v_s.get("x"))
		var v_dy = (v_p.get("y") - v_s.get("y"))
		var v_d = max(1, _len(v_dx, v_dy))
		var v_speed = (380 + (v_s.get("age") * 900))
		v_s.x += ((v_dx / float(v_d)) * min(v_d, (v_speed * v_dt)))
		v_s.y += ((v_dy / float(v_d)) * min(v_d, (v_speed * v_dt)))
		if (v_d < 18):
			v_s.dead = true
			v_collected += 1
			self.score += ((v_s.get("value") * self.multiplier) * (2 if _has(self.artifacts, "goldcoin") else 1))
	if v_collected:
		var _action389 = func(v_s = null):
			return (not v_s.get("dead"))
		retain(self.cancels, _action389, self.reserve.get("stars"))
		self.emit("starCollect", {"count": v_collected})

func updateFx(v_dt = null):
	var v_fx = self.fx
	var v_drag = pow(0.02, v_dt)
	for v_s in v_fx.get("sparks"):
		v_s.life -= v_dt
		v_s.x += (v_s.get("vx") * v_dt)
		v_s.y += (v_s.get("vy") * v_dt)
		v_s.vx *= v_drag
		v_s.vy *= v_drag
	for v_r in v_fx.get("rings"):
		v_r.life -= v_dt
	for v_d in v_fx.get("debris"):
		v_d.life -= v_dt
		v_d.x += (v_d.get("vx") * v_dt)
		v_d.y += (v_d.get("vy") * v_dt)
		v_d.vy += (420 * v_dt)
		v_d.rot += (v_d.get("spin") * v_dt)
	for v_q in v_fx.get("popups"):
		v_q.life -= v_dt
		v_q.y -= ((22 if v_q.get("big") else 42) * v_dt)
	for v_b in v_fx.get("blasts"):
		v_b.age += v_dt
	for v_g in v_fx.get("ghosts"):
		v_g.life -= v_dt
	for v_b in v_fx.get("beams"):
		v_b.life -= v_dt
	retain(v_fx.get("sparks"), alive, self.reserve.get("sparks"))
	retain(v_fx.get("rings"), alive)
	retain(v_fx.get("debris"), alive, self.reserve.get("debris"))
	retain(v_fx.get("popups"), alive)
	retain(v_fx.get("blasts"), unexpired)
	retain(v_fx.get("ghosts"), alive)
	retain(v_fx.get("beams"), alive)
	for v_q in self.particles:
		v_q.life -= v_dt
		v_q.x += (v_q.get("vx") * v_dt)
		v_q.y += (v_q.get("vy") * v_dt)
		v_q.vx *= 0.97
		v_q.vy *= 0.97
	retain(self.particles, alive, self.reserve.get("particles"))

func collect(v_type = null):
	if (v_type == "power"):
		var _guard390 = not not ((self.power < 5))
		if _guard390:
			self.powerPoints += 1
			_guard390 = not not ((self.powerPoints >= self.powerRequirement))
		if _guard390:
			self.power += 1
			self.powerPoints = 0
			self.emit("powerup", {"power": self.power})
			self.fxRing(self.player.get("x"), self.player.get("y"), self.hero.get("color"), 90, 0.5, 5)
			self.fxPopup(self.player.get("x"), (self.player.get("y") - 50), ("POWER " + _fmt(self.power) + ""), self.hero.get("color"), true)
		else:
			if (self.power >= 5):
				self.score += 250
	if (v_type == "life"):
		self.player.lives = min(self.maxLife, (self.player.get("lives") + 1))
		self.emit("heal")
	if (v_type == "score"):
		self.score += ((50 * self.multiplier) * (2 if _has(self.artifacts, "goldcoin") else 1))
	traitPickup(self)
	self.emit("pickup", {"item": v_type})

