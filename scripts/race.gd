extends Node3D
## Game coordinator. Simulation is fixed-step (60 Hz); presentation is independent.
const Track = preload("res://scripts/track.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const World = preload("res://scripts/world.gd")
const Hud = preload("res://scripts/hud.gd")
const RaceAudio = preload("res://scripts/audio.gd")
const Catalog=preload("res://scripts/catalog.gd")
const LAPS := 3
const COLORS := [Color(0.14,0.84,0.95),Color(1,0.22,0.52),Color(0.94,0.57,0.10),Color(0.68,0.35,1),Color(0.22,0.95,0.44),Color(0.24,0.45,1)]
var track=Track.new()
var courses: Array=[]
var selected_car:=2
var selected_course:=0
var garage_profiles: Array=Catalog.CARS.duplicate(true)
var course_profiles: Array=Catalog.COURSES.duplicate(true)
var world: Node3D
var cars: Array = []
var player
var camera: Camera3D
var hud: Control
var audio: Node
var post: ShaderMaterial
var state := "menu"
var before_pause := "race"
var elapsed := 0.0
var clock := 0.0
var countdown := 3.0
var go_flash := 0.0
var finish_rank := 0
var fx_enabled := true
var turn_load := 0.0
var test_mode := false
var capture_path := ""
var capture_count := 0
var garage_view:SubViewport
var garage_camera:Camera3D
var garage_model:Node3D

func _ready() -> void:
	test_mode="--self-test" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):capture_path=arg.substr(10)
	for i in range(course_profiles.size()):
		var t=Track.new();t.build(i);courses.append(t)
	track=courses[0]
	_load_course(0,false)
	camera=Camera3D.new();camera.name="ChaseCamera";camera.near=0.18;camera.far=3400;camera.fov=75
	add_child(camera);camera.current=true
	_setup_showroom()
	var effects:=CanvasLayer.new();effects.layer=1;add_child(effects)
	var screen:=ColorRect.new();screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	post=ShaderMaterial.new();post.shader=preload("res://scripts/post.gdshader");screen.material=post
	effects.add_child(screen)
	var overlay:=CanvasLayer.new();overlay.layer=2;add_child(overlay)
	hud=Hud.new();overlay.add_child(hud);hud.setup(self,track)
	audio=RaceAudio.new();add_child(audio);audio.setup(DisplayServer.get_name()!="headless" and capture_path.is_empty())
	reset_grid()
	state="menu"
	if test_mode:call_deferred("_self_test")
	elif not capture_path.is_empty():call_deferred("_capture")

func _load_course(id: int, reset := true) -> void:
	if is_instance_valid(world):
		world.free()
	cars.clear()
	track=courses[id]
	world=World.new();world.name="RacingWorld";add_child(world);world.build(track)
	for i in range(garage_profiles.size()):
		var car=Vehicle.new()
		var idx: int=(selected_car+i)%garage_profiles.size()
		car.configure(garage_profiles[idx]);car.ai=i!=0;car.index=i
		car.node=world.car(car.color,int(car.profile.shape));world.add_child(car.node)
		cars.append(car)
	player=cars[0]
	if is_instance_valid(hud):hud.setup(self,track)
	if reset:reset_grid()

func _setup_showroom() -> void:
	garage_view=SubViewport.new()
	garage_view.size=Vector2i(650,206)
	garage_view.own_world_3d=true
	garage_view.transparent_bg=false
	garage_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(garage_view)
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR;e.background_color=Color(0.025,0.055,0.10)
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color(0.60,0.76,1);e.ambient_light_energy=1.0
	env.environment=e;garage_view.add_child(env)
	for config in [[Vector3(-48,-40,0),Color(0.65,0.87,1),2.5],[Vector3(-35,140,0),Color(1,0.35,0.55),1.5]]:
		var lamp:=DirectionalLight3D.new();lamp.rotation_degrees=config[0];lamp.light_color=config[1];lamp.light_energy=config[2];garage_view.add_child(lamp)
	var stage:=Node3D.new();garage_view.add_child(stage)
	var disc:=CylinderMesh.new();disc.top_radius=3.5;disc.bottom_radius=3.5;disc.height=0.17;disc.radial_segments=48
	var base:=MeshInstance3D.new();base.mesh=disc;base.position.y=-0.52;base.material_override=world.material(Color(0.065,0.105,0.16),0.12,0.45);stage.add_child(base)
	var rim:=TorusMesh.new();rim.inner_radius=3.29;rim.outer_radius=3.43
	var line:=MeshInstance3D.new();line.mesh=rim;line.position.y=-0.39;line.material_override=world.neon(Color(0.10,0.80,0.95));stage.add_child(line)
	garage_camera=Camera3D.new();garage_camera.fov=34;garage_camera.near=0.1;garage_camera.far=100
	garage_view.add_child(garage_camera);garage_camera.current=true
	_refresh_showroom()

func _refresh_showroom() -> void:
	if not is_instance_valid(garage_view):return
	if is_instance_valid(garage_model):garage_model.free()
	var profile:Dictionary=garage_profiles[selected_car]
	garage_model=world.car(profile.color,profile.shape)
	garage_view.add_child(garage_model)
	garage_model.get_node("Thrusters").visible=false
	garage_camera.position=Vector3(6.3,3.7,7.9)
	garage_camera.look_at(Vector3(0,0,0),Vector3.UP)

func select_car(index: int) -> void:
	selected_car=posmod(index,garage_profiles.size())
	if player==null:return
	var old_node:Node3D=player.node
	player.configure(garage_profiles[selected_car])
	player.node=world.car(player.color,int(player.profile.shape));world.add_child(player.node)
	world.paint_car(player,0.0)
	if is_instance_valid(old_node):old_node.free()
	_refresh_showroom()

func open_garage() -> void:
	state="garage"
	garage_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for car in cars:
		car.node.visible=car==player
	_update_camera(1.0,true)

func open_courses() -> void:
	garage_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	state="courses"

func start_selected() -> void:
	_load_course(selected_course)
	start_race()

func accept() -> void:
	match state:
		"menu":open_garage()
		"garage":open_courses()
		"courses":start_selected()
		"finish":start_race()
		"paused":state=before_pause

func change_selection(delta: int) -> void:
	if state=="garage":select_car(selected_car+delta)
	elif state=="courses":selected_course=posmod(selected_course+delta,course_profiles.size())

func back() -> void:
	match state:
		"menu":_quit_clean(0)
		"garage":menu()
		"courses":open_garage()
		"paused","finish":menu()
		_:before_pause=state;state="paused"

func reset_grid() -> void:
	# A two-column starting grid, all pilots start behind or near the line.
	for i in range(cars.size()):
		var lane := -4.2 if i%2==0 else 4.2
		cars[i].reset(-20.0+i*5.6,lane)
		cars[i].node.visible=true
		world.paint_car(cars[i],0.0)
	player.lane=0.0
	world.paint_car(player,0.0)
	elapsed=0;countdown=3.4;go_flash=0;finish_rank=0;turn_load=0
	world.update_obstacles(0)
	_update_camera(1.0,true)

func start_race() -> void:
	reset_grid();state="countdown"

func menu() -> void:
	garage_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	reset_grid();state="menu"

func rank() -> int:
	if finish_rank>0:return finish_rank
	var order:=1
	for car in cars:
		if car!=player and (car.finished or car.progress>player.progress+0.001):order+=1
	return order

func lap() -> int:
	return clampi(floori(maxf(0,player.progress)/track.length)+1,1,LAPS)

func time_string(seconds: float) -> String:
	var cent:=maxi(0,int(seconds*100))
	return "%02d:%02d.%02d" % [cent/6000,(cent/100)%60,cent%100]

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ENTER:accept()
		elif event.keycode==KEY_R and state in ["race","countdown","paused","finish"]:start_race()
		elif state in ["garage","courses"] and event.keycode in [KEY_LEFT,KEY_A,KEY_UP,KEY_W]:change_selection(-1)
		elif state in ["garage","courses"] and event.keycode in [KEY_RIGHT,KEY_D,KEY_DOWN,KEY_S]:change_selection(1)
		elif event.keycode==KEY_P:
			if state in ["race","countdown"]:
				before_pause=state;state="paused"
			elif state=="paused":state=before_pause
		elif event.keycode==KEY_ESCAPE:back()
		elif event.keycode==KEY_M:audio.toggle()
		elif event.keycode==KEY_O:fx_enabled=not fx_enabled
		elif event.keycode==KEY_F11:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if state in ["garage","courses"]:
			for i in range(hud.selection_rects.size()):
				if hud.selection_rects[i].has_point(event.position):
					if state=="garage":select_car(i)
					else:selected_course=i
					return
			if hud.select_next_rect.has_point(event.position):accept()
			elif hud.back_rect.has_point(event.position):back()
		elif state in ["menu","paused","finish"] and hud.primary_rect.has_point(event.position):
			accept()
	if event is InputEventJoypadButton and event.pressed:
		if state in ["garage","courses"] and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP]:change_selection(-1)
		elif state in ["garage","courses"] and event.button_index in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]:change_selection(1)
		elif state in ["menu","garage","courses","paused","finish"] and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_START]:accept()
		elif state in ["garage","courses","paused","finish"] and event.button_index==JOY_BUTTON_B:back()
		elif event.button_index==JOY_BUTTON_START and state in ["race","countdown"]:
			before_pause=state;state="paused"

func _controls() -> Dictionary:
	var throttle:=1.0 if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) else 0.0
	var brake:=1.0 if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) else 0.0
	var steer:=float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var boost:=Input.is_physical_key_pressed(KEY_SPACE)
	var drift:=Input.is_physical_key_pressed(KEY_SHIFT)
	var joysticks:=Input.get_connected_joypads()
	if not joysticks.is_empty():
		var id:=joysticks[0]
		var axis:=Input.get_joy_axis(id,JOY_AXIS_LEFT_X)
		if absf(axis)>0.12:steer=axis
		throttle=maxf(throttle,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT))
		brake=maxf(brake,Input.get_joy_axis(id,JOY_AXIS_TRIGGER_LEFT))
		boost=boost or Input.is_joy_button_pressed(id,JOY_BUTTON_A)
		drift=drift or Input.is_joy_button_pressed(id,JOY_BUTTON_X)
	return {"throttle":throttle,"brake":brake,"steer":steer,"boost":boost,"drift":drift}

func _wake(car) -> bool:
	for rival in cars:
		if rival==car or rival.falling>0 or rival.branch!=car.branch:continue
		var gap:float=rival.progress-car.progress
		if gap>9.0 and gap<75.0 and absf(car.lane-rival.lane)<3.7:return true
	return false

func _ai_controls(car) -> Dictionary:
	var s:float=track.wrap_distance(car.progress)
	var target:=sin(s*0.0037+car.index*1.65)*3.0
	# Overtaking and collision avoidance: choose a safe lane in advance of hazards.
	for o in world.obstacle_specs:
		var gap:float=track.wrap_distance(float(o.s)-s)
		if bool(o.branch)==car.branch and gap<90 and absf(target-float(o.lane))<4.5:target=-6.5 if float(o.lane)>0 else 6.5
	for other in cars:
		if other==car or other.branch!=car.branch:continue
		if other.progress-car.progress>0 and other.progress-car.progress<24.0 and absf(other.lane-target)<2.8:
			target=clampf(target+(4.5 if target<=other.lane else -4.5),-7.0,7.0)
	if car.index%2==0 and s>=track.branch_start-38 and s<track.branch_start+30 and not car.branch:target=6.7*track.branch_side
	if car.branch:target=clampf(target,-3.0,3.0)
	var f:Dictionary=track.sample(s,car.branch)
	var ahead:Dictionary=track.sample(s+16.0,car.branch)
	var turn:float=absf(ahead.forward.dot(f.right))
	var desired: float=car.max_speed-8.5+car.index*0.9-turn*29.0
	var throttle:=clampf((desired-car.speed)*0.09+0.3,0.12,1.0)
	var boost:bool=car.energy>18 and car.speed>53 and (sin(elapsed*0.29+car.index*1.9)>0.64 or _wake(car))
	return {"throttle":throttle,"brake":0.0,"steer":clampf((target-car.lane)*0.22-car.lateral_speed*0.035,-1,1),"boost":boost,"drift":turn>0.13}

func _simulate(dt: float, input_state: Dictionary) -> void:
	elapsed+=dt
	world.update_obstacles(elapsed)
	for car in cars:
		var c:Dictionary=_ai_controls(car) if car.ai else input_state
		car.step(track,dt,c.throttle,c.brake,c.steer,c.boost,c.drift,_wake(car))
		for o in world.obstacle_specs:
			var ds:float=track.wrap_distance(car.progress-float(o.s)+track.length*0.5)-track.length*0.5
			if bool(o.branch)==car.branch and absf(ds)<4.5 and absf(car.lane-float(o.lane))<2.9:car.obstacle_hit()
		if not car.finished and car.progress>=track.length*LAPS:
			car.finished=true;car.finish_time=elapsed
			if car==player:
				finish_rank=rank();state="finish"
		world.paint_car(car,elapsed)
	# Cars avoid overlap with a gentle side deflection without changing route progress.
	for i in range(cars.size()):
		for j in range(i+1,cars.size()):
			var a=cars[i];var b=cars[j]
			if a.branch==b.branch and absf(a.progress-b.progress)<3.0 and absf(a.lane-b.lane)<2.5:
				var shift := 0.18 if a.lane>b.lane else -0.18
				a.lane+=shift;b.lane-=shift

func _physics_process(dt: float) -> void:
	if test_mode or not capture_path.is_empty():return
	clock+=dt
	if state=="countdown":
		countdown-=dt
		if countdown<=0:
			state="race";go_flash=1.0
	elif state=="race":
		_simulate(dt,_controls())
		go_flash=maxf(0,go_flash-dt*0.9)
	elif state in ["menu","garage","courses"]:
		# Camera slowly floats behind a visible grid; no hidden race progression.
		world.update_obstacles(clock)
	_update_camera(dt)

func _process(dt: float) -> void:
	if player==null or not is_instance_valid(player.node) or not is_instance_valid(audio):return
	if state=="garage" and is_instance_valid(garage_model):
		garage_model.rotation.y+=dt*0.38
	turn_load=absf(track.sample(player.progress+18,player.branch).forward.dot(track.sample(player.progress,player.branch).right))
	post.set_shader_parameter("speed_amount",clampf(player.speed/130.0,0,1))
	post.set_shader_parameter("boost_amount",player.heat)
	post.set_shader_parameter("impact",player.impact_flash)
	post.set_shader_parameter("enabled",1.0 if fx_enabled else 0.0)
	audio.update_sound(player,turn_load,dt,state=="race")
	hud.queue_redraw()

func _update_camera(dt: float, snap := false) -> void:
	var f:Dictionary=track.sample(player.progress,player.branch)
	var pos:Vector3=player.node.position
	if state=="garage":
		# Actual 3D selected chassis, shown from the side ahead of the menu.
		var theta:=0.77+sin(clock*0.4)*0.32
		var eye:Vector3=pos+f.right*cos(theta)*8.0+f.forward*sin(theta)*8.0+f.up*3.2
		camera.transform=Transform3D(Basis.looking_at((pos+f.up*0.2-eye).normalized(),f.up),eye)
		camera.fov=42.0
		return
	var speed_ratio: float=player.speed/130.0
	var offset:=10.2+speed_ratio*2.2
	var desired:Vector3=pos-f.forward*offset+f.up*(4.8+speed_ratio*0.6)
	var target:Vector3=pos+f.forward*(15.0+speed_ratio*11.0)+f.up*1.2
	# Up follows the same transported frame as the road, so inversion remains readable.
	var goal:=Transform3D(Basis.looking_at((target-desired).normalized(),f.up),desired)
	if snap or state in ["menu","courses"]:camera.transform=goal
	else:
		var alpha:=1.0-exp(-dt*10.0)
		camera.position=camera.position.lerp(goal.origin,alpha)
		camera.basis=Basis(camera.basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(),alpha))
	camera.fov=lerpf(camera.fov,75.0+speed_ratio*8.0+player.heat*8.0,1.0-exp(-dt*4.0))

func _self_test() -> void:
	# Verify catalog selection, all course mechanics, and full three-lap races.
	open_garage()
	for i in range(garage_profiles.size()):
		select_car(i)
		if player.profile.name!=garage_profiles[i].name or player.max_speed!=garage_profiles[i].max:
			push_error("Vehicle selection failed");_quit_clean(1);return
	for id in range(courses.size()):
		selected_car=id*2;selected_course=id
		start_selected();state="race"
		var peak:=0.0
		var saw_loop:=false
		var saw_branch:=false
		for i in range(23500):
			var s:float=track.wrap_distance(player.progress)
			var target_lane:float=5.6*track.branch_side if s>track.branch_start-65 and s<track.branch_start+60 and not player.branch else 0.0
			var steer:=clampf((target_lane-player.lane)*0.24-player.lateral_speed*0.04,-1,1)
			var c={"throttle":1.0,"brake":0.0,"steer":steer,"boost":player.energy>28 and player.speed>72,"drift":false}
			_simulate(1.0/60.0,c)
			peak=maxf(peak,player.speed)
			saw_loop=saw_loop or track.is_zone(player.progress,"loop")
			saw_branch=saw_branch or player.branch
			if state=="finish":break
		_update_camera(1.0,true)
		audio.update_sound(player,turn_load,0.3,true)
		if state!="finish" or lap()!=LAPS or peak<100 or cars.size()!=6 or not saw_loop or not saw_branch or player.shortcut_count==0 or not is_instance_valid(audio.base.stream):
			push_error("RMP full race failed: "+track.title+" state="+state+" branch="+str(saw_branch)+" count="+str(player.shortcut_count));_quit_clean(1);return
		print("PASS RMp full race | ",track.title," | ",roundi(track.length)," m | ",LAPS," laps | peak ",roundi(peak*3.6)," km/h | shortcuts ",player.shortcut_count," | ",time_string(elapsed))
	_quit_clean(0)

func _save_capture(file: String) -> void:
	hud.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join(file))

func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(capture_path)
	await _save_capture("RMp-Menu.png")
	open_garage();select_car(0);_update_camera(1,true)
	await _save_capture("RMp-Garaje.png")
	open_courses();selected_course=1
	await _save_capture("RMp-Circuitos.png")
	for id in range(courses.size()):
		selected_course=id;selected_car=id*2;start_selected();state="race"
		player.progress=150;player.speed=105;player.energy=74;player.heat=0.74;player.boosting=true
		for car in cars:
			if car!=player:car.progress=player.progress+12+car.index*15;car.lane=sin(car.index*2.0)*6
			world.paint_car(car,0.0)
		_update_camera(1,true)
		await _save_capture(["RMp-Carrera.png","RMp-Puerto.png","RMp-Nebula.png"][id])
		if id==0:
			player.progress=lerpf(track.markers.loop_in,track.markers.loop_out,0.40)
			for car in cars:
				if car!=player:car.progress=player.progress+12+car.index*9
				world.paint_car(car,0.0)
			_update_camera(1,true)
			await _save_capture("RMp-Loop.png")
		if id==1:
			player.progress=lerpf(track.branch_start,track.branch_end,0.35);player.branch=true;player.lane=0.0
			for car in cars:
				if car!=player:car.progress=player.progress+12+car.index*9
				world.paint_car(car,0.0)
			_update_camera(1,true)
			await _save_capture("RMp-Atajo.png")
	print("PASS RMp GPU captures");_quit_clean(0)

func _quit_clean(code: int) -> void:
	audio.shutdown()
	# Give the audio server time to retire the OGG decoder references.
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(code)
