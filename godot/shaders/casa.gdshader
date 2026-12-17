// Casa do gnomo (arte/casa/gerar_casa.py). Um shader com modos:
//   0 textura (madeira, reboco, telha, pedra, porta) x tom; a cor do vértice (R) escurece o lado de dentro
//   1 rodelas de tronco: cor do vértice R = 1 no topo (anéis) e 0 na lateral (casca das árvores do jogo)
//   2 cor do vértice (flores)      3 cor lisa (ferro, calha, barro, água)
//   4 musgo (as cores da grama)    5 fogo (brilha e tremula)    6 brasas (vermelhas, pulsando)
// Em todos (menos fogo) cresce musgo nas superfícies viradas para cima, com a cor da grama do campo.
shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;   // dupla face: peças finas (telhas, tábuas) não somem vistas por trás
#include "res://shaders/terreno.gdshaderinc"

uniform int modo = 0;
uniform sampler2D tex_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_cor2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // casca (modo 1)
uniform sampler2D tex_normal2 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 uv_esc = vec2(0.5, 0.5);
uniform vec2 uv_esc2 = vec2(1.0, 1.0);
uniform bool gira2 = false;      // modo 1: veio da textura 2 ao longo de v (toras)
uniform vec3 tom : source_color = vec3(1.0);
uniform vec3 tom2 : source_color = vec3(1.0);
uniform float musgo = 0.0;          // quanto musgo cresce nas partes viradas para cima
uniform float aspereza = 0.85;
uniform float metal = 0.0;
uniform float normal_forca = 1.0;
uniform float noite = 0.0;
uniform vec4 cor_base : source_color = vec4(0.165, 0.455, 0.275, 1.0);
uniform vec4 cor_meio : source_color = vec4(0.345, 0.722, 0.361, 1.0);
uniform vec4 cor_ponta : source_color = vec4(0.651, 0.882, 0.518, 1.0);
uniform vec4 cor_seca : source_color = vec4(0.725, 0.902, 0.561, 1.0);


// vista em corte (gnomo dentro da casa): 1 = some por cima das paredes e do lado da câmera; 2 = só por cima
uniform int cortavel = 0;
uniform float corte = 0.0;
uniform vec3 corte_centro = vec3(0.0);
uniform vec2 corte_dir = vec2(0.0, 1.0);
bool cortado(vec3 w, vec2 frag) {
	if (cortavel == 0 || corte <= 0.0) return false;
	float alto = smoothstep(corte_centro.y + 3.0, corte_centro.y + 3.25, w.y);
	float lado = 0.0;
	if (cortavel == 1) lado = smoothstep(0.85, 1.25, dot(w.xz - corte_centro.xz, corte_dir)) * smoothstep(corte_centro.y + 0.55, corte_centro.y + 0.75, w.y);
	float k = max(alto, lado) * corte;
	const vec3 mg = vec3(0.06711056, 0.00583715, 52.9829189);
	return k > 0.0 && k >= fract(mg.z * fract(dot(frag, mg.xy)));
}

varying vec3 v_w;
varying vec3 v_nw;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 cor_grama(vec2 p, float claro) {
	float m = mancha(p);
	vec3 ponta = mix(cor_ponta.rgb, cor_seca.rgb, smoothstep(0.55, 0.8, m));
	vec3 c = mix(cor_base.rgb, cor_meio.rgb, 0.55 + 0.45 * claro);
	return mix(c, ponta, 0.35 * claro);
}

void fragment() {
	// encostado na câmera: some em pontilhado em vez de cortar
	const vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);
	float perto = 1.0 - smoothstep(0.35, 1.1, -VERTEX.z);
	if (perto > 0.0 && perto >= fract(magic.z * fract(dot(FRAGCOORD.xy, magic.xy)))) discard;
	if (cortado(v_w, FRAGCOORD.xy)) discard;

	vec3 nw = normalize(v_nw);
	vec3 alb = tom; vec3 nm = vec3(0.5, 0.5, 1.0); float rough = aspereza; float escurece = 1.0;
	if (modo == 0) {
		alb = texture(tex_cor, UV * uv_esc).rgb * tom * COLOR.rgb;   // cor do vértice: tom de cada pedra / lado de dentro
		nm = texture(tex_normal, UV * uv_esc).rgb;
		escurece = COLOR.r;
	} else if (modo == 1) {
		if (COLOR.r > 0.5) { alb = texture(tex_cor, UV).rgb * tom; nm = texture(tex_normal, UV).rgb; }
		else {
			vec2 u2 = (gira2 ? UV.yx : UV) * uv_esc2;
			alb = texture(tex_cor2, u2).rgb * tom2; nm = texture(tex_normal2, u2).rgb;
			if (gira2) nm = vec3(nm.g, nm.r, nm.b);
		}
	} else if (modo == 2) {
		alb = COLOR.rgb;
		BACKLIGHT = COLOR.rgb * 0.35;
	} else if (modo == 3) {
		alb = tom;
	} else if (modo == 4) {
		// musgo: fofo, cor da grama com manchas e um pouco de luz atravessando
		float f = fbm(v_w.xz * 3.0 + v_w.y * 2.0);
		float g = vnoise(v_w.xz * 22.0 + v_w.y * 17.0);
		alb = cor_grama(v_w.xz, f) * (0.72 + 0.35 * g);
		nm = vec3(0.5 + (g - 0.5) * 0.5, 0.5 + (f - 0.5) * 0.5, 1.0);
		BACKLIGHT = alb * 0.3;
		rough = 1.0;
	} else if (modo == 6) {
		// brasas: carvão escuro com rachaduras em brasa que pulsam devagar
		float n = fbm(v_w.xz * 18.0 + v_w.y * 9.0 + TIME * 0.3);
		float pulsa = 0.6 + 0.4 * sin(TIME * 2.3 + COLOR.r * 20.0) * sin(TIME * 1.1 + v_w.x * 13.0);
		alb = vec3(0.05, 0.04, 0.035);
		EMISSION = vec3(1.0, 0.32, 0.05) * smoothstep(0.35, 0.75, n) * COLOR.r * pulsa * 2.5;
		rough = 1.0;
	} else {
		float pisca = 0.75 + 0.25 * sin(TIME * 13.0 + v_w.y * 9.0) * sin(TIME * 7.3 + v_w.x * 5.0);
		vec3 c = mix(vec3(1.0, 0.35, 0.05), vec3(1.0, 0.85, 0.4), clamp(1.0 - UV.y, 0.0, 1.0));
		alb = vec3(0.0); EMISSION = c * 3.0 * pisca; rough = 1.0;
	}
	// musgo crescendo nas superfícies viradas para cima (telhado, vigas, pedras)
	if (musgo > 0.0 && modo != 4) {
		float cima = smoothstep(0.25, 0.75, nw.y);
		float n = fbm(v_w.xz * 0.9 + v_w.y * 0.6);
		float n2 = vnoise(v_w.xz * 6.0 + v_w.y * 3.0);
		// manchas: um ruído largo decide onde tem musgo, o fino recorta a borda
		float larga = fbm(v_w.xz * 0.35 + v_w.y * 0.25 + 4.0);
		float m = smoothstep(0.72 - musgo * 0.4, 0.8 - musgo * 0.4, larga * 0.8 + n * 0.25 + n2 * 0.12) * cima;
		m *= step(0.7, escurece);    // não cresce do lado de dentro (paredes de dentro têm cor 0.62)
		alb = mix(alb, cor_grama(v_w.xz, n2) * (0.75 + 0.3 * n2), m);
		nm = mix(nm, vec3(0.5 + (n2 - 0.5) * 0.4, 0.5, 1.0), m);
		rough = mix(rough, 1.0, m);
	}
	if (!FRONT_FACING) NORMAL = -NORMAL;   // lado de trás de peça fina: luz do lado certo
	ALBEDO = alb * (modo == 0 ? 1.0 : escurece);
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_forca;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
}
