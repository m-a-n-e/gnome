// Vidro das janelas: transparente de verdade (dá para ver o interior e a luz passa), com reflexo do céu
// nas bordas (Fresnel), leve tom azul-esverdeado e umas manchinhas de sujeira. Não faz sombra.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
#include "res://shaders/terreno.gdshaderinc"
uniform vec3 tom : source_color = vec3(0.78, 0.88, 0.9);

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float suja = smoothstep(0.55, 0.85, fbm(w.xz * 3.0 + w.y * 4.0)) * 0.25 + smoothstep(0.3, 0.0, UV.y - floor(UV.y)) * 0.0;
	ALBEDO = mix(tom, vec3(0.6, 0.58, 0.52), suja);
	ALPHA = clamp(0.08 + 0.55 * fres + suja * 0.35, 0.0, 0.85);
	ROUGHNESS = mix(0.04, 0.5, suja);
	SPECULAR = 0.75;
	METALLIC = 0.0;
}
