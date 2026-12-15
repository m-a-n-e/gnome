// Piso de tábuas do interior (textura pintada, coordenadas do mundo).
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D floor_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 3.2;
varying vec3 v_wp;
void vertex() { v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = texture(floor_tex, v_wp.xz / tile).rgb;
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.35;
}
