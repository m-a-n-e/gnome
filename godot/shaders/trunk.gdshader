// Tronco da casa: a parede do lado da câmera desce até a altura do corte; o que desce troca para a cor sem musgo.
// Com use_rim, a parede interna termina na borda da casca do Tripo (rim_tex: altura da borda por ângulo).
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/common.gdshaderinc"
uniform bool use_rim = false;
uniform sampler2D rim_tex : filter_linear, repeat_enable;
uniform bool use_wall_tex = false;
uniform sampler2D wall_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wall_tiles = 12.0;   // repetições na volta toda (inteiro: emenda sem costura)
uniform float wall_tile_h = 2.93;  // altura de uma repetição (m)
varying vec3 v_wp0;
varying vec3 v_cc;
varying float v_low;
varying float v_over;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = cut_height(wp);
	v_cc = CUSTOM0.rgb;
	v_low = wp.y > h + 0.004 ? 1.0 : 0.0;
	v_over = -1.0;
	v_wp0 = wp;
	if (use_rim) {
		float u = fract(atan(wp.x, wp.z) / 6.2831853 + 1.0);
		v_over = wp.y - textureLod(rim_tex, vec2(u, 0.5), 0.0).r;
	}
	if (wp.y > h) VERTEX.y += (h + (wp.y - h) * 0.002) - wp.y;
}
void fragment() {
	if (use_rim && v_over > 0.0) discard;
	vec3 c = COLOR.rgb;
	if (use_wall_tex) {
		vec2 uv = vec2(fract(atan(v_wp0.x, v_wp0.z) / 6.2831853 + 1.0) * wall_tiles, -v_wp0.y / wall_tile_h);
		c = textureGrad(wall_tex, uv, dFdx(v_wp0.xy) * 0.3, dFdy(v_wp0.xy) * 0.3).rgb;
		c *= mix(0.78, 1.0, smoothstep(0.0, 1.2, v_wp0.y));   // pé da parede mais escuro
	}
	if (v_low > 0.5) {
		if (v_cc.r < 0.0) discard;
		c = v_cc;
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.5;
}
