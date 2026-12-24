/* All sounds are made in the browser, so there are no audio files to load. */
(function () {
  let ctx, on = true; try { on = localStorage.getItem('rtt.mute') !== '1'; } catch { }
  const ac = () => { if (!on) return null; try { ctx ||= new (window.AudioContext || window.webkitAudioContext)(); if (ctx.state === 'suspended') ctx.resume(); return ctx; } catch { return null; } };
  function tone(f, t, type = 'square', v = .06, at = 0, to) { const c = ac(); if (!c) return; const o = c.createOscillator(), g = c.createGain(), s = c.currentTime + at; o.type = type; o.frequency.setValueAtTime(f, s); if (to) o.frequency.exponentialRampToValueAtTime(to, s + t); g.gain.setValueAtTime(v, s); g.gain.exponentialRampToValueAtTime(.0005, s + t); o.connect(g).connect(c.destination); o.start(s); o.stop(s + t); }
  function noise(t, f, v, at = 0, shape) { const c = ac(); if (!c) return; const n = c.sampleRate * t, b = c.createBuffer(1, n, c.sampleRate), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1; const s = c.createBufferSource(), q = c.createBiquadFilter(), g = c.createGain(), a = c.currentTime + at; s.buffer = b; q.type = 'bandpass'; q.frequency.value = f; q.Q.value = .6; if (shape === 'swell') { g.gain.setValueAtTime(.001, a); g.gain.exponentialRampToValueAtTime(v, a + t * .25); g.gain.exponentialRampToValueAtTime(.001, a + t); } else { g.gain.setValueAtTime(v, a); g.gain.exponentialRampToValueAtTime(.001, a + t); } s.connect(q).connect(g).connect(c.destination); s.start(a); }
  window.SFX = {
    get on() { return on; }, toggle() { on = !on; try { localStorage.setItem('rtt.mute', on ? '0' : '1'); } catch { } if (on) this.lock(); return on; }, wake: ac,
    tick() { tone(900 + Math.random() * 200, .035, 'square', .03); }, lock() { tone(170, .16, 'triangle', .25, 0, 70); tone(1300, .07, 'square', .03); },
    pick() { noise(.28, 3800, .16); tone(520, .1, 'triangle', .1, .04, 780); }, taken() { tone(240, .2, 'sawtooth', .06, 0, 120); }, steal() { tone(880, .12, 'sawtooth', .06, 0, 440); tone(660, .22, 'sawtooth', .06, .12, 220); },
    pop() { tone(420, .07, 'sine', .12, 0, 760); }, squeak() { tone(1500, .08, 'triangle', .07, 0, 2300); }, deal() { [0, .08, .16, .24].forEach(a => noise(.07, 2600, .1, a)); }, join() { tone(520, .09, 'triangle', .12); tone(780, .12, 'triangle', .12, .09); },
    bounce() { tone(150, .13, 'sine', .3, 0, 62); }, jump() { tone(260, .16, 'triangle', .08, 0, 620); }, swish() { noise(.3, 4200, .2); tone(660, .09, 'triangle', .1, .05); tone(990, .14, 'triangle', .1, .13); }, roll() { tone(236, .06, 'triangle', .08, 0, 205); }, clank() { tone(310, .18, 'square', .06, 0, 250); tone(467, .14, 'square', .04); },
    clock() { tone(1050, .06, 'square', .05); }, buzzer() { tone(233, .75, 'sawtooth', .11); tone(277, .75, 'square', .06); }, react() { tone(700, .08, 'sine', .1, 0, 1100); },
    crowd() { noise(1.8, 900, .13, 0, 'swell'); }, roar() { noise(5, 800, .3, 0, 'swell'); noise(4.5, 1700, .16, .2, 'swell'); [392, 523, 659, 784].forEach((f, i) => tone(f, .5, 'square', .05, .15 + i * .16)); }
  };
})();
