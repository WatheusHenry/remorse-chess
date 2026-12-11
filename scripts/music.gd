extends Node
## Autoload "Music": toca a trilha em loop com crossfade entre faixas.

const TRACKS := {
	"menu": preload("res://assets/music/menu.ogg"),
	"game": preload("res://assets/music/game.ogg"),
	"map": preload("res://assets/music/map.ogg"),     ## A Estrada (mapa da campanha)
	"boss": preload("res://assets/music/boss.ogg"),   ## O General Cinzento (batalha do chefe)
}
const TRACK_GAIN := {"menu": 0.8, "game": 1.0, "map": 1.0, "boss": 0.95}   ## equaliza o volume percebido das faixas
const FADE := 1.2
const SILENT_DB := -60.0

var current := ""
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = SILENT_DB
		add_child(p)
		_players.append(p)
	Settings.changed.connect(_apply_volume)


func play(track: String) -> void:
	if track == current or not TRACKS.has(track):
		return
	current = track
	var old := _players[_active]
	_active = 1 - _active
	var new := _players[_active]
	new.stream = TRACKS[track]
	new.volume_db = SILENT_DB
	new.play()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(new, "volume_db", _target_db(), FADE)
	if old.playing:
		_tween.tween_property(old, "volume_db", SILENT_DB, FADE)
		_tween.chain().tween_callback(old.stop)


func _target_db() -> float:
	if not Settings.sound_on or not Settings.music_on or Settings.music_volume <= 0.0:
		return -80.0
	return linear_to_db(Settings.music_volume * TRACK_GAIN.get(current, 1.0))


func _apply_volume() -> void:
	if _tween != null and _tween.is_running():
		_tween.kill()
		_players[1 - _active].stop()
	_players[_active].volume_db = _target_db()
