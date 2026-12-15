// Escada/andar esmaecido: passada de profundidade antes da transparência (sem ver o interior do bloco).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#define FADE
#include "res://shaders/vcol_core.gdshaderinc"
