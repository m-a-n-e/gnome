// Chão: perto fica escuro (é o pé da grama); longe assume a cor do topo da grama, como um tapete.
shader_type spatial;
render_mode diffuse_burley;
#include "res://shaders/terreno.gdshaderinc"
uniform vec4 cor_perto : source_color = vec4(0.13, 0.27, 0.04, 1.0);
uniform vec4 cor_longe : source_color = vec4(0.30, 0.52, 0.08, 1.0);
uniform vec4 cor_seca : source_color = vec4(0.42, 0.50, 0.12, 1.0);
uniform vec3 centro = vec3(0.0);
varying vec3 v_w;
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = length(v_w.xz - centro.xz);
	float m = mancha(v_w.xz);
	vec3 longe = mix(cor_longe.rgb, cor_seca.rgb, smoothstep(0.55, 0.8, m) * 0.7);
	longe *= 0.85 + 0.3 * fbm(v_w.xz * 0.35);
	ALBEDO = mix(cor_perto.rgb * (0.8 + 0.4 * fbm(v_w.xz * 2.0)), longe, smoothstep(14.0, 36.0, d));
	ROUGHNESS = 0.9;
	SPECULAR = 0.05;
}
