// Exporta a cena Three.js do jogo para o Godot: malhas com cores por vértice, instâncias, luzes e dados de jogo.
window.__dump = (() => {
  const X = window.__exp, THREE_ = X.scene.constructor; // só para referência
  const out = { objects: [], lights: [], buffers: [] };
  const bufs = [];
  const addBuf = (arr) => { bufs.push(arr instanceof Float32Array ? arr : new Float32Array(arr)); return bufs.length - 1; };
  const skip = new Set();
  const markSkip = (o) => o && o.traverse && o.traverse((c) => skip.add(c));
  markSkip(X.hero); X.ARMS.forEach((A) => Object.values(A).forEach(markSkip)); X.CAR.puffs.forEach((p) => markSkip(p.m));
  skip.add(X.grassNear); skip.add(X.grassFar);
  X.blocks.forEach((b) => { skip.add(b.pre); });
  const blockOf = new Map(X.blocks.map((b) => [b.mesh, b.name]));
  const src = (m) => (m.onBeforeCompile ? m.onBeforeCompile.toString() : '');
  const hex = (c) => (c ? '#' + c.getHexString() : null);
  function matDesc(m, o) {
    const s = src(m);
    let kind = 'std';
    if (m === X.trunkMat || /cutColor/.test(s)) kind = 'trunk';
    else if (/vCutW/.test(s)) kind = 'cutclip';
    else if (/instanceMatrix\[3\]/.test(s) && m.clippingPlanes && m.clippingPlanes.length) kind = 'tree';
    else if (/instanceMatrix\[3\]/.test(s)) kind = 'grass';
    else if (m.clippingPlanes && m.clippingPlanes.length) kind = 'treeclip';
    return {
      kind, vcol: !!m.vertexColors, color: hex(m.color), emissive: m.emissive ? hex(m.emissive) : null,
      emissiveIntensity: m.emissiveIntensity || 0, glowV: /totalEmissiveRadiance\*=vColor/.test(s),
      roughness: m.roughness ?? 1, side: m.side, transparent: !!m.transparent, opacity: m.opacity,
      flat: !!m.flatShading, depthWrite: m.depthWrite,
    };
  }
  function geo(g, flat) {
    g = g.index ? g.toNonIndexed() : g;
    const p = g.attributes.position.array, n = p.length / 3;
    let nor;
    if (flat || !g.attributes.normal) {
      nor = new Float32Array(n * 3);
      for (let t = 0; t < n; t += 3) {
        const ax = p[t*3], ay = p[t*3+1], az = p[t*3+2], bx = p[t*3+3]-ax, by = p[t*3+4]-ay, bz = p[t*3+5]-az, cx = p[t*3+6]-ax, cy = p[t*3+7]-ay, cz = p[t*3+8]-az;
        let nx = by*cz-bz*cy, ny = bz*cx-bx*cz, nz = bx*cy-by*cx; const l = Math.hypot(nx, ny, nz) || 1; nx/=l; ny/=l; nz/=l;
        for (let v = 0; v < 3; v++) nor.set([nx, ny, nz], (t+v)*3);
      }
    } else nor = g.attributes.normal.array;
    const r = { count: n, pos: addBuf(Float32Array.from(p)), nor: addBuf(Float32Array.from(nor)) };
    if (g.attributes.color) { r.colorSize = g.attributes.color.itemSize; r.col = addBuf(Float32Array.from(g.attributes.color.array)); }
    if (g.attributes.cutColor) r.cut = addBuf(Float32Array.from(g.attributes.cutColor.array));
    return r;
  }
  const geoCache = new Map();
  const geoRef = (g, flat) => { const k = g.uuid + (flat ? 'f' : 's'); if (!geoCache.has(k)) geoCache.set(k, geo(g, flat)); return geoCache.get(k); };
  function classify(o) {
    let p = o, path = [];
    while (p && p !== X.scene) { if (p === X.CAR.root) return 'car'; if (p === X.doorG) return 'door'; p = p.parent; }
    if (o.parent !== X.scene) return 'wall';
    return blockOf.has(o) ? 'block' : 'static';
  }
  X.scene.updateMatrixWorld(true);
  X.scene.traverse((o) => {
    if (skip.has(o)) return;
    if (o.isPointLight) {
      let p = o, inCar = false; while (p) { if (p === X.CAR.root) inCar = true; p = p.parent; }
      if (!inCar && o.intensity > 0) out.lights.push({ pos: o.getWorldPosition(new o.position.constructor()).toArray(), color: hex(o.color), intensity: o.intensity, distance: o.distance, decay: o.decay });
      return;
    }
    if (!o.isMesh) return;
    const cls = classify(o), m = o.material, md = matDesc(m, o);
    const rec = { cls, name: o.name || '', block: blockOf.get(o) || null, mat: md, castShadow: o.castShadow, receiveShadow: o.receiveShadow, renderOrder: o.renderOrder };
    rec.geo = geoRef(o.geometry, md.flat);
    rec.world = o.matrixWorld.toArray();
    rec.local = o.matrix.toArray();
    if (cls === 'wall') rec.group = o.parent.matrixWorld.toArray();
    if (cls === 'car') {
      // caminho dentro do rig do carro
      const C = X.CAR; let role = 'body';
      if (o.parent === C.swSpin.parent && o === C.swSpin) role = 'wheelSpin';
      if (o === C.swSpin) role = 'steer';
      else if (C.wheels.some((w) => w.spin === o)) role = 'wheel' + C.wheels.findIndex((w) => w.spin === o);
      else if (o.material === C.glowMat) role = 'glow';
      else if (o.parent !== C.chassis) role = 'column';
      rec.role = role;
    }
    if (o.isInstancedMesh) {
      const n = o.count; rec.instances = n;
      rec.mats = addBuf(Float32Array.from(o.instanceMatrix.array.subarray(0, n * 16)));
      if (o.instanceColor) rec.icol = addBuf(Float32Array.from(o.instanceColor.array.subarray(0, n * 3)));
    }
    out.objects.push(rec);
  });
  // grama: duas geometrias de tufo + pedaços (chunks)
  out.grass = { near: geo(X.grassNear.geometry, true), far: geo(X.grassFar.geometry, true), chunks: [] };
  for (const c of X.chunks.values()) out.grass.chunks.push({ key: c.key, c: c.c.toArray(), n: c.n, m: addBuf(c.m), k: addBuf(c.k) });
  out.treeGrid = []; for (const [, l] of X.treeGrid) for (const t of l) out.treeGrid.push(t);
  out.lamps = X.LAMPS.map((v) => v.toArray());
  out.PS = X.PS.map((p) => [p.x, p.z]);
  out.pathPts = X.pathPts;
  const D = X.door; out.door = { hingeL: D.hingeL.toArray(), hingeR: D.hingeR.toArray(), doorW: D.doorW, doorBase: D.doorBase, OPEN: D.OPEN };
  const S = X.CAR.S; out.car = { x: S.x, z: S.z, yaw: S.yaw };
  out.start = X.START;
  window.__bufs = bufs;
  out.nbuf = bufs.length;
  return out;
})();
window.__buf64 = (i) => { const a = new Uint8Array(window.__bufs[i].buffer, window.__bufs[i].byteOffset, window.__bufs[i].byteLength); let s = ''; for (let k = 0; k < a.length; k += 0x8000) s += String.fromCharCode.apply(null, a.subarray(k, k + 0x8000)); return btoa(s); };
