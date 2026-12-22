extends "res://dev/range.gd"
## Right side of the historical comparison. Match the original lab's placement.
var still=false
var choice=0
var scene_zone=0

func configure(scene,stage_ix,phase_ix,power_level):
	still=scene=="still"
	choice=phase_ix
	scene_zone=stage_ix
	startStage(stage_ix,0 if scene=="wave" else 2)
	power=power_level
	player.x=225.
	player.targetX=225.
	player.y=height-150.
	player.targetY=height-150.
	if scene!="wave":
		spawnBoss()
		phase="boss"
		boss.x=225.
		boss.y=150.
		boss.cardHp.fill(1.e9)
		if still:
			boss.invuln=0.
			boss.y=maxf(100.,height-530.)
		else:declareCard(phase_ix)
		boss.hp=1.0e9
		boss.maxHp=1.0e9

func bossAttack(dt=null):
	if not still:super.bossAttack(dt)

func prepare(rank_level):
	player.lives=3
	power=rank_level
	finished=false
	if phase in ["clear","quiz","defeat","victory"]:startStage(scene_zone,0)
	if still:player.invincible=maxf(player.invincible,.05)
	elif boss:
		if boss.cardTime+1./60.>=spell.time:
			declareCard(choice)
			boss.maxHp=1.e9
		boss.hp=boss.maxHp
