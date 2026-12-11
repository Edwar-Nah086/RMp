extends Node
## Two phase-aligned original music stems. Layer, cutoff and vehicle sound
## respond continuously to speed, acceleration, boost and lateral load.
var base: AudioStreamPlayer
var layer: AudioStreamPlayer
var motor: AudioStreamPlayer
var drift: AudioStreamPlayer
var turbo: AudioStreamPlayer
var filter: AudioEffectLowPassFilter
var music_bus := 0
var muted := false
var intensity := 0.0

func _player(path: String, bus: String, db: float) -> AudioStreamPlayer:
	var p:=AudioStreamPlayer.new()
	var stream: AudioStreamOggVorbis=load("res://assets/audio/"+path+".ogg")
	stream.loop=true
	p.stream=stream;p.bus=bus;p.volume_db=db
	add_child(p)
	return p

func setup(play_streams := true) -> void:
	var existing:=AudioServer.get_bus_index("RMp Music")
	if existing<0:
		AudioServer.add_bus()
		music_bus=AudioServer.bus_count-1
		AudioServer.set_bus_name(music_bus,"RMp Music")
		AudioServer.set_bus_send(music_bus,"Master")
	else: music_bus=existing
	filter=AudioEffectLowPassFilter.new()
	filter.cutoff_hz=950.0;filter.resonance=0.16
	AudioServer.add_bus_effect(music_bus,filter)
	base=_player("district09","RMp Music",-11.0)
	layer=_player("overdrive","RMp Music",-60.0)
	motor=_player("motor","Master",-60.0)
	drift=_player("drift","Master",-60.0)
	turbo=_player("boost","Master",-60.0)
	if play_streams:
		for p in [base,layer,motor,drift,turbo]:p.play()

func toggle() -> void:
	muted=not muted

func update_sound(racer, turn: float, dt: float, racing: bool) -> void:
	if not is_instance_valid(base):return
	var ratio: float=clampf(racer.speed/130.0,0.0,1.0)
	var target: float=clampf(ratio*0.68+(0.38 if racer.boosting else 0.0)+absf(turn)*0.24,0.0,1.0) if racing else 0.12
	intensity=lerpf(intensity,target,1.0-exp(-dt*3.0))
	filter.cutoff_hz=lerpf(1550.0,15500.0,intensity)
	var m: float=-80.0 if muted else 0.0
	base.volume_db=-10.5+2.5*intensity+m
	layer.volume_db=lerpf(-42,-12,intensity)+m
	motor.pitch_scale=lerpf(0.72,2.75,ratio)
	motor.volume_db=(-34.0+20*ratio if racing else -60.0)+m
	drift.pitch_scale=1.0+ratio*0.35
	drift.volume_db=(-20.0 if racer.drifting and racing else -70.0)+m
	turbo.pitch_scale=1.0+ratio*0.75
	turbo.volume_db=(-17.0 if racer.boosting and racing else -70.0)+m

func shutdown() -> void:
	for p in [base,layer,motor,drift,turbo]:
		if is_instance_valid(p):
			p.stop()
			p.stream=null
