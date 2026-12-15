// Casca do tronco gerada no Tripo (malha game-ready, com textura).
// Corte do lado da câmera por fragmento (a malha é leve demais para descer vértices): acima da altura do corte
// nada é desenhado, e o avesso da casca que aparece por dentro vira o topo cortado da madeira.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = true;
uniform vec3 base_color : source_color = vec3(0.36, 0.22, 0.13);
uniform vec3 cut_color : source_color = vec3(0.62, 0.42, 0.25);
uniform vec3 cut_ring : source_color = vec3(0.46, 0.29, 0.16);
uniform float tint = 1.0;
varying vec3 v_wp;
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float h = cut_height(v_wp);
	if (v_wp.y > h) discard;
	bool cap = !FRONT_FACING && cut_amt > 0.001 && v_wp.y > h - 3.0 && length(v_wp.xz) > 5.4;
	if (cap) {
		// avesso visto pelo corte: madeira cortada com anéis, normal para cima
		float r = length(v_wp.xz);
		float ring = 0.5 + 0.5 * sin(r * 9.0 + sin(atan(v_wp.x, v_wp.z) * 5.0) * 0.6);
		ALBEDO = mix(cut_color, cut_ring, smoothstep(0.55, 0.95, ring) * 0.6);
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		ROUGHNESS = 0.92;
	} else if (use_tex) {
		ALBEDO = texture(albedo_tex, UV).rgb * tint;
		vec3 rm = texture(rm_tex, UV).rgb;
		ROUGHNESS = clamp(rm.g, 0.5, 1.0);
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	} else {
		float n = 0.5 + 0.5 * sin(v_wp.y * 7.0 + sin(atan(v_wp.x, v_wp.z) * 40.0) * 1.5);
		ALBEDO = base_color * (0.85 + 0.25 * n);
		ROUGHNESS = 0.9;
	}
	SPECULAR = 0.4;
}
