/* Things that carry on from one game to the next: daily missions and the record book. And the front page about the season you just played. */
(function () {
  const { P, SLOTS, SYSTEMS, hash, seat, count, table, inLg, shooter, needs, momentText, eraLabel, comboOf } = window.RTT, X = window.Extra;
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

  /* ---------- the record book ----------
     { n: games, w: wins and l: losses in full seasons, t: titles, best: your best season, top: your highest rated team, men: {id: how often you drafted him} }.
     Tank, dynasty and challenge games don't count, and neither do shared phones, because nobody knows whose game it was. add() is the same as rtt.book_add() in setup.sql. */
  const empty = () => ({ n: 0, w: 0, l: 0, t: 0, best: null, top: null, men: {}, q: [] });
  function entry(s, id) { // one finished game as a line for the book, or null if it doesn't count
    const R = s.results, L = R.lg, row = R.rows.find(r => r.id === id), p = s.players.find(q => q.id === id), t = L ? L.pl.find(q => q.id === id) : p; if (!row || !t?.roster || count(t.roster) < 5 || s.settings.tank || s.dyn || s.beat || R.th) return null;
    return { at: Math.round(R.at), m: s.settings.mode, w: row.w, l: row.l, r: row.r || 0, c: L?.cup ? 1 : 0, s: +(+row.s).toFixed(1), five: SLOTS.map(x => t.roster[x]), sys: t.sys ?? null, coach: t.coach ?? null, ids: (p || t).picks?.map(k => k.id) || Object.values(t.roster) };
  }
  function add(b, g) { // q = the last 30 games, so a game that comes in twice only counts once
    if (b?.q?.includes(g.at)) return b; const o = { ...empty(), ...b, men: { ...b?.men } }, line = { at: g.at, m: g.m, w: g.w, l: g.l, s: g.s, five: g.five, sys: g.sys, coach: g.coach, ...(g.r === 4 ? { t: 1 } : {}) }; o.n++; if (g.r === 4) o.t++; if (!g.c) { o.w += g.w; o.l += g.l; if (!o.best || g.w > o.best.w || g.w === o.best.w && g.s > o.best.s) o.best = line; }
    if (g.s && (!o.top || g.s > o.top.s)) o.top = line; g.ids.forEach(i => o.men[i] = (o.men[i] || 0) + 1); o.q = [...o.q, g.at].slice(-30); return o;
  }
  const people = b => { const l = {}; Object.entries(b.men).forEach(([id, n]) => { const p = P[id]; if (!p) return; const q = l[p.person] ||= { n: 0, p }; q.n += n; if (p.ovr > q.p.ovr) q.p = p; }); return Object.values(l); };   // one line per man, whatever team or era you took him from
  const favorites = b => people(b).sort((a, c) => c.n - a.n || c.p.ovr - a.p.ovr);
  function allTime(b) { // the best five out of everybody you've ever drafted. The ones you keep coming back to get a little extra
    let ro = {}; for (const x of people(b).filter(x => x.p.mode !== 'col').concat(people(b).filter(x => x.p.mode === 'col')).map(x => [x.p.ovr + 1.2 * Math.min(5, x.n - 1), x.p]).sort((a, c) => c[0] - a[0])) { const r = seat(ro, x[1].id); if (r) { ro = r; if (count(ro) === 5) break; } } return count(ro) === 5 ? ro : null;
  }

  /* ---------- the front page ----------
     Everything in it really happened in that season. A story is { v: how big, h: headline, d: text, p: the man in the picture, k: what it's about, so the same thing isn't told twice }.
     me = what to call the person who's reading if the game only knows him as You. The first story is always the winner. */
  function stories(s, me) {
    const R = s.results, L = R.lg, col = s.settings.mode === 'col', n = L.pl.length, half = L.days.length > 82, all = L.cup ? null : table(L.days), w1 = !L.cup && half ? table(L.days, 41).w : null, out = [], sh = X.short;
    const N = i => { const p = L.pl[i]; if (p) return p.tn || (p.name === 'You' ? me : p.name); const t = inLg(L, i), c = comboOf(s.settings.mode, t.t, t.e); if (!c) return t.gn; return `${eraLabel(t.e)} ${c.short}`; }, the = i => i < n ? N(i).replace(/^The home team$/, 'the home team') : 'the ' + N(i), The = i => i < n ? N(i) : 'The ' + N(i), many = i => i >= n || !!L.pl[i].tn && /s$/.test(L.pl[i].tn), v = (i, a, b) => many(i) ? a : b, nth = k => k + (k % 10 === 1 && k !== 11 ? 'st' : k % 10 === 2 && k !== 12 ? 'nd' : k % 10 === 3 && k !== 13 ? 'rd' : 'th');
    const seed = i => L.seeds.indexOf(i) + 1, rec = i => L.cup ? '' : `${all.w[i]}-${82 - all.w[i]}`, rd = k => k < 4 ? 'the first round' : k < 6 ? 'the semifinals' : 'the final', cnt = (m, i) => m.g.split(i === m.a ? '1' : '0').length - 1, box = L.po.map((m, k) => m.bye ? [] : X.games(L, k, col)), Z = 'gone', person = i => i < n && !L.pl[i].bot, an = x => (/^8/.test(x) ? 'an ' : 'a ') + x, ev = L.cup ? 'tournament' : 'playoffs';
    const f = L.po[6], c = wonBy(f), l = c === f.a ? f.b : f.a, sc = `${cnt(f, c)}-${cnt(f, l)}`, aw = X.awards(L, col), star = (aw.find(a => /Finals|final$|tournament/.test(a[0])) || aw[0])[1], need = needs(f), last = X.moment(L, 6, col);
    const D = R.duo, dn = D && D[0].ids.map(id => L.pl.findIndex(p => p.id === id)).sort((a, b) => (N(b) === 'The home team') - (N(a) === 'The home team'));
    if (D) out.push({ v: 100, k: 'win', h: `${N(dn[0])} and ${N(dn[1])} win it together`, d: `Their two teams won ${D[0].t} games, playoffs included. ${D[1].ids.map(id => L.pl.findIndex(p => p.id === id)).sort((a, b) => (N(b) === 'The home team') - (N(a) === 'The home team')).map(N).join(' and ')} got ${D[1].t}. ${The(c)} took the title, beating ${the(l)} ${sc}.`, p: star.p });
    else out.push({ v: 100, k: 'win', h: !L.cup && all.w[c] === 82 ? `${N(c)} ${v(c, 'run', 'runs')} the table` : !L.cup && seed(c) > 4 ? `${N(c)} ${v(c, 'shock', 'shocks')} everybody` : need > 3 && f.g.length === 4 ? `${N(c)} ${v(c, 'sweep', 'sweeps')} the final` : need > 3 && f.g.length === 7 ? `${N(c)} ${v(c, 'survive', 'survives')} Game 7` : `${N(c)} ${v(c, 'win', 'wins')} it all`,
      d: `${The(c)} beat ${the(l)} ${need > 1 ? sc + ' ' : ''}in the final.${!L.cup && seed(c) > 4 ? ` They were only the ${nth(seed(c))} seed.` : ''} ${last}.`, p: star.p });
    L.po.forEach((m, k) => { if (m.bye) return; const a = wonBy(m), b = a === m.a ? m.b : m.a, big = (person(a) || person(b)) ? 14 : 0; let x = 0, y = 0, up = false; for (const g of m.g) { (g === '1') === (b === m.a) ? x++ : y++; if (x === 3 && y <= 1) up = true; }
      if (needs(m) === 4 && up) out.push({ v: 58 + big, k: 'c' + b, h: `${N(b)} ${v(b, 'blow', 'blows')} a 3-1 lead`, d: `${The(b)} needed one more win against ${the(a)} in ${rd(k)} and never got it.` });
      else if (!L.cup && seed(b) === 1 && k < 4) out.push({ v: 52 + big, k: 'c' + b, h: `Top seed ${N(b)} out early`, d: `${rec(b)} in the season, then out in the first round. ${The(a)} did it in ${m.g.length} ${m.g.length === 1 ? 'game' : 'games'}.` });
      else if (!L.cup && seed(a) - seed(b) > 2 && a !== c) out.push({ v: 34 + big + 2 * (seed(a) - seed(b)), k: 'c' + b, h: `${N(a)} ${v(a, 'upset', 'upsets')} ${N(b)}`, d: `The ${nth(seed(a))} seed knocked out the ${nth(seed(b))} seed ${cnt(m, a)}-${cnt(m, b)} in ${rd(k)}.` });
      (m.x || []).forEach((r, j) => { const q = r[4] & 8 ? 0 : r[4] & 16 ? 1 : -1; if (q < 0 || j >= m.g.length) return; const i = q ? m.b : m.a, o = q ? m.a : m.b, hit = (m.g[j] === '1') === !q, man = shooter(L, m, q, col, r), z = box[k][j], end = j === m.g.length - 1; if (hit) out.push({ v: 50 + (k > 5 ? 16 : k > 3 ? 8 : 0) + (end ? 12 : 0), k: 's' + i, h: `${sh(man.name)} at the buzzer`, d: `His shot beat ${the(o)} ${z.sw}-${z.sl} in ${needs(m) > 1 ? `Game ${j + 1} of ` : ''}${rd(k)}${end ? ` and sent ${v(o, 'them', the(o))} home` : ''}.`, p: man }); else if (end) out.push({ v: 54 + (k > 5 ? 14 : 0), k: 's' + i, h: `${sh(man.name)} misses, season over`, d: `He had the last shot for ${the(i)} in ${rd(k)}. ${The(o)} won ${z.sw}-${z.sl}.`, p: man }); }); });
    let top = null; box.forEach((l_, k) => l_.forEach((z, j) => z.lines.forEach(q => { const td = q.reb > 9 && q.ast > 9 && q.pts > 9, val = q.pts + (td ? 12 : 0) + (person(q.i) ? 5 : 0); if (z.w === q.i && (!top || val > top.val)) top = { val, q, z, k, j, td }; })));
    if (top) out.push({ v: 26 + top.val / 2.6, k: 'top', h: top.td ? `Triple-double for ${sh(top.q.p.name)}` : `${sh(top.q.p.name)} drops ${top.q.pts}`, d: `${top.td ? `${top.q.pts} points, ${top.q.reb} rebounds and ${top.q.ast} assists` : `The biggest night of the ${ev}`} in ${an(top.z.sw + '-' + top.z.sl)} win for ${the(top.q.i)}.`, p: top.q.p });
    if (!L.cup) out.push({ v: 30, k: 'mvp', h: `${sh(aw[0][1].p.name)} is ${col ? 'Player of the Year' : 'MVP'}`, d: `${aw[0][2]} for ${the(aw[0][1].i)}, who went ${rec(aw[0][1].i)}.`, p: aw[0][1].p });
    L.pl.forEach((p, i) => { const who = N(i), r = R.rows.find(x => x.id === p.id), nt = [0, 0]; let slot = 0;
      L.po.forEach(m => (m.x || []).forEach((x, j) => { const q = m.a === i ? 0 : m.b === i ? 1 : -1; if (q < 0 || !(x[7 + q] > 10) || j >= m.g.length) return; slot = x[7 + q] % 10; nt[(m.g[j] === '1') === !q ? 0 : 1]++; }));
      if (slot && person(i)) { const man = P[p.roster[SLOTS[slot - 1]]], six = P[p.six]; out.push(nt[0] >= nt[1] ? { v: 46, k: 'i' + i, h: `${sh(six.name)} to the rescue`, d: `${man.name} got hurt, ${six.name} stepped in, and ${the(i)} went ${nt[0]}-${nt[1]} without him.`, p: six } : { v: 48, k: 'i' + i, h: `What if ${sh(man.name)} was healthy?`, d: `He got hurt in the playoffs. ${The(i)} went ${nt[0]}-${nt[1]} without him.`, p: man }); }
      const t = (L.tr || []).filter(t => t.i === i || t.j === i).at(-1); if (t && w1 && person(i)) { const got = P[t.i === i ? t.y : t.x], gave = P[t.i === i ? t.x : t.y], a = w1[i], b = all.w[i] - a, df = b - a; if (Math.abs(df) > 4) out.push({ v: 32 + Math.abs(df) * 1.6, k: 't' + i, h: df > 0 ? `The ${sh(got.name)} trade pays off` : `The ${sh(got.name)} trade backfires`, d: `${The(i)} ${v(i, 'were', 'was')} ${a}-${41 - a} before getting him for ${gave.name}, and ${b}-${41 - b} after.`, p: got }); }
      if (!L.cup && r?.r === 0 && person(i)) out.push({ v: 40 + (r.w > 41 ? 6 : 0), k: 'm' + i, h: `${who} ${v(i, 'miss', 'misses')} the playoffs`, d: `${r.w}-${82 - r.w} was only good enough for ${nth(seed(i))}. ${r.w > 41 ? 'A winning record, and still on the couch.' : 'It\'s going to be a long summer.'}` });
      if (p.mo?.o && person(i)) out.push({ v: 27, k: 'g' + i, h: p.mo.v > 0 ? `${who}'s gamble pays off` : `${who}'s gamble backfires`, d: `${momentText(p).replace(/^You/, 'They')}.` });
    });
    const buy = s.players.flatMap(p => (p.picks || []).filter(k => k.v > 34).map(k => ({ k, i: L.pl.findIndex(q => q.id === p.id) }))).filter(b => b.i >= 0).sort((a, b) => b.k.v - a.k.v)[0]; if (buy) out.push({ v: 38 + buy.k.v / 5, k: 'buy', h: `$${buy.k.v} for ${sh(P[buy.k.id].name)}`, d: `${The(buy.i)} spent that much of $100 on one man in the auction. ${buy.i === c ? 'Worth every dollar.' : 'It didn\'t bring a title.'}`, p: P[buy.k.id] });
    const th = L.th?.w; if (th) { const man = P[L.th.man[th]], o = L.th.ok[th]; out.push({ v: 20 + o.p, k: 'three', h: `${sh(man.name)} can't miss`, d: `${o.p} points in the three-point contest, with ${o.s} in a row at one point.`, p: man }); }
    // smaller news, for when it was a quiet year
    let far = null; box.forEach((l_, k) => l_.forEach(z => { if (!far || z.sw - z.sl > far.z.sw - far.z.sl) far = { z, k }; })); if (far) { const o = far.z.w === L.po[far.k].a ? L.po[far.k].b : L.po[far.k].a; out.push({ v: 14 + (far.z.sw - far.z.sl) / 2, k: 'far', h: `${N(far.z.w)} ${v(far.z.w, 'win', 'wins')} by ${far.z.sw - far.z.sl}`, d: `The widest gap of the ${ev}: ${far.z.sw}-${far.z.sl} against ${the(o)} in ${rd(far.k)}.` }); }
    const fav = L.s.reduce((a, x, i) => x > L.s[a] ? i : a, 0); if (fav !== c) out.push({ v: 21, k: 'fav', h: `The favorite ${L.po.some(m => m.a === fav || m.b === fav) ? 'falls short' : 'never shows up'}`, d: `${The(fav)} had the best team on paper, rated ${(+L.s[fav]).toFixed(1)}. ${The(c)} had the trophy.` });
    if (!L.cup) { const bst = L.seeds[0]; if (bst !== c) out.push({ v: 19, k: 'bst', h: `${rec(bst)}, and no ring`, d: `${The(bst)} had the best record in the league. It didn't count in ${rd(L.po.findLastIndex(m => m.a === bst || m.b === bst))}.` }); }
    const pt = aw.find(a => /^Top scorer|^Scoring/.test(a[0])), df = aw.find(a => /^Best defender|^Defensive/.test(a[0])); if (pt) out.push({ v: 16, k: 'pts', h: `Nobody could stop ${sh(pt[1].p.name)}`, d: `He led ${L.cup ? 'the tournament' : 'the league'} with ${pt[2]} for ${the(pt[1].i)}.`, p: pt[1].p }); if (df) out.push({ v: 15, k: 'def', h: `${sh(df[1].p.name)} locks the door`, d: `${df[2]} a game for ${the(df[1].i)}. Best defender of the ${L.cup ? 'tournament' : 'year'}.`, p: df[1].p });
    if (L.cup) out.push({ v: 17, k: 'pot', h: `${sh(star.p.name)} is the best man here`, d: `Player of the tournament with ${aw[0][2]} for ${the(star.i)}.`, p: star.p });
    const l5 = [], ks = new Set(), men = new Set(); out.sort((a, b) => b.v - a.v); for (const twice of [false, true]) for (const x of out) { if (l5.length > 4 || ks.has(x.k) || !twice && x.k !== 'win' && x.p && men.has(x.p.person)) continue; ks.add(x.k); if (x.k !== 'win' && x.p) men.add(x.p.person); l5.push(x); } return l5;   // one story per subject, and one per man unless it was a really quiet year
  }
  window.More = { stories, missions, about, REWARD, EASY, MID, HARD, empty, entry, add, favorites, allTime };
})();
