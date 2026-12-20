extends Node

## Per-region procedural score and soundscape director.
##
## Lives beside AmbientDirector and WeatherDirector on the regional map. When a
## region loads it builds a `ProceduralMusic` score and a `ProceduralAmbience`
## mix for that realm, then streams both through realtime `AudioStreamGenerator`
## players. The soundscape listens to the WeatherDirector (cloud/rain/wind) so
## birds hush and rain hiss rises when a shower rolls in, and it ducks under the
## score while the hero is inside a dungeon.
##
## Headless runs (tests, CI) and machines without an audio output device skip
## playback entirely; the generators still exist so tools and tests can render
## buffers and inspect plans without touching an audio driver.

@export var music_db := -11.0
@export var ambience_db := -7.0
@export var enabled := true
## Seconds to fade a newly loaded region's mix in.
@export var fade_seconds := 1.8

const MUSIC_RATE := 22050.0
const AMBIENCE_RATE := 16000.0
const BUFFER_SECONDS := 0.35
const MAX_PUSH_PER_TICK := 3072

var region_id := ""
var music: ProceduralMusic
var ambience: ProceduralAmbience
var live := false

var _music_player: AudioStreamPlayer
var _amb_player: AudioStreamPlayer
var _music_pb: AudioStreamGeneratorPlayback
var _amb_pb: AudioStreamGeneratorPlayback
var _fade := 0.0
var _duck := 0.0
var _weather: Node
var _dungeon: Node

func _ready() -> void:
	add_to_group("audio_director")
	_build_players()
	var world := get_parent()
	if world != null:
		var id := str(world.get("region_id"))
		if id.is_empty():
			id = "hearthmere"
		set_region(id)
	else:
		set_region("hearthmere")
	live = enabled and _audio_output_available()
	if live:
		_start_playback()

func _audio_output_available() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return AudioServer.get_driver_name() != "Dummy"

func _build_players() -> void:
	_music_player = _make_player("MusicPlayer", MUSIC_RATE, "Music")
	_amb_player = _make_player("AmbiencePlayer", AMBIENCE_RATE, "Ambience")

func _make_player(node_name: String, mix_rate: float, bus_name: String) -> AudioStreamPlayer:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = mix_rate
	gen.buffer_length = BUFFER_SECONDS
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = gen
	player.volume_db = -80.0
	if AudioServer.get_bus_index(bus_name) >= 0:
		player.bus = bus_name
	else:
		player.bus = "Master"
	add_child(player)
	return player

func set_region(id: String) -> void:
	if id == region_id and music != null and ambience != null:
		return
	region_id = id if ProceduralMusic.PLANS.has(id) else "hearthmere"
	music = ProceduralMusic.new(region_id)
	ambience = ProceduralAmbience.new(region_id)
	_fade = 0.0
	if live:
		_restart_playback()
	if _weather != null and is_instance_valid(_weather):
		ambience.set_weather(float(_weather.get("cloud_cover")), float(_weather.get("rain_strength")), float(_weather.get("wind_level")))

func _start_playback() -> void:
	_music_pb = null
	_amb_pb = null
	_music_player.play()
	_amb_player.play()
	_music_pb = _music_player.get_stream_playback() as AudioStreamGeneratorPlayback
	_amb_pb = _amb_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _music_pb == null or _amb_pb == null:
		live = false
		_music_player.stop()
		_amb_player.stop()

func _restart_playback() -> void:
	if _music_pb != null:
		_music_pb.clear_buffer()
	if _amb_pb != null:
		_amb_pb.clear_buffer()
	if not _music_player.playing or not _amb_player.playing:
		_start_playback()

func _process(delta: float) -> void:
	if not live or _music_pb == null or _amb_pb == null or music == null or ambience == null:
		return
	_fade = minf(1.0, _fade + delta / maxf(fade_seconds, 0.05))
	_update_environment(delta)
	_fill_music(_music_pb)
	_fill_ambience(_amb_pb)
	# Keep the music bed present but step it back while the hero is delving.
	var fade_lin := maxf(_fade, 0.0001)
	_music_player.volume_db = music_db - _duck * 6.0 + linear_to_db(fade_lin)
	_amb_player.volume_db = ambience_db - _duck * 11.0 + linear_to_db(fade_lin)

func _update_environment(delta: float) -> void:
	if _weather == null or not is_instance_valid(_weather):
		_weather = get_tree().get_first_node_in_group("weather")
	if _weather != null:
		ambience.set_weather(float(_weather.get("cloud_cover")), float(_weather.get("rain_strength")), float(_weather.get("wind_level")))
	if _dungeon == null or not is_instance_valid(_dungeon):
		_dungeon = get_tree().get_first_node_in_group("dungeon_manager")
	var inside := false
	if _dungeon != null and _dungeon.has_method("is_inside_dungeon"):
		inside = bool(_dungeon.call("is_inside_dungeon"))
	var target := 1.0 if inside else 0.0
	_duck = move_toward(_duck, target, delta * 1.4)
	ambience.set_indoor(_duck > 0.5)

func _fill_music(pb: AudioStreamGeneratorPlayback) -> void:
	var avail := mini(pb.get_frames_available(), MAX_PUSH_PER_TICK)
	var done := 0
	while done < avail:
		var chunk := mini(1024, avail - done)
		var buf := music.render(chunk, MUSIC_RATE)
		if not pb.push_buffer(buf):
			break
		done += chunk

func _fill_ambience(pb: AudioStreamGeneratorPlayback) -> void:
	var avail := mini(pb.get_frames_available(), MAX_PUSH_PER_TICK)
	var done := 0
	while done < avail:
		var chunk := mini(1024, avail - done)
		var buf := ambience.render(chunk, AMBIENCE_RATE)
		if not pb.push_buffer(buf):
			break
		done += chunk

## Tool/test helper: returns the current musical plan for the active region.
func current_plan() -> Dictionary:
	if music == null:
		return {}
	return music.plan
