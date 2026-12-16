// Balanço no vento, como no tutorial "Making trees" do Godot: a cor de vértice vermelha diz quanto
// cada parte balança (0 no tronco de baixo, 1 nas pontas). Tronco e folhas usam a mesma conta,
// então as folhas acompanham os galhos.
uniform float sway_speed = 1.1;
uniform float sway_strength = 0.09;
uniform float sway_phase_len = 0.9;
vec3 balancar(vec3 v, float forca, float t) {
	float s = forca * sway_strength;
	v.x += sin(v.x * sway_phase_len * 1.123 + t * sway_speed) * s;
	v.y += sin(v.y * sway_phase_len + t * sway_speed * 1.12412) * s * 0.5;
	v.z += sin(v.z * sway_phase_len * 0.9123 + t * sway_speed * 1.3123) * s;
	return v;
}
