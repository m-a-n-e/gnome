// Tufos de grama na beirada do paredão (lá em cima): mesma cor da grama do campo, balançando no vento.
// Cada tufo é uma MultiMesh; UV.y = altura na folha (0 base, 1 ponta).
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/terreno.gdshaderinc"
uniform vec4 cor_base : source_color = vec4(0.165, 0.455, 0.275, 1.0);
uniform vec4 cor_meio : source_color = vec4(0.345, 0.722, 0.361, 1.0);
uniform vec4 cor_ponta : source_color = vec4(0.651, 0.882, 0.518, 1.0);
uniform vec4 cor_seca : source_color = vec4(0.725, 0.902, 0.561, 1.0);
uniform vec2 vento_dir = vec2(0.8, 0.6);
varying vec3 v_cor;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;   // pé do tufo
	float t = UV.y;
	vec2 wd = normalize(vento_dir);
	float raj = fbm(w.xz * 0.07 - wd * TIME * 1.1);
	float bal = (0.10 + 0.45 * raj * raj) + 0.06 * sin(TIME * 3.3 + w.x * 1.7 + w.z * 1.3 + VERTEX.x * 9.0);
	// empurra a ponta com o vento (no espaço do mundo, depois volta para o local)
	vec3 emp = vec3(wd.x, -0.15, wd.y) * bal * t * t * 0.35;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * emp);
	float m = mancha(w.xz);
	vec3 c = mix(cor_base.rgb, cor_meio.rgb, smoothstep(0.0, 0.55, t));
	vec3 ponta = mix(cor_ponta.rgb, cor_seca.rgb, smoothstep(0.55, 0.8, m));
	c = mix(c, ponta, smoothstep(0.35, 1.0, t) * 0.75);
	c *= 0.85 + 0.3 * hash12(floor(w.xz * 7.0) + VERTEX.xz * 3.0);
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.6, t));
	v_cor = c;
}
void fragment() {
	ALBEDO = v_cor;
	ROUGHNESS = 1.0;
	BACKLIGHT = v_cor * 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // luz igual dos dois lados, como a grama do campo
}
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(0.35, 1.0, w * w) * ATTENUATION * LIGHT_COLOR / PI;
}
