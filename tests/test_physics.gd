extends SceneTree
## Automated deterministic tests for track frames and vehicle state transitions.
const Track=preload("res://scripts/track.gd")
const Vehicle=preload("res://scripts/vehicle.gd")
const Catalog=preload("res://scripts/catalog.gd")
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
	# Three independent courses, real reduction in metres and six distinct profiles.
	var lengths: Array[float]=[]
	for id in range(Catalog.COURSES.size()):
		var course=Track.new();course.build(id)
		lengths.append(course.length)
		check(course.points[0].distance_to(course.points[-1])<0.1 and course.ups[0].dot(course.ups[-1])>0.99,"course %d continuous seam" % id)
		check(course.sample(lerpf(course.markers.loop_in,course.markers.loop_out,0.5)).up.dot(Vector3.UP)<-0.6,"course %d magnetic inversion" % id)
		check(course.shortcut_saving()>60 and course.branch_ratio>1.10,"course %d physically shorter route" % id)
		check(course.sample(course.branch_start,true).position.distance_to(course.sample(course.branch_start).position)<0.1 and course.sample(course.branch_end,true).position.distance_to(course.sample(course.branch_end).position)<0.1,"course %d fork and merge continuity" % id)
		check(course.advance(course.branch_start,100,true)>course.branch_start+100,"course %d distance advantage" % id)
		check(absf(course.advance(course.branch_start,course.branch_length+10,true)-(course.branch_end+10))<0.05,"course %d correct merge overrun" % id)
		var p:=Vehicle.new()
		p.reset(course.branch_start+10,course.branch_side*5);p.speed=70
		p.step(course,1.0/60,1,0,course.branch_side,false,false,false)
		check(p.branch,"course %d correct signed fork" % id)
		p.progress=course.branch_end-0.3;p.lane=0;p.speed=65
		p.step(course,1.0/60,1,0,0,false,false,false)
		check(p.shortcut_count==1 and not p.branch,"course %d completed shortcut credited once" % id)
	check(lengths[0]!=lengths[1] and lengths[1]!=lengths[2],"unique course lengths")
	var brands: Array[String]=[]
	var caps: Array[float]=[]
	for c in Catalog.CARS:
		var spec:=Vehicle.new();spec.configure(c);spec.reset(0,0)
		brands.append(c.brand);caps.append(spec.boost_speed)
		check(spec.profile.name==c.name and spec.max_speed==c.max and spec.acceleration==c.accel and spec.handling==c.handling and spec.efficiency==c.efficiency,"profile "+c.name+" applied to physics")
	check(brands.size()==6 and caps.max()>caps.min(),"six reference marques and variations")
	print("RESULT: ",checks-errors,"/",checks," checks passed")
	quit(0 if errors==0 else 1)
