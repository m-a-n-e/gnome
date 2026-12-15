// Constantes e funções compartilhadas: corte da parede do tronco (mesmas regras do protótipo).
global uniform float cut_yaw;
global uniform float cut_amt;
global uniform vec4 tree_plane;
global uniform float wind_time;
const float CUT_LOW = 0.75;
const float CUT_HIGH = 12.6;
const float CUT_A = 0.8;
const float CUT_B = 1.85;
float cut_height(vec3 wp) {
	float ca = atan(wp.x, wp.z);
	float cd = abs(atan(sin(ca - cut_yaw), cos(ca - cut_yaw)));
	return mix(CUT_HIGH, mix(CUT_LOW, CUT_HIGH, smoothstep(CUT_A, CUT_B, cd)), cut_amt);
}
