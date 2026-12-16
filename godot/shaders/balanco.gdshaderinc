// Balanço no vento, como no tutorial "Making trees" do Godot: a cor de vértice vermelha diz quanto
// cada parte balança (0 no tronco de baixo, 1 nas pontas). Tronco e folhas usam a mesma conta,
// então as folhas acompanham os galhos. Por cima, rajadas que vêm e vão e empurram a copa a favor do vento.
uniform float sway_speed = 1.3;
uniform float sway_strength = 0.16;
uniform float sway_phase_len = 0.9;
uniform vec2 vento = vec2(0.8, 0.6);
vec3 balancar(vec3 v, float forca, float t) {
	vec3 o = v;
	// rajada: forte e fraca em ondas que atravessam o campo
	float raj = 0.55 + 0.45 * sin(t * 0.55 + dot(o.xz, vec2(0.045, 0.03))) * sin(t * 0.23 + 1.7 + o.x * 0.01);
	float s = forca * sway_strength * (0.6 + 0.9 * raj);
	v.x += sin(o.x * sway_phase_len * 1.123 + t * sway_speed) * s;
	v.y += sin(o.y * sway_phase_len + t * sway_speed * 1.12412) * s * 0.5;
	v.z += sin(o.z * sway_phase_len * 0.9123 + t * sway_speed * 1.3123) * s;
	// inclina a favor do vento quando a rajada aperta
	vec2 w = normalize(vento);
	v.xz += w * forca * forca * raj * 0.32;
	return v;
}
