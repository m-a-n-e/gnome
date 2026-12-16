// Constantes e funções compartilhadas: vento e plano de recorte das árvores.
global uniform vec4 tree_plane;
global uniform float wind_time;

// leve relevo de madeira: ruído de veios (alongado na vertical) perturba a normal; sem textura
float bm_h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float bm_n(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(bm_h(i), bm_h(i + vec3(1, 0, 0)), f.x), mix(bm_h(i + vec3(0, 1, 0)), bm_h(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(bm_h(i + vec3(0, 0, 1)), bm_h(i + vec3(1, 0, 1)), f.x), mix(bm_h(i + vec3(0, 1, 1)), bm_h(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float bm_grain(vec3 p) {
	// eixos girados: a grade do ruído não se alinha com tábuas nem paredes
	vec3 q = vec3(dot(p, vec3(0.8, 0.36, -0.48)), dot(p, vec3(-0.6, 0.48, -0.64)), dot(p, vec3(0.0, 0.8, 0.6)));
	return bm_n(q * 2.3) * 0.5 + bm_n(q * vec3(8.0, 1.7, 8.0) + 7.1) * 0.35 + bm_n(q * 17.0 + 3.3) * 0.15;
}
vec3 bm_normal(vec3 n, vec3 vp, vec3 wp, float amp) {
	vec3 dpx = dFdx(vp); vec3 dpy = dFdy(vp);
	float h = bm_grain(wp) * amp; float hx = dFdx(h); float hy = dFdy(h);
	vec3 r1 = cross(dpy, n); vec3 r2 = cross(n, dpx); float det = dot(dpx, r1);
	vec3 g = sign(det) * (hx * r1 + hy * r2);
	return normalize(abs(det) * n - g);
}
