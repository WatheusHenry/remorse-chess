extends Node
## Autoload "Sfx": toca os efeitos sonoros de assets/sfx/. Vários players para os sons se sobreporem.

const NAMES := ["move", "select", "capture", "castle", "guilt", "absolve_start", "absolved",
	"interrupted", "check", "mate", "draw", "promote", "blocked", "undo", "ui",
	"hover", "pop", "whoosh", "land"]
const POOL := 6

## Ordem e atraso (s) de cada efeito do lance, para não tocar tudo junto.
const DELAY := {"move": 0.0, "capture": 0.0, "castle": 0.0, "promote": 0.08, "guilt": 0.14,
	"absolve_start": 0.1, "absolved": 0.25, "interrupted": 0.2, "check": 0.3, "mate": 0.35,
	"draw": 0.3, "undo": 0.0}

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for n in NAMES:
		_streams[n] = load("res://assets/sfx/%s.wav" % n)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sound: String, pitch_jitter := 0.0) -> void:
	if not Settings.sound_on or Settings.volume <= 0.0 or not _streams.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _streams[sound]
	p.volume_db = linear_to_db(Settings.volume)
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


## Toca os efeitos de um lance (RemorseGame.effects) em sequência.
func play_effects(effects: Array) -> void:
	var done := {}
	for e in effects:
		if done.has(e):
			continue
		done[e] = true
		var jitter := 0.06 if e in ["move", "capture", "castle"] else 0.0
		var d: float = DELAY.get(e, 0.0)
		if d <= 0.0:
			play(e, jitter)
		else:
			get_tree().create_timer(d).timeout.connect(play.bind(e, jitter))
