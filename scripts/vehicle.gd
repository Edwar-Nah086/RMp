extends RefCounted
## Kinematic chassis in the track's moving tangent frame, not a rigid-body toy.
## The chassis locks to the rail normal, including upside down at the loop.
const MAX_SPEED := 101.0
const BOOST_SPEED := 130.0
const MAX_ENERGY := 100.0
var progress := 0.0
var speed := 0.0
var lane := 0.0
var lateral_speed := 0.0
var energy := MAX_ENERGY
var branch := false
var boosting := false
var drifting := false
var slipstream := false
var falling := 0.0
var fall_lane := 0.0
var recovery_time := 0.0
var impact_cooldown := 0.0
var impact_flash := 0.0
var heat := 0.0
var total_recoveries := 0
var finished := false
var finish_time := 0.0
var ai := false
var color := Color.CYAN
var node: Node3D
var index := 0
var profile: Dictionary = {}
var max_speed := MAX_SPEED
var boost_speed := BOOST_SPEED
var acceleration := 1.0
var handling := 1.0
var efficiency := 1.0
var shortcut_count := 0

func configure(data: Dictionary) -> void:
	profile=data
	color=data.color
	max_speed=data.max;boost_speed=data.boost
	acceleration=data.accel;handling=data.handling;efficiency=data.efficiency

func reset(s: float, x: float) -> void:
	progress=s; lane=x; speed=0; lateral_speed=0; energy=MAX_ENERGY
	branch=false; boosting=false; drifting=false; slipstream=false; falling=0
	recovery_time=0; impact_cooldown=0; impact_flash=0; heat=0
	total_recoveries=0; finished=false; finish_time=0;shortcut_count=0

func step(track, dt: float, throttle: float, brake: float, steer: float, want_boost: bool, want_drift: bool, wake: bool) -> void:
	if finished:
		speed=move_toward(speed,30.0,dt*24.0)
		progress=track.advance(progress,speed*dt,branch)
		return
	impact_cooldown=maxf(0,impact_cooldown-dt)
	impact_flash=maxf(0,impact_flash-dt*2.5)
	recovery_time=maxf(0,recovery_time-dt)
	if falling > 0:
		falling -= dt
		progress=track.advance(progress,speed*dt*0.25,branch)
		if falling <= 0:
			falling=0; lane=0; lateral_speed=0; speed=42; recovery_time=1.2;branch=false
			energy=maxf(25,energy-12)
		return
	var s: float = track.wrap_distance(progress)
	var f: Dictionary = track.sample(progress,branch)
	slipstream=wake and speed>25.0
	boosting=want_boost and energy>0.5 and speed>12.0 and recovery_time<0.2
	drifting=want_drift and absf(steer)>0.18 and speed>27
	# Grade influences acceleration. Magnetic traction preserves adhesion even at 0 km/h.
	var slope: float = f.forward.y
	var accel := 32.0*acceleration*throttle - 47.0*brake - speed*0.075 - 9.8*slope
	if throttle<0.1 and not boosting: accel -= 10.0
	if slipstream: accel += 7.5
	if boosting:
		accel += 39.0; energy=maxf(0,energy-dt*25.0/efficiency)
	else:
		energy=minf(MAX_ENERGY,energy+dt*(8.0 if slipstream else 3.6)*efficiency)
	if drifting:
		accel-=6.2; energy=minf(MAX_ENERGY,energy+dt*7.0)
	var boosted_zone: bool = track.is_zone(s,"boost") and absf(lane)<4.0
	if branch and track.branch_weight(s)>0.5 and absf(lane)<2.7:
		boosted_zone=true
	if boosted_zone:
		accel+=26.0; energy=minf(MAX_ENERGY,energy+dt*17.0)
	var speed_cap := boost_speed if boosting else (max_speed+13.0 if slipstream or boosted_zone else max_speed)
	speed=clampf(speed+accel*dt,0.0,maxf(speed_cap,speed-dt*19.0))
	# Steering has inertia and becomes looser during drifts. Curves push outward.
	var ahead: Dictionary = track.sample(progress+12.0,branch)
	var curvature: float = ahead.forward.dot(f.right)
	var side_force := steer * handling * (24.5 if drifting else 18.5) * clampf(speed/35.0,0.25,1.0)
	side_force -= curvature*speed*0.105/handling
	lateral_speed=move_toward(lateral_speed,side_force,dt*(39.0 if drifting else 56.0))
	if absf(steer)<0.05:
		lateral_speed=move_toward(lateral_speed,0.0,dt*24.0)
	lane+=lateral_speed*dt
	# Choose the signed entrance lane. Project onto the real branch, rather
	# than teleporting ahead in canonical race distance at the fork.
	if not branch and s>=track.branch_start and s<track.branch_start+65 and lane*track.branch_side>3.5 and steer*track.branch_side>0.15:
		var entry:Dictionary=track.branch_entry(progress,lane)
		progress=entry.progress;lane=entry.lane;branch=true
		s=track.wrap_distance(progress)
	if branch and not track.is_zone(s,"fork"):
		branch=false
	var width: float = track.width_at(s,branch)
	if absf(lane)>width*0.5+1.2:
		if ai:
			lane=clampf(lane,-width*0.38,width*0.38); lateral_speed*=0.3
		else:
			fall_lane=lane; falling=0.75; total_recoveries+=1
			boosting=false; drifting=false
	var old_s:float=track.wrap_distance(progress)
	progress=track.advance(progress,speed*dt,branch)
	if branch and old_s<track.branch_end and track.wrap_distance(progress)>=track.branch_end:
		branch=false;shortcut_count+=1
	heat=move_toward(heat,1.0 if boosting else 0.45 if drifting else 0.0,dt*2.2)

func obstacle_hit() -> void:
	if impact_cooldown>0 or falling>0 or finished: return
	speed*=0.62
	energy=maxf(0,energy-15.0)
	impact_cooldown=1.4
	impact_flash=1.0
	lateral_speed *= -0.45

func pose(track) -> Transform3D:
	var f: Dictionary = track.sample(progress,branch)
	var origin: Vector3 = f.position+f.right*lane+f.up*(0.77+track.jump_height(progress))
	if falling>0:
		origin=f.position+f.right*(fall_lane+signf(fall_lane)*(0.75-falling)*15.0)+f.up*(0.77-pow(0.75-falling,2.0)*42.0)
	var basis := Basis(f.right,f.up,-f.forward).orthonormalized()
	basis=basis.rotated(f.up,-clampf(lateral_speed*0.022,-0.32,0.32))
	if drifting:
		basis=basis.rotated(f.up,-clampf(lateral_speed*0.035,-0.5,0.5))
	return Transform3D(basis,origin)
