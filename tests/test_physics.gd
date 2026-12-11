extends SceneTree
## Automated deterministic tests for track frames and vehicle state transitions.
const Track=preload("res://scripts/track.gd")
const Vehicle=preload("res://scripts/vehicle.gd")
var checks:=0
var errors:=0
var track=Track.new()

func check(value: bool, name_id: String) -> void:
	checks+=1
	if value: print("PASS ",name_id)
	else: errors+=1;push_error("FAIL "+name_id)

func _initialize() -> void:
	track.build()
	check(track.length>3500 and track.length<4500,"closed 3.8 km course")
	check(track.points[0].distance_to(track.points[-1])<0.1,"geometry seam")
	check(track.ups[0].dot(track.ups[-1])>0.99,"frame seam")
	var orthogonal:=true
	for s in range(0,int(track.length),13):
		var f:Dictionary=track.sample(s)
		orthogonal=orthogonal and absf(f.forward.dot(f.up))<0.002 and absf(f.right.dot(f.up))<0.002 and absf(f.right.length()-1)<0.002
	check(orthogonal,"orthogonal track frames all around")
	var mid: float=lerpf(track.markers.loop_in,track.markers.loop_out,0.5)
	check(track.sample(mid).up.dot(Vector3.UP)<-0.6,"upside-down magnetic loop")
	check(track.sample(mid).position.y>220,"loop height")
	var fork_mid:float=(track.branch_start+track.branch_end)*0.5
	var branch:Dictionary=track.sample(fork_mid,true)
	check(branch.position.distance_to(track.sample(fork_mid).position)>40,"physical branch offset")
	check(track.sample(track.branch_start-0.01,true).position.distance_to(track.sample(track.branch_start-0.01).position)<0.001,"branch joins main road")
	check(track.is_zone(track.markers.boost_a+50,"boost"),"boost gate zone")
	check(track.is_zone(track.markers.glass,"glass"),"transparent span")
	check(track.is_zone(track.markers.loop_out+50,"tunnel"),"tunnel zone")
	var gap:Vector2=track.zones["jump"][0]
	check(gap.y-gap.x==40 and track.jump_height((gap.x+gap.y)*0.5)>3.0,"assisted jump module")
	check(absf(track.jump_height(gap.x))<0.001 and track.jump_height(gap.y)<0.001,"jump joins track")
	var v=Vehicle.new()
	v.reset(0,0)
	for i in range(360):v.step(track,1.0/60.0,1,0,0,false,false,false)
	check(v.speed>90 and v.progress>250,"acceleration and motion")
	var speed_before:float=v.speed
	var battery_before:float=v.energy
	for i in range(48):v.step(track,1.0/60.0,1,0,0,true,false,false)
	check(v.speed>speed_before and v.energy<battery_before and v.boosting,"turbo draws energy and accelerates")
	v.reset(500,0);v.speed=65;v.energy=40
	var no_wake=Vehicle.new();no_wake.reset(500,0);no_wake.speed=65;no_wake.energy=40
	for i in range(60):
		v.step(track,1.0/60,1,0,0,false,false,true)
		no_wake.step(track,1.0/60,1,0,0,false,false,false)
	check(v.speed>no_wake.speed and v.energy>no_wake.energy and v.slipstream,"slipstream speed and recharge")
	v.reset(10,0);v.speed=60;v.energy=50
	for i in range(12):v.step(track,1.0/60,1,0,0.75,false,true,false)
	check(v.drifting and v.lateral_speed>1 and v.energy>50,"drift inertia and energy")
	v.reset(0,16);v.speed=70
	v.step(track,1.0/60,1,0,0,false,false,false)
	check(v.falling>0 and v.total_recoveries==1,"off-track fall")
	for i in range(48):v.step(track,1.0/60,0,0,0,false,false,false)
	check(v.falling==0 and absf(v.lane)<0.5 and v.speed>30 and v.recovery_time>0,"fast return to track")
	v.reset(1000,0);v.speed=80;v.energy=80
	v.obstacle_hit()
	check(v.speed<55 and v.energy==65 and v.impact_cooldown>0,"obstacle impact penalty")
	var impact_speed:float=v.speed
	v.obstacle_hit()
	check(v.speed==impact_speed,"collision cooldown")
	v.reset(track.branch_start+10,5);v.speed=50
	v.step(track,1.0/60,1,0,1,false,false,false)
	check(v.branch,"branch selection via steering")
	v.progress=track.branch_end+2
	v.step(track,1.0/60,1,0,0,false,false,false)
	check(not v.branch,"branch merge")
	v.reset(mid,0);v.speed=45
	var pose:Transform3D=v.pose(track)
	check(pose.basis.y.dot(track.sample(mid).up)>0.95,"vehicle adheres to inverted track")
	v.reset(20,0);v.speed=60
	for i in range(120):v.step(track,1.0/60,0,1,0,false,false,false)
	check(v.speed<2,"braking")
	print("RESULT: ",checks-errors,"/",checks," checks passed")
	quit(0 if errors==0 else 1)
