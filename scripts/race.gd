extends Node3D
## Game coordinator. Simulation is fixed-step (60 Hz); presentation is independent.
const Track = preload("res://scripts/track.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const World = preload("res://scripts/world.gd")
const Hud = preload("res://scripts/hud.gd")
const RaceAudio = preload("res://scripts/audio.gd")
const LAPS := 3
const COLORS := [Color(0.14,0.84,0.95),Color(1,0.22,0.52),Color(0.94,0.57,0.10),Color(0.68,0.35,1),Color(0.22,0.95,0.44),Color(0.24,0.45,1)]
var track=Track.new()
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

func _ready() -> void:
	test_mode="--self-test" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):capture_path=arg.substr(10)
	track.build()
	world=World.new();world.name="District09";add_child(world);world.build(track)
	for i in range(COLORS.size()):
		var car=Vehicle.new();car.color=COLORS[i];car.ai=i!=0;car.index=i
		car.node=world.car(car.color);world.add_child(car.node)
		cars.append(car)
	player=cars[0]
	camera=Camera3D.new();camera.name="ChaseCamera";camera.near=0.18;camera.far=3400;camera.fov=81
	add_child(camera);camera.current=true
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

func reset_grid() -> void:
	# A two-column starting grid, all pilots start behind or near the line.
	for i in range(cars.size()):
		var lane := -4.2 if i%2==0 else 4.2
		cars[i].reset(-20.0+i*5.6,lane)
		world.paint_car(cars[i],0.0)
	player.lane=0.0
	world.paint_car(player,0.0)
	elapsed=0;countdown=3.4;go_flash=0;finish_rank=0;turn_load=0
	world.update_obstacles(0)
	_update_camera(1.0,true)

func start_race() -> void:
	reset_grid();state="countdown"

func menu() -> void:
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
		if event.keycode==KEY_ENTER:
			if state in ["menu","finish"]:start_race()
			elif state=="paused":state=before_pause
		elif event.keycode==KEY_R:start_race()
		elif event.keycode==KEY_P:
			if state in ["race","countdown"]:
				before_pause=state;state="paused"
			elif state=="paused":state=before_pause
		elif event.keycode==KEY_ESCAPE:
			if state=="menu":_quit_clean(0)
			elif state in ["paused","finish"]:menu()
			else:before_pause=state;state="paused"
		elif event.keycode==KEY_M:audio.toggle()
		elif event.keycode==KEY_O:fx_enabled=not fx_enabled
		elif event.keycode==KEY_F11:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and state in ["menu","paused","finish"]:
		if hud.primary_rect.has_point(event.position):
			if state=="paused":state=before_pause
			else:start_race()
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index==JOY_BUTTON_START:
			if state in ["menu","finish"]:start_race()
			elif state=="paused":state=before_pause
			else:before_pause=state;state="paused"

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
		if gap<90 and absf(target-float(o.lane))<4.5:target=-6.5 if float(o.lane)>0 else 6.5
	for other in cars:
		if other==car or other.branch!=car.branch:continue
		if other.progress-car.progress>0 and other.progress-car.progress<24.0 and absf(other.lane-target)<2.8:
			target=clampf(target+(4.5 if target<=other.lane else -4.5),-7.0,7.0)
	if car.index%2==0 and s>=track.branch_start-38 and s<track.branch_start+30 and not car.branch:target=6.7
	if car.branch:target=clampf(target,-4.0,4.0)
	var f:Dictionary=track.sample(s,car.branch)
	var ahead:Dictionary=track.sample(s+16.0,car.branch)
	var turn:float=absf(ahead.forward.dot(f.right))
	var desired: float=92.0+car.index*1.5-turn*29.0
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
			if not car.branch and absf(ds)<4.5 and absf(car.lane-float(o.lane))<2.9:car.obstacle_hit()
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
	elif state=="menu":
		# Camera slowly floats behind a visible grid; no hidden race progression.
		world.update_obstacles(clock)
	_update_camera(dt)

func _process(dt: float) -> void:
	if player==null or not is_instance_valid(player.node):return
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
	var speed_ratio: float=player.speed/130.0
	var offset:=14.8+speed_ratio*4.5
	var desired:Vector3=pos-f.forward*offset+f.up*(6.2+speed_ratio*0.9)
	var target:Vector3=pos+f.forward*(17.0+speed_ratio*13.0)+f.up*1.7
	# Up follows the same transported frame as the road, so inversion remains readable.
	var goal:=Transform3D(Basis.looking_at((target-desired).normalized(),f.up),desired)
	if snap or state=="menu":camera.transform=goal
	else:
		var alpha:=1.0-exp(-dt*10.0)
		camera.position=camera.position.lerp(goal.origin,alpha)
		camera.basis=Basis(camera.basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(),alpha))
	camera.fov=lerpf(camera.fov,81.0+speed_ratio*11.0+player.heat*11.0,1.0-exp(-dt*4.0))

func _self_test() -> void:
	# Exercise the actual scene until the player crosses the final finish line.
	start_race();state="race"
	var peak:=0.0
	var saw_loop:=false
	var saw_branch:=false
	for i in range(16000):
		var s:float=track.wrap_distance(player.progress)
		var target_lane:=5.5 if s>track.branch_start-50 and s<track.branch_start+45 and not player.branch else 0.0
		var steer:=clampf((target_lane-player.lane)*0.23-player.lateral_speed*0.04,-1,1)
		var c={"throttle":1.0,"brake":0.0,"steer":steer,"boost":player.energy>28 and player.speed>72,"drift":false}
		_simulate(1.0/60.0,c)
		peak=maxf(peak,player.speed)
		saw_loop=saw_loop or track.is_zone(player.progress,"loop")
		saw_branch=saw_branch or player.branch
		if state=="finish":break
	_update_camera(1.0,true)
	audio.update_sound(player,turn_load,0.3,true)
	if state!="finish" or lap()!=LAPS or peak<100 or cars.size()!=6 or not saw_loop or not saw_branch or not is_instance_valid(audio.base.stream):
		push_error("RMP scene simulation failed.");_quit_clean(1);return
	print("PASS RMp full race | ",cars.size()," pilots | ",roundi(track.length)," m | ",LAPS," laps | peak ",roundi(peak*3.6)," km/h | rank ",rank()," | ",time_string(elapsed))
	_quit_clean(0)

func _capture() -> void:
	# Actual GPU-rendered previews used by CI, not pre-rendered mock-ups.
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(capture_path)
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("RMp-Menu.png"))
	start_race();state="race"
	player.progress=150;player.speed=105;player.energy=74;player.heat=0.74;player.boosting=true
	for car in cars:
		if car!=player:car.progress=player.progress+12+car.index*15;car.lane=sin(car.index*2.0)*6
		world.paint_car(car,0.0)
	_update_camera(1,true);hud.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("RMp-Carrera.png"))
	player.progress=float(track.markers["loop_in"])+(float(track.markers["loop_out"])-float(track.markers["loop_in"]))*0.40
	for car in cars:
		if car!=player:car.progress=player.progress+12+car.index*9
		world.paint_car(car,0.0)
	_update_camera(1,true);hud.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("RMp-Loop.png"))
	print("PASS RMp GPU captures");_quit_clean(0)

func _quit_clean(code: int) -> void:
	audio.shutdown()
	# Give the audio server time to retire the OGG decoder references.
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(code)
