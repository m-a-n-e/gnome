// Chão: tem a mesma cor e as mesmas manchas da grama, e as rajadas de vento passam por ele também,
// para que de longe pareça um tapete de grama e não um chão liso.
shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/terreno.gdshaderinc"
uniform vec4 cor_meio : source_color = vec4(0.345, 0.722, 0.361, 1.0);
uniform vec4 cor_ponta : source_color = vec4(0.651, 0.882, 0.518, 1.0);
uniform vec4 cor_seca : source_color = vec4(0.725, 0.902, 0.561, 1.0);
uniform vec2 vento_dir = vec2(0.8, 0.6);
uniform vec3 centro = vec3(0.0);
varying vec3 v_w;
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = v_w.xz;
	float d = length(p - centro.xz);
	float m = mancha(p);
	vec3 ponta = mix(cor_ponta.rgb, cor_seca.rgb, smoothstep(0.55, 0.8, m));
	// mistura de meio e ponta como a grama vista de longe
	vec3 c = mix(cor_meio.rgb, ponta, 0.5);
	// textura de grama: grão fino e listras alongadas
	float g1 = fbm(p * vec2(6.0, 1.6));
	float g2 = vnoise(p * 21.0);
	c *= 0.9 + 0.12 * g1 + 0.06 * g2;
	// rajadas de vento clareando por onde passam
	vec2 wd = normalize(vento_dir);
	float raj = fbm(p * 0.07 - wd * TIME * 1.1);
	c *= 0.9 + 0.22 * raj * raj;
	// perto (debaixo das folhas) um pouco mais escuro
	c *= mix(0.75, 1.0, smoothstep(4.0, 30.0, d));
	ALBEDO = c * 0.95;
	ROUGHNESS = 1.0;
	// relevo do "tapete": normal perturbada pelo grão
	vec3 nw = normalize(vec3((g2 - 0.5) * 0.35, 1.0, (g1 - 0.5) * 0.35));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(nw, 0.0)).xyz, 0.35));
}

void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(0.35, 1.0, w * w) * ATTENUATION * LIGHT_COLOR / PI;
}
