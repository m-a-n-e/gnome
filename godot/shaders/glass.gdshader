// Vidro: quase transparente (lanternas, faróis, janelas); o brilho fica na lâmpada.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
#include "res://shaders/common.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha = 0.14;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform float rough = 0.05;
void fragment() {
	ALBEDO = tint.rgb * 0.06;  // quase sem cor própria: a luz da lâmpada não deixa o vidro branco
	ALPHA = alpha;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	EMISSION = emission_color.rgb * emission_energy;
}
