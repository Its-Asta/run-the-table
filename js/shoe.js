/* His own shoe: how it looks (a big side view with four parts to colour), and how well it sells.
   A design = { n: its name, c: [body, sole, stripe, laces] as places in COLORS, t: the pattern on the body, b: the build, p: the price }.
   Colours, pattern and name never count. Fame counts the most, then last season, the build and the price. */
(function () {
  const COLORS = [['White', '#f4f6ff'], ['Black', '#191b26'], ['Red', '#e0262f'], ['Orange', '#ff7a1f'], ['Gold', '#f9c02c'], ['Green', '#1ea65a'], ['Mint', '#7fe3c0'], ['Sky', '#4fb4ff'], ['Blue', '#1f4fd8'], ['Purple', '#7a3fe0'], ['Pink', '#ff6fae'], ['Grey', '#8a93a8']];
  const PARTS = ['Body', 'Sole', 'Stripe', 'Laces'], PATTERNS = ['Plain', 'Splatter', 'Waves', 'Tiger', 'Checks', 'Fade'];
  const rng = seed => () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const mix = (h, k, to = 0) => '#' + [1, 3, 5].map(i => { const v = parseInt(h.slice(i, i + 2), 16); return Math.round(v + (to - v) * k).toString(16).padStart(2, '0'); }).join(''), hex = i => (COLORS[i] || COLORS[0])[1];

  /* ---------- the drawing, 640 by 400, the toe on the right ---------- */
  const BODY = 'M126 96C120 116 116 140 112 166C106 212 94 246 92 304C200 322 300 300 420 306C480 310 540 314 580 300C572 252 528 232 468 218C444 212 424 204 408 192C364 160 326 122 300 84C288 76 276 72 262 76C240 96 222 108 198 108C172 108 150 86 126 96Z';
  const SOLE = 'M86 292C76 306 72 326 74 340C75 350 82 356 94 356C200 362 300 356 420 358C480 359 540 358 582 346C600 340 606 318 594 290C560 306 500 304 424 300C300 294 200 314 86 292Z';
  const PAT = [() => '',
    c => { const r = rng(77); let s = ''; for (let i = 0; i < 70; i++) { const x = 90 + r() * 490, y = 80 + r() * 230, q = 2 + r() ** 3 * 15; s += `<ellipse cx="${x.toFixed(0)}" cy="${y.toFixed(0)}" rx="${q.toFixed(1)}" ry="${(q * (.7 + r() * .5)).toFixed(1)}"/>`; } return `<g fill="${c}">${s}</g>`; },
    c => { let s = ''; for (let i = 0; i < 9; i++) { let d = `M60 ${70 + i * 30}`; for (let x = 60; x < 600; x += 60) d += `q15 -17 30 0t30 0`; s += `<path d="${d}"/>`; } return `<g fill="none" stroke="${c}" stroke-width="9">${s}</g>`; },
    c => { const r = rng(21); let s = ''; for (let i = 0; i < 17; i++) { const x = 92 + i * 30, y = i % 2 ? 330 : 60, k = i % 2 ? -1 : 1, l = 90 + r() * 70; s += `<path d="M${x} ${y}q${18 + r() * 10} ${k * l * .5} ${r() * 26 - 6} ${k * l}q${-22 - r() * 8} ${-k * l * .4} ${-26} ${-k * l}z"/>`; } return `<g fill="${c}">${s}</g>`; },
    c => { let s = ''; for (let a = 0; a < 18; a++) for (let b = 0; b < 9; b++) if ((a + b) % 2) s += `<path d="M${70 + a * 30} ${70 + b * 28}h30v28h-30z"/>`; return `<g fill="${c}">${s}</g>`; },
    (c, u) => `<linearGradient id="f${u}" x1="0" x2="1"><stop offset=".12" stop-color="${c}"/><stop offset=".78" stop-color="${c}" stop-opacity="0"/></linearGradient><path d="M60 60h540v270H60z" fill="url(#f${u})"/>`];
  let uid = 0;
  function svg(d, { on = -1, tap = false, no = '', w = '' } = {}) { // on = the part that's picked right now, tap = the parts can be tapped
    const u = 's' + ++uid, [body, sole, str, lace] = d.c.map(hex), INK = '#0b1030', g = i => tap ? ` data-act="sh-part" data-v="${i}" class="shp${on === i ? ' on' : ''}"` : '', dark = mix(body, .24), st = `stroke="${INK}" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"`;
    const eye = [[312, 104], [334, 131], [359, 156], [387, 178]];
    return `<svg viewBox="50 36 570 336" ${w} role="img" aria-label="${PARTS.map((p, i) => `${p} ${(COLORS[d.c[i]] || COLORS[0])[0].toLowerCase()}`).join(', ')}"><defs><clipPath id="c${u}"><path d="${BODY}"/></clipPath><linearGradient id="l${u}" x1=".2" y1="0" x2=".5" y2="1"><stop stop-color="#fff" stop-opacity=".3"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".28"/></linearGradient></defs>
      <ellipse cx="338" cy="360" rx="262" ry="9" fill="#04071c" opacity=".45"/>
      <g${g(0)}><path d="M128 98C152 74 226 58 262 78C246 96 226 112 196 110C170 110 150 88 128 98Z" fill="${mix(body, .62)}" ${st}/><path d="M258 80C252 58 262 44 284 42C308 40 322 52 322 72C340 104 380 146 424 178L404 196C356 172 306 128 288 92C280 84 270 80 258 80Z" fill="${dark}" ${st}/><path d="${BODY}" fill="${body}"/></g>
      <g clip-path="url(#c${u})" pointer-events="none">${(PAT[d.t] || PAT[0])(d.c[0] === d.c[2] ? mix(body, .3, d.c[0] === 1 ? 255 : 0) : str, u)}
        <path d="M262 76C276 72 288 76 300 84C326 122 364 160 408 192C416 198 424 202 432 206L416 238C360 212 304 166 266 112C256 98 252 86 262 76Z" fill="${dark}"/><path d="M466 218C452 250 440 276 436 310L600 330L600 210Z" fill="#000" opacity=".1"/><path d="M92 250C110 256 128 262 136 312L80 320Z" fill="#000" opacity=".12"/></g>
      <g clip-path="url(#c${u})"${g(2)}><path d="M280 128C306 164 340 194 380 216C364 248 354 278 352 316L262 320C258 252 262 186 280 128Z" fill="${str}"/><path d="M246 118C250 118 252 116 256 112C238 180 230 250 236 322L208 322C202 250 214 180 234 116Z" fill="${str}"/></g>
      <g clip-path="url(#c${u})" pointer-events="none"><path d="${BODY}" fill="url(#l${u})"/><g fill="none" stroke="${INK}" stroke-width="2.6" stroke-dasharray="8 6" opacity=".45"><path d="M474 222C460 252 448 276 444 306"/><path d="M118 176C146 182 176 178 206 160"/><path d="M272 122C308 170 362 214 412 234"/></g></g>
      <path d="${BODY}" fill="none" ${st} pointer-events="none"/>
      ${no === '' ? '' : `<text x="163" y="252" text-anchor="middle" font-family="Sofia,Impact,sans-serif" font-size="62" fill="${lace}" stroke="${d.c[3] === 1 ? '#f4f6ff' : INK}" stroke-width="7" paint-order="stroke" stroke-linejoin="round" pointer-events="none">${no}</text>`}
      <g${g(3)}>${eye.map(([x, y]) => `<path d="M${x - 27} ${y + 33}L${x + 15} ${y - 13}" stroke="${INK}" stroke-width="18" stroke-linecap="round"/>`).join('')}<path d="M296 82C270 60 262 92 292 92C324 96 330 62 298 82" fill="none" stroke="${INK}" stroke-width="15"/>${eye.map(([x, y]) => `<path d="M${x - 27} ${y + 33}L${x + 15} ${y - 13}" stroke="${lace}" stroke-width="10" stroke-linecap="round"/>`).join('')}<path d="M296 82C270 60 262 92 292 92C324 96 330 62 298 82" fill="none" stroke="${lace}" stroke-width="7.5"/></g>
      <g${g(1)}><path d="${SOLE}" fill="${sole}" ${st}/><path d="M76 338C200 348 420 344 600 326C598 336 592 343 582 346C540 358 480 359 420 358C300 356 200 362 94 356C82 356 75 350 76 338Z" fill="${mix(sole, .3)}"/><g fill="${mix(sole, .22)}" stroke="${INK}" stroke-width="2.5">${[0, 1, 2].map(i => `<rect x="${104 + i * 40}" y="${314 + i}" width="30" height="13" rx="6.5"/>`).join('')}</g><path d="${SOLE}" fill="none" ${st}/><path d="M100 303C200 318 300 304 424 309C490 312 550 312 586 302" fill="none" stroke="#fff" stroke-width="4" opacity=".4"/></g></svg>`;
  }

  /* ---------- how it sells ----------
     m = how much people want it, on a scale where SELL = [good enough, sold out, a classic]. The build decides how far off that can be */
  const SELL = [22, 46, 72], BUILD = [['Solid', 'The fewest surprises, but it can\'t become a classic', 5, 5], ['Light', 'A bit of risk, and it can be a big hit', 8, 0], ['Flashy', 'A huge hit or a joke. One in ten falls apart on camera', 13, 6]], PRICE = [['Cheap', 'Sells to everybody. A smaller deal for his name', 7], ['Normal', 'Like everybody else\'s', 0], ['Expensive', 'A bigger deal for his name, but only a famous man can ask for it', -11]];
  const RESULT = ['Flop', 'It sold okay', 'Sold out', 'A classic'], BREAK = .1;
  function wanted(d, c) { // c = { f: fame, r: how far the team went last season, aw: his awards, v: 2 for the second version of a classic, bad: 1 if the last one flopped }
    const a = c.aw || [], extra = (a.includes('Defensive Player of the Year') || a.includes('Scoring champ') ? 3 : 0) + (a.includes('All-NBA First Team') ? 3 : 0); return c.f * .55 + [-9, 0, 4, 8, 14][c.r ?? 1] + (a.includes('MVP') ? 9 : 0) + extra + (c.v ? 8 : 0) - (c.bad ? 6 : 0) + BUILD[d.b][3] + PRICE[d.p][2] + (d.p === 2 ? Math.max(0, c.f - 60) * .35 : 0);
  }
  const top = d => SELL[2] + (d.p ? 0 : 8), over = (x, m, s) => 1 / (1 + Math.exp((x - m) / s));   // the chance of ending up above x
  function odds(d, c) { // { flop, ok, out, classic }, together 1
    const m = wanted(d, c), s = BUILD[d.b][2], k = d.b === 2 ? 1 - BREAK : 1, best = d.b ? over(top(d), m, s) : 0, out = over(SELL[1], m, s), fine = over(SELL[0], m, s); return { flop: 1 - k * fine, ok: k * (fine - out), out: k * (out - best), classic: k * best };
  }
  const NEWS = [[() => 'Nobody\'s buying it. By spring it\'s in the bargain bin, next to the umbrellas.', () => 'You see more of them in the bin than on the street.'],
    [d => `The ${d.n} does fine. You see a pair on the bus now and then.`, d => `Not a hit, not a joke. The people who bought the ${d.n} like it.`],
    [d => `The ${d.n} sells out in one morning. People queued overnight.`, d => `Gone in an hour. The shop's website went down with it, and the ${d.n} is all anybody talks about.`],
    [d => `Everybody wants the ${d.n}. Players on other teams wear it. In twenty years, people will still know this shoe.`, d => `They'll put the ${d.n} in a museum one day. Kids sleep next to theirs.`]];
  const FAME = [-7, 6, 13, 22], WORTH = [.75, 1, 1.4];
  function drop(d, c, r = Math.random) { // it comes out: { r: 0 to 3, k: thousands of pairs, t: what happens, e: what it does for him }
    const o = odds(d, c); let x = r(), v = 3; for (const [i, k] of ['classic', 'out', 'ok', 'flop'].entries()) { if ((x -= o[k]) < 0) { v = 3 - i; break; } v = 0; } const fell = !v && d.b === 2 && r() < BREAK / o.flop, pairs = Math.round([30, 190, 720, 2600][v] * (.75 + .6 * r()) * [1.9, 1, .4][d.p]);
    return { r: v, k: pairs, t: fell ? `The sole comes off the ${d.n} in a summer game. On camera. Twice.` : NEWS[v][Math.floor(r() * 2)](d), e: { f: Math.round(FAME[v] * WORTH[d.p]), ...(v === 3 ? { b: 6 } : v === 0 ? { b: -3 } : {}) } };
  }
  const sold = k => k > 999 ? `${(k / 1000).toFixed(1).replace('.0', '')} million pairs` : `${k},000 pairs`, blank = n => ({ n, c: [0, 3, 8, 1], t: 0, b: 1, p: 1 });
  const fine = d => !!d && Array.isArray(d.c) && d.c.length === 4 && d.c.every(i => COLORS[i]) && !!PAT[d.t] && !!BUILD[d.b] && !!PRICE[d.p] && typeof d.n === 'string' && d.n.trim().length > 0;
  window.Shoe = { COLORS, PARTS, PATTERNS, BUILD, PRICE, RESULT, svg, odds, drop, sold, blank, fine, hex };
})();
