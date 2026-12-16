// Folhas: muitos cartões com um cacho denso de folhinhas; cada folhinha tem o seu tom (canal G da textura)
// e um degradê da base para a ponta (canal R). Balanço do tutorial "Making trees" + rajadas + tremor das folhas,
// luz atravessando as folhas e miolo da copa mais escuro.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://shaders/balanco.gdshaderinc"
uniform sampler2D folhas : filter_linear_mipmap, repeat_disable;   // dados (não é cor)
uniform vec4 cor_a : source_color = vec4(0.784, 0.251, 0.110, 1.0);
uniform vec4 cor_b : source_color = vec4(0.898, 0.416, 0.149, 1.0);
uniform vec4 cor_c : source_color = vec4(0.549, 0.110, 0.078, 1.0);
uniform vec4 cor_d : source_color = vec4(0.949, 0.627, 0.235, 1.0);
uniform vec4 translucidez : source_color = vec4(1.0, 0.55, 0.25, 1.0);
varying float v_tom;
varying float v_dentro;
void vertex() {
	vec3 v = balancar(VERTEX, COLOR.r, TIME);
	// tremor das folhas: rápido e pequeno, diferente em cada cartão
	float ph = COLOR.g * 40.0;
	v += vec3(sin(TIME * 5.3 + ph + VERTEX.y * 5.0), sin(TIME * 4.1 + ph) * 0.6, cos(TIME * 4.7 + ph + VERTEX.x * 5.0)) * 0.05 * COLOR.r;
	VERTEX = v;
	v_tom = COLOR.g;
	v_dentro = COLOR.b;
}
vec3 paleta(float t) {
	t = fract(t);
	if (t < 0.35) return mix(cor_c.rgb, cor_a.rgb, t / 0.35);
	if (t < 0.75) return mix(cor_a.rgb, cor_b.rgb, (t - 0.35) / 0.4);
	if (t < 0.9) return mix(cor_b.rgb, cor_d.rgb, (t - 0.75) / 0.15);
	return mix(cor_d.rgb, cor_c.rgb, (t - 0.9) / 0.1);
}
void fragment() {
	vec4 tx = texture(folhas, UV);
	vec3 c = paleta(tx.g * 0.75 + v_tom * 0.35);
	c *= 0.45 + 0.7 * tx.r;                 // base da folha escura, ponta clara
	c *= mix(0.45, 1.0, v_dentro);          // miolo da copa mais escuro
	ALBEDO = c;
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ROUGHNESS = 1.0;
	BACKLIGHT = translucidez.rgb * 0.3 * v_dentro;
}
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(0.3, 1.0, w) * ATTENUATION * LIGHT_COLOR / PI;
}
