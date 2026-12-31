/* The dunk contest on screen: a man made of joints who runs, takes off and dunks, drawn from the side. The rules and the scores are in js/engine.js.
   Distances are in meters. The rim is at x = 0, 3.05 up, and he comes from the left. A dunk is one timeline: the run, the flight (p from 0 to 1, where 1 is
   the ball going through), hanging on the rim, and landing. Playing it live and watching it again use the same drawing code. */
(function () {
  const DUNKS = window.RTT.DUNKS, RIM = 3.05, TAU = Math.PI * 2, rad = d => d * Math.PI / 180, mix = (a, b, t) => a + (b - a) * t, ease = t => t * t * (3 - 2 * t), clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const L = { torso: .56, neck: .1, head: .128, arm: .32, fore: .31, thigh: .47, shin: .46, foot: .25 };
  /* A pose: lean of the body, [upper arm, elbow] and [thigh, knee] for his right and left side, and how far he has turned. An arm at 0 hangs down, 90 points
     forward, 180 straight up, and past that behind his head. ball: which hand has it, b = both */
  const K = (lean, aR, aL, lR, lL, spin = 0, ball = 'b') => ({ lean, aR, aL, lR, lL, spin, ball });
  const GATHER = K(8, [58, 62], [62, 60], [88, 98], [-24, 12]), F = {
    0: [GATHER, [.3, K(-6, [176, 62], [172, 66], [78, 112], [40, 104])], [.72, K(-12, [204, 84], [200, 86], [66, 118], [44, 112])], [1, K(16, [158, 4], [155, 6], [38, 78], [20, 84])]],
    1: [GATHER, [.3, K(-4, [150, 70], [96, 30], [84, 96], [-14, 62], 0, 'r')], [.7, K(-14, [214, 104], [92, 16], [80, 84], [-32, 84], 0, 'r')], [1, K(18, [160, 4], [60, 30], [44, 70], [-6, 74], 0, 'r')]],
    2: [GATHER, [.35, K(0, [120, 74], [116, 74], [72, 104], [18, 80], 60)], [.72, K(-4, [168, 58], [166, 58], [56, 100], [30, 92], 150)], [1, K(-10, [196, 10], [192, 12], [34, 74], [14, 80], 180)]],
    3: [GATHER, [.24, K(4, [34, 14], [84, 40], [90, 92], [-14, 50], 0, 'r')], [.46, K(8, [-48, 8], [98, 24], [84, 84], [-26, 74], 0, 'r')], [.7, K(-4, [-140, 6], [92, 22], [74, 82], [-30, 86], 0, 'r')], [1, K(18, [-202, 2], [56, 30], [42, 70], [-4, 76], 0, 'r')]],
    4: [GATHER, [.3, K(0, [74, 88], [78, 88], [74, 108], [24, 88], 100)], [.68, K(0, [112, 86], [104, 70], [62, 108], [34, 100], 262, 'r')], [1, K(16, [160, 4], [66, 40], [40, 74], [10, 80], 360, 'r')]],
    5: [K(16, [64, 56], [70, 50], [92, 88], [-34, 8]), [.22, K(12, [120, 34], [52, 30], [88, 62], [-46, 40], 0, 'r')], [.6, K(6, [168, 22], [34, 20], [86, 54], [-52, 62], 0, 'r')], [.8, K(0, [184, 36], [30, 24], [80, 58], [-46, 70], 0, 'r')], [1, K(20, [160, 2], [40, 26], [56, 64], [-26, 74], 0, 'r')]],
    6: [GATHER, [.28, K(14, [30, 22], [66, 36], [118, 74], [-10, 46], 0, 'r')], [.44, K(26, [46, 4], [34, 6], [124, 62], [-16, 60], 0, 'r')], [.52, K(24, [34, 14], [48, 4], [120, 64], [-18, 64], 0, 'l')], [.76, K(-2, [58, 34], [170, 58], [84, 92], [-10, 78], 0, 'l')], [1, K(16, [48, 34], [160, 4], [44, 74], [8, 80], 0, 'l')]],
    7: [GATHER, [.24, K(4, [34, 18], [80, 46], [84, 98], [2, 66], 90, 'r')], [.46, K(6, [-48, 10], [92, 30], [78, 96], [6, 82], 190, 'r')], [.7, K(-2, [-140, 6], [88, 28], [70, 92], [8, 88], 285, 'r')], [1, K(18, [-202, 2], [56, 32], [42, 72], [4, 78], 360, 'r')]],
    8: [GATHER, [.26, K(14, [30, 22], [66, 36], [116, 78], [-6, 52], 80, 'r')], [.42, K(26, [46, 4], [34, 6], [122, 64], [-12, 62], 160, 'r')], [.5, K(24, [34, 14], [48, 4], [118, 66], [-14, 66], 205, 'l')], [.76, K(0, [58, 34], [168, 60], [82, 94], [-4, 82], 300, 'l')], [1, K(16, [48, 34], [160, 4], [44, 74], [8, 80], 360, 'l')]]
  };
  Object.values(F).forEach(f => { f[0] = [0, f[0]]; });
  const two = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t)], blend = (a, b, t) => ({ lean: mix(a.lean, b.lean, t), aR: two(a.aR, b.aR, t), aL: two(a.aL, b.aL, t), lR: two(a.lR, b.lR, t), lL: two(a.lL, b.lL, t), spin: mix(a.spin, b.spin, t), ball: t < .5 ? a.ball : b.ball });
  function inAir(k, p) { const f = F[k]; let i = 1; while (i < f.length - 1 && p > f[i][0]) i++; const [a, A] = f[i - 1], [b, B] = f[i], t = clamp((p - a) / (b - a), 0, 1); return blend(A, B, i === f.length - 1 ? t * t : ease(t)); }   // the last bit speeds up: that's the slam
  const HANG = K(4, [172, 4], [120, 40], [46, 50], [30, 64]), CROUCH = K(24, [30, 30], [34, 30], [62, 92], [44, 84]), STAND = K(0, [10, 14], [12, 14], [6, 8], [-4, 6]), FLEX = K(-6, [104, 116], [100, 118], [12, 6], [-12, 6]), ARMS = K(-8, [156, 12], [154, 14], [14, 6], [-14, 6]), SAD = K(20, [8, 6], [10, 6], [6, 10], [-2, 8]);
  function running(f) { // f = where he is in his stride
    const s = Math.sin(f), c = Math.cos(f), leg = q => { const a = Math.sin(q); return [a * 46 + 14, 26 + 66 * Math.max(0, Math.sin(q - 1.25)) ** 1.2 + (a > 0 ? 30 * a : 0)]; }; return { ...K(14, [-s * 44 + 14, 74], [s * 44 + 14, 74], leg(f), leg(f + Math.PI)), up: Math.abs(c) * .07 };
  }
  /* where every joint is, with his hip at 0, 0 */
  function joints(q) {
    const t = rad(q.lean), sh = [Math.sin(t) * L.torso, Math.cos(t) * L.torso], along = (o, a, l) => [o[0] + Math.sin(rad(a)) * l, o[1] - Math.cos(rad(a)) * l], arm = ([a, e]) => { const el = along(sh, a + q.lean * .3, L.arm); return [el, along(el, a + q.lean * .3 + e, L.fore)]; }, leg = ([a, e]) => { const kn = along([0, 0], a, L.thigh), an = along(kn, a - e, L.shin); return [kn, an, along(an, a - e + 78, L.foot)]; };
    return { sh, head: [Math.sin(t * .6) * (L.neck + L.head) + sh[0] + .02, sh[1] + Math.cos(t * .6) * (L.neck + L.head)], R: arm(q.aR), L: arm(q.aL), lR: leg(q.lR), lL: leg(q.lL) };
  }
  const hand = (j, b) => b === 'r' ? j.R[1] : b === 'l' ? j.L[1] : [(j.R[1][0] + j.L[1][0]) / 2, (j.R[1][1] + j.L[1][1]) / 2], turn = (x, spin) => x * Math.cos(rad(spin));
  const low = j => Math.min(j.lR[1][1], j.lL[1][1], j.lR[2][1], j.lL[2][1]);   // his lowest foot, so he can stand on the floor

  /* ---------- the numbers behind a dunk ---------- */
  const zone = k => DUNKS[k].far ? { x: -4.55, w: .62 } : { x: -2.35 - .1 * DUNKS[k].d, w: .76 - .2 * DUNKS[k].d }, RUN = 2.8, PACE = 3.5, FROM = k => zone(k).x - PACE * RUN, SLOT = k => 1.02 - .42 * DUNKS[k].d;   // where he should take off, how long the run-up is (seconds, and meters a second), and how long there is for every swipe: a second on the easiest dunk, 0.6 on the hardest
  const flight = k => .5 + DUNKS[k].s.length * SLOT(k) + .5, LAST = { hang: .55, down: .42, end: 1.5 };
  /* the whole dunk at time t. d = { k: which one, a: how early or late he took off (-1 to 1), c: how well he timed the slam, m: did it go in, end: where it went wrong if it didn't: 'jump', 'air' or 'rim' } */
  function moment(d, t, from = FROM(d.k)) {
    const z = zone(d.k), tx = z.x + d.a * z.w, speed = PACE, T0 = (tx - from) / speed, T1 = flight(d.k), endP = d.end === 'air' ? d.f ?? .62 : 1, s = inAir(d.k, 1), js = joints(s), h = hand(js, s.ball), hx = -.04 - turn(h[0], s.spin), hy = RIM + .13 - h[1];
    if (t < T0) { // the run. He dribbles, and picks the ball up for the last two steps
      const x = from + speed * t, left = tx - x, f = -left * 2.15, q = running(f), g = clamp(1 - (left - .5) / 1.5, 0, 1), pose = g > 0 ? { ...blend(q, { ...q, aR: GATHER.aR, aL: GATHER.aL, lean: 12 }, ease(g)), up: q.up } : q, j = joints(pose), y = -low(j) + q.up;
      let ball; if (g > .15) { const b = hand(j, 'b'); ball = [x + b[0], y + b[1]]; } else { const b = (left * .62) % 1, u = Math.abs(b * 2 - 1); ball = [x + .42, .13 + .82 * (1 - (1 - u) ** 2)]; } return { st: 'run', x, y, pose, j, ball, left };
    }
    const u = t - T0, p = u / T1, y0 = -low(joints(GATHER)) - .02, B = (hy - y0) / .42, A = 1.42 * B, at = p => [mix(tx, hx, p), y0 + A * p - B * p * p];
    if (p < 1) { // in the air
      const lost = !d.m && p > endP, q = inAir(d.k, Math.min(p, lost ? endP : 1)), j = joints(q), [x, y] = at(p), b = hand(j, q.ball); let ball = [x + turn(b[0], q.spin), y + b[1]];
      if (lost) { const [ex, ey] = at(endP), e = hand(joints(inAir(d.k, endP)), q.ball), w = (p - endP) * T1; ball = [ex + turn(e[0], q.spin) + 1.3 * w, ey + e[1] + 1.2 * w - 4.9 * w * w]; } return { st: 'air', x, y, pose: q, j, ball, p, lost };
    }
    const v = u - T1; if (d.m) { // it's in: hang, drop, land
      const drop = [.02, RIM - .12 - 4.6 * v * v]; if (drop[1] < .13) { const b = Math.max(0, v - .8), n = Math.abs(Math.cos(b * 5.2)) * Math.exp(-b * 1.5) * .8; drop[1] = .13 + n; drop[0] = .02 + b * .5; }
      if (v < LAST.hang) { const e = ease(clamp(v / .2, 0, 1)), base = { ...HANG, spin: s.spin, aR: s.ball === 'l' ? HANG.aL : HANG.aR, aL: s.ball === 'l' ? HANG.aR : s.ball === 'b' ? HANG.aR : HANG.aL, lR: [46 + 26 * Math.sin(v * 9), 50], lL: [26 + 26 * Math.sin(v * 9 - .5), 60] }, q = blend(s, base, e), j = joints(q), g = hand(j, s.ball); return { st: 'hang', x: -.05 - turn(g[0], q.spin), y: RIM + .02 - g[1], pose: q, j, ball: drop, v }; }
      const w = v - LAST.hang, g0 = joints({ ...HANG, spin: s.spin }), hx0 = -.05 - turn(hand(g0, 'r')[0], s.spin), hy0 = RIM + .02 - hand(g0, 'r')[1]; if (w < LAST.down) { const r = w / LAST.down, q = blend({ ...HANG, spin: s.spin }, { ...CROUCH, spin: s.spin }, ease(r)), j = joints(q); return { st: 'down', x: hx0 - r * .35, y: mix(hy0, -low(j), r * r), pose: q, j, ball: drop, v }; }
      const r = clamp((w - LAST.down) / .4, 0, 1), happy = DUNKS[d.k].d > .6 ? ARMS : FLEX, q = blend({ ...CROUCH, spin: s.spin }, { ...happy, spin: s.spin }, ease(r)), j = joints(q); return { st: 'end', x: hx0 - .35, y: -low(j) + (happy === ARMS ? Math.abs(Math.sin(w * 7)) * .06 * r : 0), pose: q, j, ball: drop, v };
    }
    const q0 = d.end === 'air' ? inAir(d.k, endP) : s, [x1, y1] = at(1), r = clamp(v / .42, 0, 1), q = r < 1 ? blend(q0, { ...CROUCH, spin: q0.spin }, ease(r)) : blend({ ...CROUCH, spin: q0.spin }, { ...SAD, spin: q0.spin }, ease(clamp((v - .42) / .5, 0, 1))), j = joints(q); let ball;   // off the rim, or it slipped
    if (d.end === 'air') { const [ex, ey] = at(endP), e = hand(joints(q0), q0.ball), w = (1 - endP) * T1 + v; ball = [ex + turn(e[0], q0.spin) + 1.3 * w, Math.max(.13, ey + e[1] + 1.2 * w - 4.9 * w * w)]; } else { const side = d.c > 0 || d.a > 0 ? 1 : -1; ball = [-.12 - side * 1.7 * v, Math.max(.13, RIM + .2 + 3 * v - 4.9 * v * v)]; } return { st: 'miss', x: x1 + r * .1, y: r < 1 ? mix(y1, -low(j), r * r) : -low(j), pose: q, j, ball, v };
  }
  const slamAt = d => RUN + d.a * zone(d.k).w / PACE + flight(d.k), length = d => slamAt(d) + LAST.hang + LAST.down + LAST.end;

  /* ---------- drawing ---------- */
  const SKIN = ['#5a3524', '#7a4a30', '#96603f', '#b57b52', '#d8a47a', '#efc6a0'], shade = (h, f) => '#' + [1, 3, 5].map(i => clamp(Math.round(parseInt(h.slice(i, i + 2), 16) * f), 0, 255).toString(16).padStart(2, '0')).join('');
  const hash = s => { let h = 7; for (const c of String(s)) h = (h * 31 + c.charCodeAt(0)) % 1000003; return h; };
  function dress(who) { const h = hash(who.id + who.name), c = who.color || ['#c8102e', '#1d428a', '#007a4d', '#552583', '#e56020', '#0c7bdc'][h % 6]; return { skin: SKIN[h % 6 === 5 ? 4 : h % 6], kit: c, trim: who.trim || '#ffffff', no: who.no ?? h % 40, hair: h % 5, shoe: ['#f5f7ff', '#e5352b', '#ffc247', '#14183a'][h % 4], band: h % 3 === 0, ...(who.shoe ? { shoe: who.shoe[0], sole: who.shoe[1], mark: who.shoe[2] } : {}) }; }   // who.shoe = the colours of his own shoe: body, sole, stripe
  function man(x, m, w, S) { // x = the canvas, already moved so that 1 = a meter and up is up
    const { j, pose } = m, co = Math.cos(rad(pose.spin)), flip = co < 0, sq = Math.abs(co) < .3 ? .3 * (co < 0 ? -1 : 1) : co, P = ([a, b]) => [m.x + a * sq, m.y + b], bodyW = mix(.25, .33, 1 - Math.abs(co)), dark = shade(w.skin, .74);
    const limb = (pts, wd, col) => { x.strokeStyle = col; x.lineCap = x.lineJoin = 'round'; for (let i = 1; i < pts.length; i++) { x.lineWidth = wd[i - 1]; x.beginPath(); x.moveTo(...P(pts[i - 1])); x.lineTo(...P(pts[i])); x.stroke(); } };
    const leg = (l, near) => { const c = near ? w.skin : dark, kit = near ? w.kit : shade(w.kit, .72); limb([[0, -.02], l[0], l[1]], [.17, .125], c); const mid = [l[0][0] * .82, l[0][1] * .82]; x.lineCap = 'butt'; const band = (a, b, wd, col) => { x.strokeStyle = col; x.lineCap = 'butt'; x.lineWidth = wd; x.beginPath(); x.moveTo(...P([l[0][0] * a, l[0][1] * a])); x.lineTo(...P([l[0][0] * b, l[0][1] * b])); x.stroke(); }; limb([[0, 0], [mid[0] * .35, mid[1] * .35]], [.235], kit); band(.2, .88, .245, kit); band(.8, .86, .25, near ? w.trim : shade(w.trim, .72)); limb([[mix(l[0][0], l[1][0], .74), mix(l[0][1], l[1][1], .74)], l[1]], [.12], near ? '#f5f7ff' : '#aab4d8'); limb([l[1], l[2]], [.115], near ? w.shoe : shade(w.shoe, .72));
      if (w.sole) { const [a, b] = [l[1], l[2]], q = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, n = [(b[1] - a[1]) / q, -(b[0] - a[0]) / q], off = p => [p[0] + n[0] * .046, p[1] + n[1] * .046], at = t => [mix(a[0], b[0], t), mix(a[1], b[1], t)], dim = c => near ? c : shade(c, .72); x.lineCap = 'butt'; x.strokeStyle = dim(w.mark); x.lineWidth = .112; x.beginPath(); x.moveTo(...P(at(.34))); x.lineTo(...P(at(.62))); x.stroke(); limb([off(a), off(b)], [.042], dim(w.sole)); } };
    const arm = (a, near) => { const o = [j.sh[0], j.sh[1] - .06]; limb([o, a[0], a[1]], [.12, .1], near ? w.skin : dark); x.fillStyle = near ? w.skin : dark; x.beginPath(); x.arc(...P(a[1]), .064, 0, TAU); x.fill(); };
    const [nA, fA, nL, fL] = flip ? [j.L, j.R, j.lL, j.lR] : [j.R, j.L, j.lR, j.lL];
    const ball = () => { x.save(); x.translate(...m.ball); x.rotate((m.x + (m.v || 0) * 2) * 3); S(x); x.restore(); }, held = m.st === 'run' || m.st === 'air' && !m.lost, inFar = held && (pose.ball === 'r') === flip && pose.ball !== 'b';
    if (!held || inFar) ball(); arm(fA, false); leg(fL, false); leg(nL, true);
    // the jersey: shoulders wider than the waist
    const s = P(j.sh), h = P([0, 0]), ax = s[0] - h[0], ay = s[1] - h[1], len = Math.hypot(ax, ay), nx = -ay / len, ny = ax / len, W = bodyW / 2, U = W * 1.16; x.fillStyle = w.kit; x.strokeStyle = w.kit; x.lineWidth = .07; x.lineJoin = 'round'; x.beginPath(); x.moveTo(h[0] - nx * W, h[1] - ny * W - .03); x.lineTo(s[0] - nx * U, s[1] - ny * U - .02); x.lineTo(s[0] + nx * U, s[1] + ny * U - .02); x.lineTo(h[0] + nx * W, h[1] + ny * W - .03); x.closePath(); x.fill(); x.stroke();
    x.strokeStyle = w.trim; x.lineWidth = .035; x.beginPath(); x.moveTo(h[0] - nx * (W + .03), h[1] - ny * (W + .03) + .02); x.lineTo(h[0] + nx * (W + .03), h[1] + ny * (W + .03) + .02); x.stroke();
    if (Math.abs(co) > .45) { x.save(); x.translate(h[0] + ax * .56, h[1] + ay * .56); x.rotate(Math.atan2(ay, ax) - Math.PI / 2); x.scale(.01, -.01); x.fillStyle = w.trim; x.font = '26px Sofia, sans-serif'; x.textAlign = 'center'; x.textBaseline = 'middle'; x.fillText(w.no, 0, 1); x.restore(); }
    // head
    const hd = P(j.head), nk = P(j.sh); x.strokeStyle = shade(w.skin, .86); x.lineWidth = .105; x.lineCap = 'round'; x.beginPath(); x.moveTo(...nk); x.lineTo(...hd); x.stroke(); x.fillStyle = w.skin; x.beginPath(); x.ellipse(hd[0], hd[1], L.head * .93, L.head * 1.1, -rad(pose.lean * .5) * (flip ? -1 : 1), 0, TAU); x.fill(); const fx = flip ? -1 : 1; x.beginPath(); x.ellipse(hd[0] + fx * L.head * .82 * Math.abs(sq), hd[1] - .012, .03, .024, 0, 0, TAU); x.fill();
    if (w.hair !== 4) { x.fillStyle = '#14100f'; x.save(); x.beginPath(); if (w.hair === 1) x.arc(hd[0] - fx * .025, hd[1] + .05, L.head * 1.16, 0, Math.PI); else x.ellipse(hd[0] - fx * .014, hd[1] + .018, L.head * .98, L.head * 1.12, 0, -.06, Math.PI + .06); x.fill(); x.restore(); }
    if (w.band) { x.strokeStyle = w.trim; x.lineWidth = .034; x.lineCap = 'butt'; x.beginPath(); x.moveTo(hd[0] - L.head * .95, hd[1] + .03); x.lineTo(hd[0] + L.head * .95, hd[1] + .03); x.stroke(); }
    if (held && !inFar) ball(); arm(nA, true);
  }
  function plain(x) { const r = .125; x.fillStyle = '#ee7526'; x.beginPath(); x.arc(0, 0, r, 0, TAU); x.fill(); x.strokeStyle = '#2a1206'; x.lineWidth = .012; x.beginPath(); x.moveTo(-r, 0); x.lineTo(r, 0); x.moveTo(0, -r); x.lineTo(0, r); x.moveTo(-r * .72, -r * .7); x.quadraticCurveTo(-r * .1, 0, -r * .72, r * .7); x.moveTo(r * .72, -r * .7); x.quadraticCurveTo(r * .1, 0, r * .72, r * .7); x.stroke(); }

  /* the city, the lights and the crowd. Painted once for every size, then only moved around */
  function backdrop(w, h) {
    const c = document.createElement('canvas'), W = c.width = Math.round(w * 1.5), H = c.height = h, x = c.getContext('2d'), g = x.createLinearGradient(0, 0, 0, H); [[0, '#0c1444'], [.4, '#24408f'], [.62, '#6d5a9c'], [.8, '#e2704d'], [1, '#ffb562']].forEach(a => g.addColorStop(...a)); x.fillStyle = g; x.fillRect(0, 0, W, H); let z = 11; const r = () => (z = z * 16807 % 2147483647) / 2147483647;
    for (const [col, lo, hi, lit] of [['#33306f', .3, .62, 0], ['#141a4a', .18, .44, 1]]) for (let a = -20; a < W; a += 6) { const bw = W * (.05 + r() * .07), bh = H * mix(lo, hi, r()); x.fillStyle = col; x.fillRect(a, H - bh, bw, bh); if (lit) { x.fillStyle = '#ffd98a'; for (let i = 0; i < bw * bh / 900; i++) if (r() < .42) x.fillRect(a + 4 + r() * (bw - 10), H - bh + 6 + r() * (bh - 12), 2.4, 3.2); } a += bw * .82; }
    return c;
  }
  function crowd(w, h) { // three rows of heads, darker at the back
    const c = document.createElement('canvas'), W = c.width = Math.round(w * 1.7), H = c.height = Math.round(h), x = c.getContext('2d'); let z = 5; const r = () => (z = z * 16807 % 2147483647) / 2147483647, spots = [];
    ['#1d2560', '#161d52', '#0f1540'].forEach((col, k) => { x.fillStyle = col; const s = H * (.2 + k * .035), y = H * (.3 + k * .22); for (let a = -s; a < W + s; a += s * (1.15 + r() * .35)) { const yy = y + (r() - .5) * s * .5; x.beginPath(); x.arc(a, yy, s * .52, 0, TAU); x.fill(); x.beginPath(); x.ellipse(a, yy + s * 1.35, s * .95, s, 0, 0, TAU); x.fill(); if (r() < .3) { x.save(); x.strokeStyle = col; x.lineWidth = s * .3; x.lineCap = 'round'; x.beginPath(); x.moveTo(a + s * .7, yy + s); x.lineTo(a + s * (.6 + r() * .5), yy - s * (.5 + r() * .6)); x.stroke(); x.restore(); } spots.push([a / W, yy / H]); } x.fillRect(0, y + s * 1.6, W, H); }); return { c, spots };
  }
  /* The stage. cam: x and y in the middle, w = how many meters fit across. fx: things that happen, {slam: when the ball went in, shake} */
  let heavy = false;   // this phone can't keep up, so draw fewer pixels from the next dunk on
  function scene(cv, floor, fixed) {
    const dpr = fixed ? 1 : Math.min(heavy ? 1.25 : 2, window.devicePixelRatio || 1); let W, H, back, folk; const x = cv.getContext('2d');
    const size = () => { const r = fixed || cv.getBoundingClientRect(), w = Math.max(200, Math.round(r.width * dpr)), h = Math.max(200, Math.round(r.height * dpr)); if (w === W && h === H) return; W = cv.width = w; H = cv.height = h; back = backdrop(W, Math.round(H * .8)); folk = crowd(W, H * .34); };
    function draw(m, w, cam, fx = {}, S = plain, over) {
      size(); const u = W / cam.w, gy = H * .82 + (cam.y - 1.55) * u, sx = a => W / 2 + (a - cam.x) * u, t = performance.now(), shake = fx.shake ? Math.sin(t / 16) * fx.shake * u : 0; x.setTransform(1, 0, 0, 1, 0, 0);
      const far = clamp((cam.x + 5) / 9, 0, 1), lift = Math.max(0, gy - H * .82); x.fillStyle = '#0c1444'; x.fillRect(0, 0, W, lift * .1 + 2); x.fillStyle = '#141a4a'; x.fillRect(0, H * .7, W, H); x.drawImage(back, -far * (back.width - W) * .55, Math.min(0, gy - H * .82) * .1 + lift * .1); const cy = gy - H * .3; x.drawImage(folk.c, -far * (folk.c.width - W), cy);
      if (fx.flash) { x.fillStyle = '#fff'; folk.spots.forEach(([a, b], i) => { const on = Math.sin(t / 70 + i * 2.4); if (on > .94 - fx.flash * .3) { const px = a * folk.c.width - far * (folk.c.width - W), py = cy + b * folk.c.height; if (px < 0 || px > W) return; x.globalAlpha = .9; x.beginPath(); x.arc(px, py, H * .008, 0, TAU); x.fill(); x.globalAlpha = .22; x.beginPath(); x.arc(px, py, H * .024, 0, TAU); x.fill(); } }); x.globalAlpha = 1; }
      // the court
      x.fillStyle = floor; x.fillRect(0, gy - .1 * u, W, H); const g = x.createLinearGradient(0, gy - .1 * u, 0, H); g.addColorStop(0, '#0000'); g.addColorStop(1, '#050a2499'); x.fillStyle = '#f5f7ffb0'; x.fillRect(0, gy - .1 * u, W, Math.max(2, .035 * u)); const quad = (a, b, c1) => { x.fillStyle = c1; x.beginPath(); x.moveTo(sx(a), gy - .065 * u); x.lineTo(sx(b), gy - .065 * u); x.lineTo(sx(b) + (sx(b) - W / 2) * .1, H); x.lineTo(sx(a) + (sx(a) - W / 2) * .1, H); x.fill(); }; quad(-4.6, 1.2, shade(floor, .74)); quad(-4.64, -4.56, '#f5f7ffb0'); quad(1.2, 1.28, '#f5f7ffb0'); x.fillStyle = g; x.fillRect(0, gy - .1 * u, W, H);
      x.save(); x.translate(sx(0) + shake * .3, gy); x.scale(u, -u);
      if (over?.under) over.under(x);
      // the hoop: post, arm, board, rim
      const bend = fx.bend || 0; x.fillStyle = '#1a2358'; x.fillRect(1.55, 0, .2, 3.2); x.strokeStyle = '#1a2358'; x.lineWidth = .14; x.lineCap = 'round'; x.beginPath(); x.moveTo(1.65, 3.1); x.lineTo(.5, 3.35); x.moveTo(1.65, 2.5); x.lineTo(.5, 3.05); x.stroke(); x.fillStyle = '#e8edff'; x.fillRect(.36 + shake / u * .4, 2.88, .07, 1.1); x.fillStyle = '#ff6a1a'; x.fillRect(.355 + shake / u * .4, 3.08, .08, .5);
      // his shadow
      x.fillStyle = '#050a2466'; x.beginPath(); x.ellipse(m.x, -.03, .42 * clamp(1.25 - m.y * .22, .4, 1), .05, 0, 0, TAU); x.fill();
      const rim = (front) => { x.strokeStyle = front ? '#ff6a1a' : '#a83a10'; x.lineWidth = front ? .045 : .035; x.save(); x.translate(.34, RIM); x.rotate(-bend); x.beginPath(); x.ellipse(-.34, 0, .235, .045, 0, front ? Math.PI : 0, front ? TAU : Math.PI); x.stroke(); if (front) { x.beginPath(); x.moveTo(-.1, 0); x.lineTo(.03, 0); x.stroke(); } x.restore(); };
      const net = () => { const sw = fx.net || 0, d = .42 + .1 * Math.sin(sw * 14) * Math.exp(-sw * 3) * (fx.net ? 1 : 0); x.strokeStyle = '#f5f7ffcc'; x.lineWidth = .016; for (let i = 0; i <= 6; i++) { const a = -.225 + i * .075, b = a * .56; x.beginPath(); x.moveTo(a, RIM - .01); x.lineTo(b + (i % 2 ? .035 : -.035), RIM - d * .5); x.lineTo(b * .92, RIM - d); x.stroke(); } x.beginPath(); x.moveTo(-.17, RIM - d * .42); x.lineTo(.17, RIM - d * .42); x.moveTo(-.14, RIM - d * .8); x.lineTo(.14, RIM - d * .8); x.stroke(); };
      rim(false); man(x, m, w, S); net(); rim(true); if (over?.top) over.top(x); x.restore(); return { sx, gy, u, px: ([a, b]) => [sx(a) / dpr, (gy - b * u) / dpr] };
    }
    return { draw, get W() { return W; }, get H() { return H; }, dpr };
  }
  /* where the camera is: wide for the run, with at least 5 meters of floor in front of him, close for the flight, then back a bit. dt = seconds since the last picture */
  function camera(m, aspect, was, dt = 1 / 60) {
    const wide = Math.max(6.3, 6 * Math.min(aspect / .85, 1.5)), near = 3.9 * clamp(aspect / .85, .85, 1.5); let to; if (m.st === 'run') { const c = clamp(1 - m.left / 5, 0, 1); to = { x: m.x + wide / 2 - 1.15, y: 1.62, w: mix(wide, wide * .92, c) }; } else if (m.st === 'air') { const p = ease(clamp(m.p * 1.5, 0, 1)); to = { x: mix(m.x + 1.5, m.x * .55 - .3, p), y: mix(1.62, 2.4, p), w: mix(wide * .92, near, p) }; } else if (m.st === 'hang') to = { x: -.6, y: 2.4, w: near * .96 }; else to = { x: -.55, y: 1.75, w: near * 1.18 };
    if (!was) return to; const f = 1 - (1 - (m.st === 'run' ? .2 : .13)) ** (dt * 60); return { x: mix(was.x, to.x, f), y: mix(was.y, to.y, f), w: mix(was.w, to.w, f) };
  }
  function waiting(t, x = -6.2) { // dribbling, while he makes up his mind
    const b = (t * 1.25) % 1, u = Math.abs(b * 2 - 1), h = .13 + .86 * (1 - (1 - u) ** 2), q = K(12, [28 + 10 * u, 34 + 22 * u], [-14, 26], [24, 34], [-16, 20]), j = joints(q); return { st: 'run', x, y: -low(j), pose: q, j, ball: [x + .46, h], left: 9 };
  }
  const WAY = { U: [0, -1], D: [0, 1], L: [-1, 0], R: [1, 0] };
  function arrow(x, w, cx, cy, r, left, col) { // a big arrow in a ring that closes
    x.globalAlpha = .92; x.fillStyle = '#070b1fd9'; x.beginPath(); x.arc(cx, cy, r, 0, TAU); x.fill(); x.globalAlpha = 1; x.strokeStyle = col; x.lineWidth = r * .11; x.beginPath(); x.arc(cx, cy, r * 1.12, -Math.PI / 2, -Math.PI / 2 + TAU * left); x.stroke(); if (!w) return;
    x.save(); x.translate(cx, cy); x.rotate(Math.atan2(WAY[w][1], WAY[w][0])); x.fillStyle = col; x.beginPath(); x.moveTo(r * .62, 0); x.lineTo(r * .02, -r * .56); x.lineTo(r * .02, -r * .2); x.lineTo(-r * .58, -r * .2); x.lineTo(-r * .58, r * .2); x.lineTo(r * .02, r * .2); x.lineTo(r * .02, r * .56); x.closePath(); x.fill(); x.restore();
  }
  /* words on the picture, kept inside it. x, y = the middle, s = how tall */
  function words(x, W, t, cx, cy, s, col, a = 1) {
    x.globalAlpha = a; x.font = `${Math.round(s)}px Sofia, sans-serif`; x.textAlign = 'center'; x.textBaseline = 'middle'; const h = x.measureText(t).width / 2 + s * .25; cx = h * 2 > W ? W / 2 : clamp(cx, h, W - h);
    x.strokeStyle = '#070b1f'; x.lineWidth = s * .17; x.lineJoin = 'round'; x.strokeText(t, cx, cy); x.fillStyle = col; x.fillText(t, cx, cy); x.globalAlpha = 1; x.textBaseline = 'alphabetic';
  }
  const SWIPE = { U: 'Swipe up', D: 'Swipe down', L: 'Swipe left', R: 'Swipe right' }, YEL = '#ffc93f', GRN = '#4fdc94', RED = '#ff8a7a';
  /* One dunker's turn on the screen. box = where it goes, o = {who, floor, skin, snd(name)}. idle() while he waits, live(k, done) to play it, watch(d, done) to see it again */
  function stage(box, o) {
    const cv = document.createElement('canvas'); box.append(cv); const sc = scene(cv, o.floor), w = dress(o.who); let raf = 0, cam = null, mode = 0, pic0 = null, gap = 1 / 60, off = () => { }; const boom = () => { if (!o.boom || !pic0) return; const r = cv.getBoundingClientRect(), [a, b] = pic0.px([0, RIM]); o.boom(r.left + a, r.top + b); }; const snd = o.snd || (() => { }), S = o.skin || plain;
    const loop = f => { cancelAnimationFrame(raf); off(); off = () => { }; const id = ++mode; let last = performance.now(); const go = n => { if (id !== mode) return; if (!cv.isConnected) return off(); const dt = Math.min(.05, (n - last) / 1000); last = n; gap = dt; f(dt, n); raf = requestAnimationFrame(go); }; raf = requestAnimationFrame(go); };
    const shot = (m, fx, over, snap) => { cam = camera(m, sc.W / sc.H || .85, snap ? null : cam, gap); return pic0 = sc.draw(m, w, cam, fx, S, over); }, onTop = f => { const x = cv.getContext('2d'); x.setTransform(1, 0, 0, 1, 0, 0); f(x, sc.W, sc.H); };
    const after = (m, made, v) => made ? { flash: v < 1.6 ? 1 : .3, shake: .05 * Math.exp(-v * 5), bend: .16 * Math.exp(-v * 4) * Math.cos(v * 16), net: v + .001 } : { shake: .03 * Math.exp(-Math.max(0, v) * 6) };
    return {
      cv, stop() { mode++; cancelAnimationFrame(raf); off(); },
      idle() { let t = Math.random(), first = true; loop(dt => { const was = t; t += dt; if (Math.floor(was * 1.25 + .5) !== Math.floor(t * 1.25 + .5)) snd('dribble', .3); shot(waiting(t), {}, null, first); first = false; }); },
      /* 1: tap when his feet are in the zone. 2: swipe the way the arrows point. 3: tap as the ring closes on the rim. done(d, what went wrong: jump, way, slow or slam)
         A phone is always a bit behind: the picture you see is two or three frames old, and a touch takes time to arrive. So a tap counts from the moment the finger
         landed, on the picture it was aimed at. o.late = what this phone needs on top of that, in seconds, and o.learn(how late a tap was) keeps it up to date.
         coach = the first practice dunk: everything stops at each step until he does the right thing, and coach(step) says which one it is */
      live(k, done, coach) {
        const D = DUNKS[k], z = zone(k), slot = SLOT(k), T1 = flight(k), speed = PACE, x1 = FROM(k), d = { k, a: 0, b: 1, c: 0, m: 1 }, hits = [], past = [], WIN = .3 - .06 * D.d, late = clamp(o.late || 0, 0, .16), WAIT = .16 + late;
        let t = 0, rt = 0, stop = false, step = '', T0 = null, go = 0, early = false, fr = 1 / 60, pop = null, failed = '', t1 = null, slam = null, down = null, end = false, steps = 0;
        const fail = (why, end_, c) => { if (failed || slam != null) return; failed = c; d.m = 0; d.end = end_; pop = { s: why, at: rt, bad: 1 }; snd('miss'); }, air = () => t - T0, at = i => .42 + i * slot, xAt = q => x1 + speed * q, how = v => Math.abs(v) < .28 ? 'Perfect' : v < 0 ? 'A bit early' : 'A bit late';
        const when = e => { // the time in the dunk when the finger landed
          const n = performance.now(), q = e.timeStamp > n - 900 && e.timeStamp <= n + 5 ? e.timeStamp : n, slow = /touch|pen/.test(e.pointerType) ? .03 + fr * 2 : .008 + fr * 1.5; let i = past.length - 1; while (i > 0 && past[i][0] > q) i--;
          const [a, b] = past[i] || [q, t], c = past[i + 1]; return (c ? mix(b, c[1], clamp((q - a) / (c[0] - a), 0, 1)) : b + clamp(q - a, 0, 50) / 1000) - slow - late;
        };
        const jump = a => { d.a = clamp(a, -1, 1); T0 = t; go = clamp((xAt(t) - z.x) / z.w, -1.3, 1.7); snd('jump'); };   // go = where he really is when he takes off
        const tap = q => {
          if (failed || end) return; if (coach) { if (!stop) { pop = { s: 'Not yet', at: rt }; return; } if (T0 == null) jump(0); else if (hits.length === D.s.length) slam = t; else return; pop = { s: 'Perfect', at: rt }; return; } if (T0 == null) {
            if (t < .35) return; const a = (xAt(q) - z.x) / z.w; if (a < -1) { if (!early) { early = true; pop = { s: 'Early', at: rt }; } return; }   // he goes as soon as he gets there, for fewer points
            jump(a); if (a > 1) { d.c = 1; return fail('Too late', 'rim', 'jump'); } pop = { s: how(a), at: rt }; o.learn && o.learn(a * z.w / speed); return;
          }
          if (slam == null && hits.length === D.s.length && air() > T1 - .75) { const c = (q - T0 - T1) / WIN; d.c = clamp(c, -1, 1); if (c > 1) return fail('Too late', 'rim', 'slam'); slam = t; pop = { s: c < -1 ? 'Early' : how(c), at: rt }; if (c > -1) o.learn && o.learn(c * WIN); }
        };
        const swipe = (vx, vy, q) => { // a thumb never goes quite straight, so a slanted one is fine
          if (failed || end || T0 == null) return; const i = hits.length; if (i >= D.s.length) { if (vy > Math.abs(vx)) tap(q); return; } if (air() < at(i)) return; const [wx, wy] = WAY[D.s[i]];
          if (vx * wx + vy * wy < .75 * (Math.abs(vx * wy) + Math.abs(vy * wx))) { if (coach) { pop = { s: 'The other way', at: rt, bad: 1 }; return; } d.f = clamp(air() / T1, .1, .9); return fail('Wrong way', 'air', 'way'); } hits[i] = coach ? 1 : 1 - .75 * clamp((q - T0 - at(i)) / slot - .3, 0, .7) / .7; snd('hit', i); pop = { s: hits[i] > .9 ? 'Nice' : 'OK', at: rt };
        };
        const paused = (x, W, H, pic, r, big) => { // the coach has stopped the game: dim it, and light up the one thing to do now
          x.fillStyle = '#050a24a8'; x.fillRect(0, 0, W, H); const p = performance.now() / 1100 % 1, touch = (a, b, s, o) => { x.globalAlpha = o; x.fillStyle = '#fff'; x.beginPath(); x.arc(a, b, r * .3, 0, TAU); x.fill(); x.strokeStyle = '#fff'; x.lineWidth = r * .07; x.globalAlpha = o * .7; x.beginPath(); x.arc(a, b, r * s, 0, TAU); x.stroke(); x.globalAlpha = 1; }, press = (a, b) => touch(a, b, .3 + .75 * p, 1 - p);
          if (T0 == null) { const X = a => pic.sx(a), Y = b => pic.gy + b * pic.u; x.fillStyle = GRN; x.beginPath(); x.moveTo(X(z.x - z.w), Y(.02)); x.lineTo(X(z.x + z.w), Y(.02)); x.lineTo(X(z.x + z.w * 1.1), Y(.34)); x.lineTo(X(z.x - z.w * 1.1), Y(.34)); x.fill(); words(x, W, 'Tap now', X(z.x), Math.min(H - big * .7, Y(.34) + big * .85), big * 1.25, GRN); press(W / 2, H * .42); }
          else if (hits.length < D.s.length) { const w = D.s[hits.length], [a, b] = WAY[w], e = ease(Math.min(1, p * 1.5)); arrow(x, w, W / 2, H * .73, r, 1, GRN); words(x, W, SWIPE[w], W / 2, H * .92, big * 1.25, GRN); touch(W / 2 + a * r * 2 * (e - .5), H * .38 + b * r * 2 * (e - .5), .45, p > .8 ? (1 - p) * 5 : 1); }
          else { const a = pic.sx(0), b = pic.gy - RIM * pic.u; x.strokeStyle = GRN; x.lineWidth = r * .12; x.beginPath(); x.arc(a, b, r * (.45 + .06 * Math.sin(p * TAU)), 0, TAU); x.stroke(); words(x, W, 'Tap now', W / 2, H * .92, big * 1.25, GRN); press(W / 2, H * .7); }
          if (pop && rt - pop.at < .75) words(x, W, pop.s, W / 2, H * .13, H * .075, pop.bad ? RED : GRN, 1 - ((rt - pop.at) / .75) ** 2);
        };
        const pd = e => { e.preventDefault(); down = [e.clientX, e.clientY]; if (T0 == null || hits.length === D.s.length && (!coach || stop)) tap(when(e)); }, pm = e => { if (!down) return; const a = e.clientX - down[0], b = e.clientY - down[1]; if (Math.hypot(a, b) < 22) return; down = null; swipe(a, b, when(e)); }, pu = () => { down = null; }, kd = e => { const q = { ArrowUp: 'U', ArrowDown: 'D', ArrowLeft: 'L', ArrowRight: 'R' }[e.key]; if (q) { e.preventDefault(); swipe(...WAY[q], when(e)); } else if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) { e.preventDefault(); tap(when(e)); } };
        let first = true, was = 0; loop((dt, n) => {
          if (coach) { const i = hits.length; stop = !end && slam == null && (T0 == null ? xAt(t) >= z.x - .1 : i < D.s.length ? air() >= at(i) + .2 : air() >= T1 - .03); const s = T0 == null ? stop ? 'jump' : 'run' : slam != null ? 'done' : i < D.s.length ? stop ? 'swipe' : 'air' : stop ? 'slam' : 'air'; if (s !== step) coach(step = s); }
          rt += dt; if (!stop) t += dt; past.push([n, t]); if (past.length > 60) past.shift(); if (was) fr = mix(fr, clamp((n - was) / 1000, .008, .06), .1); was = n; const x0 = xAt(t);
          if (T0 == null && early && x0 >= z.x - z.w) jump(-1);
          if (T0 == null && x0 > z.x + z.w + speed * WAIT) { jump(1); d.c = 1; fail('Too late', 'rim', 'jump'); }
          if (T0 != null && !failed && slam == null && !coach) { const i = hits.length; if (i < D.s.length && air() > at(i) + slot + WAIT) { d.f = clamp(air() / T1, .1, .9); fail('Too slow', 'air', 'slow'); } else if (air() > T1 + WIN + WAIT) { d.c = 1; fail('Too late', 'rim', 'slam'); } }
          // he waits at the rim for a late slam, so the picture runs behind the clock by that much
          const hold = T0 != null && !failed && slam == null ? Math.max(0, air() - T1) : slam != null ? Math.max(0, slam - T0 - T1) : 0, run0 = T0 ?? 1e9, A = { ...d, a: go, m: failed ? 0 : 1 }, q = T0 == null ? moment({ ...A, a: 3 }, t) : moment(A, Math.min(t - hold, slam == null && !failed ? run0 + T1 - .001 : 1e9)), v = q.v ?? -1;
          if (T0 == null) { const n = Math.floor(x0 / .9); if (n !== steps) { steps = n; snd('step'); } }
          if (v >= 0 && t1 == null) { t1 = t; snd(d.m ? 'slam' : d.end === 'rim' ? 'clank' : 'fall', D.d); if (d.m) boom(); }
          const fx = v >= 0 ? after(q, d.m, v) : {}, zoneOn = T0 == null || air() < .25; const pic = shot(q, fx, { under: x => { if (!zoneOn) return; const near = T0 == null && Math.abs(x0 - z.x) < z.w; x.fillStyle = near ? '#4fdc94' : '#ffc93f'; x.globalAlpha = near ? .95 : .62; x.beginPath(); x.moveTo(z.x - z.w, -.02); x.lineTo(z.x + z.w, -.02); x.lineTo(z.x + z.w * 1.1, -.34); x.lineTo(z.x - z.w * 1.1, -.34); x.fill(); x.globalAlpha = 1; x.fillStyle = '#fff'; x.fillRect(z.x - .03, -.34, .06, .32); } }, first); first = false;
          onTop((x, W, H) => {
            const r = Math.min(W, H) * .14, big = Math.min(H * .085, W * .115), beat = 1 + .06 * Math.sin(performance.now() / 70); if (stop) return paused(x, W, H, pic, r, big * beat); const n = hits.length, i = failed || T0 == null ? -1 : n < D.s.length && air() >= at(n) ? n : n && air() < at(n) ? n - 1 : -1; if (i >= 0) { const l = clamp(1 - (air() - at(i)) / slot, 0, 1); arrow(x, D.s[i], W / 2, H * .73, r, l, hits[i] != null ? GRN : l < .35 ? RED : YEL); if (hits[i] == null) words(x, W, SWIPE[D.s[i]], W / 2, H * .92, big, '#fff'); }
            if (T0 == null && !early) { const px = pic.sx(z.x), near = Math.abs(x0 - z.x) < z.w, y = Math.min(H - big * .7, pic.gy + .34 * pic.u + big * .8); if (px - z.w * pic.u > W) words(x, W, 'Get ready', W / 2, y, big * .8, '#fff', .85); else if (x0 < z.x + z.w) words(x, W, near ? 'Tap!' : 'Tap to jump', px, y, near ? big * 1.35 * beat : big, near ? GRN : YEL); }
            if (T0 != null && !failed && slam == null && n === D.s.length && air() > T1 - .75) { const l = clamp((T1 - air()) / .6, 0, 1), ok = Math.abs(air() - T1) < WIN, [px, py] = [pic.sx(0), pic.gy - RIM * pic.u]; words(x, W, ok ? 'Tap!' : 'Tap to slam', W / 2, H * .92, ok ? big * 1.35 * beat : big, ok ? GRN : YEL); x.strokeStyle = ok ? GRN : YEL; x.lineWidth = r * .1; x.beginPath(); x.arc(px, py, r * (.42 + 1.5 * l), 0, TAU); x.stroke(); x.globalAlpha = .4; x.beginPath(); x.arc(px, py, r * .42, 0, TAU); x.stroke(); x.globalAlpha = 1; }
            if (pop && rt - pop.at < .75) { const a = (rt - pop.at) / .75; words(x, W, pop.s, W / 2, H * (.13 - .03 * a), H * .075, pop.bad ? RED : /Perf|Nice/.test(pop.s) ? GRN : '#ffe9b0', 1 - a * a); }
          });
          if (t1 != null && !end && t - t1 > (d.m ? 1.9 : 1.6)) { end = true; heavy = heavy || fr > .028; d.b = d.m ? hits.reduce((a, h) => a + h, 0) / D.s.length : 0; const n = v => Math.round(v * 1000) / 1000; done({ k, a: n(d.a), b: n(d.b), c: n(d.c), m: d.m, ...(d.m ? {} : { end: d.end, ...(d.f ? { f: n(d.f) } : {}) }) }, failed); }
        });
        cv.addEventListener('pointerdown', pd); addEventListener('pointermove', pm); addEventListener('pointerup', pu); addEventListener('pointercancel', pu); addEventListener('keydown', kd); off = () => { cv.removeEventListener('pointerdown', pd); removeEventListener('pointermove', pm); removeEventListener('pointerup', pu); removeEventListener('pointercancel', pu); removeEventListener('keydown', kd); };
        return { get t() { return t; }, get T0() { return T0; }, get x() { return xAt(t); }, get n() { return hits.length; }, get stop() { return stop; }, z, slot, T1, at, speed, WIN };   // for the tests
      },
      watch(d, done) { // the run a bit faster, the jump at real speed, and slow motion around the slam
        const Ts = slamAt(d), T1 = flight(d.k), Te = length(d); let t = Ts - T1 - 1.75, hit = false, end = false, first = true, steps = 0; loop(dt => {
          const near = Math.abs(t - Ts) < T1 * .16; t += dt * (t < Ts - T1 ? 1.15 : t < Ts ? T1 / 1.25 * (near ? .42 : 1) : t < Ts + .16 ? .45 : 1); const q = moment(d, t), v = q.v ?? -1; if (q.st === 'run') { const n = Math.floor(q.x / .9); if (n !== steps) { steps = n; snd('step'); } }
          if (v >= 0 && !hit) { hit = true; snd(d.m ? 'slam' : d.end === 'air' ? 'fall' : 'clank', DUNKS[d.k].d); if (d.m) boom(); } shot(q, v >= 0 ? after(q, d.m, v) : {}, null, first); first = false; if (!end && t > Math.min(Te, Ts + 2.1)) { end = true; done && done(); }
        });
      }
    };
  }
  /* a poster of a dunk, just before the ball goes through */
  async function poster({ who, k, floor, skin, name, score, sub, foot }) {
    const W = 1080, H = 1350, c = document.createElement('canvas'); c.width = W; c.height = H; await Promise.all(['60px Sofia', '700 30px Barlow', '60px LED'].map(f => document.fonts.load(f, name + 'aA0').catch(() => { })));
    const T = slamAt({ k, a: 0 }), m = moment({ k, a: 0, c: 0, m: 1 }, T - flight(k) * (k === 5 ? .3 : .13)); scene(c, floor, { width: W, height: H }).draw(m, dress(who), { x: m.x * .52 + .02, y: 2.27, w: k === 5 ? 3.4 : 3 }, { flash: 1 }, skin || plain); const x = c.getContext('2d'); x.setTransform(1, 0, 0, 1, 0, 0);
    const g = x.createLinearGradient(0, 760, 0, 1000); g.addColorStop(0, '#050a2400'); g.addColorStop(1, '#050a24f2'); x.fillStyle = g; x.fillRect(0, 760, W, H); const fit = (s, max, size, font) => { do { x.font = font.replace('#', size); size -= 2; } while (x.measureText(s).width > max && size > 14); }; x.textAlign = 'center'; x.fillStyle = '#f5f7ff'; x.shadowColor = '#050a24'; x.shadowOffsetY = 7;
    fit(name, 960, 150, '#px Sofia'); x.fillText(name, W / 2, 985); x.fillStyle = '#ffc93f'; fit(DUNKS[k].n, 900, 84, '#px Sofia'); x.fillText(DUNKS[k].n, W / 2, 1072); x.shadowOffsetY = 0; x.fillStyle = '#070b1f'; x.beginPath(); x.roundRect(W / 2 - 125, 1100, 250, 130, 14); x.fill(); x.fillStyle = '#ff5a41'; x.shadowColor = '#ff5a41'; x.shadowBlur = 26; x.font = '100px LED'; x.fillText(score, W / 2, 1212); x.shadowBlur = 0;
    x.fillStyle = '#f5f7ff'; fit(sub, 900, 34, '700 #px Barlow'); x.fillText(sub, W / 2, 1280); x.fillStyle = '#ffc93f'; x.font = '700 26px Barlow'; x.fillText('Run The Table  |  ' + foot, W / 2, 1326); return new Promise(r => c.toBlob(r, 'image/png'));
  }
  window.Dunk = { stage, poster, DUNKS, moment, length, slamAt, flight, zone, scene, camera, dress, joints, inAir, SLOT, RUN, PACE, FROM, plain, LAST, RIM };
})();
