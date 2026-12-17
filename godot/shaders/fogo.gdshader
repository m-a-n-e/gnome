// Chamas da lareira e da vela: cartões cruzados (arte/casa/gerar_casa.py, UV.y = altura na chama).
// A forma da chama e o tremor vêm daqui: língua que afina para cima, ondula com ruído subindo,
// núcleo amarelo-claro e bordas laranja/vermelhas. Soma luz (aditivo), não faz sombra.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/terreno.gdshaderinc"
uniform float forca = 1.0;
varying float v_sem;
void vertex() {
	v_sem = COLOR.r * 17.0;
	float h = 1.0 - UV.y;   // (a UV do glTF vem invertida em v)
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// a chama balança mais em cima
	VERTEX.x += sin(TIME * 7.0 + v_sem + h * 5.0) * 0.035 * h * h;
	VERTEX.z += cos(TIME * 6.1 + v_sem * 1.3 + h * 4.0) * 0.035 * h * h;
	VERTEX.y *= 0.85 + 0.2 * sin(TIME * 9.0 + v_sem) * sin(TIME * 4.3 + v_sem * 0.7);
}
void fragment() {
	float h = 1.0 - UV.y;
	vec2 p = vec2(UV.x - 0.5, h);
	// ruído subindo: deforma o contorno da língua
	float n = fbm(vec2(UV.x * 3.0 + v_sem, h * 2.5 - TIME * 2.4));
	float larg = 0.5 * pow(max(1.0 - h, 0.0), 0.75) * (0.75 + 0.5 * n);
	float forma = smoothstep(larg, larg * 0.35, abs(p.x + (n - 0.5) * 0.25 * h));
	forma *= smoothstep(0.0, 0.08, h) * (1.0 - smoothstep(0.75 + 0.2 * n, 1.0, h));
	float nucleo = smoothstep(0.55, 0.0, abs(p.x) / max(larg, 0.001)) * (1.0 - h);
	vec3 c = mix(vec3(0.9, 0.15, 0.02), vec3(1.0, 0.55, 0.08), smoothstep(0.0, 0.6, forma));
	c = mix(c, vec3(1.0, 0.92, 0.6), nucleo * 0.8);
	ALBEDO = c * forma * 2.2 * forca;
	ALPHA = clamp(forma, 0.0, 1.0);
}
