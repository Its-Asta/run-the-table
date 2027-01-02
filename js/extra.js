/* What happens around the result: awards, playoff box scores, and the "why you won or lost" report.
   Awards and box scores are made up from each player's real averages. The seed is the season itself, so everyone in a room sees the same ones. */
(function () {
  const { P, SLOTS, SYSTEMS, COACH, strength, seat, solve, comboOf, ME, DYN, termsOf, eraLabel, edge, beat, matchup, upper, clash, clashWhy, coachShift, expected, coachBoost, match, DAYS, won, hash, table, seriesOdds, winP, HALF, QUARTER, before, gain, calls, needs, HOT, inLg: teamAt, nightOf, stepIn, guardOf, defense, slotsOf, fitsSlot, place, benchOn, aucOn, going, AUC, rateOf, playSeason, openRound, reached, rank } = window.RTT;
  const rng = seed => () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const short = n => { const a = n.split(' '); return a.length < 2 ? n : a.slice(1).join(' ').replace(/ (Jr\.|Sr\.|II|III|IV)$/, ''); };
  const five = t => SLOTS.map(x => P[t.roster[x]]), mixed = t => Math.floor(rng(hash(t) * 31 + 5)() * 1e6);
  const share = (t, cap = 100, pow = .7) => Math.min(1, cap / five(t).reduce((a, p) => a + p.pts, 0)) ** pow;   // five scorers can't all get their usual shots
  const value = x => x.pts + .7 * x.reb + 1.1 * x.ast + 1.7 * (x.stl + x.blk), f1 = x => x.toFixed(1), plural = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`;

  const key = lg => lg.days || 'z' + lg.z, daysFrom = (lg, k) => lg.days.slice(k * 9) || 'z' + lg.z;   // what the made-up numbers grow from. A tournament has no season, so it uses its own number

  /* ---------- awards ---------- */
  /* Everybody who started for one of the 16 teams, ranked for every award. rook = who's in his first season (only a dynasty knows). A Defensive Player of the Year needs steals or blocks, and everybody has to say he's a good defender */
  function ranks(lg, col, rook) {
    const w = table(lg.days).w, r = rng(hash(key(lg)) * 7 + 1), all = [];
    for (let i = 0; i < 16; i++) { const t = teamAt(lg, i), k = share(t); five(t).forEach((p, n) => { const v = () => .94 + .12 * r(); all.push({ i, p, n, pts: p.pts * k * v(), reb: p.reb * v(), ast: p.ast * v(), stl: p.stl * v(), blk: p.blk * v() }); }); }
    const by = (f, l = all) => l.map(x => [f(x), x]).sort((a, b) => b[0] - a[0]).map(x => x[1]), mvp = by(x => value(x) + w[x.i] * .32), teams = [0, 1].map(() => Array(5).fill(null)), free = p => (p.mask || 0);
    for (const x of mvp) { const s = [x.n, ...slotsOf(free(x.p)).map(z => SLOTS.indexOf(z))], at = [0, 1].flatMap(k => s.filter(z => z >= 0 && !teams[k][z]).slice(0, 1).map(z => [k, z]))[0]; if (at) teams[at[0]][at[1]] = x; if (teams.every(t => t.every(Boolean))) break; }
    return { all, mvp, pts: by(x => x.pts), def: by(x => x.stl * 2.4 + x.blk * 1.15 + x.reb * .07 + defense(x.p.id) * .65 + w[x.i] * .03), roy: rook ? by(x => value(x) + w[x.i] * .12, all.filter(x => rook.includes(x.p.id))) : [], teams };
  }
  function awards(lg, col, rook) { // [the award, who won it, the line under his name]. In the NBA the All-NBA teams come after that, in teams()
    const all = [], cup = lg.cup, R = cup ? null : ranks(lg, col, rook);
    if (cup) { // from the box scores, because there was no season
      const sum = {}; lg.po.forEach((m, k) => m.bye || games(lg, k, col).forEach(g => g.lines.forEach(l => { const q = sum[l.i + '.' + l.p.id] ||= { i: l.i, p: l.p, n: 0, v: 0, pts: 0, reb: 0, ast: 0, stl: 0, blk: 0 }; q.n++; q.v += value(l) + (g.w === l.i ? 9 : 0); ['pts', 'reb', 'ast', 'stl', 'blk'].forEach(k => q[k] += l[k]); }))); Object.values(sum).forEach(q => { ['pts', 'reb', 'ast', 'stl', 'blk'].forEach(k => q[k] /= q.n); all.push(q); });
    }
    const top = f => all.reduce((a, b) => f(b) > f(a) ? b : a), line = x => `${f1(x.pts)} pts, ${f1(x.reb)} reb, ${f1(x.ast)} ast`, m = cup ? top(x => x.v) : R.mvp[0], s = cup ? top(x => x.pts) : R.pts[0], d = cup ? top(x => x.stl * 2 + x.blk * 1.7 + x.reb * .22) : R.def[0], out = [[cup ? 'Player of the tournament' : col ? 'Player of the Year' : 'MVP', m, line(m)]];
    if (lg.po.length === 7 && !cup) { const g = games(lg, 6, col), c = won(lg.po[6]), sum = {}; g.forEach(x => x.lines.filter(l => l.i === c).forEach(l => { const q = sum[l.p.id] ||= { i: c, p: l.p, pts: 0, reb: 0, ast: 0, stl: 0, blk: 0 }; ['pts', 'reb', 'ast', 'stl', 'blk'].forEach(k => q[k] += l[k] / g.length); })); const b = Object.values(sum).sort((a, z) => value(z) - value(a))[0]; out.push([col ? 'Best player of the final' : 'Finals MVP', b, line(b)]); }
    if (R?.roy[0]) out.push(['Rookie of the Year', R.roy[0], line(R.roy[0])]);
    out.push([cup || col ? 'Top scorer' : 'Scoring champ', s, f1(s.pts) + ' points a game'], [cup || col ? 'Best defender' : 'Defensive Player of the Year', d, `${f1(d.stl)} steals, ${f1(d.blk)} blocks`]); return out;
  }
  const TEAMS_ = ['First Team', 'Second Team'], allTeams = (lg, col) => lg.cup ? [] : ranks(lg, col).teams.map((t, k) => [`${col ? 'All-America' : 'All-NBA'} ${TEAMS_[k]}`, t]);
  /* one man's year: what he won, and where he ended up in the races he nearly won. { aw: [awards], rc: [[award, his place, the id of the winner]] } */
  function yearFor(lg, id, rook) {
    const R = ranks(lg, false, rook), aw = awards(lg, false, rook).filter(a => a[1].p.id === id).map(a => a[0]), rc = [['MVP', R.mvp, 5], ['Defensive Player of the Year', R.def, 4], ['Scoring champ', R.pts, 3], ['Rookie of the Year', R.roy, 3]].flatMap(([n, l, k]) => { const at = l.findIndex(x => x.p.id === id); return at > 0 && at < k ? [[n, at + 1, l[0].p.id]] : []; }); allTeams(lg, false).forEach(([n, t]) => t.some(x => x?.p.id === id) && aw.push(n)); return { aw, rc };
  }
  /* ---------- playoff box scores ---------- */
  function games(lg, k, col) { // every game of playoff series k, with a line for all ten starters
    const m = lg.po[k]; if (m.bye) return []; const r = rng(hash(daysFrom(lg, k) + m.a + '.' + m.b) * 13 + k);
    return [...m.g].map((x, j) => {
      const A = nightOf(lg, m, 0, m.x?.[j]), B = nightOf(lg, m, 1, m.x?.[j]);
      const lines = [[m.a, A], [m.b, B]].flatMap(([i, t]) => { const h = share(t, col ? 66 : 95, .9); return five(t).map(p => { const v = .62 + .68 * r() + (r() > .9 ? .32 : 0), n = (z, a = .55, b = .9) => Math.round(z * (a + b * r())); return { i, p, pts: Math.round(p.pts * h * v), reb: n(p.reb), ast: n(p.ast), stl: n(p.stl, .2, 1.6), blk: n(p.blk, .2, 1.6) }; }); });
      const gx = m.x?.[j]; if (gx) [[5, A, B, m.b], [6, B, A, m.a]].forEach(([q, us, them, o]) => { if (!gx[q]) return; const z = guardOf(us.roster, them.roster, gx[q] - 1, col), l = lines.find(l => l.i === o && l.p.id === z.A); l.pts = Math.round(z.A && P[z.A].pts * share(them, col ? 66 : 95, .9) * (1 - .13 * z.v) * (.9 + .2 * (mixed(lg.z + '.d' + k + '.' + j + q) % 1000) / 1000)); });   // what their star scores depends on who's on him
      const sum = i => lines.filter(l => l.i === i).reduce((a, l) => a + l.pts, 0) + Math.round((col ? 6 : 12) + r() * (col ? 6 : 11)), w = x === '1' ? m.a : m.b, l = w === m.a ? m.b : m.a; let sw = sum(w), sl = sum(l); if (sw <= sl) { const mid = Math.round((sw + sl) / 2), gap = 1 + Math.floor(r() * 9); sw = Math.max(sw, mid + gap); sl = sw - gap; }
      const f = m.x?.[j]?.[4] || 0; if (f & 25) { // the ending people saw: up to the last seconds the score is e, and a last shot decides it by one
        const o = m.x[j], e = level(lg, k, j, col, o), a = x === '1', hi = Math.max(...e), lo = Math.min(...e), v = mixed(lg.z + '.f' + k + '.' + j), hit = f & 8 ? a : !a; if (o[9] != null) [sw, sl] = f & 24 && hit ? [hi + 1, hi] : [hi, lo]; else if (f & 24) [sw, sl] = hit ? [hi + 3, hi + 2] : [hi + 2, hi + 1]; else { const own = e[a ? 1 : 0]; sw = hi + 2 + v % 5; sl = Math.min(sw - 2, own + v % 3); }
      }
      return { w, sw, sl, lines };
    });
  }
  /* The score with a few seconds left, for games that ended live or with a last shot. The plays before that are in js/live.js. o = the row of the game */
  function level(lg, k, j, col, o, who = o[4] & 8 ? 0 : o[4] & 16 ? 1 : -1) {
    if (!(o[4] & 1)) { const v = (col ? 66 : 98) + mixed(lg.z + '.m' + k + '.' + j) % (col ? 9 : 13); return [v, v]; }
    if (o[9] != null) return window.Live.ends(lg, k, j, col, o[9], o[10], o[4], who); const r = rng(hash(lg.z + '.q' + k + '.' + j) * 17 + 3); r(); r(); const top = Math.round((col ? 64 : 97) + r() * (col ? 9 : 12)); return [top, top + Math.floor(r() * 5) - 2];   // games from before the stories
  }
  const aWin = z => `${/^8/.test(z.sw) ? 'an' : 'a'} ${z.sw}-${z.sl} win`;
  function moment(lg, k, col) { // the performance people will remember from a series
    const g = games(lg, k, col), n = g.length, most = needs(lg.po[k]) * 2 - 1, best = g.flatMap((x, j) => x.lines.filter(l => l.i === x.w).map(l => ({ l, j, v: value(l) + (j === most - 1 ? 14 : j === n - 1 ? 5 : 0) + (l.reb > 9 && l.ast > 9 && l.pts > 9 ? 12 : 0) }))).reduce((a, b) => b.v > a.v ? b : a), { l, j } = best, z = g[j], at = most > 1 ? ` in Game ${j + 1}` : '', nm = short(l.p.name);
    if (n === most && g[n - 1].sw - g[n - 1].sl < 4) return `${most > 1 ? `Game ${n}` : 'It'} finished ${g[n - 1].sw}-${g[n - 1].sl}. ${nm} had ${l.pts}${j === n - 1 ? '' : at}`;
    if (l.reb > 9 && l.ast > 9 && l.pts > 9) return `${nm} had a triple-double${at}: ${l.pts} points, ${l.reb} rebounds, ${l.ast} assists`;
    const more = ['reb', 'ast', 'blk', 'stl'].map((x, q) => [l[x] / [10, 8, 3, 3][q], `${l[x]} ${['rebounds', 'assists', 'blocks', 'steals'][q]}`]).sort((a, b) => b[0] - a[0])[0]; if (z.lines.some(q => q.i === l.i && q.pts > l.pts) && more[0] >= 1) return `${nm} had ${l.pts} points and ${more[1]}${most > 1 ? `${at}, ${aWin(z)}` : ''}`;   // the best game isn't always the most points
    return `${nm} ${l.pts >= (col ? 32 : 40) ? 'dropped' : 'led the way with'} ${l.pts}${most > 1 ? `${at}, ${aWin(z)}` : ''}`;
  }

  /* ---------- why you won or lost ---------- */
  const meets = (i, from, to) => { const n = Array(16).fill(0); for (let d = from; d < to; d++) for (let k = 0; k < 8; k++) { const [a, b] = match(d, k); if (a === i) n[b]++; else if (b === i) n[a]++; } return n; };
  function expWins(lg, set, i, t, s) { // wins an average season would bring. With t and s: if team i had been this team all year
    const sh = coachShift(set), part = (from, to, old) => { const S = old > 1 && lg.s00 || old && lg.s0 || lg.s, at = j => old ? before(teamAt(lg, j)) : teamAt(lg, j), q = t || at(i), me = edge(t ? s : S[i], set.mode, sh); return meets(i, from, to).reduce((w, n, j) => n ? w + n * beat(me - edge(S[j], set.mode, sh) + upper(lg, q, at(j), set.mode), 0) : w, 0); };
    return part(0, QUARTER, 2) + part(QUARTER, HALF, 1) + part(HALF, DAYS, 0);
  }
  function report(s, id, label) { // label(i) = what to call team i. Returns plain text, the screen escapes it
    const R = s.results, lg = R.lg?.pl ? R.lg : null, i = lg ? lg.pl.findIndex(p => p.id === id) : -1, live = s.players.find(p => p.id === id), p = { ...(i >= 0 ? lg.pl[i] : {}), ...live }, row = R.rows.find(r => r.id === id); if (!row || !p.roster) return null;
    const set = s.settings, sg = set.tank ? -1 : 1, rate = q => strength(Object.values(q.roster), set.mode, q), st = rate(p), dp = before(p), ds = p.r0 ? rate(dp) : st, cup = !!lg?.cup, wins = q => { const x = +rate(q).s.toFixed(2); return lg && !cup ? expWins(lg, set, i, q, x) : expected(x, set.mode, coachShift(set)); }, base = lg && !cup ? expWins(lg, set, i) : wins(p), dBase = p.r0 ? wins(dp) : wins(p), good = [], bad = [], tips = [], th = n => n + (n % 10 === 1 && n !== 11 ? 'st' : n % 10 === 2 && n !== 12 ? 'nd' : n % 10 === 3 && n !== 13 ? 'rd' : 'th');
    const add = (v, t, d) => (v * sg > 0 ? good : bad).push({ v: Math.abs(v), t, d });
    // talent
    const tal = q => five(q).reduce((a, x) => a + x.ovr, 0) / 5, rank = (list, x) => list.filter(y => (y - x) * sg > 1e-9).length + 1, group = lg ? Array.from({ length: cup ? lg.pl.length : 16 }, (_, k) => teamAt(lg, k)) : s.players, tr = rank(group.map(tal), tal(p)), rr = lg ? rank(lg.s, lg.s[i]) : rank(R.rows.map(x => x.s), row.s), of = group.length;
    if (of > 1) { const t = `Your five average ${f1(tal(p))}, ${th(tr)} of ${of} ${lg && !cup ? 'in the league' : 'in the room'}${set.tank ? ' from the bottom' : ''}.`; if (tr <= Math.ceil(of / 3)) good.push({ v: 4, t: 'Talent', d: t }); else if (tr > of * 2 / 3) bad.push({ v: 4, t: 'Talent', d: t }); }
    st.notes.filter(n => Math.abs(n[0]) >= 1 && !/hurt$|fire$/.test(n[1])).forEach(n => add(n[0], n[1], `${n[0] > 0 ? '+' : ''}${n[0]} to your rating. ${n[2]}.`));
    // luck
    const luck = row.w - base; if (!s.daily && !s.beat && !cup && set.luck !== 'none' && Math.abs(luck) >= 3.5) add(Math.sign(luck) * Math.min(6, Math.abs(luck) / 2), 'Luck', `A team like yours wins about ${Math.round(base)} games. You got ${row.w}.`);
    // the deadline
    if (lg?.tr && p.r0) { const got = Object.values(p.roster).filter(x => !Object.values(p.r0).includes(x)), gave = Object.values(p.r0).filter(x => !Object.values(p.roster).includes(x)), d = lg.s[i] - lg.s0[i] - (p.hot ? HOT : 0), fm = p.fm || {}, nm = l => l.map(x => P[x].name).join(' and '); if (got.length) add(Math.abs(d) < .05 ? .05 : d, 'The trade deadline', `You got ${nm(got)} for ${nm(gave)}.${got.filter(x => fm[x]).map(x => fm[x] < 0 ? ` ${short(P[x].name)} was playing hurt.` : ` ${short(P[x].name)} caught fire.`).join('')} Your rating went from ${f1(lg.s0[i])} to ${f1(lg.s0[i] + d)}.`); }
    // playoffs
    if (lg) {
      const k = lg.po.findLastIndex(m => m.a === i || m.b === i), m = lg.po[k]; if (m && row.r < 4) { const mine = m.a === i, o = mine ? m.b : m.a, c = 100 * beat((mine ? 1 : -1) * seriesOdds(lg, m.a, m.b, 0, 0, set), 0), them = teamAt(lg, o), e = upper(lg, p, them, set.mode), y = lg.mx ? matchup(p, them, set.mode) : 0; bad.push({ v: 5, t: `The ${[cup ? 'quarterfinals' : 'first round', 'semifinals', 'final'][k < 4 ? 0 : k < 6 ? 1 : 2]}`, d: `On paper you had a ${Math.round(c)}% chance in each game against ${label(o)}.${e > -.08 ? '' : y <= e / 2 ? ` Their ${SYSTEMS[them.sys].n} beats your ${SYSTEMS[p.sys].n}.` : ` Their style suited them. ${clashWhy(them, p, set.mode, lg.av)}.`}` }); }
      let hit = 0, miss = 0, sum = 0; lg.po.forEach(m => { const q = m.a === i ? 0 : m.b === i ? 1 : -1; if (q >= 0 && m.x) m.x.forEach(x => { if (x[2 + q] < 0) return; const v = gain(x[q], x[2 + q]); sum += v; v > 0 ? hit++ : v < 0 && miss++; }); });
      if (hit + miss) add(sum ? Math.sign(sum) * Math.max(1, Math.min(5, Math.abs(sum) * 1.6)) : -.5, 'Your playoff calls', `${plural(hit, 'call')} paid off and ${miss} backfired.`);
      const nt = {}; lg.po.forEach((m, k) => { const q = m.a === i ? 0 : m.b === i ? 1 : -1; if (q >= 0 && m.x) m.x.forEach((x, n) => { const v = x[7 + q]; if (!v || n >= m.g.length) return; const z = nt[v] ||= [0, 0]; z[(m.g[n] === '1') === !q ? 0 : 1]++; }); });   // games without the usual five
      Object.entries(nt).forEach(([v, [w, l]]) => { if (+v === window.RTT.TOUGH) return (w >= l ? good : bad).push({ v: 2, t: 'Playing hurt', d: `${P[ME].name} played hurt in ${plural(w + l, 'game')}. You went ${w}-${l}.` }); const man = P[lg.pl[i].roster[SLOTS[v % 10 - 1]]], six = P[lg.pl[i].six]; (w >= l ? good : bad).push({ v: 1.4 + .8 * Math.abs(w - l), t: v > 10 ? `${short(man.name)} got hurt` : `Starting ${short(six.name)}`, d: v > 10 ? `He missed ${plural(w + l, 'game')}. You went ${w}-${l} with ${six.name} in his place.` : `You went ${w}-${l} with him in for ${man.name}.` }); });
      (lg.inj || []).filter(x => !x.f && Object.values(lg.pl[i].roster).includes(x.id)).forEach(x => bad.push({ v: 1.2 + x.g * .08, t: `${short(P[x.id].name)} got hurt`, d: `He missed ${x.g} games in the season with ${window.RTT.ILLS[x.k][0]}.` }));
      let made = 0, shots = 0; lg.po.forEach(m => { const q = m.a === i ? 0 : m.b === i ? 1 : -1; if (q >= 0 && m.x) m.x.forEach((x, n) => { if (x[4] & (q ? 16 : 8)) { shots++; if ((m.g[n] === '1') === !q) made++; } }); }); if (shots) (made * 2 >= shots ? good : bad).push({ v: 2 + Math.abs(made * 2 - shots) * .6, t: 'Last shots', d: `You hit ${made} of ${shots}. Each one decided a game.` });
      const men = (p.staff || []).map(c => [c, calls(lg, i, c)]).filter(x => x[1][1]); if (men.length) { const d = men.map(([c, [a, b]]) => `${COACH[c].name} was right in ${a} of ${plural(b, 'game')}`).join('. ') + '.', q = men.reduce((a, x) => a + x[1][0], 0) / men.reduce((a, x) => a + x[1][1], 0); (q >= .55 ? good : bad).push({ v: 1.2, t: 'Your assistants', d }); }
    }
    // the draft: what else was on the table in each round
    if (live && aucOn(s.settings)) { // the auction: what everybody cost
      const l = p.picks.filter(k => !k.bin).map(k => ({ k, q: P[k.id], w: Math.round(going(k.id)) })).sort((a, b) => b.w - b.k.v - a.w + a.k.v), a = l[0], z = l.at(-1), cash = AUC.cash - p.picks.reduce((t, k) => t + (k.v || 0), 0), bin = p.picks.filter(k => k.bin).map(k => P[k.id].name);
      if (a && a.w - a.k.v > 5) good.push({ v: 3, t: `${short(a.q.name)} for $${a.k.v}`, d: `Your best buy. A man like ${a.q.name} usually goes for about $${a.w}.` }); if (z && z.k.v - z.w > 6) bad.push({ v: 3, t: `$${z.k.v} for ${short(z.q.name)}`, d: `That was a lot. A man like ${z.q.name} usually goes for about $${z.w}.` });
      if (cash > 9) tips.push({ t: `You had $${cash} left`, d: 'Money is worth nothing after the auction. Bid a little higher next time.' }); if (bin.length) bad.push({ v: 2 + bin.length, t: 'The bargain bin', d: `The auction ended before your team was full, so you got ${bin.length > 1 ? bin.slice(0, -1).join(', ') + ' and ' + bin.at(-1) : bin[0]}.` });
    } else if (live && !s.daily && !((s.dyn || s.fd)?.y > 1)) {
      const others = new Map(); s.players.forEach(q => { if (q.id !== id && q.id !== 'rival') q.picks.forEach(k => others.set(P[k.id].person, Math.min(k.r, others.get(P[k.id].person) || 9))); }); let miss = null, hit = null;
      p.picks.forEach((k, n) => { if (k.stolen || k.auto) return; const q = P[k.id], slot = SLOTS.find(x => dp.roster[x] === k.id), rest = { ...dp.roster }; if (!slot) return; delete rest[slot]; const own = new Set([...Object.values(rest), ...(p.six ? [p.six] : [])].map(x => P[x].person)); let top = null;
        for (const x of q.combo.ids) { const a = P[x]; if (x === k.id || own.has(a.person) || (s.bans || []).includes(a.person) || !set.dupes && others.has(a.person) && others.get(a.person) <= k.r) continue; const ro = a.mask >> SLOTS.indexOf(slot) & 1 ? { ...rest, [slot]: x } : seat(rest, x); if (!ro) continue; const v = rate({ ...dp, roster: ro }).s * sg; if (!top || v > top.v) top = { v, a, ro }; }
        if (!top) return; const d = top.v - ds.s * sg; if (d > 0 && (!miss || d > miss.d)) miss = { d, a: top.a, q, r: k.r, ro: top.ro }; if (d < 0 && (!hit || d < hit.d)) hit = { d, a: top.a, q, r: k.r, ro: top.ro }; });
      const say = x => { const n = Math.round(Math.abs(wins({ ...dp, roster: x.ro }) - dBase)); return n ? `about ${plural(n, set.tank ? 'loss' : 'more win').replace('losss', 'losses')}${cup ? ' over a full season' : ''}` : 'a slightly better rating'; };
      if (hit && hit.d < -.8) good.push({ v: Math.min(5, -hit.d), t: `Taking ${short(hit.q.name)} in round ${hit.r}`, d: `Your best pick. Next best was ${hit.a.name}, and ${short(hit.q.name)} was worth ${say(hit)}.` });
      if (miss && miss.d > .4) tips.push({ old: miss.q.id, neu: miss.a.id, t: `Take ${short(miss.a.name)} over ${short(miss.q.name)}`, d: `He was there in round ${miss.r}, and he'd have been worth ${say(miss)}.` }); else if (p.picks.every(k => !k.auto)) good.push({ v: 1.5, t: 'The draft', d: 'You took the right player every round.' });
    }
    if (p.sys != null && !s.daily) {
      const alt = SYSTEMS.map((x, k) => [rate({ ...p, sys: k }).s * sg, k]).sort((a, b) => b[0] - a[0])[0], d = alt[0] - st.s * sg; if (alt[1] !== p.sys && d >= 1.5) tips.push({ sys: alt[1], t: `Run ${SYSTEMS[alt[1]].n} with this five`, d: `Same players, same coach, and your rating goes ${set.tank ? 'down' : 'up'} by ${f1(d)}.` });
      const free = live ? rbCoaches(s, id) : [], b = free.map(c => [coachBoost(COACH[c].rate[p.sys]) * sg, c]).sort((x, y) => y[0] - x[0])[0], cd = b ? b[0] - coachBoost(COACH[p.coach].rate[p.sys]) * sg : 0; if (cd >= 1) tips.push({ co: b[1], t: `Hire ${COACH[b[1]].name}`, d: `He was one of your four, and he's ${f1(cd)} points better for ${SYSTEMS[p.sys].n} than ${COACH[p.coach].name}.` });
    }
    const by = (a, b) => b.v - a.v, soft = t => ({ Coach: 'Your coach', 'System fit': 'A poor system fit', 'System demands': 'Missing your system\'s demands' })[t] || t; good.sort(by); bad.sort(by); const champ = lg ? row.r === 4 : R.champ === id, luckBad = bad.find(x => x.t === 'Luck'), over = lg && rr > 3 && champ;
    const head = s.daily ? 'What made your record' : champ ? 'Why you won' : lg && row.r === 0 ? 'Why you missed the playoffs' : 'Why you lost';
    const sum = s.daily || s.beat ? (bad[0] ? `${soft(bad[0].t)} hurt you most.` : 'Nothing held this team back.') : champ ? (over ? `You got hot at the right time. Your team was only rated ${th(rr)}.` : rr === 1 ? 'You had the best team, and you finished the job.' : `You had the ${th(rr)} best team and made it count.`) : rr === 1 ? (luckBad ? 'You had the best team on paper, and the luck went against you.' : 'You had the best team on paper. It just wasn\'t your night.') : `You had the ${th(rr)} best team of ${of}${bad.find(x => x.t !== 'Talent' && !x.t.startsWith('The ')) ? `. ${soft(bad.find(x => x.t !== 'Talent' && !x.t.startsWith('The ')).t)} hurt you most` : ''}.`;
    return { head, sum, good: good.slice(0, 5), bad: bad.slice(0, 5), tips };
  }
  function moveName(lg, o, v, t = teamAt(lg, o)) { return v === 1 ? `Doubling ${short(five(t).sort((a, b) => b.pts - a.pts || a.id - b.id)[0].name)}` : v === 2 ? 'Slowing it down' : v === 3 ? 'Pushing the pace' : v > 9 ? `Switching to ${SYSTEMS[v - 10].n}` : 'Playing it straight'; }   // o = the team it was used on
  /* ---------- run it back ----------
     The same league again with one thing changed. ch = { old, neu } for another player, { sys } for another system, { co } for another coach, { best } for the best six he could have had,
     { keep } in dynasty mode for a man you let go last summer: he takes the place of whoever you signed instead. If somebody else ended up with the man you take, they get yours instead. There are no trades, and nobody
     makes calls in the playoffs, so it's only about the players. Nothing here is saved or counted. */
  const dynOf = (s, id) => s.dyn || (s.fd ? { z: s.fd.z, y: s.fd.y, men: s.fd.men, dead: s.fd.dead?.[id] || 0, gone: s.fd.gone?.[id] || [], four: s.fd.four?.[id] || [], ...(s.fd.sc ? { sc: s.fd.sc[id] ?? 2 } : {}) } : null);   // his dynasty, alone or with friends
  const rbOn = (s, id) => s.phase === 'done' && !aucOn(s.settings) && !s.daily && !s.beat && !s.results.th && !!(s.players.find(p => p.id === id)?.picks?.some(k => !k.stolen) || s.dyn && s.dyn.y > 1 && s.host === id || s.fd?.y > 1 && s.fd.gone?.[id]?.length);
  const rbHas = (t, person) => [...SLOTS.filter(x => P[t.roster[x]]?.person === person), ...(t.six && P[t.six].person === person ? ['six'] : [])][0];
  function rbPut(t, at, id) { // team t with this man in place of whoever is at that spot, or null if he can't play there
    if (at === 'six') return { ...t, six: id }; const rest = { ...t.roster }; delete rest[at]; const ro = fitsSlot(id, at) ? { ...rest, [at]: id } : seat(rest, id); return ro && { ...t, roster: ro };
  }
  const rbCoaches = (s, id) => { const p = s.players.find(p => p.id === id); return ((dynOf(s, id)?.y > 1 ? dynOf(s, id).four : p?.cs?.c) || []).filter(c => c !== p.coach && !p.staff?.includes(c) && (s.settings.dupes || !s.players.some(q => q !== p && q.id !== 'rival' && (q.coach === c || q.staff?.includes(c))))); };   // the others he could have hired
  function rbTeams(s, id, ch) { // every team as it was drafted, with the change made. Returns { all, i: mine, to: who got the other man } or null
    const lg = s.results.lg, set = s.settings, all = (lg ? [...lg.pl, ...lg.ai] : s.players).map(before), i = all.findIndex(p => p.id === id); if (i < 0) return null; if (!ch) return { all, i, to: -1 }; const me = all[i], { old, neu } = ch; if (ch.best) return rbBest(s, id)?.T || null; if (ch.keep) return rbKeep(s, id, all, i, ch.keep);
    if (ch.sys != null) { if (!SYSTEMS[ch.sys] || me.sys == null || ch.sys === me.sys) return null; all[i] = { ...me, sys: ch.sys }; return { all, i, to: -1 }; } if (ch.co) { if (!rbCoaches(s, id).includes(ch.co)) return null; all[i] = { ...me, coach: ch.co }; return { all, i, to: -1 }; }
    const at = [...SLOTS, 'six'].find(x => (x === 'six' ? me.six : me.roster[x]) === old); if (!at) return null; const rest = { ...me, roster: { ...me.roster } }; if (at === 'six') rest.six = null; else delete rest.roster[at];
    if (rbHas(rest, P[neu].person)) return null; const mine = rbPut(me, at, neu); if (!mine) return null; all[i] = mine;
    const to = set.dupes ? -1 : all.findIndex((t, j) => j !== i && rbHas(t, P[neu].person)); if (to >= 0) { const t = rbPut(all[to], rbHas(all[to], P[neu].person), old); if (!t) return null; all[to] = t; } return { all, i, to };
  }
  function rbMen(s, id, old) { // who else was there when he spun that team? Nobody who was banned, gone already, or can't be fitted in
    const p = s.players.find(p => p.id === id), k = p.picks.find(k => k.id === old), gone = new Set(s.bans || []); if (!s.settings.dupes) s.players.forEach(q => { if (q !== p) q.picks.forEach(z => { if (z.r <= k.r) gone.add(P[z.id].person); }); }); p.picks.forEach(z => { if (z.r < k.r) gone.add(P[z.id].person); });
    if (dynOf(s, id)?.y > 1) s.players.forEach(q => { if (q !== p) q.picks.forEach(z => gone.add(P[z.id].person)); }); const D = dynOf(s, id), left = D ? rbRoom(s, id) + (D.men[old] || termsOf(D, old)).m : 999;   // in a dynasty the rivals sign first, and he has to fit under the cap
    return P[old].combo.ids.filter(x => x !== old && !gone.has(P[x].person) && (!D || termsOf(D, x).m <= left) && rbTeams(s, id, { old, neu: x })).sort((a, b) => P[b].pts - P[a].pts);
  }
  function rbKeep(s, id, all, i, man) { // out = who makes room for him: the newcomer he'd have been better than
    const g = dynOf(s, id)?.gone?.find(x => x.id === man), me = all[i], p = s.players.find(p => p.id === id); if (!g || rbHas(me, P[man].person)) return null; const in_ = SLOTS.filter(x => me.roster[x] !== ME), new_ = in_.filter(x => p.picks.some(k => k.id === me.roster[x])); let top = null;
    for (const x of new_.length ? new_ : in_) { const q = rbPut({ ...me, dy: { ...me.dy, [man]: g.d } }, x, man), v = q && rateOf(q, s.settings.mode); if (q && (!top || v > top.v)) top = { v, q, out: me.roster[x] }; } if (!top) return null; all[i] = top.q;
    const to = all.findIndex((t, j) => j !== i && rbHas(t, P[man].person)); if (to >= 0) { const t = rbPut(all[to], rbHas(all[to], P[man].person), top.out); if (!t) return null; all[to] = t; } return { all, i, to, out: top.out };
  }
  const rbRoom = (s, id) => { const d = dynOf(s, id), me = before(s.players.find(p => p.id === id)); return d.y < 2 ? 999 : window.RTT.capOf(s.settings) - (d.dead || 0) - (window.RTT.SCOUTS[d.sc]?.m || 0) - [...Object.values(me.roster), ...(me.six ? [me.six] : [])].reduce((a, i) => a + (d.men[i] || termsOf(d, i)).m, 0); };   // what was left under the cap that year
  const rbPaid = (s, id, man, out) => { const d = dynOf(s, id), g = d.gone.find(x => x.id === man); return rbRoom(s, id) + (d.men[out] || termsOf(d, out)).m + (g.r ? Math.round(g.m / 2) : 0) >= g.m; };   // could he have paid the man he let go? Releasing him cost half his salary
  let bestOf = null;
  function rbBest(s, id) { // the perfect draft: the best man of every team he picked from, as long as they all fit together. Same system, same coach. Returns { l: [{ r: round, old, neu }], hit: how many he got right, T }
    const key = s.results.at + '.' + s.game + '.' + id; if (bestOf?.key === key) return bestOf.v; const B = rbTeams(s, id), p = s.players.find(p => p.id === id); if (!B || !rbOn(s, id) || s.dyn || s.fd) return null; const me = B.all[B.i], set = s.settings, sg = set.tank ? -1 : 1, men = [...SLOTS.map(x => me.roster[x]), ...(me.six ? [me.six] : [])], rounds = p.picks.filter(k => !k.stolen && men.includes(k.id)).sort((a, b) => a.r - b.r), fixed = men.filter(i => !rounds.some(k => k.id === i)), no = new Set(), memo = new Map();
    const worth = i => sg * (P[i].ovr + (me.sys == null ? 0 : .8 * P[i].fit[me.sys]));
    const lay = ids => { // the best way to line these men up, or null if they can't play together
      const all = [...ids, ...fixed], k = [...all].sort((a, b) => a - b).join(); if (memo.has(k)) return memo.get(k); let top = null; if (new Set(all.map(i => P[i].person)).size === all.length) {
        const put = six => { const ro = solve({}, all.filter(i => i !== six), me.roster); if (!ro) return; const t = { ...me, roster: ro, ...(six ? { six } : {}) }, v = sg * rateOf(t, set.mode); if (!top || v > top.v + 1e-9) top = { v, t }; };
        if (me.six) { const l = [...all].sort((a, b) => P[a].ovr - P[b].ovr); l.slice(0, 3).forEach(put); if (!top) l.slice(3).forEach(put); } else put(null); if (men.every(i => all.includes(i))) { const v = sg * rateOf(me, set.mode); if (!top || v >= top.v) top = { v, t: me }; } } memo.set(k, top); return top;
    };
    for (let z = 0; z < 8; z++) {
      const opt = rounds.map(k => { const gone = new Set([...(s.bans || []), ...fixed.map(i => P[i].person)]); if (!set.dupes) s.players.forEach(q => { if (q !== p) q.picks.forEach(u => { if (u.r <= k.r) gone.add(P[u.id].person); }); }); const l = P[k.id].combo.ids.filter(i => i !== k.id && !no.has(i) && !gone.has(P[i].person)).sort((a, b) => worth(b) - worth(a)).slice(0, 9); return [k.id, ...l]; });
      let top = null; for (const from of [rounds.map(k => k.id), opt.map(l => [...l].sort((a, b) => worth(b) - worth(a))[0])]) { // climb from two places: one man at a time, then two at a time
        let ids = from, v = lay(ids)?.v ?? -1e9; const go = (n, l) => { const x = [...ids]; l.forEach(([k, i]) => x[k] = i); const w = lay(x); if (w && w.v > v + 1e-9) { v = w.v; ids = x; return true; } return false; };
        for (let more = true; more;) { more = false; opt.forEach((l, k) => l.forEach(i => { if (i !== ids[k]) more = go(1, [[k, i]]) || more; })); if (!more) opt.forEach((l, a) => opt.forEach((m, b) => { if (b > a) l.forEach(i => m.forEach(j => { if (i !== ids[a] && j !== ids[b]) more = go(2, [[a, i], [b, j]]) || more; })); })); }
        if (v > (top?.v ?? -1e9)) top = { v, ids };
      }
      if (!top) return null; const t = lay(top.ids).t, all = [...B.all]; all[B.i] = t; let spare = rounds.map(k => k.id).filter(i => !top.ids.some(h => P[h].person === P[i].person)).sort((a, b) => P[b].ovr - P[a].ovr), stuck = 0;   // whoever loses a man gets one of the ones he let go
      if (!set.dupes) for (const i of top.ids) { const j = all.findIndex((q, h) => h !== B.i && rbHas(q, P[i].person)); if (j < 0) continue; const at = rbHas(all[j], P[i].person), y = spare.find(y => rbPut(all[j], at, y)); if (y == null) { stuck = i; break; } all[j] = rbPut(all[j], at, y); spare = spare.filter(a => a !== y); }
      if (stuck) { no.add(stuck); continue; } const l = rounds.map((k, h) => ({ r: k.r, old: k.id, neu: top.ids[h] })), v = { l, hit: l.filter(a => a.old === a.neu).length, T: { all, i: B.i, to: -1 } }; bestOf = { key, v }; return v;
    } return null;
  }
  function rbSim(s, T) { // one more season with these teams. Call the function it returns as often as you like
    const lg = s.results.lg, set = s.settings, sh = coachShift(set), rate = T.all.map(t => rateOf(t, set.mode)), n = lg ? lg.pl.length : 0;
    if (!lg) { const p = winP(rate[T.i], set.mode, sh); return () => { let g = ''; for (let k = 0; k < 82; k++) g += (set.luck === 'none' ? k < Math.round(82 * p) : Math.random() < p) ? 'W' : 'L'; if (set.luck !== 'real') g = [...g].sort(() => Math.random() - .5).join(''); const w = g.split('W').length - 1; return { g, w, l: 82 - w, top: s.results.rows.every(r => r.id === T.all[T.i].id || (set.tank ? r.w >= w : r.w <= w)) }; }; }
    const base = { ...lg, pl: T.all.slice(0, n), ai: T.all.slice(n), s: rate, gs: null, th: null, tr: null }, e = rate.map(x => edge(x, set.mode, sh)), adv = new Map(), on = (a, b) => { const k = a * 16 + b; if (!adv.has(k)) adv.set(k, upper(base, T.all[a], T.all[b], set.mode)); return adv.get(k); };
    return () => { const g = lg.cup ? { days: '', seeds: rate.map((_, k) => k).sort((a, b) => rate[b] - rate[a]) } : playSeason(e, set.luck, on), L = { ...base, ...g, po: [], z: Math.floor(Math.random() * 1e6) }; for (let r = 0; r < 3; r++) openRound(L, r, set); const w = lg.cup ? 0 : table(L.days).w[T.i]; return { L, w, l: 82 - w, r: reached(L, T.i), seed: L.seeds.indexOf(T.i) + 1 }; };
  }
  function rbOften(s, T, n = 150) { // what a team like this does on average
    const f = rbSim(s, T); let w = 0, t = 0; for (let k = 0; k < n; k++) { const x = f(); w += x.w; t += x.r === 4 || x.top ? 1 : 0; } return { w: w / n, t: t / n };
  }

  window.Extra = { dynOf, rbPaid, rbOn, rbTeams, rbMen, rbCoaches, rbBest, rbSim, rbOften, level, awards, allTeams, ranks, yearFor, games, moment, report, moveName, teamAt, expWins, short };
})();
