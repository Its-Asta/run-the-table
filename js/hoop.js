/* The hoop on the home screen. The angle of a swipe is the aim and its speed is the power. The ball then flies through a small
   3D world with a rim and a glass board to hit, so the same swipe always gives the same result. There is no luck in here. */
(function () {
  const G = 7, R = .2225, TUBE = .012, BALL = .115, HOOPZ = .95, GLASS = 1.26, K = .351 / HOOPZ, CAM = .3;   // lengths are in hoop widths
  const V0 = 5.2, TOUCH = .3;          // the perfect swipe speed (hoop widths a second), and how strongly speed changes the power
  const MOVES = [[0, 4], [.09, 4.6], [.14, 3.9], [.18, 3.3], [.22, 2.8]];   // how far and how fast the hoop slides, one step every 5 in a row
  const clamp = (x, a, b) => Math.max(a, Math.min(b, x));

  function world(w, height) { // the hoop hangs higher on taller screens, so work out the perfect shot for this one
    const D = (height - 15) / w - .773, h = (D - .26 * CAM) / .74, vy = Math.sqrt(2 * G * (h + .5)), t = vy / G + Math.sqrt(1 / G); return { w, D, h, vy, vz: HOOPZ / t, t };
  }
  class Shot {
    constructor(W, speed, angle) {
      const p = clamp(1 + TOUCH * Math.log(speed / V0), .5, 1.6); this.W = W; this.x = this.y = this.z = this.t = this.spin = 0; this.rim = this.glass = this.floor = 0; this.made = false; this.down = null;
      this.vx = Math.tan(clamp(angle, -1.2, 1.2)) * W.D / .74 / W.t * p; this.vy = W.vy * p; this.vz = W.vz * p;
    }
    step(dt, hx) { // returns what just happened, if anything
      const { h } = this.W, y0 = this.y, z0 = this.z; let ev = ''; this.t += dt; this.vy -= G * dt; this.x += this.vx * dt; this.y += this.vy * dt; this.z += this.vz * dt; this.spin += this.vz * dt * 420 + this.vx * dt * 260;
      if (this.made) { if (this.y > h - .28) { this.vx = (hx - this.x) * 9; this.vz = (HOOPZ - this.z) * 9; this.vy = Math.max(this.vy, -1.9); } else this.vx = this.vz = 0; }
      else {
        if (this.vz > 0 && z0 + BALL <= GLASS && this.z + BALL > GLASS && Math.abs(this.x - hx) < .73 && this.y > h - .08 && this.y < h + .8) { this.z = GLASS - BALL; this.vz *= -.58; this.vx *= .95; this.glass++; ev = 'glass'; }
        const dx = this.x - hx, dz = this.z - HOOPZ, d = Math.hypot(dx, dz) || 1e-6, nx = dx - dx / d * R, ny = this.y - h, nz = dz - dz / d * R, q = Math.hypot(nx, ny, nz) || 1e-6;
        if (q < BALL + TUBE) { const k = (BALL + TUBE - q) / q; this.x += nx * k; this.y += ny * k; this.z += nz * k; const v = (this.vx * nx + this.vy * ny + this.vz * nz) / q; if (v < 0) { const j = 1.5 * v / q; this.vx -= j * nx; this.vy -= j * ny; this.vz -= j * nz; if (v < -.25) { this.rim++; ev = 'rim'; } } }
        if (y0 >= h && this.y < h) { const off = Math.hypot(this.x - hx, this.z - HOOPZ); this.down ||= { x: this.x - hx, z: this.z - HOOPZ }; if (off < R) { this.made = true; return 'in'; } }
      }
      if (this.y < 0 && this.vy < 0 && this.t > .1) { this.y = 0; this.vy *= -.55; this.floor++; return 'floor'; }
      return ev;
    }
    why() { // what to change next time
      const d = this.down; if (!d) return 'Too soft'; if (Math.abs(d.x) > R * .55 && Math.abs(d.x) > Math.abs(d.z) * .7) return d.x < 0 ? 'Wide left' : 'Wide right'; if (this.rim && Math.abs(d.z) < R * 1.15) return 'Rimmed out'; return d.z < 0 && !this.glass ? 'Too soft' : 'Too hard';
    }
    static play(W, speed, angle, hx = () => 0) { const s = new Shot(W, speed, angle); while (s.t < 4 && !s.floor) s.step(1 / 240, hx(s.t)); return s; }
  }
  function read(p) { // a list of finger positions in, aim and speed out
    const z = p.at(-1), from = p.findIndex(a => z.t - a.t <= 220), q = p.slice(Math.max(0, from)); if (q.length < 2) return null;
    let speed = 0, i = 0; for (let j = 1; j < q.length; j++) { while (i < j - 1 && q[j].t - q[i + 1].t >= 45) i++; const dt = Math.max(q[j].t - q[i].t, 24), up = q[i].y - q[j].y; if (up > 0) speed = Math.max(speed, Math.hypot(q[j].x - q[i].x, up) / dt * 1000); }
    const dx = z.x - q[0].x, up = q[0].y - z.y; return { dx, up, speed, angle: Math.atan2(dx, up) };
  }

  function attach(H, o) {
    const $ = q => H.querySelector(q), S = window.SFX, ball = $('.ball'), net = $('.net'), shade = $('.shade'), led = $('#hl'), tip = $('#tip'), parts = [led, $('.pole'), $('.bb'), ...H.querySelectorAll('.rim')];
    let W, shot = null, pts = null, back = 0, from = null, amp = 0, ph = 0, streak = 0, best = o.best || 0, made = 0, missed = 0, last = 0, run = false, key = 0;
    const alive = () => H.isConnected, hx = () => amp * Math.sin(ph), level = () => Math.min(MOVES.length - 1, Math.floor(streak / 5));
    const say = () => { tip.innerHTML = made + missed ? `Streak ${streak}<small>Best ${best}</small>` : best ? `Swipe up to shoot<small>Best streak ${best}</small>` : 'Swipe up to shoot'; };
    const face = c => { ball.classList.remove('ha', 'sa', 'oh'); if (c) ball.classList.add(c); };
    const again = (el, c) => { el.classList.remove(c); void el.getBoundingClientRect(); el.classList.add(c); };
    const place = (X, Y, s, r) => { ball.style.transform = `translate3d(${X}px,${Y}px,0) scale(${s}) rotate(${r}deg)`; };
    function draw(s) {
      const k = 1 / (1 + K * s.z), w = W.w, X = s.x * k * w, Y = ((CAM - s.y) * k - CAM) * w; from = [X, Y, k, s.spin]; place(X, Y, k, s.spin);
      ball.style.zIndex = s.z > GLASS ? 0 : s.made || (s.y < W.h && s.z > HOOPZ - R) ? 3 : 5; shade.style.transform = `translate(${X}px,${((CAM + .135) * k - CAM - .135) * w}px) scale(${k * clamp(1 - s.y * .28, .4, 1)})`;
    }
    function call(text, good) {
      const c = document.createElement('b'); c.className = 'call' + (good ? '' : ' off'); c.textContent = text; H.append(c);
      c.animate([{ transform: 'translate(-50%,0) scale(2)', opacity: 0 }, { transform: 'translate(-50%,0)', opacity: 1, offset: .16 }, { transform: 'translate(-48%,0)', opacity: 1, offset: .72 }, { transform: 'translate(-20%,0)', opacity: 0 }], { duration: 950, easing: 'ease-out' }).onfinish = () => c.remove();
    }
    function settle(ok) {
      const s = shot; if (s.told) return; s.told = true;
      if (ok) {
        made++; streak++; const nb = streak > best; if (nb) { best = streak; o.save(best); } S.swish(); again(net, 'go'); face('ha'); navigator.vibrate?.(14);
        call(nb && streak > 2 && best > 3 ? `New best: ${streak}` : s.glass ? 'Bank shot!' : s.rim ? 'Rattled in!' : 'Swish!', true); const r = net.getBoundingClientRect(); o.burst(r.left + r.width / 2, r.top + 10, s.rim || s.glass ? 14 : 26); if (streak % 10 === 0) { S.crowd(); o.confetti(70); }
      } else { missed++; streak = 0; face('sa'); call(s.why()); }
      led.textContent = made + '-' + missed; say();
    }
    function frame(t) {
      if (!alive()) { run = false; return; } const dt = Math.min(.034, (t - last) / 1000 || .016); last = t;
      const [A, T] = MOVES[level()]; amp += (A - amp) * Math.min(1, dt * 2.2); if (A || amp > .002) ph += dt * 2 * Math.PI / T; else { amp = 0; ph = 0; }
      const px = hx() * .74 * (W?.w || 0); parts.forEach(e => { e.style.translate = px ? px.toFixed(2) + 'px 0' : ''; });
      if (shot) {
        for (let n = Math.ceil(dt * 240), i = 0; i < n && shot; i++) {
          const ev = shot.step(dt / n, hx()); if (ev === 'glass') { again($('.bb'), 'hit'); S.clank(); } else if (ev === 'rim') S.clank(); else if (ev === 'in') settle(true);
          if (ev === 'floor' || shot.t > 4) { settle(false); S.bounce(); draw(shot); shot = null; back = t; ball.style.zIndex = ''; }
        }
        if (shot) draw(shot);
      } else if (back) { // the ball gets passed back to you
        const x = Math.min(1, (t - back) / 360), e = 1 - (1 - x) ** 3, k = from[2] + (1 - from[2]) * e; place(from[0] * (1 - e), from[1] * (1 - e) - Math.sin(Math.PI * x) * W.w * .1, k, from[3] + (Math.round(from[3] / 360) * 360 - from[3]) * e); shade.style.transform = `translate(${from[0] * (1 - e)}px,0) scale(${k})`;
        if (x === 1) { back = 0; ball.style.transform = shade.style.transform = ''; H.classList.remove('air'); S.bounce(); setTimeout(() => { if (!shot && !back) face(); }, 700); }
      }
      if (shot || back || amp) requestAnimationFrame(frame); else run = false;
    }
    const wake = () => { if (!run) { run = true; last = performance.now(); requestAnimationFrame(frame); } };
    function fire(speed, angle) { if (shot || back) return; W = world(H.offsetWidth, H.offsetHeight); shot = new Shot(W, speed, angle); H.classList.add('air'); face('oh'); S.jump(); wake(); }
    const hint = () => { tip.textContent = 'Swipe up to shoot'; again(tip, 'nudge'); };
    const mark = e => pts.push({ x: e.clientX, y: e.clientY, t: e.timeStamp });
    H.addEventListener('pointerdown', e => { if (shot || back || e.button) return; pts = []; mark(e); H.classList.add('hold'); try { H.setPointerCapture(e.pointerId); } catch { } });
    H.addEventListener('pointermove', e => { if (pts) (e.getCoalescedEvents?.().length ? e.getCoalescedEvents() : [e]).forEach(mark); });
    const up = e => { if (!pts) return; mark(e); const s = read(pts), w = H.offsetWidth; pts = null; H.classList.remove('hold'); S.wake(); if (!s || s.up < w * .07) return hint(); fire(s.speed / w, s.angle); };
    H.addEventListener('pointerup', up); H.addEventListener('pointercancel', () => { pts = null; H.classList.remove('hold'); });
    ball.addEventListener('keydown', e => { if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) { key = performance.now(); e.preventDefault(); } }); ball.addEventListener('keyup', e => { if (key && (e.key === ' ' || e.key === 'Enter')) { const held = Math.min(1400, performance.now() - key); key = 0; S.wake(); fire(V0 * Math.exp((held - 600) / 900), 0); } });   // no mouse or finger: hold the key longer for more power
    say(); return { get shots() { return made + missed; }, get state() { return { made, missed, streak, best, amp, flying: !!(shot || back) }; } };
  }
  window.Hoop = { attach, world, Shot, read, V0, MOVES };
})();
