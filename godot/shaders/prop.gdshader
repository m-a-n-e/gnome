// Objetos do Tripo (porta, moldura, poste, janela, lanterna, degraus): textura pintada.
// glow: partes amarelas-claras da textura (vidro das lanternas/janelas) brilham à noite.
// cut: some acima da altura do corte da parede (itens presos na parede do lado da câmera).
shader_type spatial;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal = false;
uniform bool cut = false;
uniform float glow = 0.0;
uniform float tint = 1.0;
varying vec3 v_wp;
void vertex() { v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (cut && v_wp.y > cut_height(v_wp)) discard;
	vec3 a = texture(albedo_tex, UV).rgb;
	ALBEDO = a * tint;
	vec3 rm = texture(rm_tex, UV).rgb;
	ROUGHNESS = clamp(rm.g, 0.35, 1.0);
	METALLIC = clamp(rm.b, 0.0, 1.0);
	if (has_normal) { NORMAL_MAP = texture(normal_tex, UV).rgb; NORMAL_MAP_DEPTH = 1.0; }
	if (glow > 0.0) {
		float warm = smoothstep(0.62, 0.9, a.r) * smoothstep(0.42, 0.7, a.g) * (1.0 - smoothstep(0.45, 0.75, a.b));
		EMISSION = a * warm * glow;
	}
}
