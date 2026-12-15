// Tufos de grama instanciados com vento: rajadas lentas + tremida rápida, mais forte na ponta.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/common.gdshaderinc"
void vertex() {
	vec2 o = MODEL_MATRIX[3].xz;
	vec3 c0 = MODEL_MATRIX[0].xyz, c2 = MODEL_MATRIX[2].xyz;
	float k = VERTEX.y * VERTEX.y * length(MODEL_MATRIX[1].xyz) * 1.7;
	float t = wind_time, gust = sin(t * 0.6 + o.x * 0.05 + o.y * 0.035);
	vec3 d = vec3(k * (0.1 * sin(t * 1.9 + o.x * 0.35 + o.y * 0.21) + 0.08 * gust + 0.05), 0.0, k * (0.07 * sin(t * 1.5 + o.x * 0.23 - o.y * 0.31) + 0.035 * gust));
	VERTEX.x += dot(c0, d) / dot(c0, c0);
	VERTEX.z += dot(c2, d) / dot(c2, c2);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.5;
}
