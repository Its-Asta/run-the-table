/* What happens around the result: awards, playoff box scores, and the "why you won or lost" report.
   Awards and box scores are made up from each player's real averages. The seed is the season itself, so everyone in a room sees the same ones. */
(function () {
  const { P, SLOTS, SYSTEMS, COACH, strength, seat, comboOf, eraLabel, edge, beat, matchup, coachShift, expected, coachBoost, match, DAYS, won, hash, table, seriesOdds, winP } = window.RTT;
  const rng = seed => () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const short = n => { const a = n.split(' '); return a.length < 2 ? n : a.slice(1).join(' ').replace(/ (Jr\.|Sr\.|II|III|IV)$/, ''); };
  const teamAt = (lg, i) => { const pl = lg.pl; return i < pl.length ? pl[i] : lg.ai[i - pl.length]; }, five = t => SLOTS.map(x => P[t.roster[x]]);
  const share = (t, cap = 100, pow = .7) => Math.min(1, cap / five(t).reduce((a, p) => a + p.pts, 0)) ** pow;   // five scorers can't all get their usual shots
  const value = x => x.pts + .7 * x.reb + 1.1 * x.ast + 1.7 * (x.stl + x.blk), f1 = x => x.toFixed(1), plural = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`;
  function games(lg, k, col) { // every game of playoff series k, with a line for all ten starters
    const m = lg.po[k], r = rng(hash(lg.days.slice(k * 9) + m.a + '.' + m.b) * 13 + k), A = teamAt(lg, m.a), B = teamAt(lg, m.b);
    return [...m.g].map(x => {
      const lines = [[m.a, A], [m.b, B]].flatMap(([i, t]) => { const h = share(t, col ? 66 : 95, .9); return five(t).map(p => { const v = .62 + .68 * r() + (r() > .9 ? .32 : 0), n = (z, a = .55, b = .9) => Math.round(z * (a + b * r())); return { i, p, pts: Math.round(p.pts * h * v), reb: n(p.reb), ast: n(p.ast), stl: n(p.stl, .2, 1.6), blk: n(p.blk, .2, 1.6) }; }); });
      const sum = i => lines.filter(l => l.i === i).reduce((a, l) => a + l.pts, 0) + Math.round((col ? 6 : 12) + r() * (col ? 6 : 11)), w = x === '1' ? m.a : m.b, l = w === m.a ? m.b : m.a; let sw = sum(w), sl = sum(l); if (sw <= sl) { const mid = Math.round((sw + sl) / 2), gap = 1 + Math.floor(r() * 9); sw = Math.max(sw, mid + gap); sl = sw - gap; }
      return { w, sw, sl, lines };
    });
  }
  function moment(lg, k, col) { // the performance people will remember from a series
    const g = games(lg, k, col), n = g.length, best = g.flatMap((x, j) => x.lines.filter(l => l.i === x.w).map(l => ({ l, j, v: value(l) + (j === 6 ? 14 : j === n - 1 ? 5 : 0) + (l.reb > 9 && l.ast > 9 && l.pts > 9 ? 12 : 0) }))).reduce((a, b) => b.v > a.v ? b : a), { l, j } = best, z = g[j], at = `Game ${j + 1}`, nm = short(l.p.name);
    if (n === 7 && g[6].sw - g[6].sl < 4) return `Game 7 finished ${g[6].sw}-${g[6].sl}. ${nm} had ${l.pts}${j === 6 ? '' : ' in ' + at}`;
    if (l.reb > 9 && l.ast > 9 && l.pts > 9) return `${nm} had a triple-double in ${at}: ${l.pts} points, ${l.reb} rebounds, ${l.ast} assists`;
    return `${nm} ${l.pts >= (col ? 32 : 40) ? 'dropped' : 'led the way with'} ${l.pts} in ${at}, a ${z.sw}-${z.sl} win`;
  }
  function moveName(lg, m, k) { const v = m.m[k], o = teamAt(lg, k ? m.a : m.b); return v === 1 ? `Doubling ${short(five(o).sort((a, b) => b.pts - a.pts || a.id - b.id)[0].name)}` : v === 2 ? 'Slowing it down' : `Switching to ${SYSTEMS[v - 10].n}`; }
  window.Extra = { games, moment, moveName, teamAt, short };
})();
