// Céu azul com nuvens brancas fofas e sol.
shader_type sky;
#include "res://shaders/terreno.gdshaderinc"
uniform vec3 sol_dir = vec3(0.4, 0.6, -0.5);
uniform vec4 topo : source_color = vec4(0.16, 0.38, 0.82, 1.0);
uniform vec4 horizonte : source_color = vec4(0.70, 0.84, 0.98, 1.0);
uniform vec4 chao : source_color = vec4(0.70, 0.84, 0.98, 1.0);
void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	vec3 c = mix(horizonte.rgb, topo.rgb, pow(smoothstep(-0.02, 0.7, y), 0.6));
	if (y > 0.0) {
		vec2 p = d.xz / (y + 0.12) * 1.6 + vec2(TIME * 0.006, TIME * 0.002);
		float n = fbm(p * 1.2) * 0.65 + fbm(p * 3.1 + 4.0) * 0.35;
		float nuv = smoothstep(0.5, 0.72, n) * smoothstep(0.0, 0.18, y);
		float lado = clamp(dot(normalize(vec3(d.x, 0.0, d.z)), normalize(vec3(sol_dir.x, 0.0, sol_dir.z))) * 0.5 + 0.5, 0.0, 1.0);
		vec3 cn = mix(vec3(0.80, 0.84, 0.92), vec3(1.0), smoothstep(0.55, 0.8, n) * 0.6 + lado * 0.3);
		c = mix(c, cn, nuv * 0.92);
	} else {
		c = mix(horizonte.rgb, chao.rgb, smoothstep(0.0, -0.15, y));
	}
	float s = max(dot(d, normalize(sol_dir)), 0.0);
	c += vec3(1.0, 0.92, 0.75) * (pow(s, 900.0) * 6.0 + pow(s, 12.0) * 0.18);
	COLOR = c;
}
