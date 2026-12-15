// Árvores gigantes e postes: some quem fica entre a câmera e a casa (só na visão de dentro).
shader_type spatial;
render_mode cull_disabled;
#define TREE_CLIP
#include "res://shaders/vcol_core.gdshaderinc"
