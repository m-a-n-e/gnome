// Céu azul com nuvens brancas fofas e sol.
shader_type sky;
#include "res://shaders/terreno.gdshaderinc"
uniform vec3 sol_dir = vec3(0.4, 0.6, -0.5);
uniform vec4 topo : source_color = vec4(0.247, 0.525, 0.878, 1.0);
uniform vec4 horizonte : source_color = vec4(0.706, 0.847, 0.949, 1.0);
uniform vec4 chao : source_color = vec4(0.624, 0.816, 0.659, 1.0);
void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	vec3 c = mix(horizonte.rgb, topo.rgb, pow(smoothstep(-0.02, 0.7, y), 0.6));
	if (y > 0.0) {
		vec2 p = d.xz / (y + 0.12) * 1.6 + vec2(TIME * 0.006, TIME * 0.002);
		float n = fbm(p * 1.2) * 0.65 + fbm(p * 3.1 + 4.0) * 0.35;
		// nuvens de desenho: borda definida, miolo branco e parte de baixo lilás
		float nuv = smoothstep(0.47, 0.5, n) * smoothstep(0.0, 0.1, y);
		vec3 cn = mix(vec3(0.74, 0.76, 0.95), vec3(1.0), smoothstep(0.52, 0.66, n));
		c = mix(c, cn, nuv);
	} else {
		c = mix(horizonte.rgb, chao.rgb, smoothstep(0.0, -0.15, y));
	}
	float s = max(dot(d, normalize(sol_dir)), 0.0);
	c += vec3(1.0, 0.92, 0.75) * (pow(s, 900.0) * 6.0 + pow(s, 12.0) * 0.18);
	COLOR = c;
}
