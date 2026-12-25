/* What Buckets buy: ball skins, mascot outfits, jersey patterns, court floors and win celebrations. Drawings only, no game rules in here. */
(function () {
  const INK = '#0c1330', W = '#f5f7ff';
  /* balls: c = colour, s = shade, l = seams, f = mouth, d = gradient, x = extra drawing on top of the ball */
  const rad = (id, ...st) => `<defs><radialGradient id="${id}" cx=".36" cy=".3" r=".8">${st.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</radialGradient></defs>`;
  const BALLS = {
    'b.money': { c: '#ffc93f', s: '#dd9512', l: '#5a3800' },   // the last ball on every rack of the three-point contest. It's not in the shop
    'b.street': { c: '#2d3458', s: '#151a35', l: '#aab6e6', f: W }, 'b.ice': { c: '#c4e8ff', s: '#7fb9e6', l: '#2a6bb0' }, 'b.gum': { c: '#ff8fc8', s: '#dd5a9d', l: '#fff' }, 'b.lime': { c: '#bdea3f', s: '#83b718', l: '#234509' },
    'b.tri': { c: '#f5f7ff', s: '#c3cbe8', l: INK, x: '<path d="M19 23.5A55 55 0 0019 96.5C37 77 37 44 19 23.5z" fill="#e5352b"/><path d="M101 23.5A55 55 0 01101 96.5C83 77 83 44 101 23.5z" fill="#2c62e8"/>' },
    'b.galaxy': { d: rad('gx', [0, '#9b5cff'], [.45, '#4a1fb0'], [1, '#12083a']), c: 'url(#gx)', s: '#0a0426', l: '#b79bff', f: W, x: '<g fill="#fff"><circle cx="24" cy="48" r="1.5"/><circle cx="36" cy="94" r="1.8"/><circle cx="92" cy="44" r="1.4"/><circle cx="99" cy="74" r="1.9"/><circle cx="60" cy="108" r="1.3"/><circle cx="17" cy="72" r="1.2"/><circle cx="83" cy="101" r="1.4"/><circle cx="29" cy="82" r=".9"/><circle cx="88" cy="88" r=".9"/></g><path d="M10 78Q50 104 108 66" stroke="#ff8ce0" stroke-width="5" opacity=".28" fill="none"/>' },
    'b.lava': { c: '#33120e', s: '#160605', l: '#ff7a1f', f: '#ffd9a0', x: '<g fill="none" stroke="#ff5a1f" stroke-width="9" opacity=".3"><path d="M19 29C37 46 37 75 19 92M101 29C83 46 83 75 101 92"/></g><path d="M30 98l7-9 5 5 8-10M78 104l3-10 9 2 5-9M12 74l8 2 4-6" fill="none" stroke="#ffc247" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>' },
    'b.silver': { d: rad('gs', [0, '#fff'], [.5, '#b4bfd4'], [1, '#66718c']), c: 'url(#gs)', s: '#56617c', l: '#3a4460' }, 'b.gold': { d: rad('gg', [0, '#fff3c2'], [.45, '#ffc93f'], [1, '#a96b06']), c: 'url(#gg)', s: '#8a5200', l: '#6b4300', x: '<path d="M90 82l2.5 6 6 2.5-6 2.5-2.5 6-2.5-6-6-2.5 6-2.5zM28 84l1.7 4 4 1.7-4 1.7-1.7 4-1.7-4-4-1.7 4-1.7z" fill="#fff"/>' }
  };
  /* mascot: band = keep the headband (or give it new colours), x = drawn on top */
  const FITS = {
    'm.red': { band: ['#e5352b', W] },
    'm.bow': { band: 1, x: `<path d="M60 111L36 100v23zM60 111l24-11v23z" fill="#e5352b" stroke="${INK}" stroke-width="2.5" stroke-linejoin="round"/><circle cx="60" cy="111" r="5.5" fill="#ff7a6e" stroke="${INK}" stroke-width="2.5"/>` },
    'm.party': { x: `<path d="M61-34L35 21Q60 9 85 21z" fill="#7a4be0" stroke="${INK}" stroke-width="2.5" stroke-linejoin="round"/><path d="M52-15l19 5M45 1l33 8" stroke="#ffc247" stroke-width="5"/><circle cx="61" cy="-35" r="8" fill="#ff8fc8"/>` },
    'm.shades': { band: 1, x: `<g stroke="${INK}" stroke-width="2.5"><path d="M27 53h29l-3 19q-1 5-7 5h-9q-6 0-7-5zM64 53h29l-3 19q-1 5-7 5h-9q-6 0-7-5z" fill="#10172f"/><path d="M55 58q5-4 10 0M27 57L9 52M93 57l18-5" fill="none" stroke-width="4"/></g><path d="M34 58l8 0-5 12-3 0zM71 58l8 0-5 12-3 0z" fill="#fff" opacity=".28"/>` },
    'm.beanie': { x: `<path d="M11 38C12-14 108-14 109 38Q60 16 11 38z" fill="#12855a"/><path d="M36 26Q38 0 60-2M84 26Q82 0 60-2M60 21V-2" stroke="#0b5c3d" stroke-width="3" fill="none"/><path d="M7 43Q60 20 113 43L108 27Q60 5 12 27z" fill="#1ba673" stroke="${INK}" stroke-width="2.5" stroke-linejoin="round"/><circle cx="60" cy="-7" r="9" fill="${W}"/>` },
    'm.cap': { x: `<path d="M12 36C15-12 105-12 108 36Q60 14 12 36z" fill="#2c62e8" stroke="${INK}" stroke-width="2.5"/><path d="M60 21V-1M36 25Q36 4 58-1" stroke="#1b46b4" stroke-width="3" fill="none"/><path d="M66 23Q104 16 134 37Q120 47 100 40Q84 30 66 30z" fill="#1b46b4" stroke="${INK}" stroke-width="2.5" stroke-linejoin="round"/><circle cx="60" cy="-2" r="4" fill="${W}"/>` },
    'm.phones': { band: 1, x: `<path d="M7 58C0-18 120-18 113 58" fill="none" stroke="${INK}" stroke-width="11"/><path d="M7 58C0-18 120-18 113 58" fill="none" stroke="#e5352b" stroke-width="6"/><g fill="#e5352b" stroke="${INK}" stroke-width="2.5"><rect x="-6" y="46" width="19" height="34" rx="8"/><rect x="107" y="46" width="19" height="34" rx="8"/></g>` },
    'm.chain': { band: 1, x: '<path d="M17 93Q60 131 103 93" fill="none" stroke="#a96b06" stroke-width="8" stroke-linecap="round"/><path d="M17 93Q60 131 103 93" fill="none" stroke="#ffd45e" stroke-width="5.5" stroke-linecap="round" stroke-dasharray="1 7.5"/><circle cx="60" cy="118" r="10" fill="#ffc93f" stroke="#a96b06" stroke-width="2.5"/><path d="M60 111l2 5 5 .4-3.8 3.3 1.2 5-4.4-2.7-4.4 2.7 1.2-5-3.8-3.3 5-.4z" fill="#fff3c2"/>' },
    'm.crown': { x: '<path d="M27 24L20-15L42 3L60-23L78 3L100-15L93 24Q60 12 27 24z" fill="#ffc93f" stroke="#8a5200" stroke-width="3" stroke-linejoin="round"/><g fill="#e5352b"><circle cx="60" cy="9" r="4.5"/><circle cx="20" cy="-16" r="4"/><circle cx="100" cy="-16" r="4"/></g><circle cx="60" cy="-24" r="4.5" fill="#2c62e8"/><path d="M27 24Q60 12 93 24" fill="none" stroke="#fff3c2" stroke-width="3"/>' }
  };
  const BAND = /<path d="M8\.5 41[^>]*>(?:<\/path>)?<path d="M11 35\.5[^>]*>(?:<\/path>)?/;
  function ball(base, w = {}) { // the mascot from index.html with a different ball and outfit
    const b = BALLS[w.b], m = FITS[w.m]; let s = base;
    if (b) {
      const at = s.indexOf('class="mo sm"'); let top = s.slice(0, at), face = s.slice(at); top = (b.d ? top.replace(/<g class="mb">/, b.d + '$&') : top).replace('#f27a28', b.c).replace('#c9560f', b.s).replace(/(<g fill="none" stroke=")#0c1330/, `$1${b.l}`); if (b.f) face = face.replaceAll(INK, b.f); s = top + face;
      if (b.x) s = s.replace(/(<path d="M103 26[^>]*>(?:<\/path>)?)/, `$1${b.x}`);
    }
    if (m) { if (!m.band) s = s.replace(BAND, ''); else if (m.band !== 1) s = s.replace(BAND, x => x.replace('#f5f7ff', m.band[0]).replace('#2c62e8', m.band[1])); if (m.x) s = s.replace(/<\/g><\/svg>\s*$/, m.x + '</g></svg>'); }
    return s;
  }
  /* jerseys: the pattern is drawn in the team's second colour */
  const JB = 'M13 4c1 6 3 8 9 8s8-2 9-8l6 2c-1 8 0 11 4 14v21H3V20c4-3 5-6 4-14z', JP = {
    'j.stripe': c => `<path d="M3 0h7v44H3zM34 0h7v44h-7z" fill="${c}"/>`, 'j.pin': c => `<path d="M8 0v44M13 0v44M18 0v44M26 0v44M31 0v44M36 0v44" stroke="${c}" stroke-width="1.1" opacity=".75"/>`, 'j.split': c => `<path d="M22 0h22v44H22z" fill="${c}"/>`,
    'j.hoop': c => `<path d="M0 12h44v5H0zM0 35h44v4H0z" fill="${c}"/>`, 'j.star': c => `<path d="M22 11l4.2 9 9.8 1.1-7.2 6.8 1.9 9.7-8.7-4.8-8.7 4.8 1.9-9.7-7.2-6.8 9.8-1.1z" fill="${c}" opacity=".85"/>`, 'j.bolt': c => `<path d="M30 3L10 25h9L11 44 36 19h-10L38 3z" fill="${c}" opacity=".9"/>`
  };
  const jersey = (t, ink, letter, style) => { const p = JP[style]?.(t.c2); return `<svg viewBox="0 0 44 44" aria-hidden="true">${p ? `<defs><clipPath id="jb"><path d="${JB}"/></clipPath></defs>` : ''}<path d="${JB}" fill="${t.c1}" stroke="${t.c2}" stroke-width="2.4"/>${p ? `<g clip-path="url(#jb)">${p}</g><path d="${JB}" fill="none" stroke="${t.c2}" stroke-width="2.4"/>` : ''}<text x="22" y="33" text-anchor="middle" font-family="Sofia,Impact,sans-serif" font-size="19" fill="${ink}" ${p ? `stroke="${t.c1}" stroke-width="4" stroke-linejoin="round" paint-order="stroke"` : ''}>${letter}</text></svg>`; };
  /* floors: court, key, border, lines. The same colours are set in styles.css */
  const FLOORS = { '': ['#2152c9', '#c5472b', '#143179', '#eef2ff'], 'f.night': ['#1b2145', '#c08a1e', '#0b0f26', '#f3d58a'], 'f.wood': ['#a8662e', '#7a2417', '#4e2b12', '#fff1dc'], 'f.beach': ['#12808f', '#d99a3c', '#0b4a56', '#fff6df'], 'f.ice': ['#4f93c4', '#1f5b98', '#23456f', '#ffffff'], 'f.grape': ['#5a2ba0', '#d9651f', '#2f1360', '#f1e6ff'], 'f.neon': ['#0e1024', '#25105a', '#05060f', '#38f5cf'], 'f.gold': ['#a87412', '#5a1212', '#5c3c06', '#fff1c2'] };
  const court = k => { const [c, y, a, l] = FLOORS[k] || FLOORS['']; return `<svg viewBox="0 0 120 80" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><path d="M0 0h120v80H0z" fill="${a}"/><path d="M10 8h100v64H10z" fill="${c}"/><path d="M10 28h22v24H10zM88 28h22v24H88z" fill="${y}"/><g fill="none" stroke="${l}" stroke-width="1.6"><path d="M10 8h100v64H10zM60 8v64M10 28h22v24H10M110 28H88v24h22M32 32a8 8 0 010 16M88 32a8 8 0 000 16M10 14h8c26 4 26 48 0 52h-8M110 14h-8c-26 4-26 48 0 52h8"/><circle cx="60" cy="40" r="9"/></g></svg>`; };
  const COIN = '<svg class="coin" viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10.5" fill="#ffc93f" stroke="#a96b06" stroke-width="1.8"/><path d="M5.5 5c3.7 4 3.7 10 0 14M18.5 5c-3.7 4-3.7 10 0 14M1.8 12h20.4M12 1.8v20.4" fill="none" stroke="#a96b06" stroke-width="1.5"/></svg>';
  window.Looks = { ball, jersey, court, COIN, BALLS, FITS, FLOORS };
})();
