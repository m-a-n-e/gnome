// Altura do terreno: igual a scripts/terreno.gd
const float T_A = 1.7;
float terreno_h(vec2 p) {
	float x = p.x; float z = p.y;
	return T_A * (2.4 * sin(x * 0.021 + 0.6) * cos(z * 0.017 - 0.3)
		+ 1.3 * sin((x * 0.6 + z) * 0.033 + 1.7)
		+ 0.7 * cos((x - z * 0.8) * 0.051 + 0.4)
		+ 0.35 * sin(x * 0.083 + z * 0.061 + 2.1));
}
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { s += vnoise(p) * a; p = p * 2.03 + vec2(17.1, 9.3); a *= 0.5; }
	return s;
}
// manchas de cor da grama (mesmas no chão e nas folhas)
float mancha(vec2 p) { return fbm(p * 0.045); }
