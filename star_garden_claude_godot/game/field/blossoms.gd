extends RefCounted
## Share the GPU program and immutable color ramp between the boot probe
## and the battlefield. Each pool slot has its own velocity controls.
const A=preload("res://ui/art.gd")
static var fade:GradientTexture1D

static func make():
	var item=GPUParticles2D.new()
	item.emitting=false
	item.one_shot=true
	item.name="Blossoms"
	item.texture=A.icon("spark")
	item.material=A._add
	item.amount=17
	item.lifetime=.61
	item.explosiveness=.95
	item.fixed_fps=60
	item.z_index=22
	item.visibility_rect=Rect2(-490,-510,980,1050)
	item.process_material=process_template()
	return item

static func process_template():
	var m=ParticleProcessMaterial.new()
	m.particle_flag_disable_z=true
	m.direction=Vector3(0,-1.,0)
	m.spread=135.
	m.gravity=Vector3(0,460,0)
	m.initial_velocity_min=115.
	m.initial_velocity_max=297.
	m.angular_velocity_min=-230.
	m.angular_velocity_max=360.
	m.scale_min=.032
	m.scale_max=.097
	m.damping_min=1.35
	m.damping_max=2.37
	# Build the twelve parameters directly. Duplicating the entire material
	# walks every property for every emitter while the HUD is opening.
	if not fade:fade=create_ramp()
	m.color_ramp=fade
	return m

static func create_ramp():
	var ramp=GradientTexture1D.new()
	ramp.gradient=Gradient.new()
	ramp.gradient.offsets=PackedFloat32Array([0.,.3,.86,1.])
	ramp.gradient.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,.37),Color(1,1,1,0)])
	return ramp

