// Vidro das janelas: transparente de verdade (dá para ver o interior e a luz passa), com reflexo do céu
// nas bordas (Fresnel), leve tom azul-esverdeado e umas manchinhas de sujeira. Não faz sombra.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
#include "res://shaders/terreno.gdshaderinc"
uniform vec3 tom : source_color = vec3(0.78, 0.88, 0.9);
// vista em corte (gnomo dentro da casa): 1 = some por cima das paredes e do lado da câmera; 2 = só por cima
uniform int cortavel = 0;
uniform float corte = 0.0;
uniform vec3 corte_centro = vec3(0.0);
uniform vec2 corte_dir = vec2(0.0, 1.0);
bool cortado(vec3 w, vec2 frag) {
	if (cortavel == 0 || corte <= 0.0) return false;
	float alto = smoothstep(corte_centro.y + 3.0, corte_centro.y + 3.25, w.y);
	float lado = 0.0;
	if (cortavel == 1) lado = smoothstep(0.85, 1.25, dot(w.xz - corte_centro.xz, corte_dir)) * smoothstep(corte_centro.y + 0.55, corte_centro.y + 0.75, w.y);
	float k = max(alto, lado) * corte;
	const vec3 mg = vec3(0.06711056, 0.00583715, 52.9829189);
	return k > 0.0 && k >= fract(mg.z * fract(dot(frag, mg.xy)));
}

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (cortado(w, FRAGCOORD.xy)) discard;
	float suja = smoothstep(0.55, 0.85, fbm(w.xz * 3.0 + w.y * 4.0)) * 0.25 + smoothstep(0.3, 0.0, UV.y - floor(UV.y)) * 0.0;
	ALBEDO = mix(tom, vec3(0.6, 0.58, 0.52), suja);
	ALPHA = clamp(0.08 + 0.55 * fres + suja * 0.35, 0.0, 0.85);
	ROUGHNESS = mix(0.04, 0.5, suja);
	SPECULAR = 0.75;
	METALLIC = 0.0;
}
