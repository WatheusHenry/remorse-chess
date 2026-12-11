extends Control
## Tela de jogo: tabuleiro "físico" no centro e uma coluna de cada lado com o jogador,
## as peças que ele capturou e quantas das suas estão com culpa. Esc abre a pausa.
## Resolução interna 640x360. Casas e peças de 32x32.

const MENU_SCENE := "res://scenes/menu.tscn"
const RUN_SCENE := "res://scenes/run_map.tscn"
const SQ := 32
const BOARD_POS := Vector2(176, 30)           ## canto da imagem do tabuleiro (288x298, com moldura)
const ORIGIN := BOARD_POS + Vector2(16, 16)   ## canto da casa a8 (sem virar)
const MAT := Rect2(92, 12, 456, 338)          ## "mesa" onde ficam o tabuleiro, os reis e as capturas
const PIECES_TEX := preload("res://assets/sprites/pieces.png")

const TEX_BOARD := preload("res://assets/sprites/board.png")
const TEX_ICONS := preload("res://assets/sprites/icons.png")
const R_X := Rect2(40, 0, 11, 11)
const R_SHADOW := Rect2(0, 16, 24, 7)
const R_SPARKLE := Rect2(30, 16, 7, 7)

const C_LAST := Color(1.0, 0.85, 0.35, 0.30)
const C_MOVE := Color(0.24, 0.07, 0.14, 0.55)
const C_TEARDROP := Color("#9ad6ff")

const MOVE_TIME := 0.2        ## duração do pulo da peça
const SQUASH_TIME := 0.16

const PROMO_CHOICES := [RemorseGame.QUEEN, RemorseGame.ROOK, RemorseGame.BISHOP, RemorseGame.KNIGHT]
const POPUP := {
	"guilt": ["CULPA!", Color("#ff6f86")],
	"absolve_start": ["absolvendo...", Color("#ffd75e")],
	"absolved": ["ABSOLVIDO!", Color("#ffd75e")],
	"interrupted": ["interrompido", Color("#d9b8c0")],
	"check": ["XEQUE!", Color("#ff6f86")],
}
const START_COUNT := {RemorseGame.PAWN: 8, RemorseGame.KNIGHT: 2, RemorseGame.BISHOP: 2,
	RemorseGame.ROOK: 2, RemorseGame.QUEEN: 1}

var game := RemorseGame.new()
var selected := -1
var hovered := -1
var moves: Array = []
var blocked: Array = []
var promo_pending := {}
var flipped := false
var anim_t := 0.0
var pause_layer: Control
var end_layer: Control
var bg: HalftoneBg

# --- juice
var move_fx := {}       ## lance em animação: {t, slides: {id: [de, para]}, ghosts, effects, effect_at, ...}
var squash := {}        ## id -> tempo restante do "amassadinho" ao pousar
var flying: Array = []  ## peças capturadas voando para fora: {type, color, pos, vel, rot, rv, t}
var particles: Array = []  ## {pos, vel, t, life, color, size, kind, grav}
var popups: Array = []  ## {text, pos, color, t}
var shake := 0.0
var tear_timer := 0.0

var _panel_box: PixelBox
var _mat_box: PixelBox
var _plaque_box: PixelBox
var _gold_box: PixelBox
var _key_box: PixelBox
var _key_hover: PixelBox

# --- IA
const AI_MIN_THINK_MS := 450      ## nem a IA fácil responde "instantâneo"
var ai_color := -1                ## -1 = dois jogadores
var run_mode := false             ## batalha da campanha
var start_counts := [START_COUNT, START_COUNT]
var boss_power := ""              ## poder do chefe nesta batalha (campanha)
var rosary_uid := -1   ## relíquia Rosário: quem foi salvo nesta batalha
var _clouds: Array = []   ## nuvens de culpa a desenhar por cima das peças: [canto, fase]
var deploying := false ## campanha: montando a formação antes da batalha
var deploy_drag := -1
var _deploy_ui: Control
var boss_moves := 0
var unit_of := {}                 ## id da peça no tabuleiro -> soldado do exército (campanha)
var ai_level := 1
var ai_thread: Thread
var ai: RemorseAI
var ai_ply := -1
var ai_started := 0


func _ready() -> void:
	theme = UI.theme()
	bg = HalftoneBg.new()
	add_child(bg)
	Music.play("game")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_panel_box = PixelBox.make(UI.ROSE_D, {"rim": UI.ROSE, "rim_width": 2, "shadow": 4, "corner": 4,
		"depth": 5, "depth_color": UI.WINE})
	_plaque_box = UI.plaque_box()
	_gold_box = UI.plaque_box(UI.GOLD)
	_key_box = UI.key_box("normal")
	_key_hover = UI.key_box("hover")

	var pause_btn := UI.button("II", _open_pause)
	pause_btn.position = Vector2(14, 6)
	pause_btn.custom_minimum_size = Vector2(30, 0)
	pause_btn.tooltip_text = "Pausa (Esc)"
	add_child(pause_btn)
	_mat_box = PixelBox.make(UI.PLUM, {"rim": UI.WINE, "rim_width": 2, "shadow": 6, "corner": 6,
		"depth": 6, "depth_color": UI.INK})
	_setup_match()
	if not Settings.onboarded:
		# primeira partida: tutorial antes de começar (a IA espera, como na pausa)
		Settings.set_value("onboarded", true)
		pause_layer = Tutorial.open(self, func(): pause_layer = null)


func _setup_match() -> void:
	ai_color = -1
	flipped = false
	run_mode = Run.active() and not Run.battle_node().is_empty()
	if run_mode:
		_setup_run_battle()
	elif Settings.vs_ai:
		var human: int = Settings.human_color
		if human == 2:
			human = randi() % 2
		ai_color = 1 - human
		ai_level = Settings.ai_level
		flipped = human == RemorseGame.BLACK
	_count_start()
	_maybe_ai()


## Quantas peças de cada tipo cada lado tinha no começo (para mostrar as capturas).
func _count_start() -> void:
	start_counts = [{}, {}]
	for p in game.board:
		if p != null and p.type != RemorseGame.KING:
			start_counts[p.color][p.type] = start_counts[p.color].get(p.type, 0) + 1


## Campanha: seu exército (brancas, com nomes e culpa que vem de antes) contra o do nó.
func _setup_run_battle() -> void:
	var node := Run.battle_node()
	game.clear_board()
	game.rout_wins = true
	unit_of.clear()
	var army: Array = Run.data.army
	var types: Array = []
	for u in army:
		types.append(u.type)
	for e in Run.formation(types, RemorseGame.WHITE):
		var u: Dictionary = army[e[1]]
		var p := game._spawn(e[0], u.type, RemorseGame.WHITE, u.guilty and u.type != RemorseGame.KING)
		unit_of[p.id] = u
	_load_placement()
	var enemy: Array = [RemorseGame.KING]
	enemy.append_array(node.enemy)
	for e in Run.formation(enemy, RemorseGame.BLACK):
		game._spawn(e[0], enemy[e[1]], RemorseGame.BLACK)
	ai_color = RemorseGame.BLACK
	ai_level = node.ai
	boss_power = node.get("power", "")
	boss_moves = 0
	match boss_power:
		"sem_remorso":
			game.guilt_immune[RemorseGame.BLACK] = true
		"terror":
			game.terror[RemorseGame.BLACK] = true
		"excomunhao":
			game.no_absolve[RemorseGame.WHITE] = true
		"peso":
			var mine: Array = []
			for s in 64:
				var p = game.piece_at(s)
				if p != null and p.color == RemorseGame.WHITE and p.type != RemorseGame.KING:
					mine.append(p)
			mine.sort_custom(func(a, b): return Run.VALUE[a.type] > Run.VALUE[b.type])
			for p in mine.slice(0, 3):
				p.guilty = true
	_apply_relics()
	_start_deploy()
	if boss_power != "":
		_announce_boss.call_deferred()


# ---------------------------------------------------------------- formação (campanha)

## Casas onde dá para posicionar: as 2 primeiras fileiras das brancas.
func _deploy_squares() -> Array:
	var out: Array = []
	for r in 2:
		for f in 8:
			out.append(RemorseGame.sq(f, r))
	return out


## Ordem de casas livres para uma peça sem lugar salvo (parecida com a formação padrão).
func _fallback_order(type: int) -> Array:
	var files := [4, 3, 2, 5, 1, 6, 0, 7]
	var ranks := [1, 0] if type == RemorseGame.PAWN else [0, 1]
	var out: Array = []
	for r in ranks:
		for f in files:
			out.append(RemorseGame.sq(f, r))
	return out


## Tira as brancas do tabuleiro (devolve as peças).
func _lift_white() -> Array:
	var mine: Array = []
	for s in 64:
		var p = game.board[s]
		if p != null and p.color == RemorseGame.WHITE:
			mine.append(p)
			game.board[s] = null
	return mine


## Usa a formação da batalha anterior (soldado -> casa), quando ainda dá.
func _load_placement() -> void:
	var saved: Dictionary = Run.data.get("placement", {})
	if saved.is_empty():
		return
	var zone := _deploy_squares()
	var rest: Array = []
	for p in _lift_white():
		var uid: int = unit_of[p.id].uid if unit_of.has(p.id) else -1
		var target: int = saved.get(uid, -1)
		if target in zone and game.board[target] == null:
			game.board[target] = p
		else:
			rest.append(p)
	for p in rest:
		for s in _fallback_order(p.type):
			if game.board[s] == null:
				game.board[s] = p
				break


func _start_deploy() -> void:
	deploying = true
	deploy_drag = -1
	var box := VBoxContainer.new()
	box.position = Vector2(98, 34)
	box.custom_minimum_size.x = 74
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_deploy_ui = box
	var cc := CenterContainer.new()
	cc.add_child(UI.plaque("Formação", UI.FS_UI))
	box.add_child(cc)
	var l := UI.label("Clique ou arraste para trocar as peças de lugar. Só nas 2 primeiras fileiras.", UI.FS_SMALL)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 74
	box.add_child(l)
	box.add_child(UI.button("Lutar!", _end_deploy))
	box.add_child(UI.button("Padrão", _reset_formation))


func _reset_formation() -> void:
	var mine := _lift_white()
	var types: Array = []
	for p in mine:
		types.append(p.type)
	for e in Run.formation(types, RemorseGame.WHITE):
		game.board[e[0]] = mine[e[1]]
		squash[mine[e[1]].id] = SQUASH_TIME
	selected = -1
	Sfx.play("castle")


func _end_deploy() -> void:
	deploying = false
	selected = -1
	var placement := {}
	for s in 64:
		var p = game.board[s]
		if p != null and p.color == RemorseGame.WHITE and unit_of.has(p.id):
			placement[unit_of[p.id].uid] = s
	Run.data.placement = placement
	Run.save()
	if _deploy_ui != null:
		_deploy_ui.queue_free()
		_deploy_ui = null
	_popup("À batalha!", Vector2(320, 170), UI.GOLD)
	_kick(3.0)


func _deploy_swap(a: int, b: int) -> void:
	var pa = game.board[a]
	var pb = game.board[b]
	game.board[b] = pa
	game.board[a] = pb
	for p in [pa, pb]:
		if p != null:
			squash[p.id] = SQUASH_TIME
	Sfx.play("move")
	_dust(_sq_pos(b) + Vector2(16, 30), 4, [UI.CREAM, UI.CREAM_D])


func _deploy_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hovered = _sq_from_pos(event.position)
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var s := _sq_from_pos(event.position)
	var zone := _deploy_squares()
	if event.pressed:
		if selected >= 0 and s in zone and s != selected:
			_deploy_swap(selected, s)
			selected = -1
			deploy_drag = -1
			return
		var p = game.piece_at(s) if s >= 0 else null
		if p != null and p.color == RemorseGame.WHITE:
			selected = s
			deploy_drag = s
			Sfx.play("select")
		else:
			selected = -1
			deploy_drag = -1
			if s >= 0:
				Sfx.play("blocked")
	else:
		# soltou em outra casa: foi um arrasto
		if deploy_drag >= 0 and s in zone and s != deploy_drag and selected == deploy_drag:
			_deploy_swap(deploy_drag, s)
			selected = -1
		deploy_drag = -1


## Relíquias da campanha que valem durante a batalha.
func _apply_relics() -> void:
	rosary_uid = -1
	var W := RemorseGame.WHITE
	if Run.has_relic("ferradura"):
		game.immune_types[W] = [RemorseGame.KNIGHT]
		for s in 64:
			var p = game.piece_at(s)
			if p != null and p.color == W and p.type == RemorseGame.KNIGHT:
				p.guilty = false
	if Run.has_relic("agua_benta"):
		var best = null
		for s in 64:
			var p = game.piece_at(s)
			if p != null and p.color == W and p.guilty and (best == null or Run.VALUE[p.type] > Run.VALUE[best[0].type]):
				best = [p, s]
		if best != null:
			best[0].guilty = false
			get_tree().create_timer(0.6).timeout.connect(
				_popup.bind("Água Benta!", _sq_pos(best[1]) + Vector2(16, 0), UI.GOLD))
	if Run.has_relic("estandarte"):
		for r in [1, 0]:
			var placed := false
			for f in [4, 3, 5, 2, 6, 1, 7, 0]:
				var sq := RemorseGame.sq(f, r)
				if game.piece_at(sq) == null:
					game._spawn(sq, RemorseGame.PAWN, W)
					placed = true
					break
			if placed:
				break


func _announce_boss() -> void:
	var pw: Array = Run.BOSS_POWERS[boss_power]
	var vb := UI.overlay(self, Run.BOSS_NAME, 300)
	pause_layer = vb.get_meta("overlay")
	var name_l := UI.label("Poder: " + pw[0], UI.FS_UI, UI.GOLD)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_l)
	var d := UI.label(pw[1])
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.custom_minimum_size.x = 260
	vb.add_child(d)
	vb.add_child(UI.button("Lutar!", _close_pause))


## Poder "Reforços": um peão novo na fileira de peões do chefe, numa casa livre.
func _reinforce() -> void:
	var free: Array = []
	for f in 8:
		var s := RemorseGame.sq(f, 6)
		if game.piece_at(s) == null:
			free.append(s)
	if free.is_empty():
		return
	var s: int = free.pick_random()
	var p := game._spawn(s, RemorseGame.PAWN, RemorseGame.BLACK)
	p.moved = true
	start_counts[RemorseGame.BLACK][RemorseGame.PAWN] = start_counts[RemorseGame.BLACK].get(RemorseGame.PAWN, 0) + 1
	squash[p.id] = SQUASH_TIME
	_dust(_sq_pos(s) + Vector2(16, 30), 8, [UI.CREAM, UI.ROSE_L])
	_popup("Reforços!", _sq_pos(s) + Vector2(16, 0), Color("#ff6f86"))
	Sfx.play("pop")


func _survivors() -> Array:
	var out: Array = []
	for s in 64:
		var p = game.piece_at(s)
		if p != null and p.color == RemorseGame.WHITE and unit_of.has(p.id):
			out.append({"uid": unit_of[p.id].uid, "type": p.type, "guilty": p.guilty})
	if rosary_uid >= 0:
		var u := Run.unit_by_uid(rosary_uid)
		if not u.is_empty():
			out.append({"uid": u.uid, "type": u.type, "guilty": u.guilty})
	return out


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if ai != null:
		ai.abort()
	if ai_thread != null:
		ai_thread.wait_to_finish()


# ---------------------------------------------------------------- IA

func _ai_turn() -> bool:
	return ai_color >= 0 and game.turn == ai_color and game.result == ""


func _thinking() -> bool:
	return ai_thread != null


func _maybe_ai() -> void:
	if not _ai_turn() or _thinking():
		return
	ai = RemorseAI.new(ai_level)
	ai_ply = game.ply
	ai_started = Time.get_ticks_msec()
	ai_thread = Thread.new()
	ai_thread.start(ai.choose.bind(game.clone()))


func _poll_ai() -> void:
	if ai_thread == null or ai_thread.is_alive() or _animating():
		return
	if Time.get_ticks_msec() - ai_started < AI_MIN_THINK_MS:
		return
	var res: Dictionary = ai_thread.wait_to_finish()
	ai_thread = null
	# a partida mudou enquanto pensava (desfazer/reiniciar): descarta e pensa de novo se for o caso
	if game.ply != ai_ply or not _ai_turn():
		_maybe_ai()
		return
	if not res.is_empty():
		_commit(res.move, res.promo)


# ---------------------------------------------------------------- tempo

func _animating() -> bool:
	return not move_fx.is_empty()


func _process(delta: float) -> void:
	anim_t += delta
	if pause_layer == null:
		_poll_ai()

	if not move_fx.is_empty():
		move_fx.t += delta
		if move_fx.t >= MOVE_TIME:
			_land()
	for id in squash.keys():
		squash[id] -= delta
		if squash[id] <= 0.0:
			squash.erase(id)

	for f in flying:
		f.t += delta
		f.vel.y += 620.0 * delta
		f.pos += f.vel * delta
		f.rot += f.rv * delta
	flying = flying.filter(func(f): return f.t < 1.4 and f.pos.y < 420)

	for p in particles:
		p.t += delta
		p.vel.y += p.grav * delta
		p.vel *= 1.0 - 2.5 * delta if p.kind == "dust" else 1.0
		p.pos += p.vel * delta
	particles = particles.filter(func(p): return p.t < p.life)

	for p in popups:
		p.t += delta
	popups = popups.filter(func(p): return p.t < 1.4)

	_spawn_ambient(delta)

	shake = maxf(0.0, shake - delta * 22.0)
	if shake > 0.0 and Settings.shake:
		position = Vector2(randf_range(-1, 1), randf_range(-1, 1)).round() * ceilf(shake)
	else:
		position = Vector2.ZERO
	queue_redraw()


## Lágrimas pingando das peças culpadas e brilhos nas que estão sendo absolvidas.
func _spawn_ambient(delta: float) -> void:
	tear_timer -= delta
	if tear_timer > 0.0:
		return
	tear_timer = randf_range(0.35, 0.8)
	var guilty: Array = []
	var absolving := game.absolving_ids()
	for s in 64:
		var p = game.piece_at(s)
		if p == null or (not move_fx.is_empty() and move_fx.slides.has(p.id)):
			continue
		if p.guilty:
			guilty.append(s)
		if absolving.has(p.id):
			_spark(_sq_pos(s) + Vector2(randf_range(4, 28), randf_range(2, 24)), 1)


func _dust(at: Vector2, n: int, colors: Array) -> void:
	for i in n:
		var dir := Vector2(randf_range(-1, 1), randf_range(-0.6, 0.1)).normalized()
		particles.append({"pos": at + Vector2(randf_range(-10, 10), 0), "vel": dir * randf_range(30, 90),
			"t": 0.0, "life": randf_range(0.25, 0.5), "color": colors.pick_random(),
			"size": [1, 2, 2, 3].pick_random(), "kind": "dust", "grav": 60.0})


func _spark(at: Vector2, n: int) -> void:
	for i in n:
		particles.append({"pos": at, "vel": Vector2(randf_range(-25, 25), randf_range(-50, -15)),
			"t": 0.0, "life": randf_range(0.5, 0.9), "color": UI.GOLD, "size": 1, "kind": "spark",
			"grav": 30.0})


func _kick(amount: float) -> void:
	shake = maxf(shake, amount)


func _hitstop(sec: float) -> void:
	Engine.time_scale = 0.05
	get_tree().create_timer(sec, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


# ---------------------------------------------------------------- coordenadas

func _sq_pos(s: int) -> Vector2:
	var f := RemorseGame.file_of(s)
	var r := RemorseGame.rank_of(s)
	var col := 7 - f if flipped else f
	var row := r if flipped else 7 - r
	return ORIGIN + Vector2(col * SQ, row * SQ)


func _sq_from_pos(pos: Vector2) -> int:
	var local := (pos - ORIGIN) / SQ
	if local.x < 0 or local.y < 0 or local.x >= 8 or local.y >= 8:
		return -1
	var col := int(local.x)
	var row := int(local.y)
	return RemorseGame.sq(7 - col if flipped else col, row if flipped else 7 - row)


# ---------------------------------------------------------------- desenho

func _draw() -> void:
	var f := UI.font()
	_mat_box.draw(get_canvas_item(), MAT)
	# costura tracejada da mesa
	var st := MAT.grow(-9)
	st.size.y -= 6
	for x in range(int(st.position.x), int(st.end.x), 8):
		draw_rect(Rect2(x, st.position.y, 4, 1), UI.WINE)
		draw_rect(Rect2(x, st.end.y, 4, 1), UI.WINE)
	for y in range(int(st.position.y), int(st.end.y), 8):
		draw_rect(Rect2(st.position.x, y, 1, 4), UI.WINE)
		draw_rect(Rect2(st.end.x, y, 1, 4), UI.WINE)
	var bottom := RemorseGame.BLACK if flipped else RemorseGame.WHITE
	_draw_side(bottom, Vector2(102, 266), Vector2(470, 300), 1)
	_draw_side(1 - bottom, Vector2(474, 20), Vector2(100, 20), -1)
	if boss_power != "":
		var pw: String = "Poder: " + Run.BOSS_POWERS[boss_power][0]
		var w := f.get_string_size(pw, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_TEXT).x + 24
		var pr := Rect2(roundf(320 - w / 2), 2, w, 24)
		_gold_box.draw(get_canvas_item(), pr)
		draw_string(f, pr.position + Vector2(0, 17), pw, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, UI.FS_TEXT, UI.INK)
	draw_texture(TEX_BOARD, BOARD_POS)

	var absolving := game.absolving_ids()
	var in_check := game.result == "" and game.in_check(game.turn)
	var check_sq := game.find_king(game.turn) if in_check else -1
	var pulse := 0.5 + 0.5 * sin(anim_t * 6.0)

	for s in 64:
		var rect := Rect2(_sq_pos(s), Vector2(SQ, SQ))
		if not game.last_move.is_empty() and (s == game.last_move.from or s == game.last_move.to):
			draw_rect(rect, C_LAST)
		if s == check_sq:
			draw_rect(rect, Color(1.0, 0.15, 0.25, 0.35 + 0.3 * pulse))
		if s == hovered and s != selected and _interactive() and not _ai_turn() and promo_pending.is_empty():
			UI.pixel_frame(self, rect, Color(1, 1, 1, 0.5))
		if deploying and RemorseGame.rank_of(s) < 2:
			draw_rect(rect, Color(UI.GOLD, 0.16 + 0.10 * pulse))
		if s == selected:
			draw_rect(rect, Color(UI.GOLD, 0.25))
			UI.pixel_frame(self, rect, UI.GOLD, 2)

	# coordenadas, gravadas na moldura
	for i in 8:
		var fi := 7 - i if flipped else i
		var ri := i if flipped else 7 - i
		draw_string(f, ORIGIN + Vector2(i * SQ + 14, SQ * 8 + 11), "abcdefgh"[fi],
			HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_SMALL, UI.ROSE_L)
		draw_string(f, ORIGIN + Vector2(-11, i * SQ + 19), str(ri + 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_SMALL, UI.ROSE_L)

	# marcadores de lance (pulsando) por baixo das peças
	for m in moves:
		var p0 := _sq_pos(m.to)
		if m.capture < 0:
			var k := 6 + int(round(pulse * 2.0))
			var o := (SQ - k) / 2
			draw_rect(Rect2(p0 + Vector2(o, o + 2), Vector2(k, k)), C_MOVE)

	_clouds.clear()
	# fantasmas: peças que vão ser capturadas continuam no lugar até a outra pousar
	if not move_fx.is_empty():
		for g in move_fx.ghosts:
			_draw_piece_at(g.type, g.color, _sq_pos(g.sq), g.guilty)

	var lifted := {}
	for s in 64:
		var p = game.piece_at(s)
		if p == null:
			continue
		if not move_fx.is_empty() and move_fx.slides.has(p.id):
			lifted[p.id] = p
			continue
		var p0 := _sq_pos(s)
		var lift := 0.0
		if s == selected:
			lift = -2.0 - roundf(1.5 + 1.5 * sin(anim_t * 8.0))
		var sx := 1.0
		var sy := 1.0
		if squash.has(p.id):
			var k: float = squash[p.id] / SQUASH_TIME
			sx = 1.0 + 0.22 * k
			sy = 1.0 - 0.2 * k
		_draw_piece_at(p.type, p.color, p0, p.guilty, lift, sx, sy)
		if absolving.has(p.id):
			var c := Color(UI.GOLD, 0.45 + 0.55 * pulse)
			UI.pixel_frame(self, Rect2(p0 + Vector2(1, 1), Vector2(SQ - 2, SQ - 2)), c)

	for m in moves:
		if m.capture >= 0:
			_corners(Rect2(_sq_pos(m.to), Vector2(SQ, SQ)).grow(-1 + round(pulse)), Color(UI.RED, 0.85))
	for t in blocked:
		draw_texture_rect_region(TEX_ICONS, Rect2(_sq_pos(t) + Vector2(11, 11), R_X.size), R_X)

	# peças pulando para a casa nova (por cima das outras)
	if not move_fx.is_empty():
		var k: float = clampf(move_fx.t / MOVE_TIME, 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		for id in move_fx.slides:
			var sl: Array = move_fx.slides[id]
			var p = lifted.get(id)
			if p == null:
				continue
			var ground: Vector2 = sl[0].lerp(sl[1], e)
			var hop: float = (8.0 + sl[0].distance_to(sl[1]) * 0.08) * sin(PI * k)
			_draw_piece_at(p.type, p.color, ground.round(), p.guilty, -roundf(hop), 1.0 - 0.08 * sin(PI * k),
				1.0 + 0.1 * sin(PI * k))

	for cl in _clouds:
		UI.draw_guilt_cloud(self, cl[0], anim_t, cl[1])

	for fl in flying:
		draw_set_transform(fl.pos, fl.rot, Vector2.ONE)
		UI.draw_piece(self, fl.type, fl.color, Vector2(-16, -16), false)
		draw_set_transform_matrix(Transform2D.IDENTITY)

	for p in particles:
		var a: float = 1.0 - p.t / p.life
		if p.kind == "spark":
			var r: Rect2 = R_SPARKLE
			if a < 0.4:
				r = Rect2(R_SPARKLE.position + Vector2(2, 2), Vector2(3, 3))
			draw_texture_rect_region(TEX_ICONS, Rect2(p.pos.round() - r.size / 2, r.size), r)
		else:
			var sz: float = p.size
			draw_rect(Rect2(p.pos.round(), Vector2(sz, sz + (1 if p.kind == "drop" else 0))),
				Color(p.color, minf(1.0, a * 1.6)))

	for p in popups:
		_draw_popup(p)

	# campanha: nome do soldado sob o mouse
	if run_mode and hovered >= 0 and _interactive() and promo_pending.is_empty():
		var hp = game.piece_at(hovered)
		if hp != null and unit_of.has(hp.id):
			var u: Dictionary = unit_of[hp.id]
			var label: String = u.name if hp.type != RemorseGame.KING else "O Rei"
			var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_TEXT).x + 18
			var tp := _sq_pos(hovered) + Vector2(16 - w / 2, -24)
			tp.x = clampf(tp.x, 8, 632 - w)
			_plaque_box.draw(get_canvas_item(), Rect2(tp.round(), Vector2(w, 24)))
			draw_string(f, tp.round() + Vector2(0, 17), label, HORIZONTAL_ALIGNMENT_CENTER, w, UI.FS_TEXT, UI.INK)

	if not promo_pending.is_empty():
		_draw_promo_picker()


func _draw_piece_at(type: int, color: int, p0: Vector2, guilty: bool, lift := 0.0, sx := 1.0, sy := 1.0) -> void:
	# sombra no chão (encolhe quando a peça sobe)
	var sh := clampf(1.0 + lift / 24.0, 0.5, 1.0)
	var sw := roundf(R_SHADOW.size.x * sh)
	draw_texture_rect_region(TEX_ICONS, Rect2(p0 + Vector2(16 - sw / 2, 25), Vector2(sw, R_SHADOW.size.y)), R_SHADOW)
	if guilty:
		UI.draw_guilt_token(self, p0)
	var base := p0 + Vector2(16, 32 + lift)
	draw_set_transform(base, 0.0, Vector2(sx, sy))
	UI.draw_piece(self, type, color, Vector2(-16, -32), false, UI.GUILT_TINT if guilty else Color.WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if guilty:
		# a nuvem vai por cima de tudo (desenhada depois das outras peças)
		_clouds.append([p0 + Vector2(0, lift), (p0.x * 0.37 + p0.y * 0.11)])


func _draw_popup(p: Dictionary) -> void:
	var t: float = p.t
	var s := 1.0
	if t < 0.1:
		s = lerpf(0.3, 1.3, t / 0.1)
	elif t < 0.2:
		s = lerpf(1.3, 1.0, (t - 0.1) / 0.1)
	var rise := 22.0 * (1.0 - pow(1.0 - minf(t / 1.0, 1.0), 3.0))
	var alpha := 1.0 if t < 1.0 else (0.6 if t < 1.2 else 0.3)  # some em degraus
	var pos: Vector2 = p.pos - Vector2(0, 4 + rise)
	pos.x = clampf(pos.x, 70, 570)
	draw_set_transform(pos.round(), 0.0, Vector2(s, s))
	UI.outlined(self, Vector2(-70, 0), p.text, UI.FS_TEXT, Color(p.color, alpha), 140,
		HORIZONTAL_ALIGNMENT_CENTER, 5)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Um lado da mesa: o rei (brilha e pula na vez dele; "..." quando a IA pensa) e,
## no canto oposto, as peças que ele capturou empilhadas. dir: 1 empilha para cima, -1 para baixo.
func _draw_side(color: int, king_pos: Vector2, tray: Vector2, dir: int) -> void:
	var my_turn := game.result == "" and game.turn == color
	var kp := king_pos
	if my_turn:
		var glow := 0.5 + 0.5 * sin(anim_t * 4.0)
		var halo := Color(1.0, 0.2, 0.3) if game.in_check(color) else UI.GOLD
		draw_rect(Rect2(kp + Vector2(4, 56), Vector2(56, 6)), Color(halo, 0.3 + 0.3 * glow))
		draw_rect(Rect2(kp + Vector2(10, 60), Vector2(44, 3)), Color(halo, 0.2 + 0.2 * glow))
		kp.y -= roundf(3.0 * absf(sin(anim_t * 3.0)))
	draw_texture_rect_region(TEX_ICONS, Rect2(king_pos + Vector2(8, 50), Vector2(48, 14)), R_SHADOW)
	draw_set_transform(kp, 0.0, Vector2(2, 2))
	var shade := Color.WHITE if my_turn else Color(0.8, 0.72, 0.76)
	draw_texture_rect_region(PIECES_TEX, Rect2(0, 0, 32, 32), Rect2((RemorseGame.KING - 1) * 32, color * 32, 32, 32), shade)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if my_turn and color == ai_color:
		for i in 3:
			var h := roundf(maxf(0.0, sin(anim_t * 7.0 - i * 0.9)) * 4.0)
			draw_rect(Rect2(king_pos + Vector2(20 + i * 9, -4 - h), Vector2(5, 5)), UI.INK)
			draw_rect(Rect2(king_pos + Vector2(21 + i * 9, -3 - h), Vector2(3, 3)), UI.CREAM)

	var lost := _lost(1 - color)
	for i in lost.size():
		var col := i % 3
		var row := i / 3
		var pos := tray + Vector2(col * 18, -dir * row * 20)
		UI.draw_piece(self, lost[i], 1 - color, pos.round(), true)


## Peças que a cor perdeu, pela contagem de material (promoções saem de peões).
func _lost(color: int) -> Array:
	var cur := {}
	for s in 64:
		var p = game.piece_at(s)
		if p != null and p.color == color:
			cur[p.type] = cur.get(p.type, 0) + 1
	var out: Array = []
	var promoted := 0
	for t in [RemorseGame.QUEEN, RemorseGame.ROOK, RemorseGame.BISHOP, RemorseGame.KNIGHT]:
		var n: int = cur.get(t, 0)
		var n0: int = start_counts[color].get(t, 0)
		promoted += maxi(0, n - n0)
		for i in maxi(0, n0 - n):
			out.append(t)
	for i in maxi(0, start_counts[color].get(RemorseGame.PAWN, 0) - cur.get(RemorseGame.PAWN, 0) - promoted):
		out.append(RemorseGame.PAWN)
	return out


func _corners(r: Rect2, c: Color) -> void:
	var k := 8
	var w := 3
	for x in [r.position.x, r.end.x - k]:
		for y in [r.position.y, r.end.y - w]:
			draw_rect(Rect2(x, y, k, w), c)
	for x in [r.position.x, r.end.x - w]:
		for y in [r.position.y, r.end.y - k]:
			draw_rect(Rect2(x, y, w, k), c)


func _promo_rects() -> Array:
	var out: Array = []
	var w := 48
	var start := ORIGIN + Vector2(SQ * 4 - w * 2, SQ * 3 + 12)
	for i in 4:
		out.append(Rect2(start + Vector2(i * w, 0), Vector2(w, w)))
	return out


func _draw_promo_picker() -> void:
	var ci := get_canvas_item()
	draw_rect(Rect2(ORIGIN, Vector2(SQ * 8, SQ * 8)), Color(0.05, 0.02, 0.04, 0.6))
	var rects := _promo_rects()
	var area: Rect2 = rects[0].merge(rects[3]).grow(10)
	area.position.y -= 26
	area.size.y += 26
	_panel_box.draw(ci, area)
	var plate := Rect2(area.position.x + 40, area.position.y - 10, area.size.x - 80, 28)
	_plaque_box.draw(ci, plate)
	draw_string(UI.font(), plate.position + Vector2(0, 19), "Promover", HORIZONTAL_ALIGNMENT_CENTER,
		plate.size.x, UI.FS_TEXT, UI.INK)
	var mouse := get_local_mouse_position()
	for i in 4:
		var r: Rect2 = rects[i].grow(-3)
		var hot := r.has_point(mouse)
		(_key_hover if hot else _key_box).draw(ci, r)
		UI.draw_piece(self, PROMO_CHOICES[i], game.turn, r.position + Vector2(5, 1 - (2 if hot else 0)), false)


# ---------------------------------------------------------------- input

func _interactive() -> bool:
	return pause_layer == null and end_layer == null


func _gui_input(event: InputEvent) -> void:
	if not _interactive():
		return
	if deploying:
		_deploy_input(event)
		return
	if event is InputEventMouseMotion:
		var h := _sq_from_pos(event.position)
		if h != hovered and h >= 0 and promo_pending.is_empty():
			for m in moves:
				if m.to == h:
					Sfx.play("hover")
		hovered = h
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _animating():
		return
	var pos: Vector2 = event.position
	if not promo_pending.is_empty():
		var rects := _promo_rects()
		for i in 4:
			if rects[i].has_point(pos):
				_commit(promo_pending, PROMO_CHOICES[i])
				return
		promo_pending = {}
		return
	if game.result != "" or _ai_turn():
		return
	var s := _sq_from_pos(pos)
	if s < 0:
		_deselect()
		return
	for m in moves:
		if m.to == s:
			if m.promo:
				promo_pending = m
				Sfx.play("pop")
			else:
				_commit(m)
			return
	if s in blocked:
		Sfx.play("blocked")
		_kick(2.0)
		_popup("não consegue...", _sq_pos(s) + Vector2(SQ / 2, 0), Color("#d9b8c0"))
		return
	var p = game.piece_at(s)
	if p != null and p.color == game.turn and s != selected:
		selected = s
		moves = game.legal_moves(s)
		blocked = game.blocked_captures(s)
		Sfx.play("select")
		_dust(_sq_pos(s) + Vector2(16, 30), 3, [UI.CREAM, UI.CREAM_D])
	else:
		_deselect()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE:
		if pause_layer != null:
			_close_pause()
		elif end_layer == null:
			_open_pause()


func _deselect() -> void:
	selected = -1
	moves = []
	blocked = []


func _popup(text: String, pos: Vector2, color: Color) -> void:
	popups.append({"text": text, "pos": pos, "color": color, "t": 0.0})


func _commit(m: Dictionary, promo := RemorseGame.QUEEN) -> void:
	_finish_fx()
	# onde cada peça estava antes do lance (por id), para animar o que mudou
	var before := {}
	for s in 64:
		var p = game.piece_at(s)
		if p != null:
			before[p.id] = {"id": p.id, "sq": s, "type": p.type, "color": p.color, "guilty": p.guilty}
	var mover = game.piece_at(m.from)
	game.make_move(m, promo)
	promo_pending = {}
	_deselect()

	var slides := {}
	var after := {}
	for s in 64:
		var p = game.piece_at(s)
		if p == null:
			continue
		after[p.id] = true
		if before.has(p.id) and before[p.id].sq != s:
			slides[p.id] = [_sq_pos(before[p.id].sq), _sq_pos(s)]
	# promoção: a peça nova nasce com outro id; anima ela vindo da casa do peão
	if mover != null and not after.has(mover.id):
		var np = game.piece_at(m.to)
		if np != null:
			slides[np.id] = [_sq_pos(m.from), _sq_pos(m.to)]
	var ghosts: Array = []
	for id in before:
		if not after.has(id) and (mover == null or id != mover.id):
			ghosts.append(before[id])
	move_fx = {"t": 0.0, "slides": slides, "ghosts": ghosts, "to": m.to,
		"effects": game.effects.duplicate(), "effect_at": game.effect_at.duplicate()}
	Sfx.play("select", 0.1)
	_maybe_ai()


## A peça pousou: som, poeira, captura voando, tremor, popups.
func _land() -> void:
	var fx := move_fx
	move_fx = {}
	var effects: Array = fx.effects
	for id in fx.slides:
		squash[id] = SQUASH_TIME
	var to_pos := _sq_pos(fx.to) + Vector2(16, 30)
	Sfx.play_effects(effects)
	Sfx.play("land", 0.1)
	_dust(to_pos, 6, [UI.CREAM, UI.CREAM_D, UI.ROSE_L])
	for g in fx.ghosts:
		var gp := _sq_pos(g.sq) + Vector2(16, 16)
		var dir := -1.0 if gp.x < 320 else 1.0
		flying.append({"type": g.type, "color": g.color, "pos": gp,
			"vel": Vector2(dir * randf_range(80, 160), randf_range(-260, -200)), "rot": 0.0,
			"rv": dir * randf_range(8, 14), "t": 0.0})
		_dust(gp + Vector2(0, 14), 12, [UI.CREAM, UI.RED, UI.MAGENTA, UI.GOLD])
		if run_mode and unit_of.has(g.id):
			var u: Dictionary = unit_of[g.id]
			var txt := "%s caiu..." % u.name
			var col := Color("#d9b8c0")
			if rosary_uid < 0 and Run.has_relic("rosario") and u.type != RemorseGame.KING:
				rosary_uid = u.uid
				txt = "%s foi salvo pelo Rosário" % u.name
				col = UI.GOLD
			get_tree().create_timer(0.3).timeout.connect(_popup.bind(txt, gp - Vector2(0, 14), col))
	if not fx.ghosts.is_empty():
		_kick(5.0)
		_hitstop(0.07)
		bg.pulse(0.5)
	if "mate" in effects:
		_kick(8.0)
	elif "check" in effects:
		_kick(3.0)

	var delay := 0.05
	for e in fx.effect_at:
		var info: Array = POPUP[e[0]]
		var pos := _sq_pos(e[1]) + Vector2(SQ / 2, 0)
		get_tree().create_timer(delay).timeout.connect(_effect_popup.bind(e[0], e[1], info, pos))
		delay += 0.25
	if "check" in effects:
		var k := game.find_king(game.turn)
		get_tree().create_timer(delay + 0.1).timeout.connect(
			_popup.bind(POPUP.check[0], _sq_pos(k) + Vector2(SQ / 2, 0), POPUP.check[1]))
	if boss_power == "reforcos" and game.result == "" and game.turn == RemorseGame.WHITE:
		boss_moves += 1
		if boss_moves % Run.REINFORCE_EVERY == 0:
			_reinforce()   # na hora: é a vez do jogador, a IA não está pensando
	if game.result != "":
		get_tree().create_timer(1.1).timeout.connect(_open_end)


func _effect_popup(tag: String, s: int, info: Array, pos: Vector2) -> void:
	_popup(info[0], pos, info[1])
	var c := _sq_pos(s) + Vector2(16, 16)
	match tag:
		"absolved":
			_spark(c, 10)
		"absolve_start":
			_spark(c, 4)
		"guilt":
			for i in 3:
				particles.append({"pos": c + Vector2(randf_range(-8, 10), -6), "vel": Vector2(randf_range(-20, 20), -30),
					"t": 0.0, "life": 0.8, "color": C_TEARDROP, "size": 2, "kind": "drop", "grav": 200.0})


## Termina na hora uma animação de lance em andamento (antes de outro lance/desfazer).
func _finish_fx() -> void:
	if not move_fx.is_empty():
		_land()


func _restart() -> void:
	if ai != null:
		ai.abort()
	move_fx = {}
	game.reset()
	popups.clear()
	flying.clear()
	squash.clear()
	promo_pending = {}
	_deselect()
	_setup_match()


# ---------------------------------------------------------------- pausa e fim

func _open_pause() -> void:
	if pause_layer != null or end_layer != null:
		return
	_deselect()
	var vb := UI.overlay(self, "Pausa", 230)
	pause_layer = vb.get_meta("overlay")
	vb.add_child(UI.button("Continuar", _close_pause))
	if not run_mode:
		vb.add_child(UI.button("Reiniciar partida", func(): _restart(); _close_pause()))
	vb.add_child(UI.button("Como jogar", func(): Tutorial.open(pause_layer)))
	vb.add_child(UI.button("Configurações", func(): Panels.open_settings(pause_layer)))
	if run_mode:
		var retreat := UI.button("Bater em retirada", func():
			Run.end_battle("draw", _survivors())
			Fx.change_scene(RUN_SCENE))
		retreat.tooltip_text = "Volta ao mapa sem recompensa. Quem caiu não volta."
		vb.add_child(retreat)
	else:
		vb.add_child(UI.button("Menu principal", func(): Fx.change_scene(MENU_SCENE)))


func _close_pause() -> void:
	if pause_layer != null:
		pause_layer.queue_free()
		pause_layer = null


func _open_end() -> void:
	if end_layer != null or game.result == "":
		return
	_close_pause()
	var title := "Xeque-mate!" if game.result.begins_with("Xeque") else "Empate"
	if ai_color >= 0 and game.result.begins_with("Xeque"):
		title = "Você perdeu..." if game.turn != ai_color else "Você venceu!"
	if run_mode:
		_open_run_end()
		return
	var vb := UI.overlay(self, title, 260)
	end_layer = vb.get_meta("overlay")
	var msg := UI.label(game.result.trim_prefix("Xeque-mate! "))
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(msg)
	vb.add_child(UI.label("%d lances" % ceili(game.move_log.size() / 2.0), UI.FS_UI, UI.C_DIM))
	vb.add_child(UI.button("Jogar de novo", func(): _close_end(); _restart()))
	vb.add_child(UI.button("Ver tabuleiro", _close_end))
	vb.add_child(UI.button("Menu principal", func(): Fx.change_scene(MENU_SCENE)))


func _open_run_end() -> void:
	var won := game.result.begins_with("Xeque") or game.result.begins_with("Debandada")
	var outcome := "draw"
	if won:
		outcome = "win" if game.turn == ai_color else "loss"
	var fallen: Array = []
	var alive := {}
	for s in _survivors():
		alive[s.uid] = true
	for id in unit_of:
		if not alive.has(unit_of[id].uid):
			fallen.append(unit_of[id].name)
	Run.end_battle(outcome, _survivors())
	var title: String = {"win": "Vitória!", "loss": "Derrota...", "draw": "Empate"}[outcome]
	var vb := UI.overlay(self, title, 300)
	end_layer = vb.get_meta("overlay")
	var lines := game.result
	if outcome == "loss":
		lines = "O Rei caiu. A campanha termina aqui."
	elif outcome == "draw":
		lines = "Ninguém venceu. Vocês recuam para o acampamento."
	var msg := UI.label(lines)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD
	msg.custom_minimum_size.x = 280
	vb.add_child(msg)
	var fl := UI.label("Ninguém caiu." if fallen.is_empty() else "Caíram: " + ", ".join(fallen), UI.FS_UI, UI.C_DIM)
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fl.autowrap_mode = TextServer.AUTOWRAP_WORD
	fl.custom_minimum_size.x = 280
	vb.add_child(fl)
	vb.add_child(UI.button("Continuar", func(): Fx.change_scene(RUN_SCENE)))


func _close_end() -> void:
	if end_layer != null:
		end_layer.queue_free()
		end_layer = null
