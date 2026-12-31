/* The hoop on the home screen. The angle of a swipe is the aim and its speed is the power. The ball then flies through a small
   3D world with a rim and a glass board to hit, so the same swipe always gives the same result. There is no luck in here. */
(function () {
  const G = 7, R = .2225, TUBE = .012, BALL = .115, HOOPZ = .95, GLASS = 1.26, K = .351 / HOOPZ, CAM = .3;   // lengths are in hoop widths
  const V0 = 5.2, TOUCH = .3;          // the perfect swipe speed (hoop widths a second), and how strongly speed changes the power
  const MOVES = [[0, 4], [.09, 4.6], [.14, 3.9], [.18, 3.3], [.22, 2.8]];   // how far and how fast the hoop slides, one step every 5 in a row
  const BACK = 8, SPRING = .6, LEAN = BALL + TUBE;   // backspin in radians a second, how bouncy the rim and glass are, and how far the ball sits from the metal
  const ALONG = .7, TIP = .2, DRAG = .3;   // rolling: how much of the speed has to run along the rim to get caught, how fast the ball tips over, how fast it slows down
  const clamp = (x, a, b) => Math.max(a, Math.min(b, x));

  function world(w, height, D = (height - 15) / w - .773) { // the hoop hangs higher on taller screens, so work out the perfect shot for this one
    const h = (D - .26 * CAM) / .74, vy = Math.sqrt(2 * G * (h + .5)), t = vy / G + Math.sqrt(1 / G); return { w, D, h, vy, vz: HOOPZ / t, t };
  }
  class Shot {
    constructor(W, speed, angle) {
      const p = clamp(1 + TOUCH * Math.log(speed / V0), .5, 1.6); this.W = W; this.x = this.y = this.z = this.t = this.spin = 0; this.rim = this.glass = this.floor = this.turns = this.hug = 0; this.made = false; this.down = this.hx = this.ride = null;
      this.vx = Math.tan(clamp(angle, -1.2, 1.2)) * W.D / .74 / W.t * p; this.vy = W.vy * p; this.vz = W.vz * p; this.a = BACK * p; this.b = this.c = 0;   // a, b, c: spin around x, y, z. Every shot leaves the hand with backspin
    }
    hit(nx, ny, nz, wall, grip) { // bounce off something. n points from it to the ball, wall is how fast it slides sideways
      const vx = this.vx - wall, v = vx * nx + this.vy * ny + this.vz * nz; if (v >= 0) return 0;
      const push = -v * (1 + SPRING), sx = vx - v * nx - BALL * (this.b * nz - this.c * ny), sy = this.vy - v * ny - BALL * (this.c * nx - this.a * nz), sz = this.vz - v * nz - BALL * (this.a * ny - this.b * nx);
      const slip = Math.hypot(sx, sy, sz) || 1e-9, f = -Math.min(slip / 2.5, grip * push) / slip, fx = sx * f, fy = sy * f, fz = sz * f, q = 1.5 / BALL;   // the ball grips what it hits, so spin turns into speed and back
      this.vx += push * nx + fx; this.vy += push * ny + fy; this.vz += push * nz + fz; this.a -= q * (ny * fz - nz * fy); this.b -= q * (nz * fx - nx * fz); this.c -= q * (nx * fy - ny * fx); return -v;
    }
    roll(dt, hx, wall) { // circling on top of the rim. lean 0 is balanced on the metal, more is towards the middle. Its speed holds it out, gravity pulls it in
      const o = this.ride, r = R - LEAN * Math.sin(o.lean), v = o.m / r; o.m *= 1 - DRAG * dt; o.tip += TIP * (G * Math.sin(o.lean) - v * v / r * Math.cos(o.lean)) / LEAN * dt; o.lean += o.tip * dt; o.at += v / r * dt; this.turns += Math.abs(v / r * dt) / 6.2832;
      const q = R - LEAN * Math.sin(o.lean), sin = Math.sin(o.at), cos = Math.cos(o.at); this.x = hx + q * sin; this.z = HOOPZ + q * cos; this.y = this.W.h + LEAN * Math.cos(o.lean); this.spin += v / BALL * 32 * dt;
      if (this.z > GLASS - BALL) { this.z = GLASS - BALL; o.tip = Math.max(o.tip, .4); }
      if (o.lean < 1.45 && o.lean > .06) return; this.ride = null; const go = -LEAN * Math.cos(o.lean) * o.tip; this.vx = wall + v * cos + go * sin; this.vz = -v * sin + go * cos; this.vy = -LEAN * Math.sin(o.lean) * o.tip; 
      const nx = -Math.sin(o.lean) * sin, ny = Math.cos(o.lean), nz = -Math.sin(o.lean) * cos; this.a = (ny * this.vz - nz * this.vy) / BALL; this.b = (nz * (this.vx - wall) - nx * this.vz) / BALL; this.c = (nx * this.vy - ny * (this.vx - wall)) / BALL;   // it leaves the rim still rolling
    }
    step(dt, hx) { // returns what just happened, if anything
      const { h } = this.W, y0 = this.y, z0 = this.z, wall = this.hx === null ? 0 : (hx - this.hx) / dt; let ev = ''; this.hx = hx; this.t += dt; this.hug += ((this.ride ? 1 : 0) - this.hug) * Math.min(1, dt * 12);
      if (this.ride) { const n = Math.floor(this.turns * 9); this.roll(dt, hx, wall); return Math.floor(this.turns * 9) > n ? 'roll' : ''; }
      this.vy -= G * dt; this.x += this.vx * dt; this.y += this.vy * dt; this.z += this.vz * dt; this.spin += (this.a * .4 + this.c) * -57.3 * dt;
      if (this.made) { if (this.y > h - .28) { this.vx = (hx - this.x) * 9; this.vz = (HOOPZ - this.z) * 9; this.vy = Math.max(this.vy, -1.9); } else this.vx = this.vz = 0; }
      else {
        if (this.vz > 0 && z0 + BALL <= GLASS && this.z + BALL > GLASS && Math.abs(this.x - hx) < .73 && this.y > h - .08 && this.y < h + .8) { this.z = GLASS - BALL; this.hit(0, 0, -1, wall, .25); this.glass++; ev = 'glass'; }
        const dx = this.x - hx, dz = this.z - HOOPZ, d = Math.hypot(dx, dz) || 1e-6, ex = dx / d, ez = dz / d, nx = dx - ex * R, ny = this.y - h, nz = dz - ez * R, q = Math.hypot(nx, ny, nz) || 1e-6;
        if (q < LEAN) {
          const k = (LEAN - q) / q, lean = Math.atan2(R - d, ny), round = (this.vx - wall) * ez - this.vz * ex; this.x += nx * k; this.y += ny * k; this.z += nz * k;
          if (!this.turns && lean > .25 && lean < 1.2 && Math.abs(round) > ALONG) { // it came down along the rim instead of across it, so it stays on and circles
            const r = R - LEAN * Math.sin(lean), v = Math.sign(round) * Math.sqrt(r * G * Math.tan(lean)) * (1.05 + .3 * (Math.abs(round) - ALONG)); this.ride = { at: Math.atan2(dx, dz), m: v * r, lean, tip: -((this.vx - wall) * ex + this.vz * ez) }; this.rim++; ev = 'rim';
          } else if (this.hit(nx / q, ny / q, nz / q, wall, .4) > .25) { this.rim++; ev = 'rim'; }
        }
        if (y0 >= h && this.y < h) { const off = Math.hypot(this.x - hx, this.z - HOOPZ); this.down ||= { x: this.x - hx, z: this.z - HOOPZ }; if (off < R) { this.made = true; return 'in'; } }
      }
      if (this.y < 0 && this.vy < 0 && this.t > .1) { this.y = 0; this.vy *= -.55; this.floor++; return 'floor'; }
      return ev;
    }
    why() { // what to change next time
      const d = this.down; if (!d) return 'Too soft'; if (this.turns > .35) return 'Spun out'; if (Math.abs(d.x) > R * .55 && Math.abs(d.x) > Math.abs(d.z) * .7) return d.x < 0 ? 'Wide left' : 'Wide right'; if (this.rim && Math.abs(d.z) < R * 1.15) return 'Rimmed out'; return d.z < 0 && !this.glass ? 'Too soft' : 'Too hard';
    }
    static play(W, speed, angle, hx = () => 0) { const s = new Shot(W, speed, angle); while (s.t < 9 && !s.floor) s.step(1 / 240, hx(s.t)); return s; }
  }
  function read(p) { // a list of finger positions in, aim and speed out
    const z = p.at(-1), from = p.findIndex(a => z.t - a.t <= 220), q = p.slice(Math.max(0, from)); if (q.length < 2) return null;
    let speed = 0, i = 0; for (let j = 1; j < q.length; j++) { while (i < j - 1 && q[j].t - q[i + 1].t >= 45) i++; const dt = Math.max(q[j].t - q[i].t, 24), up = q[i].y - q[j].y; if (up > 0) speed = Math.max(speed, Math.hypot(q[j].x - q[i].x, up) / dt * 1000); }
    const dx = z.x - q[0].x, up = q[0].y - z.y; return { dx, up, speed, angle: Math.atan2(dx, up) };
  }

  const again = (el, c) => { el.classList.remove(c); void el.getBoundingClientRect(); el.classList.add(c); };
  function paintBall(ball, shade, W, s, owed) { // on the rim the ball follows the painted ring, which is seen from a little above
    const k = 1 / (1 + K * s.z), w = W.w, on = (CAM - s.y - (s.z - HOOPZ) * .173) * .74, late = s.ride || s.made ? 0 : owed, X = (s.x + s.vx * late) * (k + (.74 - k) * s.hug) * w, Y = ((CAM - s.y - s.vy * late) * k * (1 - s.hug) + on * s.hug - CAM) * w; ball.style.transform = `translate3d(${X}px,${Y}px,0) scale(${k}) rotate(${s.spin}deg)`;
    ball.style.zIndex = s.z > GLASS ? 0 : s.ride ? (s.z > HOOPZ ? 3 : 5) : s.made || (s.y < W.h && s.z > HOOPZ - R) ? 3 : 5; shade.style.transform = `translate(${X}px,${((CAM + .135) * k - CAM - .135) * w}px) scale(${k * clamp(1 - s.y * .28, .4, 1)})`; return [X, Y, k, s.spin];
  }
  function swipes(pad, w, o) { // finger on the pad: down(), then up(speed, angle), or up() when it wasn't a swipe
    let pts = null; const mark = e => pts.push({ x: e.clientX, y: e.clientY, t: e.timeStamp });
    pad.addEventListener('pointerdown', e => { if (pts || e.button || !o.can()) return; pts = []; pts.id = e.pointerId; mark(e); o.down(); try { pad.setPointerCapture(e.pointerId); } catch { } });
    pad.addEventListener('pointermove', e => { if (pts?.id === e.pointerId) (e.getCoalescedEvents?.().length ? e.getCoalescedEvents() : [e]).forEach(mark); });
    pad.addEventListener('pointerup', e => { if (pts?.id !== e.pointerId) return; mark(e); const s = read(pts); pts = null; window.SFX.wake(); if (!s || s.up < w() * .07) o.up(); else o.up(s.speed / w(), s.angle); });
    pad.addEventListener('pointercancel', e => { if (pts?.id === e.pointerId) { pts = null; o.off?.(); } });
  }

  function attach(H, o) {
    const $ = q => H.querySelector(q), S = window.SFX, ball = $('.ball'), net = $('.net'), shade = $('.shade'), led = $('#hl'), tip = $('#tip'), parts = [led, $('.pole'), $('.bb'), ...H.querySelectorAll('.rim')];
    let W, shot = null, back = 0, from = null, amp = 0, ph = 0, streak = 0, best = o.best || 0, made = 0, missed = 0, last = 0, owed = 0, run = false, key = 0;
    const alive = () => H.isConnected, hx = () => amp * Math.sin(ph), level = () => Math.min(MOVES.length - 1, Math.floor(streak / 5));
    const once = o.once;   // a last shot: one ball. help below 0 makes every mistake bigger, and extra() is what a defender in the air adds to that. watch = somebody else is shooting, so the ball only moves when fly() is called
    const say = () => { if (once) return; tip.innerHTML = made + missed ? `Streak ${streak}<small>Best ${best}</small>` : best ? `Swipe up to shoot<small>Best streak ${best}</small>` : 'Swipe up to shoot'; };
    const face = c => { ball.classList.remove('ha', 'sa', 'oh'); if (c) ball.classList.add(c); };
    const place = (X, Y, s, r) => { ball.style.transform = `translate3d(${X}px,${Y}px,0) scale(${s}) rotate(${r}deg)`; };
    const draw = s => { from = paintBall(ball, shade, W, s, owed); };
    function call(text, good) {
      const c = document.createElement('b'); c.className = 'call' + (good ? '' : ' off'); c.textContent = text; H.append(c);
      c.animate([{ transform: 'translate(-50%,0) scale(2)', opacity: 0 }, { transform: 'translate(-50%,0)', opacity: 1, offset: .16 }, { transform: 'translate(-48%,0)', opacity: 1, offset: .72 }, { transform: 'translate(-20%,0)', opacity: 0 }], { duration: 950, easing: 'ease-out' }).onfinish = () => c.remove();
    }
    function settle(ok) {
      const s = shot; if (s.told) return; s.told = true; if (once) { if (ok) { S.swish(); again(net, 'go'); face('ha'); call(s.turns > .5 ? 'Rolled in!' : s.glass ? 'Bank shot!' : s.rim ? 'Rattled in!' : 'Swish!', true); const r = net.getBoundingClientRect(); o.burst(r.left + r.width / 2, r.top + 10, 26); } else { face('sa'); call(once.word || s.why()); } return once.done(ok); }
      if (ok) {
        made++; streak++; const nb = streak > best; if (nb) { best = streak; o.save(best); } S.swish(); again(net, 'go'); face('ha'); navigator.vibrate?.(14);
        call(nb && streak > 2 && best > 3 ? `New best: ${streak}` : s.turns > .5 ? 'Rolled in!' : s.glass ? 'Bank shot!' : s.rim ? 'Rattled in!' : 'Swish!', true); const r = net.getBoundingClientRect(); o.burst(r.left + r.width / 2, r.top + 10, s.rim || s.glass ? 14 : 26); if (s.turns > 1) S.crowd(); if (streak % 10 === 0) { S.crowd(); o.confetti(70); }
      } else { missed++; streak = 0; face('sa'); call(s.why()); }
      led.textContent = made + '-' + missed; say();
    }
    function frame(t) {
      if (!alive()) { run = false; return; } const dt = Math.min(.034, (t - last) / 1000 || .016); last = t;
      const h0 = hx(), [A, T] = MOVES[level()]; amp += (A - amp) * Math.min(1, dt * 2.2); if (A || amp > .002) ph += dt * 2 * Math.PI / T; else { amp = 0; ph = 0; }
      const px = hx() * .74 * (W?.w || 0); parts.forEach(e => { e.style.translate = px ? px.toFixed(2) + 'px 0' : ''; });
      if (shot) {
        owed += dt; // always the same tiny steps, so a slow phone and a fast one get exactly the same shot
        for (let n = Math.floor(owed * 240 + 1e-6), i = 1, h1 = hx(); i <= n && shot; i++) {
          owed -= 1 / 240; const ev = shot.step(1 / 240, h0 + (h1 - h0) * i / n); if (ev === 'glass') { again($('.bb'), 'hit'); S.clank(); } else if (ev === 'rim') S.clank(); else if (ev === 'roll') S.roll(); else if (ev === 'in') settle(true);
          if (ev === 'floor' || shot.t > 9) { settle(false); S.bounce(); draw(shot); shot = null; back = once ? 0 : t; ball.style.zIndex = ''; if (once) ball.classList.add('gone'); }
        }
        if (shot) draw(shot);
      } else if (back) { // the ball gets passed back to you
        const x = Math.min(1, (t - back) / 360), e = 1 - (1 - x) ** 3, k = from[2] + (1 - from[2]) * e; place(from[0] * (1 - e), from[1] * (1 - e) - Math.sin(Math.PI * x) * W.w * .1, k, from[3] + (Math.round(from[3] / 360) * 360 - from[3]) * e); shade.style.transform = `translate(${from[0] * (1 - e)}px,0) scale(${k})`;
        if (x === 1) { back = 0; ball.style.transform = shade.style.transform = ''; H.classList.remove('air'); S.bounce(); setTimeout(() => { if (!shot && !back) face(); }, 700); }
      }
      if (shot || back || amp) requestAnimationFrame(frame); else run = false;
    }
    const wake = () => { if (!run) { run = true; last = performance.now(); requestAnimationFrame(frame); } };
    let used = false; function fly(speed, angle, D) { if (shot || back) return; W = world(H.offsetWidth, H.offsetHeight, D); shot = new Shot(W, speed, angle); owed = 0; H.classList.add('air'); face('oh'); S.jump(); wake(); }
    function fire(speed, angle) {
      if (shot || back || used) return; if (once) { if (once.watch || !once.open()) return; used = true; const W = world(H.offsetWidth, H.offsetHeight), h = once.help - (once.extra?.() || 0); speed = V0 * (speed / V0) ** (1 - h); angle *= 1 - h; once.shot(Shot.play(W, speed, angle).made, speed, angle, W.D); } fly(speed, angle);
    }
    const hint = () => { tip.textContent = once ? 'Swipe up' : 'Swipe up to shoot'; again(tip, 'nudge'); };
    const grip = on => { H.classList.toggle('hold', on); if (!once?.watch) once?.hold?.(on); };
    swipes(H, () => H.offsetWidth, { can: () => !shot && !back && !used && !once?.watch, down: () => grip(true), off: () => grip(false), up: (speed, angle) => { grip(false); speed ? fire(speed, angle) : hint(); } });
    ball.addEventListener('keydown', e => { if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) { key = performance.now(); e.preventDefault(); } }); ball.addEventListener('keyup', e => { if (key && (e.key === ' ' || e.key === 'Enter')) { const held = Math.min(1400, performance.now() - key); key = 0; S.wake(); fire(V0 * Math.exp((held - 600) / 900), 0); } });   // no mouse or finger: hold the key longer for more power
    say(); const aim = ok => { const W = world(H.offsetWidth, H.offsetHeight); for (let n = 0; ; n++) { const r = () => Math.random() + Math.random() - 1, s = V0 * Math.exp(r() * (ok ? .16 : .55)), a = r() * (ok ? .07 : .22); if (n > 300 || Shot.play(W, s, a).made === ok) return [s, a]; } };   // a shot for somebody who isn't here: one that goes in, or one that doesn't
    return { fly, aim, hold: on => H.classList.toggle('hold', on), get shots() { return made + missed; }, get state() { return { made, missed, streak, best, amp, flying: !!(shot || back) }; } };
  }

  /* The three-point contest: racks of five, and the next ball is in your hands before the last one lands. After every rack the hoop moves to a new spot.
     o: pad = where you can swipe, racks, sway (0 to 2), help, skins = [ball, money ball], from = what the balls you already shot were worth,
     open() = is the clock running, got(list) = a ball landed, end(list) = the last one is down */
  const SPOTS = [-.18, .15, -.05, .2, -.12], SWAY = [[0, 4], [.055, 4.4], [.095, 3.5]], FEED = 110;
  function rack(H, o) {
    const S = window.SFX, $ = q => H.querySelector(q), pad = o.pad || H, net = $('.net'), bb = $('.bb'), parts = [$('.led'), $('.pole'), bb, ...H.querySelectorAll('.rim')], first = $('.ball'), shade0 = $('.shade'), total = o.racks * 5, got = [...(o.from || [])], w = () => H.offsetWidth;
    const balls = Array.from({ length: 6 }, (_, i) => { const el = i ? first.cloneNode(true) : first, sh = i ? shade0.cloneNode() : shade0; if (i) H.append(sh, el); el.tabIndex = -1; return { el, sh, skin: 0, shot: null }; }), off = b => { b.shot = null; b.el.classList.add('off'); b.sh.classList.add('off'); }; balls.forEach(off);
    let W = null, next = got.length, spot = Math.min(o.racks - 1, Math.floor(next / 5)), x = SPOTS[spot], ph = 0, last = 0, hand = null, free = 0, early = null, note = null, ended = false, streak = 0, key = 0;
    const flying = () => balls.filter(b => b.shot), waiting = () => flying().some(b => !b.told), worth = k => k % 5 === 4 ? 2 : 1;
    const say = (text, c = '') => { note?.remove(); note = document.createElement('b'); note.className = 'call sm ' + c; note.textContent = text; H.append(note); const n = note; n.animate([{ transform: 'translate(-50%,0) scale(1.6)', opacity: 0 }, { transform: 'translate(-50%,0)', opacity: 1, offset: .15 }, { transform: 'translate(-50%,0)', opacity: 1, offset: .7 }, { transform: 'translate(-50%,-12px)', opacity: 0 }], { duration: 800, easing: 'ease-out' }).onfinish = () => n.remove(); };
    function feed(t) { // the next ball. On a new rack it waits until the last one is down and the hoop has moved
      if (hand || next >= total || !o.open() || t < free) return; const b = balls.find(b => !b.shot); if (!b || next % 5 === 0 && waiting()) return; spot = Math.floor(next / 5); hand = b; b.k = next; b.told = false; const gold = next % 5 === 4 ? 1 : 0;
      if (b.skin !== gold) { b.skin = gold; b.el.querySelector('.sq').innerHTML = o.skins[gold]; } b.el.className = 'ball hand' + (gold ? ' gold' : ''); b.sh.className = 'shade'; b.el.style.transform = b.sh.style.transform = b.el.style.zIndex = ''; if (early) { const e = early; early = null; if (t - e.t < 260) fire(e.speed, e.angle); }
    }
    function fire(speed, angle) {
      if (!hand) { early = { speed, angle, t: performance.now() }; return; } if (!o.open()) return; W = world(w(), H.offsetHeight); const h = o.help || 0; speed = V0 * (speed / V0) ** (1 - h); angle *= 1 - h; const b = hand; hand = null; next++; free = performance.now() + FEED; b.shot = new Shot(W, speed, angle); b.owed = 0; b.el.className = 'ball away oh' + (b.skin ? ' gold' : ''); S.jump();
    }
    function settle(b, ok) {
      if (b.told) return; b.told = true; const v = ok ? worth(b.k) : 0, s = b.shot; got[b.k] = v; b.el.classList.remove('oh'); b.el.classList.add(ok ? 'ha' : 'sa');
      if (ok) { streak++; S.swish(); again(net, 'go'); navigator.vibrate?.(12); if (v > 1 || streak > 2) { const q = net.getBoundingClientRect(); o.burst?.(q.left + q.width / 2, q.top + 10, v > 1 ? 22 : 12, v > 1 ? ['#ffc93f', '#fff3c2'] : undefined); } say(v > 1 ? '+2' : streak > 2 ? streak + ' straight' : s.glass ? 'Bank!' : s.turns > .5 ? 'Rolled in!' : 'Yes!', v > 1 ? 'gold' : ''); if (streak === 5 || streak === 10) S.crowd(); }
      else { streak = 0; say(s.why(), 'off'); } o.got(Array.from(got, v => v || 0));
    }
    function frame(t) {
      if (!H.isConnected) return; const dt = Math.min(.034, (t - last) / 1000 || .016), [A, T] = SWAY[o.sway || 0], hoop = () => x + A * Math.sin(ph), h0 = hoop(); last = t; x += (SPOTS[spot] - x) * (1 - Math.exp(-dt * 11)); ph += dt * 6.2832 / T;
      const h1 = hoop(), px = (h1 * .74 * w()).toFixed(2) + 'px 0'; if (px !== parts.px) { parts.px = px; parts.forEach(e => { e.style.translate = px; }); }
      for (const b of flying()) {
        b.owed += dt; for (let n = Math.floor(b.owed * 240 + 1e-6), i = 1; i <= n && b.shot; i++) {
          b.owed -= 1 / 240; const s = b.shot, ev = s.step(1 / 240, h0 + (h1 - h0) * i / n); if (ev === 'glass') { again(bb, 'hit'); S.clank(); } else if (ev === 'rim') S.clank(); else if (ev === 'roll') S.roll(); else if (ev === 'in') settle(b, true);
          if (!s.made && !s.ride && s.vy < 0 && s.y < W.h - .13) settle(b, false); if (ev === 'floor' || s.t > 7) { settle(b, false); if (!s.made) S.bounce(); off(b); }
        } if (b.shot) paintBall(b.el, b.sh, W, b.shot, b.owed);
      }
      feed(t); if (!o.open() && o.begun() || next >= total) { if (hand) { off(hand); hand = null; } if (!waiting() && !ended) { ended = true; o.end(Array.from(got, v => v || 0)); } } if (!ended || flying().length) requestAnimationFrame(frame);
    }
    swipes(pad, w, { can: () => !ended, down() { hand?.el.classList.add('hold'); }, off() { hand?.el.classList.remove('hold'); }, up(speed, angle) { hand?.el.classList.remove('hold'); if (speed) fire(speed, angle); } });
    pad.addEventListener('keydown', e => { if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) { key = performance.now(); e.preventDefault(); } }); pad.addEventListener('keyup', e => { if (key && (e.key === ' ' || e.key === 'Enter')) { const held = Math.min(1400, performance.now() - key); key = 0; fire(V0 * Math.exp((held - 450) / 900), Math.atan(SPOTS[spot] * .74 / world(w(), H.offsetHeight).D)); } });   // with a keyboard the aim is done for you, and how long you hold is the power
    parts.forEach(e => { e.style.translate = (x * .74 * w()).toFixed(2) + 'px 0'; }); requestAnimationFrame(t => { last = t; frame(t); });
    return { fire, get list() { return Array.from(got, v => v || 0); }, get spot() { return SPOTS[spot]; }, get ready() { return !!hand; }, get next() { return next; } };
  }
  function trail(speed = V0, angle = 0, D = .6) { // the flight of a shot as points to draw: [x, y, size] in hoop widths from where the ball starts, y going up
    const W = world(1, 0, D), s = new Shot(W, speed, angle), out = []; let n = 0; while (s.t < 6 && !s.floor && !(s.made && s.y < W.h - .1)) { if (n++ % 9 === 0) { const k = 1 / (1 + K * s.z); out.push([s.x * k, CAM - (CAM - s.y) * k, k, s.z > HOOPZ - R && s.vy < 0]); } s.step(1 / 240, 0); } return { D, dots: out, made: s.made };
  }
  window.Hoop = { attach, rack, trail, world, Shot, read, V0, MOVES, SPOTS };
})();
