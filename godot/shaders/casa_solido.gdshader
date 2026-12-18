// A mesma casa sem o pontilhado de quando a câmera encosta (sem discard). Vai nos móveis de dentro, que a
// câmera nunca alcança: sem discard a placa de vídeo descarta os pixels escondidos antes de pintá-los e não
// precisa rodar o shader de novo na passada de profundidade, e lá dentro esses móveis cobrem boa parte da tela.
shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
#define SEM_ESMAECER
#include "res://shaders/casa.gdshaderinc"
