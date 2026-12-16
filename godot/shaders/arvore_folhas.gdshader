// Folhas: cartões com textura de cacho (recorte por alfa), balanço do tutorial "Making trees",
// luz atravessando as folhas (translucidez) e miolo da copa mais escuro.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://shaders/balanco.gdshaderinc"
uniform sampler2D folhas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cor_a : source_color = vec4(0.78, 0.24, 0.10, 1.0);
uniform vec4 cor_b : source_color = vec4(0.93, 0.46, 0.16, 1.0);
uniform vec4 cor_c : source_color = vec4(0.62, 0.12, 0.10, 1.0);
uniform vec4 translucidez : source_color = vec4(1.0, 0.55, 0.25, 1.0);
varying vec3 v_cor;
void vertex() {
	vec3 v = balancar(VERTEX, COLOR.r, TIME);
	// tremidinha extra das folhas
	v += vec3(sin(TIME * 3.1 + VERTEX.y * 7.0), 0.0, cos(TIME * 2.7 + VERTEX.x * 6.0)) * 0.025 * COLOR.r;
	VERTEX = v;
	float t = COLOR.g;
	v_cor = t < 0.5 ? mix(cor_c.rgb, cor_a.rgb, t * 2.0) : mix(cor_a.rgb, cor_b.rgb, (t - 0.5) * 2.0);
	v_cor *= mix(0.5, 1.0, COLOR.b);   // miolo da copa mais escuro
}
void fragment() {
	vec4 tx = texture(folhas, UV);
	ALBEDO = v_cor * (0.55 + 0.6 * tx.r);
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ROUGHNESS = 1.0;
	BACKLIGHT = translucidez.rgb * 0.45;
}
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(0.35, 1.0, w) * ATTENUATION * LIGHT_COLOR / PI;
}
