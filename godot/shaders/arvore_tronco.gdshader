// Tronco, galhos e raízes: casca clara (bege embaixo, cinza-lilás em cima) com estrias verticais.
shader_type spatial;
render_mode world_vertex_coords, specular_disabled;
#include "res://shaders/balanco.gdshaderinc"
#include "res://shaders/terreno.gdshaderinc"
uniform vec4 cor_base : source_color = vec4(0.86, 0.80, 0.68, 1.0);
uniform vec4 cor_alta : source_color = vec4(0.62, 0.56, 0.60, 1.0);
varying float v_y;
varying vec2 v_uv;
void vertex() {
	v_y = VERTEX.y - NODE_POSITION_WORLD.y;
	VERTEX = balancar(VERTEX, COLOR.r, TIME);
	v_uv = UV;
}
void fragment() {
	float estria = vnoise(vec2(v_uv.x * 26.0, v_uv.y * 3.0));
	float man = fbm(v_uv * vec2(6.0, 2.0));
	vec3 c = mix(cor_base.rgb, cor_alta.rgb, smoothstep(0.6, 2.6, v_y));
	c *= 0.82 + 0.22 * estria + 0.12 * man;
	c *= mix(0.65, 1.0, smoothstep(-0.1, 0.5, v_y));   // escurece onde entra no chão
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(0.3, 1.0, w * w) * ATTENUATION * LIGHT_COLOR / PI;
}
