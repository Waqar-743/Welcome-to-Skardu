// frame ms / script+engine ms / wait for graphics ms / game frames advanced / draws / thousand triangles
(() => {
  const raf = window.requestAnimationFrame.bind(window), B = window.B = { b: 0, w: 0, t: [] };
  window.requestAnimationFrame = f => raf(t => { const s = performance.now(); f(t); B.b += performance.now() - s; B.t.push(s); });
  const P = WebGL2RenderingContext.prototype, g = P.getParameter; P.getParameter = function (p) { const s = performance.now(), r = g.call(this, p); B.w += performance.now() - s; return r; };
  let G = 0, X = 0; for (const k of ['drawElements', 'drawElementsInstanced', 'drawArrays', 'drawArraysInstanced']) { const o = P[k]; P[k] = function (...a) { G++; return o.apply(this, a); }; }
  window.probe = async ([q, scale, extra], secs) => {
    gd(`main.get_node('/root/World').apply_quality(${q})\nmain.get_tree().root.scaling_3d_scale=${scale}${extra ? '\n' + extra : ''}`); await new Promise(r => setTimeout(r, 2500));
    B.b = B.w = G = 0; B.t = []; const f0 = +gd('return Engine.get_process_frames()'); await new Promise(r => setTimeout(r, secs * 1000));
    const n = B.t.length, d = B.t.slice(1).map((v, i) => v - B.t[i]).sort((a, b) => a - b), f = +gd('return Engine.get_process_frames()') - f0;
    return `${(secs * 1000 / n).toFixed(1)} p95 ${d[d.length * .95 | 0]?.toFixed(0)} (${((B.b - B.w) / n).toFixed(1)}+${(B.w / n).toFixed(1)}) f${f} gl${G / n | 0} ${gd('return "%d draws %dk" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)/1000]')}`;
  };
})();
