import base64
open('index.html','w').write(open('src.html').read().replace('__GNOME__',base64.b64encode(open('../gnomo_animado_v2.glb','rb').read()).decode()))
