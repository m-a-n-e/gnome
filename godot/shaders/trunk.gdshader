// Tronco da casa: a parede do lado da câmera desce até a altura do corte; o que desce troca para a cor sem musgo.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/common.gdshaderinc"
varying vec3 v_cc;
varying float v_low;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = cut_height(wp);
	v_cc = CUSTOM0.rgb;
	v_low = wp.y > h + 0.004 ? 1.0 : 0.0;
	if (wp.y > h) VERTEX.y += (h + (wp.y - h) * 0.002) - wp.y;
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (v_low > 0.5) {
		if (v_cc.r < 0.0) discard;
		c = v_cc;
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.5;
}
