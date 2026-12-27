/* Things that carry on from one game to the next: daily missions. */
(function () {
  const { P, SYSTEMS, hash } = window.RTT;
  const wonBy = m => m.g.at(-1) === '1' ? m.a : m.b, SEVEN = 84;

  /* ---------- daily missions ----------
     Three a day, the same for everybody: one easy, one normal, one hard. They change at midnight UTC, like the daily challenge. n = how often you have to do it
     that day, f = how often you did it in one game. x is made by about() below. */
  const EASY = [
    { t: 'Finish 2 games', n: 2, f: () => 1 }, { t: 'Draft 3 players from the 1980s or earlier', n: 3, f: x => x.men(p => /^19[678]/.test(p.era)) }, { t: 'Draft 2 men who are 7 feet tall', n: 2, f: x => x.men(p => p.tall >= SEVEN) },
    { t: 'Draft 5 shooters', n: 5, f: x => x.men(p => p.shoot) }, { t: 'Play the daily challenge', n: 1, f: x => x.s.daily && !x.s.wk ? 1 : 0 }, { t: 'Draft 2 men who average 25 points', n: 2, f: x => x.men(p => p.pts >= 25) }
  ];
  const MID = [
    { t: 'Win 55 games in a season', n: 1, f: x => +(x.league && x.row.w >= 55) }, { t: 'Win 2 playoff series', n: 2, f: x => x.series }, { t: 'Make 2 trades at the deadline', n: 2, f: x => x.deals },
    { t: 'Gamble on a season moment and win', n: 1, f: x => +(x.p.mo?.o && x.p.mo.v > 0) }, { t: 'Win 2 playoff games with a new man on their star', n: 2, f: x => x.wins(r => r[5 + x.side(r)] > 0) }, { t: 'Play an auction draft', n: 1, f: x => +!!x.s.settings.auction },
    { t: 'Finish a 2 v 2 game', n: 1, f: x => +!!x.R.duo }, { t: 'Make the playoffs running {sys}', n: 1, f: (x, k) => +(x.row.r > 0 && x.p.sys === k) }
  ];
  const HARD = [
    { t: 'Win a title', n: 1, f: x => +(x.row.r === 4) }, { t: 'Hit a last shot in the playoffs', n: 1, f: x => x.wins(r => r[4] & (x.side(r) ? 16 : 8)) }, { t: 'Score 15 in the three-point contest', n: 1, f: x => +(x.three >= 15) },
    { t: 'Win a playoff game with your sixth man starting', n: 1, f: x => x.wins(r => r[7 + x.side(r)] > 0) }, { t: 'Win 3 playoff games on a trick that worked', n: 3, f: x => x.wins(r => r[x.side(r)] > 0 && r[x.side(r)] < 4 && r[x.side(r)] === r[2 + x.side(r)]) }, { t: 'Win 65 games in a season', n: 1, f: x => +(x.league && x.row.w >= 65) }
  ];
  const REWARD = 25;
  function missions(day) { // the three of this day: [{ t, n, f }]
    return [EASY, MID, HARD].map((l, i) => { const h = hash(day + '.mission' + i), m = l[h % l.length], k = Math.floor(h / 31) % 8; return { t: m.t.replace('{sys}', SYSTEMS[k].n), n: m.n, f: x => m.f(x, k) }; });
  }
  function about(s, id) { // everything the missions ask about one person's game
    const R = s.results, L = R.lg, row = R.rows.find(r => r.id === id), i = L ? L.pl.findIndex(p => p.id === id) : -1, p = { ...(i >= 0 ? L.pl[i] : {}), ...s.players.find(q => q.id === id) }, mine = L ? L.po.filter(m => !m.bye && (m.a === i || m.b === i)) : [], games = mine.flatMap(m => (m.x || []).map((r, j) => ({ r: Object.assign([...r], { side: m.a === i ? 0 : 1 }), won: (m.g[j] === '1') === (m.a === i) })).slice(0, m.g.length)); if (!row) return null;
    return { s, R, row, p, league: !!L && !L.cup, series: mine.filter(m => wonBy(m) === i).length, deals: (L?.tr || []).filter(t => t.i === i || t.j === i).length, side: r => r.side, wins: f => games.filter(g => g.won && f(g.r)).length, men: f => (s.players.find(q => q.id === id)?.picks || []).filter(k => f(P[k.id])).length, three: L?.th?.ok[id]?.p ?? (R.th ? row.b : 0) };
  }

  window.More = { missions, about, REWARD, EASY, MID, HARD };
})();
