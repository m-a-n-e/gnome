# Roda o jogo Three.js sem tela, executa exp.js e grava world.json + world.bin para o importador do Godot.
from playwright.sync_api import sync_playwright
import os, json, base64, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/godot_export'
os.makedirs(OUT, exist_ok=True)
with sync_playwright() as p:
    br = p.chromium.launch(args=['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    pg = br.new_page(viewport={'width': 640, 'height': 400})
    pg.on('pageerror', lambda e: print('ERR', e))
    pg.route('https://cdn.jsdelivr.net/npm/three@0.160.0/**', lambda r: r.fulfill(path='../jogo/node_modules/three/' + r.request.url.split('0.160.0/')[1], content_type='text/javascript'))
    pg.goto('file://' + os.path.abspath('index.html'))
    pg.wait_for_function('window.__exp', timeout=180000)
    pg.evaluate('__g.stop()')
    pg.add_script_tag(path='exp.js')
    meta = pg.evaluate('JSON.stringify(window.__dump)')
    meta = json.loads(meta)
    offs = []
    with open(os.path.join(OUT, 'world.bin'), 'wb') as f:
        for i in range(meta['nbuf']):
            b = base64.b64decode(pg.evaluate(f'__buf64({i})'))
            offs.append([f.tell(), len(b) // 4])
            f.write(b)
    meta['buffers'] = offs
    json.dump(meta, open(os.path.join(OUT, 'world.json'), 'w'))
    print('objetos', len(meta['objects']), 'luzes', len(meta['lights']), 'buffers', len(offs), 'MB', round(sum(o[1] for o in offs) * 4 / 1e6, 1), 'chunks', len(meta['grass']['chunks']))
    from collections import Counter
    print(Counter((o['cls'], o['mat']['kind'], 'inst' if o.get('instances') else 'mesh') for o in meta['objects']))
    br.close()
