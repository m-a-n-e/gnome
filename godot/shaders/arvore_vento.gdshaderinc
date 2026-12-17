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
// troca suave para o cartão de longe: some pontilhado entre lod_min e lod_max, no padrão exatamente
// complementar ao do cartão (que aparece com o mesmo pontilhado do Godot), sem buraco nem sobreposição
uniform float lod_min = 63.0;
uniform float lod_max = 87.0;
// folhas no mesmo verde da grama (as cores do pacote são ignoradas nas folhas)
uniform vec4 verde_base : source_color = vec4(0.165, 0.455, 0.275, 1.0);
uniform vec4 verde_meio : source_color = vec4(0.345, 0.722, 0.361, 1.0);
uniform vec4 verde_ponta : source_color = vec4(0.651, 0.882, 0.518, 1.0);
varying float v_peso;
// troncos de madeira (as mesmas texturas da casa): metade das árvores com a madeira dos pilares e
// metade com a variação avermelhada, sorteado pela posição de cada árvore
uniform bool usa_madeira = false;
uniform sampler2D mad_a_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mad_a_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mad_b_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mad_b_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 mad_esc = vec2(0.64, 0.12);   // (ao longo do tronco, em volta): ladrilhos por unidade de UV
uniform float mad_brilho = 1.0;
varying flat float v_qual;
void vertex() {
	float h = clamp(VERTEX.y / altura, 0.0, 1.0);
	float r = clamp(length(VERTEX.xz) / (altura * 0.35), 0.0, 1.0);
	float peso = pow(h, 1.7) * (0.55 + 0.6 * r);
	v_peso = peso;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float esc = length(MODEL_MATRIX[0].xyz);
	v_qual = step(0.5, fract(sin(dot(floor(MODEL_MATRIX[3].xz * 2.0), vec2(12.9898, 78.233))) * 43758.5453));
	// árvores grandes balançam mais em metros (a conta do tutorial é para árvores pequenas)
	vec3 off = (balancar(wp, peso, TIME) - wp) * (0.6 + altura * 0.09);
#ifdef FOLHAS
	float ph = dot(wp, vec3(3.1, 2.3, 4.7));
	off += vec3(sin(TIME * 5.1 + ph), sin(TIME * 4.3 + ph * 1.3) * 0.5, cos(TIME * 4.7 + ph * 0.7)) * 0.045 * (0.3 + peso);
#endif
	VERTEX += transpose(mat3(MODEL_MATRIX)) * off / (esc * esc);
}
void fragment() {
	{
		float fd = length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz);
		float fade = clamp(smoothstep(lod_min, lod_max, fd), 0.0, 1.0);
		const vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);
		if (fade > 0.999 || fade >= fract(magic.z * fract(dot(FRAGCOORD.xy, magic.xy)))) discard;
		// encostado na câmera: some em pontilhado em vez de cortar (câmera perto do tronco/folhas)
		float perto = 1.0 - smoothstep(0.35, 1.1, -VERTEX.z);
		if (perto > 0.0 && perto >= fract(magic.z * fract(dot(FRAGCOORD.xy + 0.5, magic.xy)))) discard;
	}
	vec4 t = texture(tex, UV);
	// madeira: o veio da textura corre ao longo do tronco (UV.y), por isso u e v trocam
	vec2 tu = vec2(UV.y * mad_esc.x, UV.x * mad_esc.y);
#ifdef FOLHAS
	// claro/escuro vem da textura e da cor do pacote; o tom é o da grama; topo da copa mais claro
	float l = dot(t.rgb, vec3(0.3, 0.59, 0.11)) * (0.6 + 2.2 * dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)));
	vec3 c = mix(verde_base.rgb, verde_meio.rgb, smoothstep(0.12, 0.65, l));
	c = mix(c, verde_ponta.rgb, smoothstep(0.55, 1.0, l) * 0.45 + v_peso * 0.12);
	ALBEDO = c;
#else
	if (usa_madeira) {
		vec3 m = v_qual < 0.5 ? texture(mad_a_cor, tu).rgb : texture(mad_b_cor, tu).rgb;
		// cada espécie continua um pouco mais clara ou escura (cor do pacote), sem mudar o tom
		float l = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
		ALBEDO = m * mix(1.0, clamp(l / 0.45, 0.8, 1.25), 0.35) * mad_brilho;
	} else {
		ALBEDO = t.rgb * COLOR.rgb * brilho;
	}
#endif
#ifdef FOLHAS
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = corte;
	// (sem ALPHA_ANTIALIASING_EDGE: o alpha-to-coverage deixava valores inválidos na tela e o pós-processamento os espalhava)
	BACKLIGHT = ALBEDO * 0.2;
#else
	if (usa_madeira) {
		vec3 n = v_qual < 0.5 ? texture(mad_a_normal, tu).rgb : texture(mad_b_normal, tu).rgb;
		NORMAL_MAP = vec3(n.g, n.r, n.b);   // eixos trocados junto com a UV
	} else if (tem_normal) NORMAL_MAP = texture(tex_normal, UV).rgb;
#endif
	ROUGHNESS = 0.95;
}
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(0.3, 1.0, w * w) * ATTENUATION * LIGHT_COLOR / PI;
}
