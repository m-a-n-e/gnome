// Árvores do pacote "Gravel Rally tree pack": textura do pacote × cor de vértice (que é a cor da estação),
// e o balanço no vento do tutorial "Making trees" do Godot. O peso do balanço vem da posição no modelo:
// nada no pé do tronco, cada vez mais para cima e para fora (galhos e copa).
#include "res://shaders/balanco.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool tem_normal = false;
uniform float altura = 10.0;     // altura do modelo (m)
uniform float corte = 0.4;       // recorte da folha pela transparência
uniform float brilho = 1.3;
// folhas no mesmo verde da grama (as cores do pacote são ignoradas nas folhas)
uniform vec4 verde_base : source_color = vec4(0.165, 0.455, 0.275, 1.0);
uniform vec4 verde_meio : source_color = vec4(0.345, 0.722, 0.361, 1.0);
uniform vec4 verde_ponta : source_color = vec4(0.651, 0.882, 0.518, 1.0);
varying float v_peso;
void vertex() {
	float h = clamp(VERTEX.y / altura, 0.0, 1.0);
	float r = clamp(length(VERTEX.xz) / (altura * 0.35), 0.0, 1.0);
	float peso = pow(h, 1.7) * (0.55 + 0.6 * r);
	v_peso = peso;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float esc = length(MODEL_MATRIX[0].xyz);
	// árvores grandes balançam mais em metros (a conta do tutorial é para árvores pequenas)
	vec3 off = (balancar(wp, peso, TIME) - wp) * (0.6 + altura * 0.09);
#ifdef FOLHAS
	float ph = dot(wp, vec3(3.1, 2.3, 4.7));
	off += vec3(sin(TIME * 5.1 + ph), sin(TIME * 4.3 + ph * 1.3) * 0.5, cos(TIME * 4.7 + ph * 0.7)) * 0.045 * (0.3 + peso);
#endif
	VERTEX += transpose(mat3(MODEL_MATRIX)) * off / (esc * esc);
}
void fragment() {
	vec4 t = texture(tex, UV);
#ifdef FOLHAS
	// claro/escuro vem da textura e da cor do pacote; o tom é o da grama; topo da copa mais claro
	float l = dot(t.rgb, vec3(0.3, 0.59, 0.11)) * (0.6 + 2.2 * dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)));
	vec3 c = mix(verde_base.rgb, verde_meio.rgb, smoothstep(0.12, 0.65, l));
	c = mix(c, verde_ponta.rgb, smoothstep(0.55, 1.0, l) * 0.45 + v_peso * 0.12);
	ALBEDO = c;
#else
	ALBEDO = t.rgb * COLOR.rgb * brilho;
#endif
#ifdef FOLHAS
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = corte;
	// (sem ALPHA_ANTIALIASING_EDGE: o alpha-to-coverage deixava valores inválidos na tela e o pós-processamento os espalhava)
	BACKLIGHT = ALBEDO * 0.2;
#else
	if (tem_normal) NORMAL_MAP = texture(tex_normal, UV).rgb;
#endif
	ROUGHNESS = 0.95;
}
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(0.3, 1.0, w * w) * ATTENUATION * LIGHT_COLOR / PI;
}
