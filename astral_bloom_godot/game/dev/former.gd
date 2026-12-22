extends "res://dev/classic.gd"
## Adapts the archived battle to the three balance-lab modes, with no campaign access.
var timeStop=0.
var still=false
var choice=0
var zone=0

func configure(scene,stage_ix,phase_ix,power_level):
	still=scene=="still"
	zone=stage_ix
	choice=phase_ix
	startStage(zone,0 if scene=="wave" else 2)
	power=power_level
	kit=heroIndex
	player.x=225.
	player.targetX=225.
	player.y=height-150.
	player.targetY=height-150.
	if scene!="wave":
		spawnBoss()
		self.phase="boss"
		boss.x=225.
		boss.y=150.
		if still:
			boss.invuln=0.
			boss.y=maxf(100.,height-530.)
		boss.hp=1.0e9
		boss.maxHp=1.0e9

func bossAttack(dt=null):
	if not still:super.bossAttack(dt)

func prepare(rank_level):
	# The older shooter did not assign a kind to straight hazards.
	for v in hazards:
		if not v.has("kind"):v.kind="line"
	player.lives=3
	power=rank_level
	finished=false
	if phase in ["clear","quiz","defeat","victory"]:startStage(zone,0)
	if still:player.invincible=maxf(player.invincible,.05)
	elif boss:boss.hp=boss.maxHp*[1.,.6,.3][choice]

func release():
	for group in [lasers,bullets,enemies,shots,particles,effects,pickups,hazards,orbitHits,zones]:
		if group!=null:group.clear()
	boss=null
