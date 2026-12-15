// Árvores instanciadas: balançam no vento (mais no alto) e somem atrás do plano da câmera de dentro.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/common.gdshaderinc"
varying vec3 v_world;
void vertex() {
	vec2 o = MODEL_MATRIX[3].xz;
	float sc = length(MODEL_MATRIX[1].xyz);
	float k = max(0.0, VERTEX.y - 0.3);
	k *= k * sc;
	float t = wind_time;
	vec3 d = vec3(k * (0.035 * sin(t * 1.1 + o.x * 0.13 + o.y * 0.07) + 0.02 * sin(t * 0.5 + o.x * 0.03)), 0.0, k * 0.025 * sin(t * 0.9 - o.y * 0.11 + o.x * 0.05));
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += inverse(m) * d;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (dot(tree_plane.xyz, v_world) + tree_plane.w < 0.0) discard;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.5;
}
