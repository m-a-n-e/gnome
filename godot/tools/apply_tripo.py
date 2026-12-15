# Junta os dados da casca do Tripo (tools/data/casca_info.json, gerado por tools/tripo/ajustar_casca.py no Blender)
# com o mundo exportado: perfil do tronco para as regras e colisores das raízes novas.
import json, math
W = json.load(open('tools/data/world.json'))
C = json.load(open('tools/data/casca_info.json'))
DA = 333.75
# colisores: tira as raízes antigas (perto do tronco, baixas) e põe as do Tripo
old = [t for t in W['treeGrid'] if not (math.hypot(t['x'], t['z']) < 12.5 and t['top'] < 2.0 and t['r'] < 2.0)]
trees = [[c[0], c[1], c[2], c[3], c[4]] for c in C['colliders']] + [[round(t['x'], 4), round(t['z'], 4), round(t['r'], 4), round(t['c'], 4), round(t['top'], 4)] for t in old]
door = W['door']
# a folha da porta vai para a frente da casca do Tripo (mantém a largura)
dr = C['door_r'] - 0.22 - math.hypot(*[(door['hingeL'][i] + door['hingeR'][i]) / 2 for i in (0, 2)])
json.dump({'trees': trees, 'start': W['start'], 'door': door}, open('world/colliders.json', 'w'))
rim = [v if v is not None else 10.6 for v in C['rim']]
json.dump({'rout': [round(v, 3) for v in C['rout']], 'rim': [round(v - 0.04, 3) for v in rim], 'door_shift': round(dr, 4), 'door_r': round(C['door_r'], 3), 'rin_h': C['rin_h'], 'rin': {k: [round(x, 3) for x in v] for k, v in C['rin'].items()}}, open('world/casca_perfil.json', 'w'))
print('colisores', len(trees), 'raizes novas', len(C['colliders']), 'removidos', len(W['treeGrid']) - len(old), 'porta desloca', round(dr, 3))
