// Faixa de terra do caminho: degradê com transparência nas bordas, um pouco à frente do chão.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;
void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z += 0.00004 * POSITION.w;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
	ROUGHNESS = 1.0;
}
