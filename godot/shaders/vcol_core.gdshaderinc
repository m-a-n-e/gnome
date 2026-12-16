// Material base: cor por vértice (degradês do jogo) + tom, rugosidade e emissão.
#include "res://shaders/common.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_vcol = true;
uniform float rough = 0.9;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform bool glow_from_vcol = false;
uniform float alpha = 1.0;
uniform float bump = 0.0;
varying vec3 v_world;
void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
#ifdef TREE_CLIP
	if (dot(tree_plane.xyz, v_world) + tree_plane.w < 0.0) discard;
#endif
	vec3 c = (use_vcol ? COLOR.rgb : vec3(1.0)) * tint.rgb;
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	if (bump > 0.0) NORMAL = bm_normal(NORMAL, VERTEX, v_world, bump);
	EMISSION = emission_color.rgb * emission_energy * (glow_from_vcol ? COLOR.rgb : vec3(1.0));
#ifdef FADE
	ALPHA = alpha;
#endif
}
