# Interface: acabamento de tela, aviso de interação, relógio, créditos e o menu de pausa no estilo pergaminho e madeira.
extends CanvasLayer

signal play_pressed
signal restart_pressed

const PARCH := Color("#f4ead2")
const WOOD := Color("#7a5232")
const WOOD_DARK := Color("#4e3421")
const INK := Color("#4a3020")

var post: ColorRect
var prompt: Label
var prompt_box: PanelContainer
var clock: Label
var overlay: Control
var title: Label
var sub: Label
var b_play: Button
var b_restart: Button

func _ready() -> void:
	layer = 5
	# acabamento de tela
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new(); pm.shader = load("res://shaders/post.gdshader")
	post.material = pm
	add_child(post)
	# aviso "E: abrir a porta"
	prompt_box = PanelContainer.new()
	prompt_box.add_theme_stylebox_override("panel", box(Color("#f3ead6f0"), WOOD, 3, 14, Vector4(16, 6, 16, 6), Color("#5a3b23"), 4))
	prompt = Label.new(); prompt.add_theme_color_override("font_color", INK); prompt.add_theme_font_size_override("font_size", 18)
	prompt_box.add_child(prompt)
	prompt_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH; prompt_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt_box.offset_bottom = -64
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_box.visible = false
	add_child(prompt_box)
	# relógio
	clock = Label.new()
	clock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	clock.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	clock.offset_right = -16; clock.offset_top = 12
	clock.add_theme_color_override("font_color", Color("#f3ead6"))
	clock.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	clock.add_theme_constant_override("shadow_offset_y", 1)
	clock.add_theme_font_size_override("font_size", 15)
	add_child(clock)
	# créditos do modelo do gnomo
	var credit := Label.new()
	credit.text = "Gnomo: adaptado de “Christmas Gnome Ornament” por Stlify AI · CC BY-NC 4.0"
	credit.add_theme_font_size_override("font_size", 11); credit.add_theme_color_override("font_color", INK)
	var cbox := PanelContainer.new(); cbox.add_theme_stylebox_override("panel", box(Color("#f3ead6cc"), Color(0, 0, 0, 0), 0, 8, Vector4(10, 4, 10, 4)))
	cbox.add_child(credit); cbox.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cbox.grow_vertical = Control.GROW_DIRECTION_BEGIN; cbox.offset_left = 12; cbox.offset_bottom = -8
	cbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cbox)
	build_pause()

func box(bg: Color, border: Color, bw: int, radius: int, pad: Vector4, shadow := Color(0, 0, 0, 0), shadow_y := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = border; s.set_border_width_all(bw); s.set_corner_radius_all(radius)
	s.content_margin_left = pad.x; s.content_margin_top = pad.y; s.content_margin_right = pad.z; s.content_margin_bottom = pad.w
	if shadow.a > 0:
		s.shadow_color = shadow; s.shadow_size = 1; s.shadow_offset = Vector2(0, shadow_y)
	return s

func build_pause() -> void:
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.color = Color("#16200fb0")
	overlay.add_child(dim)
	var center := CenterContainer.new(); center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var card := PanelContainer.new()
	var cs := box(PARCH, WOOD, 7, 26, Vector4(30, 34, 30, 24), Color(0.31, 0.2, 0.13, 1.0), 10)
	card.add_theme_stylebox_override("panel", cs)
	card.custom_minimum_size = Vector2(440, 0)
	center.add_child(card)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	# chapéu vermelho em cima do cartão
	var hat := Control.new(); hat.custom_minimum_size = Vector2(0, 6)
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(28, 0), Vector2(14, 34), Vector2(2, 70), Vector2(28, 78), Vector2(54, 70), Vector2(42, 34)])
	poly.vertex_colors = PackedColorArray([Color("#e0453a"), Color("#d23a2f"), Color("#b8241d"), Color("#b8241d"), Color("#b8241d"), Color("#d8402f")])
	poly.position = Vector2(192, -100); poly.rotation = -0.1
	hat.add_child(poly); v.add_child(hat)
	title = Label.new(); title.text = "Gnomo na Torre"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36); title.add_theme_color_override("font_color", Color("#5a3b23"))
	v.add_child(title)
	sub = Label.new(); sub.text = "Um gnomo, uma árvore e muitos cogumelos."; sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16); sub.add_theme_color_override("font_color", Color("#7a5a3c"))
	v.add_child(sub)
	b_play = make_button("Jogar", false); b_play.pressed.connect(func(): play_pressed.emit())
	b_restart = make_button("Recomeçar", true); b_restart.pressed.connect(func(): restart_pressed.emit())
	v.add_child(b_play); v.add_child(b_restart)
	var grid := GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12); grid.add_theme_constant_override("v_separation", 6)
	for row in [["W A S D", "andar"], ["Espaço", "pular"], ["Shift", "correr"], ["E", "abrir e fechar a porta (lá fora, clique nela)"],
			["Mouse", "olhar em volta, lá fora"], ["Roda", "aproximar e afastar"], ["E", "perto do carro: entrar e sair"],
			["W S A D", "no carro: acelerar, ré e virar (Espaço freia)"], ["T", "segurar para o tempo passar rápido"], ["Esc P", "pausar"]]:
		var keys := HBoxContainer.new(); keys.add_theme_constant_override("separation", 3)
		for k in row[0].split(" "):
			var kb := PanelContainer.new()
			var ks := box(Color("#fffaf0"), Color("#a8865e"), 2, 7, Vector4(7, 1, 7, 1))
			ks.border_width_bottom = 4
			kb.add_theme_stylebox_override("panel", ks)
			var kl := Label.new(); kl.text = k; kl.add_theme_font_size_override("font_size", 12); kl.add_theme_color_override("font_color", INK)
			kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			kb.add_child(kl); keys.add_child(kb)
		grid.add_child(keys)
		var d := Label.new(); d.text = row[1]; d.add_theme_font_size_override("font_size", 14); d.add_theme_color_override("font_color", INK)
		grid.add_child(d)
	var m := MarginContainer.new(); m.add_theme_constant_override("margin_top", 10); m.add_child(grid)
	v.add_child(m)

func make_button(t: String, ghost: bool) -> Button:
	var b := Button.new(); b.text = t
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", 20)
	var c0 := Color("#e6d6b5") if ghost else Color("#a87244")
	var n := box(c0, Color("#5a3b23"), 3, 16, Vector4(12, 8, 12, 8), WOOD_DARK, 5)
	var hv := box(c0.lightened(0.08), Color("#5a3b23"), 3, 16, Vector4(12, 8, 12, 8), WOOD_DARK, 5)
	var pr := box(c0.darkened(0.08), Color("#5a3b23"), 3, 16, Vector4(12, 10, 12, 6), WOOD_DARK, 2)
	b.add_theme_stylebox_override("normal", n); b.add_theme_stylebox_override("hover", hv); b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var fc := Color("#5a3b23") if ghost else Color("#fbf2df")
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(s, fc)
	return b

func show_start() -> void:
	title.text = "Gnomo na Torre"; sub.text = "Um gnomo, uma árvore e muitos cogumelos."
	b_play.text = "Jogar"; b_restart.visible = false; overlay.visible = true

func show_pause() -> void:
	title.text = "Pausado"; sub.text = "O gnomo está esperando você."
	b_play.text = "Continuar"; b_restart.visible = true; overlay.visible = true

func hide_pause() -> void:
	overlay.visible = false

func set_prompt(t: String) -> void:
	if prompt.text != t:
		prompt.text = t
		prompt_box.visible = t != ""

func set_clock(t: String) -> void:
	if clock.text != t: clock.text = t

func set_night(n: float) -> void:
	(post.material as ShaderMaterial).set_shader_parameter("night", n)
