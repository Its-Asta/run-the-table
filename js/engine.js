/* Game rules. Solo games run entirely on this file; online games run the same rules inside the database (supabase/setup.sql). */
(function () {
  const D = window.RTT_DATA, SLOTS = ['PG', 'SG', 'SF', 'PF', 'C'], ERAS = ['1960', '1970', '1980', '1990', '2000', '2010', '2020'];
  const COL_ERAS = ['LEG', '2000', '2010', '2020'];
  const combos = D.combos.map((c, i) => ({ i, mode: c[0], team: c[1], era: c[2], name: c[3], daily: !!c[4], coach: c[5], sys: c[6], short: c[7], real: c[8] || 0, best: c[9] || 0, ids: [] }));
  const P = {};
  { // unpack the columns in data/players.js
    const names = D.names.split('|'); let pr = 0, co = 0, nm = 0;
    for (let i = 0; i < D.mask.length; i++) {
      pr += D.person[i]; co += D.combo[i]; nm += D.name[i]; const c = combos[co], f = +D.flag[i];
      P[i + 1] = { id: i + 1, person: pr, combo: c, mode: c.mode, team: c.team, era: c.era, name: names[nm], mask: D.mask.charCodeAt(i) - 64, pts: D.pts[i] / 10, reb: D.reb[i] / 10, ast: D.ast[i] / 10, stl: D.stl[i] / 10, blk: D.blk[i] / 10,
        est: !!(f & 1), star: !!(f & 2), shoot: !!(f & 4), season: D.season[i] + 1960, ovr: D.ovr[i] / 10, ht: D.ht[i], tall: Math.abs(D.ht[i]), fit: D.fit.map(x => +x[i]) };
      c.ids.push(i + 1);
    }
  }
  const comboOf = (mode, team, era) => combos.find(c => c.mode === mode && c.team === team && c.era === era);
  const teamInfo = (mode, team) => { const t = D.teams[mode + ':' + team] || [team, '#333', '#fff']; return { name: t[0], c1: t[1], c2: t[2] }; };
  const eraLabel = e => e === 'LEG' ? 'Legends' : e + 's';
  const seasonLabel = y => (y - 1) + '-' + String(y % 100).padStart(2, '0');
  const slotsOf = mask => SLOTS.filter((s, i) => mask >> i & 1);
  const fitsSlot = (id, slot) => !!(P[id].mask >> SLOTS.indexOf(slot) & 1);
  const count = roster => SLOTS.filter(s => roster[s]).length;

  /* Seat a new player. Tries an open spot first, then slides team-mates around. Returns a full lineup or null. */
  function seat(roster, id, wanted) {
    const ids = SLOTS.filter(s => roster[s]).map(s => roster[s]);
    if (wanted) {
      if (!fitsSlot(id, wanted)) return null;
      if (!roster[wanted]) return { ...roster, [wanted]: id };
      const rest = { ...roster }; const bumped = rest[wanted]; delete rest[wanted];
      const out = solve({ [wanted]: id }, SLOTS.filter(s => rest[s]).map(s => rest[s]), rest, bumped);
      return out;
    }
    const open = SLOTS.find(s => !roster[s] && fitsSlot(id, s));
    if (open) return { ...roster, [open]: id };
    return solve({}, [...ids, id], roster);
  }
  function solve(done, left, prefer, extra) {
    const all = extra ? [...left, extra] : left;
    if (!all.length) return done;
    const [id, ...rest] = all, home = SLOTS.find(s => prefer[s] === id);
    const tries = [...(home ? [home] : []), ...SLOTS.filter(s => s !== home)];
    for (const s of tries) if (!done[s] && fitsSlot(id, s)) { const r = solve({ ...done, [s]: id }, rest, prefer); if (r) return r; }
    return null;
  }
  /* With a bench there's a sixth spot, for anybody. Where does a new man go? A starting spot if he fits one, or the bench. If the bench man can fill the hole
     in the five, he moves up. Returns { l: the five, six } or null */
  function place(p, id, bench) {
    const n = count(p.roster), l = n < 5 && seat(p.roster, id); if (l) return { l, six: p.six || null }; if (!bench) return null; if (!p.six) return { l: p.roster, six: id };
    const up = n === 4 && seat(p.roster, p.six); return up ? { l: up, six: id } : null;
  }
  const legal = lineup => { const ids = Object.values(lineup); return Object.keys(lineup).every(s => SLOTS.includes(s) && P[lineup[s]] && fitsSlot(lineup[s], s)) && new Set(ids).size === ids.length; };

  /* Playstyles: how the five fit together. The same list lives in rtt.style() in setup.sql. */
  const FIT = {
    nba: { ast: 7, reb: 10, blk: 2, stl: 1.8, pts: 25, pass: 5, big: 6, small: 78 }, col: { ast: 5, reb: 8, blk: 1.8, stl: 1.8, pts: 20, pass: 3.5, big: 4, small: 77 }
  };
  FIT.star = FIT.nba;
  const BIG = 83;
  const feet = h => Math.floor(h / 12) + "'" + Math.round(h % 12) + '"';
  const STYLES = [
    { n: 'Floor general', v: 1.5, d: f => `Someone averages ${f.ast}+ assists`, ok: (t, f) => t.some(p => p.ast >= f.ast) },
    { n: 'Glass cleaner', v: 1.5, d: f => `Someone averages ${f.reb}+ rebounds`, ok: (t, f) => t.some(p => p.reb >= f.reb) },
    { n: 'Rim protector', v: 1.5, d: f => `Someone averages ${f.blk}+ blocks`, ok: (t, f) => t.some(p => p.blk >= f.blk) },
    { n: 'Ball hawk', v: 1, d: f => `Someone averages ${f.stl}+ steals`, ok: (t, f) => t.some(p => p.stl >= f.stl) },
    { n: 'Splash zone', v: 1.5, d: () => '4 or 5 shooters, so nobody can help off anyone', ok: t => t.filter(p => p.shoot).length >= 4 },
    { n: 'Twin towers', v: 1, d: () => `Two players ${feet(BIG)} or taller`, ok: t => t.filter(p => p.tall >= BIG).length >= 2 },
    { n: 'Passing big', v: 1, d: f => `A center averaging ${f.big}+ assists`, ok: (t, f) => t.some(p => p.mask & 16 && p.ast >= f.big) },
    { n: 'Old teammates', v: 1, d: () => 'Two players from the same team and era (not in All-Stars mode)', ok: (t, f, m) => m !== 'star' && new Set(t.map(p => p.combo.i)).size < t.length },
    { n: 'Small ball', v: 1, d: f => `Average height ${feet(f.small)} or less, with 4 or 5 shooters`, ok: (t, f) => t.length === 5 && small(t, f) && t.filter(p => p.shoot).length >= 4 },
    { n: 'Too small', v: -2, d: f => `Average height ${feet(f.small)} or less without 4 shooters to make it work`, ok: (t, f) => t.length === 5 && small(t, f) && t.filter(p => p.shoot).length < 4 },
    { n: 'No spacing', v: -3, d: () => 'No shooters at all, so the paint is packed', ok: t => !t.some(p => p.shoot) },
    { n: 'Tight spacing', v: -1.5, d: () => 'Only one shooter', ok: t => t.filter(p => p.shoot).length === 1 },
    { n: 'Nobody passes', v: -2, d: f => `Nobody averages ${f.pass}+ assists`, ok: (t, f) => !t.some(p => p.ast >= f.pass) },
    { n: 'One ball problem', v: -2, d: f => `4 players average ${f.pts}+ points, and there's only one ball`, ok: (t, f) => t.filter(p => p.pts >= f.pts).length === 4 },
    { n: 'Nobody shares', v: -4, d: f => `All 5 players average ${f.pts}+ points`, ok: (t, f) => t.filter(p => p.pts >= f.pts).length === 5 }
  ];
  const small = (t, f) => t.reduce((a, p) => a + p.tall, 0) <= f.small * 5;
  const notesFor = (ids, mode, sys) => { const t = ids.map(i => P[i]), f = FIT[mode], skip = sys == null ? [] : SYSTEMS[sys].skip; return STYLES.filter(s => !skip.includes(s.n) && s.ok(t, f, mode)).map(s => [s.v, s.n, s.d(f)]); };
  const SHIFT = { nba: 0.5, star: 4, col: 1.5 }; // All-Star pools are stacked, so they need a stronger team for the same record
  /* ---------- systems and coaches ---------- */
  /* Each system asks for three things. v(team) is what you have, n is what you need. College numbers come second.
     The same list lives in rtt.asks() in setup.sql. */
  const sum = (t, k) => t.reduce((a, p) => a + p[k], 0), most = (t, k) => t.reduce((a, p) => Math.max(a, p[k]), 0);
  const shooters = { w: 'shooters', v: x => x.t.filter(p => p.shoot).length };
  const ask = (n, c, w, v) => ({ n, c, w, v });
  const SYSTEMS = [ // order matters: it matches the ratings in data/coaches.js and the fit digits in data/players.js
    { n: 'Seven Seconds', d: 'Push it and shoot before the defense is set', skip: ['Too small'], ask: [ask(3, 3, shooters.w, shooters.v), ask(8, 5.5, 'assists from one passer', x => most(x.t, 'ast')), ask(115, 90, 'points between your five', x => sum(x.t, 'pts'))] },
    { n: 'Pace and Space', d: 'Five out, threes all night', skip: ['Too small'], ask: [ask(4, 4, shooters.w, shooters.v), ask(1, 1, 'a shooter at PF or C', x => x.big.filter(p => p.shoot).length), ask(25, 16, 'assists between your five', x => sum(x.t, 'ast'))] },
    { n: 'Motion', d: 'Cut, screen and keep the ball moving', skip: ['Too small'], ask: [ask(28, 17, 'assists between your five', x => sum(x.t, 'ast')), ask(4, 4, 'players with 4+ assists', x => x.t.filter(p => p.ast >= x.c(4, 2.5)).length), ask(3, 3, shooters.w, shooters.v)] },
    { n: 'Triangle', d: 'Read and react from the wing and the post', skip: ['Tight spacing'], ask: [ask(25, 19, 'points from your SG or SF', x => most(x.wing, 'pts')), ask(4, 2.4, 'assists from your PF or C', x => most(x.big, 'ast')), ask(79, 78, 'average height', x => x.t.length ? sum(x.t, 'tall') / x.t.length : 0)] },
    { n: 'Post-Centric', d: 'Throw it inside and let him work', skip: ['Tight spacing', 'Too small'], ask: [ask(46, 36, 'points from your PF and C', x => sum(x.big, 'pts')), ask(22, 18, 'rebounds from your PF and C', x => sum(x.big, 'reb')), ask(7, 4.5, 'assists from your PG or SG', x => most(x.guard, 'ast'))] },
    { n: 'Grit and Grind', d: 'Slow it down and defend', skip: ['Tight spacing', 'Nobody passes'], ask: [ask(40, 33, 'rebounds between your five', x => sum(x.t, 'reb')), ask(12.5, 12, 'steals and blocks between your five', x => sum(x.t, 'stl') + sum(x.t, 'blk')), ask(3, 3, 'players with 1.5+ steals or blocks', x => x.t.filter(p => p.stl >= 1.5 || p.blk >= 1.5).length)] },
    { n: 'Run and Press', d: 'Full-court pressure and fast breaks', skip: ['Tight spacing', 'Too small'], ask: [ask(7.5, 7.5, 'steals between your five', x => sum(x.t, 'stl')), ask(3, 3, 'players with 1.5+ steals', x => x.t.filter(p => p.stl >= 1.5).length), ask(115, 90, 'points between your five', x => sum(x.t, 'pts'))] },
    { n: 'Star Ball', d: 'Give one star the ball and spread out', skip: ['One ball problem'], ask: [ask(29, 22, 'points from one star', x => most(x.t, 'pts')), ask(3, 3, shooters.w, shooters.v), ask(8, 5.5, 'assists from one passer', x => most(x.t, 'ast'))] }
  ];
  const HIT = 1, MISS = -1.5;
  function asks(roster, sys, mode) { // what the system wants, and how close this lineup is
    const at = (...k) => k.map(s => P[roster[s]]).filter(Boolean), col = mode === 'col', x = { t: at(...SLOTS), big: at('PF', 'C'), wing: at('SG', 'SF'), guard: at('PG', 'SG'), c: (a, b) => col ? b : a };
    return SYSTEMS[sys].ask.map(k => { const need = col ? k.c : k.n, have = Math.round(k.v(x) * 10) / 10; return { need, have, ok: have >= need, w: col ? k.w.replace('4+ assists', '2.5+ assists') : k.w, tall: k.w === 'average height' }; });
  }
  /* Matchups: every system beats two others and loses to two. How big the edge is depends on how many of its own three demands
     the team hits: all three turns an even game into 58-42, none is worth nothing. Same list as rtt.edge() in setup.sql. */
  const BEATS = [{ 3: 'Runs before the Triangle gets set', 6: 'One long pass beats a press' }, { 4: 'Shooters pull the big men away from the rim', 5: 'Shooters stretch out a packed defense' },
    { 6: 'Quick passing breaks a press', 7: 'Five players moving beat one star' }, { 2: 'Patient reads take away its rhythm', 5: 'Cuts and reads pick a set defense apart' }, { 0: 'Too big inside for a small, fast five', 2: 'Size punishes all those cutters' },
    { 0: 'Slows it down and stops the running', 7: 'The whole defense loads up on the star' }, { 1: 'Pressure ruins the passes to open shooters', 4: 'Never lets the big men get set' }, { 1: 'Hunts the weakest defender every time', 3: 'One star breaks the pattern' }];
  const EDGE = .3228, PLAYOFFS = 1.2,   // the best players play more in the playoffs, so the better team's advantage grows by a fifth
    losesTo = sys => BEATS.map((b, i) => sys in b ? i : -1).filter(i => i >= 0);
  const hits = (p, mode) => p.sys == null ? 0 : asks(p.roster, p.sys, mode).filter(a => a.ok).length;
  function matchup(a, b, mode) { // > 0 when a's system has the edge over b's. In log-odds, so it adds straight onto the difference between the two teams
    if (a.sys == null || b.sys == null) return 0; if (b.sys in BEATS[a.sys]) return EDGE * hits(a, mode) / 3; if (a.sys in BEATS[b.sys]) return -EDGE * hits(b, mode) / 3; return 0;
  }
  /* Styles: where a five gets its points against who is guarding it. A team that lives at the rim struggles against shot blockers, and a team that
     lives on threes struggles against ball hawks. The other way round, a team that shoots from outside leaves the shot blockers with nothing to do.
     look = [rim, threes, blocks, steals]. The first two come from data/tend.js and count for more the more a man scores. A team is measured against the
     average of its own league (lg.av), so nobody gains or loses from the eras in play. Rooms without a league use MIDDLE, what drafted teams average.
     Same numbers as rtt.look() and rtt.clash() in setup.sql. */
  const MIDDLE = { nba: [8.8, 5.5, 4.95, 7.3], star: [9.6, 5.1, 6.2, 8.3], col: [9, 7.7, 4.8, 7.2] }, SPREAD = { nba: [1.8, 3, 1.3, 1.1], star: [2, 3.3, 1.7, 1.2], col: [1.5, 2.4, 1.6, 1.2] }, CLASH = .06, CLASHTOP = .25, seenLook = new Map();
  function look(roster) {
    const ids = Object.values(roster).sort((a, b) => a - b), key = ids.join(), had = seenLook.get(key); if (had) return had; const T = window.RTT_TEND || '', n = T.length / 6, lv = (k, i) => P[i].tend ? P[i].tend[k] : T ? parseInt(T[k * n + i - 1], 36) : 0, w = ids.reduce((a, i) => a + P[i].pts, 0) || 1;
    const out = [1, 0].map(k => ids.reduce((a, i) => a + P[i].pts * lv(k, i), 0) / w).concat([['blk', 'wall'], ['stl', 'hawk']].map(([k, m]) => ids.reduce((a, i) => a + P[i][k] + (P[i][m] || 0), 0))); if (seenLook.size > 4000) seenLook.clear(); seenLook.set(key, out); return out;
  }
  const lookAvg = teams => [0, 1, 2, 3].map(k => +(teams.reduce((a, t) => a + look(t.roster)[k], 0) / teams.length).toFixed(2));
  const leans = (roster, mode, av) => look(roster).map((x, k) => Math.max(-2, Math.min(2, (x - (av || MIDDLE[mode])[k]) / SPREAD[mode][k])));   // how far from the average, -2 to 2
  function clash(a, b, mode, av) { // > 0 when a's style suits a better than b. In log-odds, like matchup()
    const x = leans(a.roster, mode, av), y = leans(b.roster, mode, av); return Math.max(-CLASHTOP, Math.min(CLASHTOP, CLASH * (y[0] * x[2] + y[1] * x[3] - x[0] * y[2] - x[1] * y[3])));
  }
  const CLASHES = [['Blocks shots, against a team that lives at the rim', 'Gives up the rim, but the other team rarely goes there'], ['Quick hands, against a team that lives on threes', 'Slow to shooters, but the other team rarely shoots threes'],
    ['Attacks the rim, and nobody\'s there to block it', 'Scores away from the shot blockers'], ['Rains threes on a team that can\'t chase shooters', 'Barely shoots threes, so the ball hawks have nobody to chase']];
  function clashWhy(a, b, mode, av) { // the biggest reason a's style beats b's
    const x = leans(a.roster, mode, av), y = leans(b.roster, mode, av), t = [[y[0], x[2]], [y[1], x[3]], [x[0], -y[2]], [x[1], -y[3]]].map(([p, q]) => [p * q, p > 0 ? 0 : 1]), k = t.reduce((m, z, i) => z[0] > t[m][0] ? i : m, 0); return CLASHES[k][t[k][1]];
  }
  const STYLED = [[0, 'Attacks the rim', 'Rarely gets to the rim'], [1, 'Lives on threes', 'Rarely shoots threes'], [2, 'Blocks shots', 'Weak at protecting the rim'], [3, 'Quick hands', 'Slow to shooters']];
  const styled = (roster, mode, av) => { const x = leans(roster, mode, av); return STYLED.filter(z => Math.abs(x[z[0]]) >= .75).map(z => z[x[z[0]] > 0 ? 1 : 2]); };   // how a team plays, in words
  const upper = (lg, a, b, mode) => (lg.mx ? matchup(a, b, mode) : 0) + (lg.mx > 1 ? clash(a, b, mode, lg.av) : 0);   // everything in a's favor before a ball is bounced. mx: 1 = systems only (leagues from before styles counted), 2 = styles too
  /* Who guards who: before a playoff game you can put any of your five on their star. His own man covers whoever is left. A good defender (data/def.js, 0 to 9)
     takes something away, but a small man gets shot over and a big one can't keep up with a shooter or a point guard. Worth up to 3 rating points either way,
     and nothing if you leave it alone. Same numbers as rtt.hold() and rtt.guard() in setup.sql. */
  const defense = i => P[i].dfn ?? (window.RTT_DEF ? +window.RTT_DEF[i - 1] : 4), tendLv = (k, i) => { if (P[i].tend) return P[i].tend[k] / 23; const T = window.RTT_TEND || '', n = T.length / 6; return T ? parseInt(T[k * n + i - 1], 36) / 23 : .3; };
  const durable = i => P[i].dur ?? (window.RTT_DUR ? +window.RTT_DUR[i - 1] : 2);   // how well his body holds up, 0 (always hurt) to 4 (iron man), from the games he really missed (data/dur.js)
  function hold(d, a) { // how well man d can guard man a
    const x = P[d].tall - P[a].tall, off = x < -4 ? (-4 - x) * .25 * (.5 + 1.5 * tendLv(1, a)) : x > 4 ? (x - 4) * .25 * (.5 + 1.5 * tendLv(0, a) + (P[a].mask & 1 ? .4 : 0)) : 0; return Math.max(-4, Math.min(3, (defense(d) - 4) * .55 - off)) + (P[d].lock || 0) - (P[a].free || 0);
  }
  function guardOf(us, them, k, col) { // k = the slot of the man you put on their star. Returns who is on who, and what it takes off their rating (v)
    const star = SLOTS.reduce((a, s, i) => P[them[s]].pts > P[them[SLOTS[a]]].pts || P[them[s]].pts === P[them[SLOTS[a]]].pts && them[s] < them[SLOTS[a]] ? i : a, 0), at = (r, i) => r[SLOTS[i]], w = i => Math.min(1.25, P[i].pts / (col ? 20 : 26)); if (k == null || k < 0) k = star;
    const A = at(them, star), B = at(them, k), man = at(us, k), own = at(us, star), v = k === star ? 0 : w(A) * (hold(man, A) - hold(own, A)) + .4 * w(B) * (hold(own, B) - hold(man, B));
    return { star, k, A, B, man, own, v: r1(Math.max(-3, Math.min(3, v))) };
  }
  const guardVal = (us, them, k, col) => k ? guardOf(us, them, k - 1, col).v : 0;   // k = slot + 1 here, 0 = nobody moved
  function bestGuard(us, them, col) { let top = .05, out = 0; for (let k = 1; k < 6; k++) { const v = guardVal(us, them, k, col); if (v > top) { top = v; out = k; } } return out; }
  const askText = a => a.tall ? feet(a.need) + ' average height' : a.w.startsWith('a shooter') ? 'A' + a.w.slice(1) : a.need + '+ ' + a.w;
  const COACH = {}; (window.RTT_COACHES || []).forEach(c => COACH[c[0]] = { id: c[0], mode: c[1], name: c[2], eras: c[3], known: Object.entries(c[4]).map(([k, v]) => [['S7', 'PS', 'MO', 'TR', 'PO', 'GG', 'RP', 'ST'].indexOf(k), v]).sort((a, b) => b[1] - a[1]), rate: c[5] });
  Object.values(COACH).forEach(c => c.prime = c.known[0][0]);
  const coachMode = m => m === 'col' ? 'col' : 'nba';
  const r1 = x => Math.sign(x) * Math.round(Math.abs(x) * 10 + 1e-7) / 10, r3 = x => Math.round(x * 1000) / 1000;
  const coachBoost = q => r1(Math.max(-5, Math.min(4, (q - 62) / 8.5)));               // 62 out of 100 is neutral
  const FITMID = 7.2; // good players suit most systems, so a neutral five sits at a high B
  const fitAvg = (ids, sys) => ids.reduce((a, i) => a + +P[i].fit[sys], 0) / ids.length;
  const fitBoost = (ids, sys) => r1(Math.max(-5, Math.min(4, (fitAvg(ids, sys) - FITMID) * 1.6)));
  const grade = d => 'FFDDCCBBAA'[d];
  function planNotes(ids, plan) {
    if (!plan || plan.sys == null) return [];
    const out = [], n = SYSTEMS[plan.sys].n, c = COACH[plan.coach];
    if (c) { const q = c.rate[plan.sys]; out.push([coachBoost(q), 'Coach', `${c.name} is ${q} out of 100 at ${n}`, 1]); }
    if (plan.roster) { const a = asks(plan.roster, plan.sys, P[ids[0]].mode), k = a.filter(z => z.ok).length; out.push([k * HIT + (3 - k) * MISS, 'System demands', `You hit ${k} of 3: ` + a.map(z => `${askText(z)} (${z.tall ? feet(z.have) : z.have})`).join(', '), 1]); }
    out.push([fitBoost(ids, plan.sys), 'System fit', `Your five average ${/[AF]/.test(grade(Math.floor(fitAvg(ids, plan.sys)))) ? 'an' : 'a'} ${grade(Math.floor(fitAvg(ids, plan.sys)))} for ${n}`, 1]);
    return out;
  }
  const realText = (p, mode) => { if (p.gn) return `The real ${p.gn} went ${p.rec}, and that's what you're up against`; const c = comboOf(mode, p.t, p.e); return `The real ${eraLabel(p.e)} ${c.short} were ${p.real > 0 ? 'better' : 'weaker'} than this five looks on paper${c.best ? `. Their best season was ${c.best} wins` : ''}`; };
  const HOT = 1.5, OOP = -1.5, plays = (p, id) => !p.roster || Object.values(p.roster).includes(+id), formNotes = p => [...(p?.oop ? [[OOP, 'Out of position', `${P[p.oop].name} had to play somewhere he doesn't usually play`]] : []), ...Object.entries(p?.fm || {}).filter(([id]) => plays(p, id)).map(([id, v]) => [v, v > 0 ? 'Caught fire' : 'Playing hurt', `${P[id].name} ${v > 0 ? 'got hot' : 'was hurt'} after the trade`]), ...(p?.hot && plays(p, p.hot) ? [[HOT, 'Hot from three', `${P[p.hot].name} won the three-point contest`]] : []), ...(p?.mo?.v ? [[p.mo.v, 'Season moment', momentText(p)]] : []), ...(p?.sv ? [[p.sv, 'Locker room', p.sv > 0 ? 'The team plays for each other this season' : 'Not everybody gets along this season']] : [])];   // mo = what came out of the season moment. hot = your shooter, if he won the contest at the halfway point
  /* The sixth man: he plays behind the weakest starter at a position he can play. Worth 1 point if he's as good as that man, up to 2 if he's better, down to
     nothing if he's a lot worse, plus half a point if he brings something the five don't have. Same numbers as rtt.bench() in setup.sql. */
  const BENCHES = [['playmaking', 'ast'], ['rebounding', 'reb'], ['shot blocking', 'blk'], ['steals', 'stl']];
  function benchOf(p) { // { v: what he's worth, man: him, over: who he plays behind, adds: what he brings }
    if (!p?.six || !p.roster) return null; const S = P[p.six], f = FIT[S.mode], o = q => q.ovr + (p.dy?.[q.id] || 0), at = SLOTS.filter((x, i) => S.mask >> i & 1 && p.roster[x]).map(x => P[p.roster[x]]), five = Object.values(p.roster).map(i => P[i]); if (!at.length) return null;
    const over = at.reduce((a, q) => o(q) < o(a) ? q : a), adds = (BENCHES.find(([, k]) => S[k] >= f[k] && !five.some(q => q[k] >= f[k])) || (S.shoot && five.filter(q => q.shoot).length < 2 ? ['shooting'] : []))[0];
    return { v: r1(Math.max(0, Math.min(2, 1 + (o(S) - o(over)) * .1)) + (adds ? .5 : 0)), man: S, over, adds };
  }
  const benchNote = p => { const b = benchOf(p); return b ? [[b.v, 'Sixth man', `${b.man.name} plays behind ${b.over.name}${b.adds ? ` and brings ${b.adds}` : ''}`, 1]] : []; };
  const dyNote = (ids, p) => { if (!p?.dy) return []; const l = ids.map(i => [p.dy[i] || 0, i]).filter(x => x[0]), v = r1(l.reduce((a, x) => a + x[0], 0) / 5); return v ? [[v, 'Growth and age', l.sort((a, b) => Math.abs(b[0]) - Math.abs(a[0])).slice(0, 3).map(([d, i]) => `${P[i].name} ${d > 0 ? '+' : ''}${d}`).join(', '), 1]] : []; };   // dynasty mode: how much better or worse each man is than on his card
  function strength(ids, mode, plan) {
    const fit = notesFor(ids, mode, plan?.sys), notes = [...dyNote(ids, plan), ...planNotes(ids, plan), ...benchNote(plan), ...(ids.some(i => P[i].arc) ? sigNotes(ids, plan, fit) : []), ...fit, ...plan?.real ? [[plan.real, 'Real-life strength', realText(plan, mode)]] : [], ...formNotes(plan)], avg = ids.reduce((a, i) => a + P[i].ovr, 0) / 5;
    return { avg, s: avg + notes.reduce((a, n) => a + n[0], 0), notes };
  }
  // coaches lift most teams, so the bar moves up with them (and down in tank mode, where everyone hires the wrong man)
  const coachShift = x => !x.coach ? 0 : x.tank ? -10 : { nba: 4, star: 4.5, col: 3 }[x.mode] + (benchOn(x) ? 1 : 0);   // everybody has a sixth man, so he lifts the bar too
  const winP = (s, mode, shift = 0) => {
    s -= SHIFT[mode] + shift; const hi = Math.max(0, s - 92), lo = Math.max(0, 78 - s);
    return 1 / (1 + Math.exp(-(0.1 * (s - 83.5) + (shift > 0 ? 0.03 : 0.072) * hi * hi - 0.009 * lo * lo)));
  };
  /* luck: real = every game is a coin flip weighted by rating, low = half the swing, none = exactly the expected record */
  const expected = (s, mode, shift) => 82 * winP(s, mode, shift);
  function season(s, mode, luck, shift, rnd = Math.random) {
    const p = winP(s, mode, shift); let w = 0; for (let i = 0; i < 82; i++) if (rnd() < p) w++;
    if (luck === 'low') w = Math.round(82 * p + (w - 82 * p) / 2);
    return luck === 'none' ? seasonFixed(s, mode, rnd, shift) : scatter(w, rnd);
  }
  function seasonFixed(s, mode, rnd, shift) { // daily: same team, same record
    return scatter(Math.round(82 * winP(s, mode, shift)), rnd);
  }
  function scatter(w, rnd) { // spread the losses randomly over the season
    const a = Array(82).fill('W'); let l = 82 - w;
    while (l > 0) { const i = Math.floor(rnd() * 82); if (a[i] === 'W') { a[i] = 'L'; l--; } } return a.join('');
  }
  function h2h(a, b, luck, rnd = Math.random, m = 0) {
    const d = (a.s - b.s) / 6 + m, aw = luck === 'none' && d ? d > 0 : rnd() < 1 / (1 + Math.exp(-d * (luck === 'low' ? 2 : 1))), hi = 100 + Math.floor(rnd() * 28), lo = hi - 1 - Math.floor(rnd() * 12);
    return { a: a.id, b: b.id, sa: aw ? hi : lo, sb: aw ? lo : hi };
  }

  const DEFAULTS = { mode: 'nba', stats: true, respins: 1, timer: 30, eras: [], dupes: false, ban: false, steal: false, tank: false, luck: 'real', coach: true, league: true, moves: true, staff: true, trade: true, clutch: true, guess: true, bo: 7, contest: true, moments: true, cup: false, bench: true, inj: true, auction: false, duo: false, dyn: 0 };   // cup = no season: everybody drafts, then it's a knockout between the people in the room
  const benchOn = x => !!(x.bench && !x.tank), roundsIn = x => benchOn(x) ? 6 : 5, have = p => count(p.roster) + (p.six ? 1 : 0);   // bench = a sixth round for a man who comes off the bench
  const injOn = x => !!(benchOn(x) && x.inj && x.league && x.moves !== false);   // a starter can miss a playoff game. Only with a sixth man, because somebody has to step in
  /* ---------- 2 v 2 ----------
     Two people make a pair, and each of them runs a team of their own. A pair's score is every game both teams win, playoffs included. p.pr = which pair, 0 to 3.
     Teammates get SWAPS extra trades with each other that don't use up their own, and a bot says yes to his teammate if it's good for the two of them together. Same as in setup.sql. */
  const duoOn = x => !!(x.duo && x.league && !x.tank && !x.cup), mates = (lg, i, j) => !!lg.duo && i !== j && !!lg.pl[i] && !!lg.pl[j] && lg.pl[i].pr === lg.pl[j].pr;
  function pairUp(l) { // which pair everybody is in. Whoever chose one keeps it, the others fill the gaps in order. null = it needs 4, 6 or 8 people
    const n = l.length / 2; if (n < 2 || n % 1) return null; const c = Array(n).fill(0), out = l.map(p => p.pr >= 0 && p.pr < n && c[p.pr] < 2 ? (c[p.pr]++, p.pr) : null); return out.map(k => { if (k != null) return k; const z = c.findIndex(x => x < 2); c[z]++; return z; });
  }
  function duoTable(lg, rows) { // the pairs, best first: { k: pair, ids, w: games won in the season, po: in the playoffs, t: together }
    const po = i => lg.po.reduce((a, m) => a + (m.bye ? 0 : m.a === i ? m.g.split('1').length - 1 : m.b === i ? m.g.split('0').length - 1 : 0), 0), l = [];
    rows.forEach(r => { const i = lg.pl.findIndex(p => p.id === r.id), k = lg.pl[i].pr, d = l.find(x => x.k === k) || (l.push({ k, ids: [], w: 0, po: 0, r: 0, s: 0 }), l.at(-1)); d.ids.push(r.id); d.w += r.w; d.po += po(i); d.r = Math.max(d.r, r.r); d.s += r.s; });
    return l.sort((a, b) => b.w + b.po - a.w - a.po || b.r - a.r || b.s - a.s || a.k - b.k).map(d => ({ k: d.k, ids: d.ids, w: d.w, po: d.po, t: d.w + d.po }));
  }
  /* ---------- the auction ----------
     Instead of spins, everybody gets the same money and players come up one at a time. A bid gives the others at least RAISE to answer, and a man is sold as soon as nobody
     else can or wants to go higher. You always keep $1 for every other spot you still have to fill. About a third more men come up than the room needs, usually the best man of a random team. Whoever
     still has spots after that gets somebody out of the bargain bin for free. Same numbers as in setup.sql.
     s.au = { k: which man this is, of: how many come up, id: him, v: the price, u: who's leading, out: who passed on him, at: when bidding opens, cash, seen: people who came up and went unsold, last: the sale before this one } */
  const AUC = { cash: 100, first: 9000, raise: 5000, sold: 1900, gone: 1300, extra: 1.35, bin: { nba: [71, 77], star: [80, 84], col: [75, 80] }, rank: [.87, 1], base: { nba: 79, star: 84, col: 80 } };
  const aucOn = x => !!(x.auction && !x.tank), lotTime = x => ({ 15: 7000, 60: 14000 })[x.timer] || AUC.first, going = (id, per = AUC.cash / 6) => { const q = P[id].ovr - AUC.base[P[id].mode]; return q <= 0 ? 1 : Math.max(1, per * (q / 9) ** 1.5); };   // going = about what a man like this sells for
  const cupOn = x => !!(x.cup && x.league && !x.tank), tradeOn = x => !!(x.trade && x.league && !x.tank && !x.cup), staffOn = x => !!(x.staff && x.coach && x.league && !x.tank && (x.moves !== false || tradeOn(x)));
  const clutchOn = x => !!(x.clutch && x.moves !== false && x.league && !x.tank && x.luck !== 'none'), guessOn = x => !!(x.guess && x.moves !== false && x.league && !x.tank), contestOn = x => !!(x.contest && x.league && !x.tank && !x.cup), momentsOn = x => !!(x.moments && x.league && !x.tank && !x.cup);
  /* four random coaches from one era */
  function coachRoll(mode, taken, eras, not) {
    const free = e => Object.values(COACH).filter(c => c.mode === coachMode(mode) && c.eras.includes(e) && !taken.has(c.id));
    let list = (eras.length ? eras : erasFor(mode)).filter(e => e !== not && free(e).length >= 4); if (!list.length) list = erasFor(mode).filter(e => free(e).length >= 4);
    const e = pickOne(list), pool = free(e), draw = () => pool.map(c => [Math.random(), c]).sort((a, b) => a[0] - b[0]).slice(0, 4).map(x => x[1]);
    let four = draw(); for (let k = 0; k < 20 && new Set(four.map(c => c.prime)).size < 2; k++) four = draw(); const c = four.map(c => c.id);
    return { e, c };
  }
  const erasFor = m => m === 'col' ? COL_ERAS : ERAS;
  const PRESETS = {
    Classic: {},
    Quick: { bench: false, bo: 3, staff: false, trade: false, contest: false, moments: false, timer: 20 },
    Tournament: { cup: true, bo: 3 },
    Auction: { auction: true },
    Dynasty: { dyn: 5, bench: false, inj: false, bo: 3 },
    'Ball Knowledge': { stats: false },
    'No Mercy': { stats: false, respins: 0, timer: 15 },
    Chaos: { ban: true, steal: true, respins: -1 },
    Tank: { tank: true }
  };

  const hash = s => { let h = 7; for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 1000003; return h; };
  const DAILY_MODES = ['nba', 'col', 'star', 'nba', 'col', 'nba', 'star'];
  function dealt(key, mode) { // five spins and four coaches that are the same for everyone. Must match rtt.dealt() in setup.sql
    const hd = hash(key) + 17;
    const list = combos.filter(c => c.mode === mode && c.daily).map(c => ({ c, k: hd * (hash(c.team + c.era) + 31) % 1000003 }));
    list.sort((a, b) => a.k - b.k || (a.c.team + a.c.era < b.c.team + b.c.era ? -1 : 1));
    const out = [], seen = {}; for (const { c } of list) { if (mode !== 'star' && seen[c.team]) continue; seen[c.team] = 1; out.push({ team: c.team, era: c.era }); if (out.length === 5) break; }
    // the same era and the same four coaches for everyone, all known for different systems
    const ck = c => hd * (hash(c.name) + 31) % 1000003, by = (a, b) => ck(a) - ck(b) || a.id - b.id, all = Object.values(COACH).filter(c => c.mode === coachMode(mode));
    const era = [...erasFor(mode)].map(e => [hd * (hash(e) + 31) % 1000003, e]).sort((a, b) => a[0] - b[0]).map(x => x[1]).find(e => new Set(all.filter(c => c.eras.includes(e)).map(c => c.prime)).size >= 4);
    const used = {}, four = []; for (const c of all.filter(c => c.eras.includes(era)).sort(by)) { if (used[c.prime] || four.length === 4) continue; used[c.prime] = 1; four.push(c.id); }
    return { mode, spins: out, coaches: { e: era, c: four } };
  }
  const daily = day => ({ day, ...dealt(day, DAILY_MODES[Math.round(Date.parse(day + 'T00:00:00Z') / 864e5) % 7]) });
  /* The weekly challenge: five drafts a week, the same for everyone, one try each. A draft scores its wins, plus v for every player who fits the week's theme.
     Weeks run from Monday to Sunday in UTC and are called 2026-W52. Same list as rtt.themed() in setup.sql, in the same order */
  const WEEKLY = [
    { n: 'Small ball', d: '6\'4" or shorter', v: 4, ok: p => p.tall <= 76 }, { n: 'Nobody famous', d: 'who never made an All-Star team', v: 5, ok: p => !p.star }, { n: 'Pickpockets', d: 'with 1.5 or more steals', v: 3, ok: p => p.stl >= 1.5 }, { n: 'Land of giants', d: '6\'10" or taller', v: 4, ok: p => p.tall >= 82 },
    { n: 'Glue guys', d: 'scoring under 15 points', v: 5, ok: p => p.pts < 15 }, { n: 'Bombs away', d: 'who can shoot threes', v: 3, ok: p => p.shoot }, { n: 'No fly zone', d: 'with 1.5 or more blocks', v: 4, ok: p => p.blk >= 1.5 }, { n: 'Share the ball', d: 'with 5 or more assists', v: 3, ok: p => p.ast >= 5 }
  ];
  const weekStart = id => { const [y, w] = id.split('-W').map(Number), j = Date.UTC(y, 0, 4); return j - (new Date(j).getUTCDay() + 6) % 7 * 864e5 + (w - 1) * 6048e5; };
  const weekOf = (t = Date.now()) => { const d = Math.floor(t / 864e5), mon = d - (d + 3) % 7, y = new Date((mon + 3) * 864e5).getUTCFullYear(); return y + '-W' + String(1 + Math.round((mon * 864e5 - weekStart(y + '-W01')) / 6048e5)).padStart(2, '0'); };
  const themeOf = id => WEEKLY[(weekStart(id) / 864e5 - 4) / 7 % WEEKLY.length], weekly = (id, n) => ({ week: id, n, ...dealt(id + '#' + n, 'nba') }), themeBonus = (id, ids) => { const t = themeOf(id); return t.v * ids.filter(i => t.ok(P[i])).length; };

  /* ---------- League: 16 teams, 82 games, top 8 make the playoffs, every series is best of 7 (or 3 in a quick game) ----------
     The people in the room are teams 0 to n-1. The rest are real team+era squads built from whoever is left, run by their real coach.
     Same rules as rtt.league() in setup.sql, which only sends the results; both sides work out the schedule with match(). */
  const TEAMS = 16, DAYS = 82, HALF = 41, QUARTER = 20, STRETCH = { 82: 15000, 62: 11000, 41: 8000, 21: 4600, 20: 4600 }, TIME = { race: 15000, gap: 1400, po: 6500, half: 8000, moment: 20000, trade: 90000, call: 1600, end: 3200 };   // how long everything takes on screen. Same as in setup.sql
  const match = (day, k) => { const r = day % 15; return k ? [(r + k) % 15, (r - k + 15) % 15] : [r, 15]; };   // round robin: 5 or 6 games against everyone
  const edge = (s, mode, shift) => { const p = winP(s, mode, shift); return Math.log(p / (1 - p)); };            // difference between two edges = log-odds of the game
  const beat = (a, b) => 1 / (1 + Math.exp(b - a));
  function squad(c, taken) { // the best five who are still free and can line up together
    let ro = {}; for (const i of [...c.ids].sort((a, b) => P[b].ovr - P[a].ovr || a - b)) { if (taken.has(P[i].person)) continue; const n = seat(ro, i); if (n) { ro = n; if (count(ro) === 5) return ro; } } return null;
  }
  const benchMan = (c, ro, taken) => { const mine = new Set(Object.values(ro).map(i => P[i].person)); return [...c.ids].sort((a, b) => P[b].ovr - P[a].ovr || a - b).find(i => !taken.has(P[i].person) && !mine.has(P[i].person)) || null; };   // the best man left in that squad
  /* AI teams run whatever suits their five and their coach best, and stick with what they're known for when it's close */
  function bestSys(roster, coach, mode, known) { let top = -1e9, out = known; for (let i = 0; i < 8; i++) { const v = strength(Object.values(roster), mode, { roster, sys: i, coach }).s + (i === known ? 1.5 : 0); if (v > top + 1e-9) { top = v; out = i; } } return out; }
  /* ...and they're as good as that team really was: c.real (tools/real.py) moves a squad towards its real results. A great team loses a third of that for each star who got drafted away */
  function realFor(c, roster, taken) { if (c.real <= 0) return c.real; const low = Math.min(...Object.values(roster).map(i => P[i].ovr)), gone = c.ids.filter(i => taken.has(P[i].person) && P[i].ovr >= low).length; return r1(c.real * Math.max(0, 3 - gone) / 3); }
  function rivals(n, set, taken, hired) {
    const pool = combos.filter(c => c.mode === set.mode && c.era !== 'LEG').map(c => [set.eras.length && !set.eras.includes(c.era) ? 1 + Math.random() : Math.random(), c]).sort((a, b) => a[0] - b[0]), out = [];
    for (const [, c] of [...pool, ...pool]) { if (out.length === n) break; const ro = squad(c, taken); if (!ro) continue; const real = realFor(c, ro, taken), six = benchOn(set) ? benchMan(c, ro, taken) : null; if (!set.dupes) [...Object.values(ro), ...(six ? [six] : [])].forEach(i => taken.add(P[i].person));
      const co = set.coach && c.coach && !hired.has(c.coach) ? c.coach : 0; if (co && !set.dupes) hired.add(co); out.push({ t: c.team, e: c.era, roster: ro, ...(six ? { six } : {}), real, ...(set.coach ? { sys: set.mode === 'star' ? c.sys : bestSys(ro, co, set.mode, co ? COACH[co].prime : c.sys), coach: co } : {}) }); }
    return out;
  }
  function pairWins(p, n, luck) { let w = 0; for (let i = 0; i < n; i++) if (Math.random() < p) w++; return luck === 'none' ? Math.round(n * p) : luck === 'low' ? Math.round(n * p + (w - n * p) / 2) : w; }
  function series(p, luck, need = 4) { // p = chance the better seed wins a game, need = wins it takes. '1' = better seed won
    if (luck === 'none') { const l = p >= .5 ? 1 : 0, x = Math.abs(p - .5), k = need < 2 ? 0 : need < 4 ? +(x <= .2) : x > .4 ? 0 : x > .25 ? 1 : x > .1 ? 2 : 3; return String(1 - l).repeat(k) + String(l).repeat(need); }
    if (luck === 'low') p = 1 / (1 + Math.pow((1 - p) / p, 1.5)); let g = '', a = 0, b = 0; while (a < need && b < need) { if (Math.random() < p) { a++; g += '1'; } else { b++; g += '0'; } } return g;
  }
  function playDays(odds, luck, from, to) { // games from one day up to another. odds(a, b) = the chance that team a beats team b
    const left = {}, games = {}; for (let d = from; d < to; d++) for (let k = 0; k < 8; k++) { const [a, b] = match(d, k), q = a < b ? a * 16 + b : b * 16 + a; games[q] = (games[q] || 0) + 1; }
    for (const q in games) left[q] = [pairWins(odds(q >> 4, q & 15), games[q], luck), games[q]];
    let days = ''; for (let d = from; d < to; d++) { let x = 0; for (let k = 0; k < 8; k++) { const [a, b] = match(d, k), q = a < b ? a * 16 + b : b * 16 + a, l = left[q], lo = Math.random() < l[0] / l[1]; l[1]--; if (lo) l[0]--; if (lo === (a < b)) x |= 1 << k; } days += x.toString(16).padStart(2, '0'); } return days;
  }
  function playSeason(e, luck, adv = () => 0) { // 82 games each. adv(a, b) = the matchup edge between two teams
    const days = playDays((a, b) => beat(e[a] - e[b] + adv(a, b), 0), luck, 0, DAYS); return { days, seeds: rank(table(days), e), po: [] };
  }
  const won = m => m.g.at(-1) === '1' ? m.a : m.b;
  function pairs(lg, r) { // who plays who in playoff round 0, 1 or 2, better seed first
    const sd = lg.seeds, w = lg.po.map(won), at = i => i < 0 ? 99 : sd.indexOf(i), hi = (a, b) => at(a) <= at(b) ? [a, b] : [b, a];   // -1 = nobody. A tournament with fewer than 8 teams has gaps, and whoever is drawn against one goes straight through
    return r === 0 ? [[0, 7], [3, 4], [1, 6], [2, 5]].map(([a, b]) => [sd[a] ?? -1, sd[b] ?? -1]) : r === 1 ? [hi(w[0], w[1]), hi(w[2], w[3])] : [hi(w[4], w[5])];
  }
  /* ---------- assistant coaches ----------
     Before every playoff game the other team has something going on: 0 they're ready for tricks, 1 their star is forcing it, 2 they want to
     run, 3 they're tired. The matching move (same number) pays off, any other trick backfires. Only assistants can see it, and a man who knows
     their system 80 out of 100 is right 80% of the time. At the trade deadline it's the same with a player's health: 0 hurt, 1 fine, 2 about to get hot.
     What they say comes from the season's own number (lg.z), so every phone and the database agree on it. What was really going on is
     only decided once the game is played, with the odds their advice left. So there's no answer to find in the data. */
  const STAFFTIME = 15, READ = .7, WRONG = .45, FORM = [-3, 0, 1.5], SWAPS = 2, LIFT = 3;
  const mix = t => { let x = hash(t); for (const c of [12345, 678901]) x = (x * x + c) % 1000003; return x / 1000003; };
  const sure = q => Math.max(.35, Math.min(.97, q / 100));
  function hear(z, key, c, q, n) { const t = Math.floor(n * mix(z + key)); return mix(z + key + '.' + c) < sure(q) ? t : (t + 1 + Math.floor((n - 1) * mix(z + key + '.' + c + 'x'))) % n; }   // one man's opinion
  const lean = (z, key, who, n) => { const w = Array.from({ length: n }, (_, o) => who.reduce((a, [c, q]) => a * (hear(z, key, c, q, n) === o ? sure(q) : (1 - sure(q)) / (n - 1)), 1)), t = w.reduce((a, x) => a + x, 0); return w.map(x => x / t); };   // everyone's opinion together
  const draw = w => { let r = Math.random(); for (let i = 0; i < w.length; i++) if ((r -= w[i]) < 0) return i; return w.length - 1; };
  const advisers = (t, sys) => sys == null ? [] : (t.staff?.length ? t.staff : t.coach ? [t.coach] : []).map(c => [c, COACH[c].rate[sys]]);   // teams without assistants ask their head coach
  const gameKey = (r, g, i) => `.g${r}.${g}.${i}`, manKey = (id, i) => `.p${id}.${i}`;
  const gain = (m, o) => m === 0 || m > 9 ? 0 : m === o ? READ : -WRONG;   // playing it straight is never wrong, it just wins you nothing extra

  /* ---------- playoff games ----------
     Moves: 0 play it straight, 1 double their star, 2 slow it down, 3 push the pace, 10+n switch to system n for a game. Same numbers as in setup.sql. */
  const SWITCH = 1.5, SLOW = .7, PUSH = 1.2;   // new plays cost 1.5 rating points. Fewer possessions shrink the favorite's edge to 70%, more of them grow it to 120%
  const inLg = (lg, i) => i < lg.pl.length ? lg.pl[i] : lg.ai[i - lg.pl.length];
  function star(roster, col) { // how much doubling a team's top scorer takes away: a lot from a one-man team, less than nothing if he's surrounded by shooters
    const t = Object.values(roster).map(i => P[i]).sort((a, b) => b.pts - a.pts || a.id - b.id), sh = t.slice(1).filter(p => p.shoot).length, gap = t[0].pts - t[1].pts;
    return { p: t[0], next: t[1], sh, v: r1(Math.min(4.5, gap * (col ? .45 : .35)) - [0, .5, 1.2, 2.4, 3.8][sh]) };
  }
  /* ---------- tonight's five ----------
     Before a playoff game you can start your sixth man for anybody, just for that game. And if injuries are on, a starter can miss a game or two: then the
     sixth man has to step in, even if it's not a position he plays (OOP). Who gets hurt comes from the season's own number, so every phone and the database agree.
     A lineup is one number: 0 = the usual five, 1 to 5 = the sixth man in for the PG, SG and so on, 11 to 15 = the same because that man is hurt. Who it is and how often depends on their bodies (durable). Same as in setup.sql. */
  const INJ = .07, LONG = .35, WORST = 105, AGED = a => a < 25 ? .78 : a < 34 ? 1 : a < 38 ? 1.2 : 1.45, TOUGH = 20;   // WORST = a team of glass men gets hurt about twice as often as a normal one, not more. AGED = how much more often it happens to older men, in a dynasty. TOUGH = the lineup number for your own player going out there hurt
  const WORN = [40, 19, 10, 6, 3], wornOf = i => P[i].worn ?? WORN[durable(i)];   // how often every kind of body breaks down. 10 is a normal one. Same as rtt.worn() in setup.sql
  const ageWeights = (lg, t) => SLOTS.map(x => (lg.ij > 1 ? wornOf(t.roster[x]) : 10) * (lg.ag ? AGED(lg.ag[t.roster[x]] ?? 28) : 1));   // leagues from before that (ij = 1) treat everybody the same
  function hurt(lg, i, r, g) { // the lineup number for team i in game g of round r if somebody's hurt, or 0. lg.ag = how old everybody is (only in a dynasty), lg.ph = games where you or his knee decided otherwise
    const t = inLg(lg, i); if (!lg.ij || !t.six) return 0; if (lg.ph?.[i + '.' + r + '.' + g] != null) return lg.ph[i + '.' + r + '.' + g]; const w = lg.ag || lg.ij > 1 ? ageWeights(lg, t) : null, p = w ? INJ * Math.min(WORST, w.reduce((a, v) => a + v, 0)) / 50 : INJ, k = n => `${lg.z}.h${r}.${n}.${i}`, at = n => n >= 0 && mix(k(n)) < p, n = at(g - 1) && mix(k(g - 1) + 'l') < LONG ? g - 1 : at(g) ? g : -1; if (n < 0) return 0;
    const u = mix(k(n) + 's'); if (!w) return 11 + Math.floor(5 * u); let v = u * w.reduce((a, x) => a + x, 0); const at_ = w.findIndex(x => (v -= x) < 0); return 11 + (at_ < 0 ? 4 : at_);
  }
  function stepIn(t, q) { // team t with lineup number q
    if (q === TOUGH) return { ...t, dy: { ...t.dy, [ME]: r1((t.dy?.[ME] || 0) - PAIN) } };
    if (!q || !t.six) return t; const at = SLOTS[q % 10 - 1], out = t.roster[at], ro = subIn(t.roster, out, t.six); return { ...t, roster: ro || { ...t.roster, [at]: t.six }, six: q > 9 ? null : out, ...(ro ? {} : { oop: t.six }) };
  }
  const nightOf = (lg, m, side, row) => stepIn(inLg(lg, side ? m.b : m.a), row?.[7 + side] || 0);   // the five a team played in a game that's over. side = 0 for a, 1 for b
  const canStart = (t, k) => !!t.six && !!swapIn(t.roster, t.roster[SLOTS[k]], t.six);   // can the sixth man take the place of the man at slot k?
  function seriesOdds(lg, a, b, ma, mb, set, ga = 0, gb = 0, na = 0, nb = 0) { // log-odds of team a winning one game against team b, before anyone's read on the night. ga and gb = who they put on the other team's star, na and nb = their lineups tonight
    const col = set.mode === 'col', sh = coachShift(set), side = (i, mv, q) => { const t = stepIn(inLg(lg, i), q); return mv < 10 ? { t, s: q ? rateOf(t, set.mode) : lg.s[i] } : { t: { ...t, sys: mv - 10 }, s: +strength(Object.values(t.roster), set.mode, { ...t, sys: mv - 10 }).s.toFixed(2) - SWITCH }; }, A = side(a, ma, na), B = side(b, mb, nb), pace = m => m === 2 ? SLOW : m === 3 ? PUSH : 1;
    if (ma === 1) B.s -= star(B.t.roster, col).v; if (mb === 1) A.s -= star(A.t.roster, col).v; B.s -= guardVal(A.t.roster, B.t.roster, ga, col); A.s -= guardVal(B.t.roster, A.t.roster, gb, col);
    const fa = Object.values(A.t.roster), fb = Object.values(B.t.roster); return (edge(A.s, set.mode, sh) - edge(B.s, set.mode, sh) + upper(lg, A.t, B.t, set.mode) + poOf(fa, fb) - poOf(fb, fa)) * PLAYOFFS * pace(ma) * pace(mb);
  }
  const gameLean = (lg, i, j, r, g) => lean(lg.z, gameKey(r, g, i), advisers(inLg(lg, i), inLg(lg, j).sys), 4);   // what's going on with team j tonight, going by team i's coaches
  function staffMove(lg, i, j, set, r, g, ride, ni = 0, nj = 0) { // the best move going by what a team's coaches say. ride = for people who let their staff run the series: they get exactly what the staff told them
    const w = staffOn(set) ? gameLean(lg, i, j, r, g) : []; let top = -1e9, out = 0;
    for (const m of [0, 1, 2, 3]) { const v = ride && w.length ? w[m] : seriesOdds(lg, i, j, m, 0, set, 0, 0, ni, nj) - (m ? .05 : 0) + w.reduce((a, p, o) => a + p * gain(m, o), 0); if (v > top + 1e-9) { top = v; out = m; } } return out;
  }
  const winsFor = set => ({ 1: 1, 3: 2 })[set.bo] || 4, FIRST = [0, 4, 6, 7], needs = m => m.n || 4, over = m => { const a = m.g.split('1').length - 1; return a >= needs(m) || m.g.length - a >= needs(m); },   // n = wins it takes, 4 unless it says so
    roundOf = (lg, r) => lg.po.slice(FIRST[r], FIRST[r + 1]);
  const roundsDone = lg => [0, 1, 2].filter(r => lg.po.length >= FIRST[r + 1] && roundOf(lg, r).every(over)).length;
  const playing = l => l.filter(m => (Array.isArray(m) ? m[1] : m.b) >= 0).flatMap(m => Array.isArray(m) ? m : [m.a, m.b]), allByes = l => l.every(m => m[1] < 0);   // the teams with an opponent this round
  function openRound(lg, r, set, live = () => false, hold) { // series with nobody from the room in them are played straight away, unless somebody still has to predict them (hold). They have no x
    const w = winsFor(set), n = w < 4 ? { n: w } : {}; lg.po = [...lg.po, ...pairs(lg, r).map(([a, b]) => b < 0 ? { a, b, g: '1', n: 1, bye: 1 } : live(a) || live(b) ? { a, b, g: '', x: [], ...n } : { a, b, g: hold ? '' : wholeSeries(lg, a, b, set), ...n })];
  }
  const wholeSeries = (lg, a, b, set) => series(beat(seriesOdds(lg, a, b, 0, 0, set), 0), set.luck, winsFor(set));
  /* The end of a game that could knock somebody out: people watch the last five minutes, with one timeout and one big call. How the night falls is drawn before that, so the plays can tell
     its story: X = the log-odds of team a with everything counted, L = the luck, a logistic number. Team a wins when X + what people do - L is above 0, and how far it is from 0 decides how
     many points are between them. A timeout that stops a run is worth TIMEOUT, one that draws up a play for the star DRAWN, a big call CALL[0] if it's right and CALL[1] if it's wrong.
     A game that ends up within CLOSE of 0 comes down to a last shot. For somebody who hits half of them it changes nothing. People who let their staff run the series get none of this.
     Same numbers as in setup.sql. BRK = when the big call comes, in milliseconds, PAUSE = how long an online room waits for it, READING = how long the answer stays up, LIVE = the whole thing without that wait */
  const DUEL = .75;   // against your rival a game goes down to the last possession more often: when it ends up within this much of 0
  const CLOSE = .32, TIMEOUT = .3, DRAWN = .12, CALL = [.25, -.15], BRK = 9350, PAUSE = 10000, READING = 2300, AUTO = .45, LIVE = 19200, SHOTCLOCK = 9000, BLOCK = .35, HANG = 900;   // AUTO = how often a player hits it when nobody shoots for him. BLOCK = how much harder the shot gets with a defender in the air (75% turns into about 60%), HANG = how long he stays up
  const did = f => { const b = n => f >> n & 1, d = n => b(n) - b(n + 1); return TIMEOUT * d(1) + DRAWN * d(5) + CALL[0] * d(7) + CALL[1] * d(9); };   // what the people did in a game, for team a. f = how it ended, see playGame()
  const big = m => { const a = m.g.split('1').length - 1, b = m.g.length - a; return m.n ? a === m.n - 1 && b === a : a === 3 || b === 3; };   // could somebody go home tonight? A short series only stops for the deciding game
  function playGame(lg, r, set, mv, c) { // the next game in every series that's still going. mv = {team: move + 100 x who's on their star + 1000 x who the sixth man starts for} for the people. x keeps both moves, what was going on with the other team, how it ended (1 = live, 2 and 4 = a timeout by a or b that stopped a run, 8 and 16 = a last shot by a or b, 32 and 64 = a timeout for a play, 128 and 256 = the right big call, 512 and 1024 = the wrong one), who both teams put on the star (slot + 1, 0 = nobody moved), both lineups, and for a live game X and L. c.prep = {} only draws the live games, for c.d later
    const rd = staffOn(set), g = lg.pl.length; lg.po = lg.po.map((m, k) => {
      if (k < FIRST[r] || over(m)) return m; const on = !!(c?.live(m.a) || c?.live(m.b)); if (c?.prep && !on) return m; if (!m.x) return { ...m, g: wholeSeries(lg, m.a, m.b, set) };
      const n = m.g.length, col = set.mode === 'col', nt = i => hurt(lg, i, r, n) || (i in mv ? Math.floor(mv[i] / 1000) : 0), na = nt(m.a), nb = nt(m.b), five = i => stepIn(inLg(lg, i), i === m.a ? na : nb).roster, grd = (i, j) => !lg.gd ? 0 : i in mv ? Math.floor(mv[i] / 100) % 10 : i < g && !lg.pl[i].bot || set.luck === 'none' || Math.random() < .5 ? bestGuard(five(i), five(j), col) : 0, call = (i, j) => i in mv ? mv[i] % 100 : i < g && !lg.pl[i].bot ? staffMove(lg, i, j, set, r, n, true) : set.luck === 'none' || Math.random() < .5 ? staffMove(lg, i, j, set, r, n, false, ...(i === m.a ? [na, nb] : [nb, na])) : 0;
      const ma = call(m.a, m.b), mb = call(m.b, m.a), ga = grd(m.a, m.b), gb = grd(m.b, m.a), oa = rd ? draw(gameLean(lg, m.a, m.b, r, n)) : -1, ob = rd ? draw(gameLean(lg, m.b, m.a, r, n)) : -1, had = c?.d?.[k], X = had ? had[0] : r3((set.luck === 'low' ? 1.5 : 1) * (seriesOdds(lg, m.a, m.b, ma, mb, set, ga, gb, na, nb) + (rd ? gain(ma, oa) - gain(mb, ob) : 0) + (lg.bk?.find(b => b.k === k && b.n === n)?.v || 0) * (m.a ? -1 : 1)));   // bk = a fast break your own player finished before that
      const u = Math.random(), L = had ? had[1] : set.luck === 'none' ? 0 : r3(Math.log(u / (1 - u))), it = had ? had[2] : [ma, mb, oa, ob, ga, gb, na, nb]; if (c?.prep) { c.prep[k] = [X, L, it]; return m; }
      const f = (on ? 1 : 0) + [m.a, m.b].reduce((s, i, q) => { const t = c?.to?.[i], y = had && c.ca?.[i]; return s + ((t === 1 ? 2 : had && t === 0 ? 32 : 0) + (y === 1 ? 128 : y === 0 ? 512 : 0)) * (q + 1); }, 0), M = X + did(f) - L, w = M >= 0, row = had ? [...it.slice(0, 4), f, ...it.slice(4), X, L] : [...it.slice(0, 4), ...(clutchOn(set) ? [f] : lg.gd ? [0] : []), ...(lg.gd ? it.slice(4, 6) : []), ...(lg.nt ? it.slice(6) : [])];
      if (c && Math.abs(M) < DUEL && c.duel?.(m, it)) { c.pend.push([m.a ? m.b : m.a, k, w === !m.a ? 'd' : 's']); return { ...m, x: [...m.x, row] }; }   // you against your rival: whoever is behind takes the shot, the other one tries to block it
      if (c && Math.abs(M) < CLOSE) { const A = c.own(m.a), B = c.own(m.b), who = A && B ? (w ? m.b : m.a) : A ? m.a : B ? m.b : -1; if (who >= 0 && c.can(who)) { c.pend.push([who, k]); return { ...m, x: [...m.x, row] }; } }   // two people playing each other: whoever is behind gets the shot
      return { ...m, g: m.g + (w ? '1' : '0'), x: [...m.x, row] };
    });
  }
  function shooter(lg, m, side, col, row = m.x.at(-1)) { // who takes the last shot for a team. If they doubled the star, he passes it to the next man
    const five = nightOf(lg, m, side, row).roster, st = star(five, col), back = lg.sb?.find(b => b.a === m.a && b.b === m.b && b.n === m.x.indexOf(row)), his = Object.values(five).find(i => P[i].ball); if (lg.rl?.some(b => b.a === m.a && b.b === m.b && b.n === m.x.indexOf(row))) return P[Object.values(five).find(i => i === ME || i === RIV)]; if (back) return P[back.id];   // sb = last shots that missed, and who put them back, rl = the ones between you and your rival
    return his && his !== st.p.id ? P[his] : row[side ? 0 : 1] === 1 ? st.next : st.p;
  }
  const touch = (p, col) => Math.max(0, Math.min(1, (p.pts - (col ? 12 : 16)) / (col ? 12 : 16))) * .6 + (p.shoot ? .4 : 0) + (p.clutch || 0);   // how good a man is with the game on the line, 0 to 1. It decides how much a bad swipe is held against him
  /* predictions: people who are out pick who wins each series. The final counts 4, the semifinals 2 each, the first round 1 each */
  const GP = [1, 2, 4], GMIN = 5;   // the best guesser needs at least 5 points to win the extra respin
  function tipped(lg) { // {id: {n: right, p: points}}
    const out = {}; (lg.gs || []).forEach((g, r) => Object.entries(g || {}).forEach(([id, l]) => { const o = out[id] ||= { n: 0, p: 0 }; roundOf(lg, r).forEach((m, k) => { if (!m.bye && over(m) && won(m) === l[k]) { o.n++; o.p += GP[r]; } }); })); return out;
  }
  /* ---------- three-point contest ----------
     Five racks of five balls in 30 seconds. The last ball on every rack counts double, so a perfect round is 30. In a draft it happens at the
     halfway point: everybody's best shooter goes once, and the winner is hot for the rest of the year. As a game of its own it's either a few
     rounds with the points added up, or a knockout where the bottom one goes home (two of them while there are more than four left).
     ok[id] = {p: points, m: made, s: longest streak, n: balls shot}. Level on points? Then the longest streak wins, then most made.
     Same rules as rtt.three_step() in setup.sql. */
  const THREE = { secs: 30, racks: 5, count: 3500, show: 5600, offSecs: 12, offRacks: 2, offs: 3 }, NONE = { p: 0, m: 0, s: 0, n: 0 };
  const byRound = ok => (a, b) => { const x = ok[a] || NONE, y = ok[b] || NONE; return y.p - x.p || y.s - x.s || y.m - x.m; };
  const marksman = (roster, col) => Object.values(roster).map(i => P[i]).sort((a, b) => touch(b, col) - touch(a, col) || b.pts - a.pts || a.id - b.id)[0];   // who a team sends to the contest
  function tallyThree(l) { // l = what every ball was worth, in order
    let s = 0, run = 0, m = 0, p = 0; for (const v of l) { if (v) { m++; p += v; s = Math.max(s, ++run); } else run = 0; } return { p, m, s, n: l.length };
  }
  function botThree(skill, secs, racks) { // a bot's round: [[when it lands in milliseconds, what it's worth], ...]
    const out = []; let t = 700 + Math.random() * 500; for (let k = 0; k < racks * 5 && t < secs * 1000; k++) { out.push([Math.round(t + 950), Math.random() < skill ? k % 5 === 4 ? 2 : 1 : 0]); t += 780 + Math.random() * 380 + (k % 5 === 4 ? 1150 : 0); } return out;
  }
  function threeStep(th, set) { // a round of the contest is over. Returns {next} with who shoots now, or {rows} with the final order, best first
    const hist = [...th.hist, { ok: th.ok, ...(th.off ? { off: 1 } : {}) }], l = th.in.map((id, k) => [id, k]).sort((a, b) => byRound(th.ok)(a[0], b[0]) || a[1] - b[1]).map(x => x[0]), shot = l.some(id => th.ok[id]?.n), next = (stay, x) => ({ next: { in: th.in.filter(id => stay.includes(id)), hist, r: th.r + 1, ...x } });
    const tot = id => hist.reduce((a, h) => a + (h.off ? 0 : h.ok[id]?.p || 0), 0);
    if (set.cut) {
      const k = l.length > 4 ? 2 : 1, safe = l.length - k, stay = l.filter((id, n) => n < safe || shot && th.r < 12 && !byRound(th.ok)(id, l[safe - 1])); if (shot && stay.length > 1) return next(stay);   // level with the last safe place means you stay too
    } else if (shot && !th.off && th.r + 1 < set.rounds && l.length > 1) return next(l);
    else if (shot) { const v = th.off ? id => th.ok[id]?.p || 0 : tot, top = Math.max(...l.map(v)), stay = l.filter(id => v(id) === top); if (stay.length > 1 && hist.filter(h => h.off).length < THREE.offs) return next(stay, { off: 1 }); }
    const all = [...new Set(hist.flatMap(h => Object.keys(h.ok)))], sum = (id, k) => hist.reduce((a, h) => a + (h.off ? 0 : h.ok[id]?.[k] || 0), 0), last = id => hist.findLastIndex(h => h.ok[id]);
    const rows = all.map(id => ({ id, p: tot(id), m: sum(id, 'm'), n: sum(id, 'n'), s: Math.max(...hist.map(h => h.ok[id]?.s || 0)), b: Math.max(...hist.map(h => h.off ? 0 : h.ok[id]?.p || 0)), r: last(id) }));
    rows.sort((a, b) => (set.cut ? b.r - a.r || byRound(hist[a.r].ok)(a.id, b.id) : b.p - a.p || hist.reduce((v, h) => v || (h.off ? (h.ok[b.id]?.p ?? -1) - (h.ok[a.id]?.p ?? -1) : 0), 0)) || b.s - a.s || b.m - a.m || (a.id < b.id ? -1 : 1)); return { rows, hist };
  }
  /* ---------- season moments ----------
     After 20 games everybody gets one choice: something safe that's always worth SAFE rating points, or a gamble. The gamble pays off 62% of the time if
     the team is built for it (test), 42% if not. Which moment somebody gets comes from the season's own number, like the assistants' advice.
     Same tests and numbers as rtt.moment_odds() in setup.sql. x = the five and a function that picks the NBA or the college number. */
  /* ---------- dunk contest ----------
     Everybody dunks once a round, one after the other. s.dk = { z: its own number, r: round, in: who dunks, in what order, k: whose turn it is, u: that person, st: 'go' while he picks and jumps, 'judge' while the others
     watch and give a score, 'show' while the scores are up, t: 1 or 2 (you get a second try if you miss), d: his dunk, d0: the miss before it, v: {id: 6 to 10}, s: how it was scored, hist: every dunk so far }.
     A dunk is { k: which one, a: how early or late he took off, b: how well he swiped, c: how well he timed the slam, m: did it go in }. Five judges or more give 6 to 10 each: at least two of them belong to the house,
     and the total is their average times five, so it's always out of 50. Same rules as rtt.dunk_*() in setup.sql. */
  const DUNKS = [['Two-hand slam', .1, 'U'], ['Tomahawk', .3, 'L'], ['Reverse', .42, 'RL'], ['Windmill', .56, 'DLU'], ['360', .64, 'RR'], ['Free-throw line', .74, 'UR', 1], ['Between the legs', .82, 'DRU'], ['360 windmill', .92, 'RDU'], ['360 between the legs', 1, 'RDLU']].map(([n, d, s, far]) => ({ n, d, s, ...(far ? { far } : {}) }));   // d = how hard, s = the swipes, far = he takes off from the free-throw line
  const DK = { go: 50000, replay: 5600, vote: 10000, show: 4600, offs: 2, miss: 30 };
  const clean = d => .3 * (1 - Math.abs(d.a)) + .4 * d.b + .3 * (1 - Math.abs(d.c));   // how well he did it, 0 to 1
  function dunkWorth(dk, u, d, t) { // what a dunk is worth to a judge, 6 to 10. Doing one you did before costs a point, and one that somebody else did costs a bit
    const q = clean(d), D = DUNKS[d.k].d ** .6, had = dk.hist.filter(h => h.m && h.k === d.k); return 6 + 4 * (.4 * q + .6 * D * (.5 + .5 * q)) - (had.some(h => h.u === u) ? 1 : had.length ? .3 : 0) - (t > 1 ? .5 : 0);
  }
  function dunkScore(dk, u, d, t, v) { // { s: out of 50, c: [[who, 6 to 10]] }. The house has no name
    if (!d?.m) return { s: DK.miss, c: [] }; const l = Object.entries(v), n = l.reduce((a, [k]) => a + (k === 'all' ? 3 : 1), 0), w = dunkWorth(dk, u, d, t), c = [...l.flatMap(([k, x]) => Array(k === 'all' ? 3 : 1).fill([k, x])), ...Array.from({ length: Math.max(2, 5 - n) }, (_, j) => ['', Math.max(6, Math.min(10, Math.round(w + (mix(`${dk.z}.${dk.r}.${u}.${j}`) - .5) * 1.5)))])]; return { s: Math.round(5 * c.reduce((a, x) => a + x[1], 0) / c.length), c };
  }
  const bestDunk = l => l.filter(x => x.m).sort((x, y) => y.s - x.s || DUNKS[y.k].d - DUNKS[x.k].d || (y.q || 0) - (x.q || 0))[0];   // dunk of the night: the best score, then the harder dunk, then the cleaner one
  const dunkSum = (hist, u, off) => hist.reduce((a, h) => a + (h.u === u && !!h.off === !!off ? h.s : 0), 0);
  function botDunk(sk, used) { // sk = how good he is, 0 to 1
    const l = DUNKS.map((x, k) => [x, k]).filter(([x, k]) => !used.includes(k) && x.d < sk + .32), [x, k] = l.length ? l[Math.floor(l.length * Math.random() ** (1.9 - sk))] || l.at(-1) : [DUNKS[0], 0], ok = Math.random() < 1 - x.d * (.8 - .42 * sk), rn = s => Math.max(-1, Math.min(1, (Math.random() + Math.random() - 1) * s)); return { k, a: r2(rn(1.25 - .6 * sk)), b: r2(Math.min(1, .55 + .45 * sk * Math.random() + .2 * Math.random())), c: ok ? r2(rn(1.25 - .6 * sk)) : 1, m: ok ? 1 : 0, ...(ok ? {} : Math.random() < .5 && x.s.length > 1 ? { end: 'air', f: .55 } : { end: 'rim' }) };
  }
  const r2 = x => Math.round(x * 100) / 100;
  const SAFE = .5, UPSIDE = 1.7, DOWNSIDE = -1.1, FITS = .62, NOFIT = .42;
  const MOMENTS = [
    { t: '{star} wants more shots', d: 'He says he can carry this team if you let him.', a: 'Keep sharing the ball', b: 'Let him cook', y: 'nobody else on your team scores like he does', n: 'you have other scorers who\'d stop getting the ball', test: x => x.p[0] - x.p[1] >= x.c(3.5, 2.5) },
    { t: 'Your shooters want the green light', d: 'They\'d like to fire from deep whenever they\'re open.', a: 'Take what\'s there', b: 'Let it fly', y: 'you have the shooters for it', n: 'you don\'t have many shooters', test: x => x.t.filter(p => p.shoot).length >= 3 },
    { t: 'The staff wants to press', d: 'Ninety-four feet of defense, every night, for the rest of the year.', a: 'Save your legs', b: 'Press full court', y: 'you have the quick hands for it', n: 'nobody here steals the ball much', test: x => x.sum('stl') >= 7.5 },
    { t: 'The front office says go big', d: 'They want everybody in the paint.', a: 'Stay balanced', b: 'Pound it inside', y: 'you\'re tall enough to bully people', n: 'you\'re not that tall', test: x => x.sum('tall') / x.t.length >= 79 },
    { t: '{pass} wants to run the offense', d: 'Every possession through him, no more play calls.', a: 'Keep calling plays', b: 'Hand him the keys', y: 'he\'s a real playmaker', n: 'he\'s not much of a playmaker', test: x => x.a[0] >= x.c(9, 6) },
    { t: 'You\'re losing the rebound battle', d: 'You could send everybody to the glass and forget about getting back.', a: 'Get back on defense', b: 'Crash the boards', y: 'you have the rebounders', n: 'you don\'t have the rebounders', test: x => x.sum('reb') >= x.c(40, 34) },
    { t: 'The crowd wants a show', d: 'Run on every miss and try to outscore everybody.', a: 'Play your normal game', b: 'Run all night', y: 'you have points all over the floor', n: 'you don\'t score enough for that', test: x => x.sum('pts') >= x.c(118, 93) },
    { t: 'Your defense wants a challenge', d: 'Switch everything, guard everybody, trust each other.', a: 'Keep it simple', b: 'Switch everything', y: 'you have the defenders for it', n: 'you don\'t have the defenders', test: x => x.sum('stl', 'blk') >= x.c(12.5, 12) }
  ];
  function moment(lg, i, col) { // which moment team i gets, who it's about, and whether the team is built for the gamble
    const k = Math.floor(mix(lg.z + '.m' + i) * MOMENTS.length), M = MOMENTS[k], t = Object.values(inLg(lg, i).roster).map(j => P[j]), top = f => [...t].sort((a, b) => b[f] - a[f] || a.id - b.id), R1 = v => Math.round(v * 10) / 10;
    const x = { t, p: top('pts').map(p => p.pts), a: top('ast').map(p => p.ast), sum: (...f) => R1(t.reduce((a, p) => a + f.reduce((v, k) => v + p[k], 0), 0)), c: (a, b) => col ? b : a }, fit = M.test({ ...x, p: [R1(x.p[0] - x.p[1]), 0] }); return { k, ...M, star: top('pts')[0], pass: top('ast')[0], fit, odds: fit ? FITS : NOFIT };
  }
  const momentText = p => { const M = MOMENTS[p.mo.k]; return p.mo.o ? `You gambled on "${M.b.toLowerCase()}" and it ${p.mo.v > 0 ? 'paid off' : 'backfired'}` : `You played it safe: "${M.a.toLowerCase()}"`; };
  /* Buckets: what a finished game is worth. Online games are paid by the database with the same numbers, solo ones are worth less and capped at 100 a day */
  const PAY = { on: { title: 100, po: 30, tip: 10, best: 25, win: 50, three: 25, solo3: 15, cup: 60, cup2: 20 }, solo: { title: 40, po: 10, tip: 3, best: 10, win: 15, three: 5, solo3: 3, cup: 20, cup2: 5, gt: 5, gt10: 50 } }, PAYCAP = { on: 600, solo: 100, daily: 20, three: 90 };   // three = the contest in a draft, solo3 = the contest as a game of its own
  function pay(s, id, kind) { // [[what for, how many]]
    const R = s.results, w = PAY[kind], row = R.rows.find(x => x.id === id), out = []; if (s.gt?.star) return out; if (s.gt && s.gt.n) return [[`${s.gt.n} ${s.gt.n === 1 ? 'win' : 'wins'} in the gauntlet`, s.gt.n * w.gt], ...(s.gt.n >= GT.n ? [['Beating all ten', w.gt10]] : [])]; if (!row || R.rows.length < 2) return out; if (R.th || R.dk) return R.champ === id && row.p ? [['Winning the contest', w.solo3]] : out;
    if (!R.lg) return R.champ === id ? [['Winning the room', w.win]] : out; if (R.lg.cup) { if (row.r > 2) out.push(row.r === 4 ? ['Winning the tournament', w.cup] : ['Reaching the final', w.cup2]); } else { if (row.r === 4) out.push(['Winning the title', w.title]); if (row.r) out.push(['Making the playoffs', w.po]); }
    if (R.duo?.[0].ids.includes(id)) out.push(['Winning the 2 v 2', w.win]); const t = R.gp?.[id]; if (t?.n) out.push([`${t.n} right ${t.n === 1 ? 'prediction' : 'predictions'}`, t.n * w.tip]); if (R.gw?.includes(id)) out.push(['Best predictions', w.best]); if (R.lg.th?.w === id) out.push(['The three-point contest', w.three]); return out;
  }
  function calls(lg, i, c, upto = 9) { // how often assistant c has been right in team i's playoff games: [right, all]
    const out = [0, 0]; lg.po.forEach((m, k) => { const s = m.a === i ? 0 : m.b === i ? 1 : -1; if (s < 0 || !m.x) return; const r = k < 4 ? 0 : k < 6 ? 1 : 2, q = COACH[c].rate[inLg(lg, s ? m.a : m.b).sys]; m.x.slice(0, upto).forEach((x, g) => { if (x[2 + s] < 0) return; out[1]++; if (hear(lg.z, gameKey(r, g, i), c, q, 4) === x[2 + s]) out[0]++; }); }); return out;
  }

  /* ---------- trade deadline: after 41 games ---------- */
  function swapIn(ro, out, inn, six) { // the lineup after trading one man for another, or null if it doesn't work. six = their bench man, who can't show up twice
    if (out === ME || out === RIV) return null;   // nobody trades himself, or your rival
    return six && P[six].person === P[inn].person ? null : subIn(ro, out, inn);
  }
  function subIn(ro, out, inn) { // the lineup with somebody else in his place, or null if that doesn't work
    const at = SLOTS.find(s => ro[s] === out), rest = { ...ro }; if (!at) return null; delete rest[at]; const ids = SLOTS.filter(s => rest[s]).map(s => rest[s]); if (ids.some(i => P[i].person === P[inn].person)) return null;
    return fitsSlot(inn, at) ? { ...rest, [at]: inn } : solve({}, [...ids, inn], rest);
  }
  const rateOf = (t, mode) => +strength(Object.values(t.roster), mode, t).s.toFixed(2);
  /* A man you have an offer for stays yours to take until you're done trading. This is who else has one for man y, or null */
  const keptFor = (tr, uid, y) => Object.keys(tr.of).find(u => u !== uid && !tr.done[u] && (tr.n[u] || 0) < SWAPS && tr.of[u].some(o => o.y === y)) ?? null;
  /* Three teams call (two if there are six or more people), each wanting a different player. On paper it's fair, a bit good or a bit bad.
     fix = the search for somebody who gets the team one more of what its system asks for. That's worth 2.5 rating points by itself, so the limit is higher */
  function offers(lg, i, set, fix, kept = []) { // kept = men somebody else has an offer for
    const me = inLg(lg, i), n = lg.pl.length, mine = Object.values(me.roster), pool = [], out = [], have = rateOf(me, set.mode), base = fix && me.sys != null ? hits(me, set.mode) : 3; if (fix && base > 2) return out;
    lg.ai.forEach((t, k) => mine.forEach(x => Object.values(t.roster).forEach(y => { if (Math.abs(P[x].ovr - P[y].ovr) <= (fix ? 10 : 7) && !kept.includes(y)) pool.push([Math.random(), n + k, x, y]); }))); pool.sort((a, b) => a[0] - b[0]);
    for (const [, j, x, y] of pool) {
      if (out.length === (n > 5 && !fix ? 2 : 3)) break; if (out.some(o => o.j === j || !fix && o.x === x || o.y === y)) continue; const t = inLg(lg, j), ro = swapIn(me.roster, x, y, me.six); if (!ro || fix && hits({ ...me, roster: ro }, set.mode) <= base) continue; const r2 = swapIn(t.roster, y, x, t.six); if (!r2) continue;
      const d = rateOf({ ...me, roster: ro }, set.mode) - have; if (d < -1.5 || d > (fix ? 3 : 2) || rateOf({ ...t, roster: r2 }, set.mode) - rateOf(t, set.mode) < -2) continue; out.push(fix ? { j, x, y, s: 1 } : { j, x, y });
    } return out;
  }
  /* Would team j send y to team i for x? Yes if x is about as good and doesn't wreck their lineup, or if he makes them better. If y would lift team i a lot, they know it, and they want more for him.
     The screen runs the same check, so you see the answer before you ask: 1 = yes, 0 = no, -1 = they want more. Same as rtt.takes in setup.sql */
  function takes(lg, i, j, x, y, set) {
    const A = inLg(lg, i), B = inLg(lg, j), a = swapIn(A.roster, x, y, A.six), b = swapIn(B.roster, y, x, B.six); if (!a || !b) return 0; const up = (t, ro) => +(rateOf({ ...t, roster: ro }, set.mode) - rateOf(t, set.mode)).toFixed(2); if (mates(lg, i, j)) return up(A, a) + up(B, b) >= -.2 ? 1 : 0; const v = up(B, b), o = +(P[x].ovr - P[y].ovr).toFixed(1);
    return !(o >= -1 ? v >= -2 : o >= -4 && v >= .3) ? 0 : up(A, a) <= LIFT ? 1 : -1;
  }
  const manLean = (lg, i, j, id) => lean(lg.z, manKey(id, i), advisers(inLg(lg, i), inLg(lg, j).sys), 3);   // how team i's coaches rate the health of a man on team j
  const before = t => t.r0 || t.hot ? { ...t, roster: t.r0 || t.roster, ...(t.six0 ? { six: t.six0 } : {}), fm: null, hot: null } : t;   // the team as it was in the first half
  function table(days, upto = days.length / 2) { // wins, losses and head-to-heads after so many days
    const w = Array(TEAMS).fill(0), vs = Array.from({ length: TEAMS }, () => Array(TEAMS).fill(0));
    for (let d = 0; d < upto; d++) { const x = parseInt(days.substr(d * 2, 2), 16); for (let k = 0; k < 8; k++) { const m = match(d, k), a = x >> k & 1 ? m[0] : m[1], b = x >> k & 1 ? m[1] : m[0]; w[a]++; vs[a][b]++; } }
    return { w, vs };
  }
  function rank(t, e) { // wins, then head-to-head among the tied teams, then rating
    const h = t.w.map((w, i) => t.w.reduce((a, v, j) => a + (j !== i && v === w ? t.vs[i][j] - t.vs[j][i] : 0), 0)); return t.w.map((_, i) => i).sort((a, b) => t.w[b] - t.w[a] || h[b] - h[a] || e[b] - e[a] || a - b);
  }
  const reached = (lg, i) => { const k = lg.po.reduce((a, m, n) => m.a === i || m.b === i ? n : a, -1); if (k < 0) return 0; const w = won(lg.po[k]) === i; return k < 4 ? 1 : k < 6 ? 2 : w ? 4 : 3; }; // 0 missed, 1 first round, 2 semifinals, 3 final, 4 champion

  const cupGames = (lg, i) => lg.po.reduce((a, m) => { const q = m.bye ? 0 : m.a === i ? '1' : m.b === i ? '0' : 0; if (q) for (const g of m.g) g === q ? a.w++ : a.l++; return a; }, { w: 0, l: 0 });   // games won and lost in a tournament
  const bestPair = l => { let top = -1, out = l.slice(0, 2); l.forEach((a, i) => l.slice(i + 1).forEach(b => { const v = COACH[a].rate.reduce((t, q, k) => t + Math.max(q, COACH[b].rate[k]), 0); if (v > top) { top = v; out = [a, b]; } })); return out; };   // the two who know the most systems between them

  /* ---------- Solo room: same state shape as the online one ---------- */
  const BOTS = ['Coach Clipboard', 'Captain Airball', 'Bricklayer', 'Sixth Man Sam', 'Buzzer Betty', 'Glass Cleaner', 'Heat Check', 'Full Court Fred', 'Dime Dropper', 'Bench Mob'];
  const rand = n => Math.floor(Math.random() * n), pickOne = a => a[rand(a.length)];
  class LocalRoom {
    constructor(me, settings, bots) {
      this.solo = true; this.me = me.id; this.listeners = []; this.plans = {};
      const names = [...BOTS].sort(() => Math.random() - .5);
      this.s = { v: 1, code: null, phase: 'lobby', game: 0, host: me.id, settings: { ...DEFAULTS, ...settings }, players: [{ ...me }, ...Array.from({ length: bots }, (_, i) => ({ id: 'bot' + i, name: names[i], bot: true }))], watchers: [], tally: {}, bans: [], log: [] };
      this.t = setInterval(() => this.tick(), 200);
    }
    now() { return Date.now(); }
    on(f) { this.listeners.push(f); f(this.s); }
    emit() { this.s = { ...this.s, v: this.s.v + 1 }; this.listeners.forEach(f => f(this.s)); }
    close() { clearInterval(this.t); this.listeners = []; }
    p(uid) { return this.s.players.find(x => x.id === uid); }
    log(k, uid, a, b) { this.s.log = [...this.s.log.slice(-19), { n: (this.s.log.at(-1)?.n || 0) + 1, k, u: uid, a, b }]; }
    async start() {
      const s = this.s, gw = s.results?.gw || []; s.game++; s.bans = []; s.results = null; s.log = []; s.po = null; s.th = null; s.ms = null; s.au = null; s.dk = null; if (s.settings.game === 'three') { this.openThree(s.players.map(p => p.id), { hist: [] }); return this.emit(); } if (s.settings.game === 'dunk') { s.phase = 'dunk'; s.dk = { z: rand(1e6), r: 0, in: s.players.map(p => [Math.random(), p.id]).sort((a, b) => a[0] - b[0]).map(x => x[1]), k: 0, hist: [] }; this.dunkTurn(); return this.emit(); }
      if (duoOn(s.settings)) { while (s.players.length < 4 || s.players.length % 2) { const k = s.players.filter(p => p.bot).length; s.players.push({ id: 'bot' + (k + 20), name: BOTS.find(n => !s.players.some(p => p.name === n)), bot: true }); } const pr = pairUp(s.players); s.players.forEach((p, i) => p.pr = pr[i]); } else s.players.forEach(p => delete p.pr);
      s.players.forEach(p => Object.assign(p, { roster: {}, six: null, picks: [], spin: null, rt: s.settings.respins, re: s.settings.respins, steal: s.settings.steal, ban: undefined, sys: undefined, coach: undefined, cs: null, rc: s.settings.respins, staff: undefined, as: null, ra: s.settings.respins, r0: undefined, fm: undefined, hot: undefined, six0: undefined, mo: undefined, xr: gw.includes(p.id) && s.settings.respins >= 0 ? 1 : 0 }));
      this.next('start'); this.emit();
    }
    next(after) { // ban, then system, then coach, then two assistants, then the draft
      const s = this.s, o = ['start', 'ban', 'system', 'coach', 'staff'], on = { ban: s.settings.ban, system: s.settings.coach, coach: s.settings.coach, staff: staffOn(s.settings) }, ph = o.slice(o.indexOf(after) + 1).find(k => on[k]);
      if (ph) { s.phase = ph; if (ph === 'staff') s.players.forEach(p => this.dealStaff(p)); s.round = 0; s.deadline = this.dl(ph === 'staff' ? 1000 + STAFFTIME * 1000 : 1000); this.plans = {}; } else if (aucOn(s.settings)) this.openAuction(); else this.round(1);
    }
    dl(extra = 0) { return this.s.settings.timer ? this.now() + this.s.settings.timer * 1000 + extra : null; }
    round(n) { const s = this.s; s.phase = 'draft'; s.round = n; s.deadline = this.dl(n === 1 ? 1500 : 800); s.players.forEach(p => p.spin = null); this.plans = {}; }
    taken(uid) {
      const s = this.s, t = new Set(s.bans);
      s.players.forEach(p => { if (!s.settings.dupes || p.id === uid) [...Object.values(p.roster), ...(p.six ? [p.six] : [])].forEach(i => t.add(P[i].person)); });
      return t;
    }
    open(uid, c) { const t = this.taken(uid), p = this.p(uid), b = benchOn(this.s.settings); return c.ids.filter(i => !t.has(P[i].person) && place(p, i, b)); }
    choices(uid, test) { const s = this.s, er = s.settings.eras.length ? s.settings.eras : erasFor(s.settings.mode); return combos.filter(c => c.mode === s.settings.mode && er.includes(c.era) && test(c) && this.open(uid, c).length); }
    need(uid) { const p = this.p(uid), s = this.s; if (s.phase !== 'draft') throw Error('The draft is over'); if (have(p) >= s.round) throw Error('You already picked this round'); return p; }
    async spin(uid = this.me) {
      const p = this.need(uid); if (p.spin) return;
      const c = pickOne(this.choices(uid, () => true)); if (!c) throw Error('Nobody left to draft');
      p.spin = { t: c.team, e: c.era, n: 1, k: 'both' }; this.emit();
    }
    async respin(what, uid = this.me) {
      const p = this.need(uid); if (!p.spin) return;
      const cur = comboOf(this.s.settings.mode, p.spin.t, p.spin.e), stuck = !this.open(uid, cur).length;
      if (what === 'free') { if (!stuck) throw Error('You still have someone to pick'); }
      else { const k = what === 'team' ? 'rt' : 're'; if (!p[k] && !p.xr) throw Error('No ' + what + ' respin left'); }
      const c = pickOne(this.choices(uid, c => what === 'free' ? c !== cur : what === 'team' ? c.era === cur.era && c.team !== cur.team : c.team === cur.team && c.era !== cur.era));
      if (!c) throw Error(what === 'era' ? 'That team has no other era to land on' : 'No other team to land on');
      if (what !== 'free') { const k = what === 'team' ? 'rt' : 're'; if (p[k] > 0) p[k]--; else if (!p[k]) p.xr = 0; }   // xr = the respin you get for the best predictions
     
      p.spin = { t: c.team, e: c.era, n: p.spin.n + 1, k: what === 'free' ? 'both' : what }; this.emit();
    }
    check(p, lineup, id) { // is this a lineup he could play? Whoever is left out of it goes to the bench, and that's what it returns
      const all = [...Object.values(p.roster), ...(p.six ? [p.six] : []), ...(id ? [id] : [])], got = Object.values(lineup), out = all.filter(i => !got.includes(i));
      if (got.length + out.length !== all.length || out.length > (benchOn(this.s.settings) ? 1 : 0) || !legal(lineup)) throw Error('That lineup does not work'); return out[0] || null;
    }
    async pick(id, lineup, uid = this.me, auto) {
      const p = this.need(uid); if (!p.spin) throw Error('Spin first');
      if (P[id].team !== p.spin.t || P[id].era !== p.spin.e || P[id].mode !== this.s.settings.mode) throw Error('He is not on this team');
      if (this.taken(uid).has(P[id].person)) throw Error('TAKEN');
      p.six = this.check(p, lineup, id); p.roster = lineup; p.picks = [...p.picks, { id, r: this.s.round, auto: !!auto }]; p.spin = null;
      this.log('pick', uid, id); this.advance(); this.emit();
    }
    openAuction() {
      const s = this.s; s.phase = 'bid'; s.round = 0; s.au = { k: 0, of: Math.ceil(s.players.length * roundsIn(s.settings) * AUC.extra) + 1, cash: Object.fromEntries(s.players.map(p => [p.id, AUC.cash])), seen: [], out: {}, id: null, v: 0, u: null }; s.players.forEach(p => p.spin = null); this.plans = {}; this.lot(1500);
    }
    spots(p) { return roundsIn(this.s.settings) - have(p); }
    most(p) { const s = this.s, n = this.spots(p); return n && s.au.id && place(p, s.au.id, benchOn(s.settings)) ? s.au.cash[p.id] - (n - 1) : 0; }   // the most he can bid on this man, 0 if he can't use him
    lot(wait) { // the next man comes up, or it's over
      const s = this.s, au = s.au, set = s.settings, bn = benchOn(set), need = s.players.filter(p => this.spots(p)); if (!need.length || au.k >= au.of) return this.endAuction();
      const no = new Set([...s.bans, ...au.seen, ...s.players.flatMap(p => [...Object.values(p.roster), ...(p.six ? [p.six] : [])].map(i => P[i].person))]), er = set.eras.length ? set.eras : erasFor(set.mode), all = combos.filter(c => c.mode === set.mode && er.includes(c.era)), want = Math.min(2, need.length); let top = null;
      for (let t = 0; t < 14 && !(top?.n >= want); t++) { const free = pickOne(all).ids.filter(i => !no.has(P[i].person)).sort((a, b) => P[b].ovr - P[a].ovr), z = Math.random(), id = free[Math.min(free.length - 1, AUC.rank.findIndex(x => z < x))]; if (!id) continue; const n = need.filter(p => place(p, id, bn)).length; if (n > (top?.n || 0)) top = { id, n }; }
      if (!top) return this.endAuction(); const at = this.now() + wait; s.au = { ...au, k: au.k + 1, id: top.id, v: 0, u: null, out: {}, at }; s.deadline = at + lotTime(set);
    }
    async bid(n, v, uid = this.me) { // n = which man you mean, v = how much, nothing = you're out
      const s = this.s, au = s.au, p = this.p(uid); if (s.phase !== 'bid' || !p || n !== au.k) return; if (v == null) { if (au.u === uid || au.out[uid]) return; s.au = { ...au, out: { ...au.out, [uid]: 1 } }; } else {
        const m = this.most(p); if (au.out[uid]) throw Error('You already passed on him'); if (!m) throw Error('He doesn\'t fit your team'); if (v <= au.v) throw Error('Somebody already bid that much'); if (v > m || v % 1) throw Error(`You can go up to $${m}`); if (au.u === uid) throw Error('You\'re already in front'); s.au = { ...au, v, u: uid }; s.deadline = Math.max(s.deadline, this.now() + AUC.raise);
      } if (!s.players.some(q => q.id !== s.au.u && !s.au.out[q.id] && this.most(q) > s.au.v)) this.sell(); this.emit();
    }
    award(p, id, v, bin) { const l = place(p, id, benchOn(this.s.settings)); p.roster = l.l; p.six = l.six; p.picks = [...p.picks, { id, r: have(p), v, ...(bin ? { bin: 1 } : {}) }]; this.log(bin ? 'bin' : 'sold', p.id, id, String(v)); }
    sell() { // the hammer falls
      const s = this.s, { id, u, v, cash, seen } = s.au; if (u) { this.award(this.p(u), id, v); s.au = { ...s.au, cash: { ...cash, [u]: cash[u] - v }, last: { id, u, v } }; } else s.au = { ...s.au, seen: [...seen, P[id].person], last: { id } }; this.lot(u ? AUC.sold : AUC.gone);
    }
    endAuction() { // the bargain bin fills the empty spots
      const s = this.s, set = s.settings, [lo, hi] = AUC.bin[set.mode], er = set.eras.length ? set.eras : erasFor(set.mode); s.deadline = null; for (const p of s.players) while (this.spots(p)) {
        const no = new Set([...s.bans, ...s.players.flatMap(q => [...Object.values(q.roster), ...(q.six ? [q.six] : [])].map(i => P[i].person))]), ok = x => x.mode === set.mode && !no.has(x.person) && place(p, x.id, benchOn(set)), all = Object.values(P).filter(ok), l = all.filter(x => x.ovr >= lo && x.ovr <= hi && er.includes(x.era)); this.award(p, pickOne(l.length ? l : all.sort((a, b) => a.ovr - b.ovr).slice(0, 40)).id, 0, 1); }
      s.au = null; this.finish();
    }
    worth(p, id) { // what a bot would pay
      const s = this.s, x = P[id], n = this.spots(p), m = this.most(p), five = count(p.roster) === 5, fit = (p.sys == null ? 0 : (+x.fit[p.sys] - 6) * .8) + 2.2 * (this.teamFit(p, id) - this.teamFit(p)), up = five ? Math.max(4, 4 + Math.max(-9, ...SLOTS.filter(z => fitsSlot(id, z)).map(z => x.ovr - P[p.roster[z]].ovr))) + .3 * fit : place(p, id, true)?.six === id ? .5 * (x.ovr + fit - AUC.base[x.mode]) : x.ovr + fit - AUC.base[x.mode];
      const left = s.au.of - s.au.k + 1, need = s.players.reduce((a, q) => a + this.spots(q), 0), rush = .75 + .35 * need / left; return Math.min(m, n > 2 ? Math.ceil(s.au.cash[p.id] * .6) : m, Math.max(1, Math.round(up <= 0 ? 1 : s.au.cash[p.id] / n * (up / 9) ** 1.4 * rush * (.75 + Math.random() * .5))));
    }
    teamFit(p, id) { // how well a half-finished team fits together so far, in rating points
      const s = this.s, m = s.settings.mode, l = id ? place(p, id, benchOn(s.settings))?.l : p.roster; if (!l || !count(l)) return 0; const ids = Object.values(l), k = ids.length / 5; return k * notesFor(ids, m, p.sys).reduce((a, n) => a + n[0], 0) + (p.sys == null ? 0 : asks(l, p.sys, m).reduce((a, z) => a + 2.5 * Math.min(1, z.have / z.need) * (z.ok ? 1.15 : 1), 0));
    }
    bidTick(now) {
      const s = this.s, au = s.au, bots = s.players.filter(p => p.bot), people = s.players.filter(p => !p.bot);
      if (!people.some(p => this.spots(p))) { while (this.s.phase === 'bid') this.rush(); return this.emit(); }   // nobody's watching their own team any more, so the bots finish quickly
      if (now < au.at) return; const slow = people.some(p => p.id !== au.u && !au.out[p.id] && this.most(p) > au.v) || people.some(p => p.id === au.u);
      for (const p of bots.sort(() => Math.random() - .5)) {
        if (this.s.phase !== 'bid' || this.s.au.k !== au.k) return; const a = this.s.au; if (a.u === p.id || a.out[p.id]) continue; if (this.most(p) <= a.v) { this.bid(a.k, null, p.id); continue; }
        const pl = this.plans[p.id]?.k === a.k ? this.plans[p.id] : this.plans[p.id] = { k: a.k, max: this.worth(p, a.id), v: -1 }; if (pl.v !== a.v) { pl.v = a.v; pl.at = now + (slow ? 550 + Math.random() * 1700 : 150 + Math.random() * 250); }
        if (now < pl.at) continue; if (pl.max <= a.v) this.bid(a.k, null, p.id); else this.bid(a.k, Math.min(pl.max, a.v + Math.max(1, Math.round((pl.max - a.v) * Math.random() * .6))), p.id);
      }
      if (this.s.phase === 'bid' && this.s.au.k === au.k && now > this.s.deadline) { this.sell(); this.emit(); }
    }
    rush() { // one man, straight to the best offer
      const s = this.s, l = s.players.filter(p => p.id === s.au.u || this.most(p) > s.au.v).map(p => [p.id === s.au.u ? s.au.v : this.worth(p, s.au.id), p.id]).filter(x => x[0] > 0).sort((a, b) => b[0] - a[0]); if (l[0] && l[0][0] > s.au.v) s.au = { ...s.au, u: l[0][1], v: Math.max(s.au.v + 1, Math.min(l[0][0], (l[1]?.[0] || 0) + 1)) }; this.sell();
    }
    async arrange(lineup, uid = this.me) { const p = this.p(uid); p.six = this.check(p, lineup); p.roster = lineup; this.emit(); }
    async steal(victim, id, lineup, uid = this.me) {
      const p = this.need(uid), v = this.p(victim), slot = SLOTS.find(s => v.roster[s] === id) || v.six === id && 'six';
      if (!p.steal) throw Error('Your steal card is used up'); if (!slot) throw Error('He is not there any more');
      if (v.picks.find(x => x.id === id)?.stolen) throw Error('Stolen players are safe');
      if ([...Object.values(p.roster), p.six].some(i => i && P[i].person === P[id].person)) throw Error('You already have him');
      p.six = this.check(p, lineup, id); p.roster = lineup; p.steal = false; p.spin = null; p.picks = [...p.picks, { id, r: this.s.round, stolen: true }];
      if (slot === 'six') v.six = null; else { v.roster = { ...v.roster }; delete v.roster[slot]; } v.picks = v.picks.filter(x => x.id !== id); v.spin = null; delete this.plans[victim];
      if (this.s.deadline) this.s.deadline = Math.max(this.s.deadline, this.now() + 20000);
      this.log('steal', uid, id, victim); this.advance(); this.emit();
    }
    async ban(id, uid = this.me) {
      const s = this.s, p = this.p(uid); if (s.phase !== 'ban' || p.ban !== undefined) return;
      p.ban = id || 0; if (id && !s.bans.includes(P[id].person)) s.bans = [...s.bans, P[id].person]; if (id) this.log('ban', uid, id);
      if (s.players.every(x => x.ban !== undefined)) this.next('ban'); this.emit();
    }
    async system(i, uid = this.me) {
      const s = this.s, p = this.p(uid); if (s.phase !== 'system' || p.sys !== undefined) return; if (!SYSTEMS[i]) throw Error('Pick a system');
      p.sys = i; if (s.players.every(x => x.sys !== undefined)) this.next('system'); this.emit();
    }
    hired() { return new Set(this.s.settings.dupes ? [] : this.s.players.flatMap(p => [p.coach, ...(p.staff || [])]).filter(Boolean)); }
    async coachSpin(uid = this.me) {
      const s = this.s, p = this.p(uid); if (s.phase !== 'coach' || p.coach) return;
      if (p.cs) { const h = this.hired(), stuck = p.cs.c.every(c => h.has(c)); if (!stuck) { if (!p.rc) throw Error('No coach respin left'); if (p.rc > 0) p.rc--; } }
      p.cs = { ...coachRoll(s.settings.mode, this.hired(), s.settings.eras, p.cs?.e), n: (p.cs?.n || 0) + 1 }; this.emit();
    }
    async hire(id, uid = this.me) {
      const s = this.s, p = this.p(uid); if (s.phase !== 'coach' || p.coach) return; if (!p.cs?.c.includes(id)) throw Error('He is not one of your options'); if (this.hired().has(id)) throw Error('HIRED');
      p.coach = id; this.log('hire', uid, id); if (s.players.every(x => x.coach)) this.next('coach'); this.emit();
    }
    autoPlan(p) {
      const s = this.s, h = this.hired(); if (s.phase === 'system') return p.sys === undefined && this.system(rand(8), p.id);
      if (s.phase === 'staff') { if (p.staff) return; if (p.as.c.filter(c => !h.has(c)).length < 2) this.dealStaff(p); return this.staff(bestPair(p.as.c.filter(c => !h.has(c))), p.id); }
      if (p.coach) return; if (!p.cs || p.cs.c.every(c => h.has(c))) p.cs = { ...coachRoll(s.settings.mode, h, s.settings.eras), n: 1 };
      this.hire(p.cs.c.filter(c => !h.has(c)).sort((a, b) => (COACH[b].rate[p.sys] - COACH[a].rate[p.sys]) * (s.settings.tank ? -1 : 1))[0], p.id);
    }
    dealStaff(p) { // six assistants nobody has hired, and nobody else is looking at if there are enough of them
      const s = this.s, set = s.settings, h = this.hired(), er = set.eras, seen = new Set(p.as?.c), held = new Set(set.dupes ? [] : s.players.flatMap(q => q !== p && !q.staff && q.as ? q.as.c : []));
      const score = c => (seen.has(c.id) ? 4 : 0) + (held.has(c.id) ? 2 : 0) + (er.length && !c.eras.some(e => er.includes(e)) ? 1 : 0) + Math.random() * .99;
      p.as = { c: Object.values(COACH).filter(c => c.mode === coachMode(set.mode) && c.id !== p.coach && !h.has(c.id)).map(c => [score(c), c.id]).sort((a, b) => a[0] - b[0]).slice(0, 6).map(x => x[1]), n: (p.as?.n || 0) + 1 };
    }
    async staffSpin(uid = this.me) {
      const p = this.p(uid), h = this.hired(); if (this.s.phase !== 'staff' || p.staff) return;
      if (p.as.c.filter(c => !h.has(c)).length > 1) { if (!p.ra) throw Error('No respin left for assistants'); if (p.ra > 0) p.ra--; } this.dealStaff(p); this.emit();
    }
    async staff(ids, uid = this.me) {
      const s = this.s, p = this.p(uid), h = this.hired(); if (s.phase !== 'staff' || p.staff) return; if (ids.length !== 2 || ids[0] === ids[1] || !ids.every(i => p.as.c.includes(i))) throw Error('Hire two of these six'); if (ids.some(i => h.has(i))) throw Error('HIRED');
      p.staff = [...ids]; if (s.players.every(x => x.staff)) this.next('staff'); this.emit();
    }
    advance() { const s = this.s; if (s.players.every(p => have(p) >= s.round)) { if (s.round < roundsIn(s.settings)) this.round(s.round + 1); else this.finish(); } }
    auto(uid) {
      const p = this.p(uid), s = this.s; if (have(p) >= s.round) return;
      if (!p.spin || !this.open(uid, comboOf(s.settings.mode, p.spin.t, p.spin.e)).length) { const c = pickOne(this.choices(uid, () => true)); p.spin = { t: c.team, e: c.era, n: 1, k: 'both' }; }
      const o = this.open(uid, comboOf(s.settings.mode, p.spin.t, p.spin.e)).sort((a, b) => (P[b].ovr - P[a].ovr) * (s.settings.tank ? -1 : 1));
      this.pick(o[0], place(p, o[0], benchOn(s.settings)).l, uid, true);
    }
    finish() {
      if (this.s.settings.league && !this.s.settings.tank) return this.finishLeague();
      const s = this.s, tank = s.settings.tank; s.phase = 'done'; s.deadline = null;
      const rows = s.players.map(p => { const st = strength(Object.values(p.roster), s.settings.mode, p), g = season(st.s, s.settings.mode, s.settings.luck, coachShift(s.settings)), w = g.split('W').length - 1; return { id: p.id, g, w, l: 82 - w, s: +st.s.toFixed(2) }; });
      rows.sort((a, b) => (b.w - a.w) * (tank ? -1 : 1) || (b.s - a.s) * (tank ? -1 : 1));
      const ties = []; let top = rows.filter(r => r.w === rows[0].w);
      while (top.length > 1) { const next = []; for (let i = 0; i < top.length; i += 2) { const a = top[i], b = top[i + 1]; if (!b) { next.push(a); continue; } const g = h2h(a, b, s.settings.luck, Math.random, upper({ mx: 2 }, this.p(a.id), this.p(b.id), s.settings.mode)); ties.push(g); next.push((g.sa > g.sb) !== tank ? a : b); } top = next; }
      const champ = top[0].id, order = [champ, ...rows.map(r => r.id).filter(i => i !== champ)];
      s.results = { at: this.now() + 1200, rows, ties, champ, order }; s.tally = { ...s.tally, [champ]: (s.tally[champ] || 0) + 1 };
    }
    finishLeague() { // the regular season, up to the trade deadline if there is one
      if (cupOn(this.s.settings)) return this.openCup();
      const s = this.s, set = s.settings, n = s.players.length, sh = coachShift(set), pl = s.players.map(({ id, name, tn, tc, bot, human, roster, six, sys, coach, staff, dy, sv, pr }) => ({ id, name, tn, tc, bot, human, roster, ...(six ? { six } : {}), sys, coach, ...(staff ? { staff } : {}), ...(dy ? { dy } : {}), ...(sv ? { sv } : {}), ...(pr != null ? { pr } : {}) }));
      const taken = new Set(set.dupes ? [] : s.players.flatMap(p => [...Object.values(p.roster), ...(p.six ? [p.six] : [])].map(i => P[i].person))), ai = rivals(TEAMS - n, set, taken, this.hired()), all = [...pl, ...ai], rate = all.map(p => rateOf(p, set.mode)), at = this.now() + 1200;
      const lg = { z: rand(1e6), days: '', s: rate, ai, pl, mx: 2, gd: 1, ...(benchOn(set) ? { nt: 1 } : {}), ...(injOn(set) ? { ij: 2 } : {}), ...(duoOn(set) ? { duo: 1 } : {}), av: lookAvg(all), po: [] }; s.results = { at, lg }; s.deadline = null;
      if (!momentsOn(set)) return this.halfway(this.stretch(0, this.stop(), at)); const open = this.stretch(0, QUARTER, at) + 400; s.phase = 'moment'; s.ms = { at: open, ok: {} }; s.deadline = this.msDl(open); this.plans = {};
    }
    openCup() { // a tournament: no season and no other teams. The best team is the first seed
      const s = this.s, set = s.settings, pl = s.players.map(({ id, name, tn, tc, bot, human, roster, six, sys, coach, staff, dy }) => ({ id, name, tn, tc, bot, human, roster, ...(six ? { six } : {}), sys, coach, ...(staff ? { staff } : {}), ...(dy ? { dy } : {}) })), rate = pl.map(p => rateOf(p, set.mode)), at = this.now() + 900;
      s.results = { at, lg: { z: rand(1e6), days: '', s: rate, ai: [], pl, mx: 2, gd: 1, ...(benchOn(set) ? { nt: 1 } : {}), ...(injOn(set) ? { ij: 2 } : {}), po: [], cup: 1 } }; s.deadline = null; this.playoffs(at);
    }
    stop() { const x = this.s.settings; return tradeOn(x) || contestOn(x) ? HALF : DAYS; }   // how far the season goes before the next stop
    stretch(d0, d1, at) { // plays the games from day d0 to d1, which start showing at that time. Returns when they're over on screen
      const s = this.s, lg = s.results.lg = { ...s.results.lg }, dur = STRETCH[d1 - d0]; lg.days += this.days(d0, d1); lg.seg = [...(lg.seg || []), [at, d0, d1, dur]]; return at + dur;
    }
    days(d0, d1) { const s = this.s, lg = s.results.lg; return playDays(this.odds([...lg.pl, ...lg.ai], lg.s), s.settings.luck, d0, d1); }
    halfway(end) { // the trade deadline, the three-point contest, or straight to the playoffs. end = when the games are over on screen
      const s = this.s, set = s.settings; if (s.results.lg.days.length === DAYS * 2) return this.playoffs(end + TIME.gap); const open = end + 700; if (!tradeOn(set)) return this.contest(open);
      const of = {}; s.results.lg.pl.forEach((p, i) => { of[p.id] = offers(s.results.lg, i, set, false, Object.values(of).flat().map(o => o.y)); }); s.phase = 'trade'; s.tr = { at: open, of, ask: [], done: {}, n: {}, sh: {}, k: 0, open: 1, ...(benchOn(set) ? { sb: 1 } : {}) }; s.deadline = this.trDl(open); this.plans = {};
    }
    msDl(at) { return this.s.settings.timer ? at + TIME.moment : null; }
    async moment(o, uid = this.me) { // o = 0 for the safe choice, 1 for the gamble
      const s = this.s; if (s.phase !== 'moment' || uid in s.ms.ok || !this.p(uid)) return; s.ms = { ...s.ms, ok: { ...s.ms.ok, [uid]: o ? 1 : 0 } }; this.momentDone(); this.emit();
    }
    momentDone() { // everybody has chosen: find out how the gambles went, then play on
      const s = this.s, set = s.settings; if (s.phase !== 'moment' || !s.players.every(p => p.id in s.ms.ok)) return; const lg = s.results.lg = { ...s.results.lg, s00: s.results.lg.s }, col = set.mode === 'col';
      lg.pl = lg.pl.map((t, i) => { const m = moment(lg, i, col), o = s.ms.ok[t.id] ?? 0, mo = { k: m.k, o, v: o ? Math.random() < m.odds ? UPSIDE : DOWNSIDE : SAFE }, p = this.p(t.id); if (p) p.mo = mo; return { ...t, mo }; }); lg.s = lg.s.map((v, i) => i < lg.pl.length ? rateOf(lg.pl[i], set.mode) : v); s.ms = null;
      this.halfway(this.stretch(QUARTER, this.stop(), this.now() + 900));
    }
    odds(all, rate) { const set = this.s.settings, sh = coachShift(set), e = rate.map(x => edge(x, set.mode, sh)); const lg = this.s.results.lg; return (a, b) => beat(e[a] - e[b] + upper(lg, all[a], all[b], set.mode), 0); }
    trDl(at) { return this.s.settings.timer ? at + TIME.trade : null; }
    /* trade deadline: who = the other person, k = which offer or question, x = the man you send, y = the man you get. shop = one search for players who fix what the system is missing, six = the sixth man starts for x from now on */
    async trade(act, { k, who, x, y } = {}, uid = this.me) {
      const s = this.s; if (s.phase !== 'trade') return; const tr = s.tr = { ...s.tr, ask: [...s.tr.ask], done: { ...s.tr.done }, n: { ...s.tr.n }, sh: { ...s.tr.sh } }, lg = s.results.lg, at = id => lg.pl.findIndex(p => p.id === id), i = at(uid), left = id => SWAPS - (tr.n[id] || 0), free = j => mates(lg, i, j) && (tr.mt?.[lg.pl[i].pr] || 0) < SWAPS;
      if (act === 'done') tr.done[uid] = 1;
      else if (act === 'deal') { const o = tr.of[uid]?.[k]; if (!o) return; if (!left(uid)) throw Error('You\'ve made both your trades'); if (!this.swap(i, o.j, o.x, o.y)) throw Error('That deal is gone'); }
      else if (act === 'shop') { if (uid in tr.sh) throw Error('You only get one search'); const l = offers(lg, i, s.settings, true, Object.values(tr.of).flat().map(o => o.y).filter(z => tr.of[uid].some(o => o.y === z) || keptFor(tr, uid, z) != null)); tr.sh[uid] = l.length; tr.of = { ...tr.of, [uid]: [...tr.of[uid], ...l] }; }
      else if (act === 'six') { // not a trade, so it doesn't use one up
        const t = lg.pl[i], ro = t.six && swapIn(t.roster, x, t.six); if (!ro) throw Error('He can\'t play there'); const q = { r0: t.r0 || t.roster, six0: t.six0 || t.six, roster: ro, six: x }, p = this.p(uid); s.results.lg = { ...lg, pl: lg.pl.map((z, h) => h === i ? { ...z, ...q } : z) }; if (p) Object.assign(p, q); tr.ask = tr.ask.filter(a => a.x !== x && a.y !== x);
      } else if (act === 'ai') { // a trade with one of the other teams in the league: k = the team
        if (!(k >= lg.pl.length && k < TEAMS)) return; if (!left(uid)) throw Error('You\'ve made both your trades'); if (keptFor(tr, uid, y) != null) throw Error('Somebody else has an offer for him'); if (takes(lg, i, k, x, y, s.settings) < 1) throw Error('They said no'); if (!this.swap(i, k, x, y)) throw Error('That deal is gone');
      } else if (act === 'ask') {
        const j = at(who); if (j < 0 || j === i || !this.p(who)) return; if (!free(j)) { if (!left(uid)) throw Error('You\'ve made both your trades'); if (!left(who)) throw Error('They\'ve made both their trades'); } const a = swapIn(lg.pl[i].roster, x, y, lg.pl[i].six), b = swapIn(lg.pl[j].roster, y, x, lg.pl[j].six); if (!a || !b) throw Error('That trade leaves somebody without a full lineup');
        tr.ask = tr.ask.filter(q => q.f !== uid); if (lg.pl[j].bot) { if (takes(lg, i, j, x, y, s.settings) < 1) { this.log('nodeal', who, y, uid); this.emit(); return; } this.swap(i, j, x, y, free(j)); } else tr.ask.push({ id: ++tr.k, f: uid, t: who, x, y });
      } else if (act === 'yes' || act === 'no') {
        const q = tr.ask.find(q => q.id === k && (q.t === uid || act === 'no' && q.f === uid)); if (!q) throw Error('That offer is gone'); tr.ask = tr.ask.filter(z => z !== q);
        if (act === 'no') { if (q.t === uid) this.log('nodeal', uid, q.y, q.f); } else if (!free(at(q.f)) && (!left(uid) || !left(q.f)) || !this.swap(at(q.f), i, q.x, q.y, free(at(q.f)))) throw Error('That deal is gone');
      }
      this.tradeDone(); this.emit();
    }
    likes(i, j, x, y) { const lg = this.s.results.lg, t = inLg(lg, i), ro = swapIn(t.roster, x, y, t.six); return ro ? rateOf({ ...t, roster: ro }, this.s.settings.mode) - rateOf(t, this.s.settings.mode) + (staffOn(this.s.settings) ? manLean(lg, i, j, y).reduce((a, p, k) => a + p * FORM[k], 0) : 0) : -9; }   // how much a team wants to send x for y
    swap(i, j, x, y, free) { // team i sends x to team j and gets y. free = between teammates, so it doesn't use up a trade
      const s = this.s, lg = s.results.lg, A = inLg(lg, i), B = inLg(lg, j), a = swapIn(A.roster, x, y, A.six), b = swapIn(B.roster, y, x, B.six), n = lg.pl.length; if (!a || !b) return false;
      const put = (k, ro) => { const t = inLg(lg, k), q = { ...t, r0: t.r0 || t.roster, roster: ro }; if (k < n) { lg.pl = lg.pl.map((z, h) => h === k ? q : z); const p = this.p(q.id); if (p) { p.r0 = q.r0; p.roster = ro; } if (!free) s.tr.n[q.id] = (s.tr.n[q.id] || 0) + 1; } else lg.ai = lg.ai.map((z, h) => h === k - n ? q : z); };
      if (free) s.tr.mt = { ...s.tr.mt, [A.pr]: (s.tr.mt?.[A.pr] || 0) + 1 }; put(i, a); put(j, b); lg.tr = [...(lg.tr || []), { i, j, x, y }]; s.tr.ask = s.tr.ask.filter(q => ![x, y].includes(q.x) && ![x, y].includes(q.y)); this.log('deal', A.id, y, j < n ? B.id : String(j)); return true;
    }
    tradeDone() { const s = this.s; if (s.phase === 'trade' && s.players.every(p => s.tr.done[p.id]) && !s.tr.ask.length) contestOn(s.settings) ? this.contest(this.now()) : this.secondHalf(); }
    /* three-point contest. at = when it opens, once the first half has played out on screen */
    contest(at) {
      const s = this.s, col = s.settings.mode === 'col'; s.tr = null; if (s.players.length < 2) return this.secondHalf(); this.openThree(s.players.map(p => p.id), { at, half: 1, man: Object.fromEntries(s.players.map(p => [p.id, marksman(p.roster, col).id])) });
    }
    openThree(ids, x) { // one round for everybody in ids
      const s = this.s, col = s.settings.mode === 'col', off = x.off, th = { r: 0, secs: off ? THREE.offSecs : THREE.secs, racks: off ? THREE.offRacks : THREE.racks, sway: x.half || s.settings.sway === false ? 0 : off ? 2 : Math.min(2, x.r || 0), at: this.now(), go: null, rdy: {}, ok: {}, in: ids, ...x }; s.phase = 'three'; s.deadline = null; s.th = th;
      th.bot = Object.fromEntries(s.players.filter(p => p.bot && ids.includes(p.id)).map(p => [p.id, botThree(th.man ? .36 + .22 * touch(P[th.man[p.id]], col) : (p.k3 ||= .42 + Math.random() * .22) - .03 * th.sway, th.secs, th.racks)])); if (this.pass) Object.keys(th.bot).forEach(id => th.ok[id] = tallyThree(th.bot[id].map(x => x[1])));
      if (!s.players.some(p => !p.bot && ids.includes(p.id))) this.threeOver();   // only bots left, so nobody has to watch
    }
    async three(act, v, uid = this.me) { // ready = start my round, score = what I got, skip = don't wait for the bots
      const s = this.s, th = s.th; if (s.phase !== 'three' || !th.in.includes(uid)) return; if (act === 'ready' && !th.go && !th.ok[uid]) s.th = { ...th, go: this.now() + THREE.count };
      else if (act === 'score' && th.go && !th.ok[uid]) { s.th = { ...th, ...(this.pass ? { go: null } : {}), ok: { ...th.ok, [uid]: { p: v.p, m: v.m, s: v.s, n: v.n } } }; if (this.pass && th.in.every(id => s.th.ok[id])) this.threeOver(); } else if (act === 'skip' && th.ok[uid] && !this.pass) this.threeOver(); else return; this.emit();
    }
    threeOver() {
      const s = this.s, th = s.th = { ...s.th, ok: { ...s.th.ok } }; th.in.forEach(id => th.ok[id] ||= th.bot[id] ? tallyThree(th.bot[id].map(x => x[1])) : { ...NONE });
      if (s.settings.game !== 'three') { const l = [...th.in].sort((a, b) => byRound(th.ok)(a, b) || Math.random() - .5), lg = s.results.lg = { ...s.results.lg, th: { ok: th.ok, man: th.man, w: th.ok[l[0]].p ? l[0] : null } }; s.th = null; return this.secondHalf(THREE.show); }
      const o = threeStep(th, s.settings); if (o.next) return this.openThree(o.next.in, o.next); const champ = o.rows[0].id; s.phase = 'done'; s.th = null; s.results = { at: this.now(), th: o.hist, rows: o.rows, order: o.rows.map(x => x.id), champ, ties: [] }; if (o.rows[0].p) s.tally = { ...s.tally, [champ]: (s.tally[champ] || 0) + 1 };
    }
    /* dunk contest */
    dunkTurn() { const s = this.s, dk = s.dk = { ...s.dk, st: 'go', t: 1, d: null, d0: null, v: {}, s: null, at: this.now() }; dk.u = dk.in[dk.k]; s.deadline = null; if (this.pass) { const p = this.p(dk.u); this.me = p.bot ? null : p.id; } this.plans = {}; }
    async dunk(act, v, uid = this.me) { // try = v is the dunk, null = he never went. vote = v is 6 to 10. next = on to the next one
      const s = this.s, dk = s.dk; if (s.phase !== 'dunk') return; if (act === 'try' && dk.st === 'go' && uid === dk.u) { if (v && !v.m && dk.t === 1) s.dk = { ...dk, t: 2, d0: v, at: this.now() }; else { s.dk = { ...dk, d: v, at: this.now() }; if (v?.m && this.pass && s.players.filter(p => !p.bot).length > 1 && !this.p(uid).bot) { s.dk.st = 'judge'; s.deadline = null; } else this.dunkDone(); } }
      else if (act === 'vote' && dk.st === 'judge' && v >= 6 && v <= 10) { s.dk = { ...dk, v: { all: v } }; this.dunkDone(); } else if (act === 'next' && dk.st === 'show') this.dunkNext(); else return; this.emit();
    }
    dunkDone() { // the scores go up
      const s = this.s, dk = s.dk, x = dunkScore(dk, dk.u, dk.d, dk.t, dk.v), e = { u: dk.u, r: dk.r, k: dk.d ? dk.d.k : -1, m: dk.d?.m || 0, s: x.s, t: dk.t, ...(dk.d?.m ? { q: r2(clean(dk.d)) } : {}), ...(dk.off ? { off: 1 } : {}) }; s.dk = { ...dk, st: 'show', s: x, hist: [...dk.hist, e], at: this.now() }; s.deadline = this.p(dk.u)?.bot ? this.now() + DK.replay + DK.show + 1500 : null;   // people move on when they want to
    }
    dunkNext() {
      const s = this.s, dk = s.dk, h = dk.hist; if (dk.k + 1 < dk.in.length) { s.dk = { ...dk, k: dk.k + 1 }; return this.dunkTurn(); } const tot = u => dunkSum(h, u), all = s.players.map(p => p.id);
      if (!dk.off && dk.r + 1 < (dk.n || s.settings.rounds)) { s.dk = { ...dk, r: dk.r + 1, k: 0, in: [...dk.in].sort((a, b) => tot(a) - tot(b)) }; return this.dunkTurn(); }   // whoever is last goes first
      const last = dk.off ? h.slice(-dk.in.length) : null, top = dk.off ? Math.max(...last.map(x => x.s)) : Math.max(...all.map(tot)), tied = dk.off ? last.filter(x => x.s === top).map(x => x.u) : dk.in.filter(u => tot(u) === top);
      if (tied.length > 1 && (dk.off || 0) < DK.offs) { s.dk = { ...dk, r: dk.r + 1, k: 0, in: tied, off: (dk.off || 0) + 1 }; return this.dunkTurn(); }
      const best = u => Math.max(...h.filter(x => x.u === u).map(x => x.s)), offs = u => h.filter(x => x.off && x.u === u).map(x => x.s), cmp = (a, b) => { const x = offs(a), y = offs(b); for (let i = 0; i < Math.max(x.length, y.length); i++) if ((x[i] ?? -1) !== (y[i] ?? -1)) return (y[i] ?? -1) - (x[i] ?? -1); return 0; }, order = all.sort((a, b) => tot(b) - tot(a) || cmp(a, b) || best(b) - best(a) || (a < b ? -1 : 1));
      s.dk = null; s.deadline = null; this.dunkEnd({ at: this.now(), dk: h, rows: order.map(id => ({ id, p: tot(id), b: best(id), k: h.filter(x => x.u === id).sort((a, b) => b.s - a.s)[0].k })), order, champ: order[0], ties: [] });
    }
    dunkEnd(R) { const s = this.s; s.phase = 'done'; s.results = R; s.tally = { ...s.tally, [R.champ]: (s.tally[R.champ] || 0) + 1 }; }
    dunkTick(now) { // the bots go by themselves
      const s = this.s, dk = s.dk, p = this.p(dk.u); if (dk.st === 'show') { if (s.deadline && now > s.deadline) { this.dunkNext(); this.emit(); } return; } if (dk.st !== 'go' || !p?.bot) return; const pl = this.plans[p.id] ||= { at: now + 1800 }; if (now < pl.at) return; p.dsk ||= .35 + Math.random() * .6; const d = botDunk(p.dsk, dk.hist.filter(h => h.u === p.id).map(h => h.k)); pl.at = now + DK.replay + 900; this.dunk('try', d, p.id);
    }
    secondHalf(wait = 0) { // find out who was hurt and who gets hot, then play the other 41 games
      const s = this.s, set = s.settings, lg = s.results.lg = { ...s.results.lg }, at = this.now() + 900 + wait, win = lg.th?.w;
      if (lg.tr || win || lg.pl.some(t => t.six0)) {
        lg.s0 = lg.s; const full = (t, i) => { if (!t.r0) return t; const fm = {}, old = Object.values(t.r0); if (staffOn(set)) for (const id of Object.values(t.roster)) { if (old.includes(id) || id === t.six0) continue; const d = lg.tr.findLast(d => d.i === i && d.y === id || d.j === i && d.x === id), f = FORM[draw(manLean(lg, i, d.i === i ? d.j : d.i, id))]; if (f) fm[id] = f; } return { ...t, fm }; };
        lg.pl = lg.pl.map((t, i) => { const q = full(t, i), p = this.p(t.id); if (p && q.fm) p.fm = q.fm; return q; }); lg.ai = lg.ai.map((t, k) => full(t, lg.pl.length + k));
        if (win) { const hot = lg.th.man[win], p = this.p(win); lg.pl = lg.pl.map(t => t.id === win ? { ...t, hot } : t); if (p) p.hot = hot; } lg.s = [...lg.pl, ...lg.ai].map((t, i) => t.r0 || t.hot || t.sv || t.dy ? rateOf(t, set.mode) : lg.s[i]);
      }
      lg.at2 = at; s.tr = null; this.playoffs(this.stretch(HALF, DAYS, at) + TIME.gap);
    }
    playoffs(at) { // at = when the season has played out on screen
      const s = this.s, set = s.settings, lg = s.results.lg; lg.seeds = lg.cup ? lg.pl.map((_, i) => i).sort((a, b) => lg.s[b] - lg.s[a] || a - b) : rank(table(lg.days), lg.s); lg.rt = []; s.deadline = null; set.moves !== false && this.openPo(0, at) || this.endLeague(at);
    }
    human(i) { const l = this.s.results.lg.pl; return i >= 0 && i < l.length && !l[i].bot && !!this.p(l[i].id); }
    openPo(r, at) {
      const s = this.s, set = s.settings, lg = s.results.lg, pr = pairs(lg, r), inn = playing(pr); if (allByes(pr)) { openRound(lg, r, set); lg.rt = [...lg.rt, 0]; return this.openPo(r + 1, at); } const out = this.guessers(inn); if (!out.length && !inn.some(i => this.human(i))) return false;
      openRound(lg, r, set, i => this.human(i), out.length); s.phase = 'po'; s.po = { r, g: 0, mv: {}, ride: {}, at };
      if (out.length) lg.gs = [0, 1, 2].map(k => ({ ...lg.gs?.[k], ...(k === r ? Object.fromEntries(lg.pl.map((p, i) => [p, i]).filter(([p, i]) => p.bot && !inn.includes(i)).map(([p]) => [p.id, pr.map(([a, b]) => b < 0 ? a : (seriesOdds(lg, a, b, 0, 0, set) > 0) === (Math.random() < .72) ? a : b)])) : {}) }));   // bots who are out play along
      s.deadline = this.poDl(at); return true;
    }
    guessers(inn) { const s = this.s, lg = s.results.lg; inn ||= playing(roundOf(lg, s.po.r)); return guessOn(s.settings) ? lg.pl.map((_, i) => i).filter(i => this.human(i) && !inn.includes(i) && !lg.ng?.[lg.pl[i].id]).map(i => lg.pl[i].id) : []; }   // the people who aren't in this round and still want to predict it
    alive() { const s = this.s, lg = s.results.lg; return roundOf(lg, s.po.r).filter(m => !over(m)).flatMap(m => [m.a, m.b]).filter(i => this.human(i)).sort((a, b) => a - b).map(i => lg.pl[i].id); }   // the people with a game to play
    guesses(id) { const s = this.s; return s.phase === 'po' && !s.po.st && !s.po.g && this.guessers().includes(id) && !s.results.lg.gs?.[s.po.r]?.[id]; }
    owes(id) { const s = this.s; return s.phase === 'po' && !s.po.st && (!(id in s.po.mv) && !s.po.ride[id] && this.alive().includes(id) || this.guesses(id)); }
    waits() { return this.s.players.some(p => this.owes(p.id)); }
    poDl(at) { const s = this.s, t = s.settings.timer; return !this.waits() ? at + TIME.call : t ? at + Math.max(s.settings.bo === 3 ? 20 : 30, t) * 1000 : null; }   // when nobody has a decision to make, the games play themselves
    async move(mv, ride, uid = this.me) { // mv = the move, plus 100 for the PG on their star, 200 for the SG and so on, plus 1000 to start the sixth man for the PG, 2000 for the SG and so on. ride = let the staff call the rest of the series. mv = null with ride false takes the job back
      const s = this.s; if (s.phase !== 'po' || s.po.st || !this.alive().includes(uid) || uid in s.po.mv) return; const lg = s.results.lg, base = mv % 100, gd = Math.floor(mv / 100) % 10, sb = Math.floor(mv / 1000), i = lg.pl.findIndex(p => p.id === uid); if (mv != null && (![0, 1, 2, 3].includes(base) && !(base >= 10 && base < 18 && this.p(uid).sys != null) || gd > 5 || gd && !lg.gd || sb && (sb > 5 || !lg.nt || !canStart(lg.pl[i], sb - 1)))) throw Error('Pick one of the moves');
      const po = s.po = { ...s.po, mv: { ...s.po.mv }, ride: { ...s.po.ride } }; if (ride) po.ride[uid] = 1; else delete po.ride[uid]; if (mv != null) po.mv[uid] = mv; if (this.waits()) { s.deadline ||= this.poDl(this.now()); } else if (ride && mv == null) s.deadline = this.now() + 300; else this.playNext(); this.emit();
    }
    async guess(picks, uid = this.me) { // one winner per series of this round, in order. [] = skip this round, null = no more predictions
      const s = this.s; if (!this.guesses(uid)) return; const lg = s.results.lg = { ...s.results.lg }, rd = roundOf(lg, s.po.r);
      if (picks) { if (picks.length && picks.length !== rd.length || !picks.every((t, k) => t === rd[k].a || t === rd[k].b)) throw Error('Pick a winner in every series'); lg.gs = [0, 1, 2].map(k => ({ ...lg.gs?.[k], ...(k === s.po.r ? { [uid]: [...picks] } : {}) })); } else lg.ng = { ...lg.ng, [uid]: 1 };
      if (!this.waits()) this.playNext(); this.emit();
    }
    playNext() { // everyone with a game has made a call. If somebody could go home tonight, show the end of the game first
      const s = this.s, lg = s.results.lg, at = this.now() + 700, u = clutchOn(s.settings) ? this.alive().filter(id => { const i = lg.pl.findIndex(p => p.id === id); return !s.po.ride[id] && big(roundOf(lg, s.po.r).find(m => m.a === i || m.b === i)); }) : [];
      if (!u.length) return this.playIt(); const d = {}; playGame({ ...lg }, s.po.r, s.settings, this.moves(), { prep: d, live: i => u.includes(lg.pl[i]?.id) }); s.po = { ...s.po, st: 'live', lv: { at, u, to: {}, ok: {}, ca: {}, d } }; s.deadline = null;
    }
    moves() { const s = this.s; return Object.fromEntries(s.results.lg.pl.map((p, i) => [i, s.po.mv[p.id]]).filter(x => x[1] != null)); }
    playIt() {
      const s = this.s, set = s.settings, lg = s.results.lg = { ...s.results.lg }, po = s.po, id = i => lg.pl[i]?.id, pend = [], by = o => Object.fromEntries(lg.pl.map((p, i) => [i, o?.[p.id]]).filter(x => x[1] != null));
      playGame(lg, po.r, set, this.moves(), clutchOn(set) ? { to: by(po.lv?.to), ca: by(po.lv?.ca), d: po.lv?.d, pend, live: i => !!po.lv?.u.includes(id(i)), own: i => this.human(i), can: i => !po.ride[id(i)], duel: (m, it) => this.rivals?.(m, it) } : null);
      const rv = pend.find(q => q[2]); if (rv) { const m = lg.po[rv[1]]; lg.rl = [...(lg.rl || []), { a: m.a, b: m.b, n: m.x.length - 1 }]; }
      if (pend.length) { s.po = { ...po, st: 'shot', lv: null, sh: { at: this.now() + 500, u: Object.fromEntries(pend.map(([i, k]) => [id(i), k])), ...(rv ? { rv: rv[2] } : {}) } }; s.deadline = null; } else this.played();
    }
    /* the end of a game: to = use the timeout (v = did it stop a run), call = the big call (v = was it right), ok = done watching, shot = the last shot (v = did it go in, null = nobody took it) */
    async play(act, v, uid = this.me) {
      const s = this.s, st = s.po?.st; if (s.phase !== 'po' || !st) return;
      if (st === 'live' && act !== 'shot') { const lv = { ...s.po.lv, to: { ...s.po.lv.to }, ok: { ...s.po.lv.ok }, ca: { ...s.po.lv.ca } }; if (!lv.u.includes(uid) || act === 'to' && uid in lv.to || act === 'call' && (!lv.d || uid in lv.ca)) return; if (act === 'to') lv.to[uid] = v ? 1 : 0; else if (act === 'call') { lv.ca[uid] = v ? 1 : 0; if (this.beside(uid).every(i => i in lv.ca || lv.ok[i])) lv.go = this.now() + READING; } else lv.ok[uid] = 1; s.po = { ...s.po, lv }; if (lv.u.every(i => lv.ok[i])) this.playIt(); }
      else if (st === 'shot' && act === 'shot' && uid in s.po.sh.u) this.shoot(uid, v); else return; this.emit();
    }
    beside(uid) { const s = this.s, lg = s.results.lg, i = lg.pl.findIndex(p => p.id === uid), m = roundOf(lg, s.po.r).find(m => m.a === i || m.b === i); return s.po.lv.u.filter(u => [m.a, m.b].some(t => lg.pl[t]?.id === u)); }   // everyone here who's in the same game
    shoot(uid, v) { // v = did it go in. sh.rv = you and your rival with everything on it: s = you take the shot, d = he does
      const s = this.s, lg = s.results.lg = { ...s.results.lg }, k = s.po.sh.u[uid], rv = s.po.sh.rv, mine = lg.pl[lg.po[k].a]?.id === uid, a = rv === 'd' ? !mine : mine, went = v == null ? Math.random() < AUTO : !!v, m0 = lg.po[k], put = went || rv ? null : Object.values(nightOf(lg, m0, a ? 0 : 1, m0.x.at(-1)).roster).find(i => P[i].back && Math.random() < P[i].back), hit = went || !!put; if (put) lg.sb = [...(lg.sb || []), { a: m0.a, b: m0.b, n: m0.x.length - 1, id: put }];
      const man = shooter(lg, m0, a ? 0 : 1, s.settings.mode === 'col'); if (rv) this.rivalShot(hit === (rv === 's'));
      lg.po = lg.po.map((m, j) => j === k ? { ...m, g: m.g + (hit === a ? '1' : '0'), x: [...m.x.slice(0, -1), [...m.x.at(-1).slice(0, 4), m.x.at(-1)[4] + (a ? 8 : 16), ...m.x.at(-1).slice(5)]] } : m); if (rv !== 'd') this.log('shot', uid, man.id, hit ? '1' : '0');
      const u = { ...s.po.sh.u }; delete u[uid]; s.po = { ...s.po, sh: { ...s.po.sh, u } }; if (!Object.keys(u).length) this.played();
    }
    played() { // tonight's games are over: the next game, the next round, or the end
      const s = this.s, set = s.settings, lg = s.results.lg = { ...s.results.lg }, { r } = s.po; let at = this.now() + 300; while (!this.alive().length && roundsDone(lg) <= r) playGame(lg, r, set, {});
      if (roundsDone(lg) > r) { const seen = roundOf(lg, r).some(m => m.x); lg.rt = [...lg.rt, seen ? 0 : at]; if (!seen) at += TIME.po; if (r === 2 || !this.openPo(r + 1, at + 600)) this.endLeague(seen ? at + TIME.end : at + 900 * (r === 2)); return; }
      s.po = { r, g: s.po.g + 1, mv: {}, ride: s.po.ride, at }; s.deadline = this.poDl(at);
    }
    endLeague(at) { // rt[r] = when round r starts playing out on screen, or 0 if people played it live. fin = when the last game is over
      const s = this.s, set = s.settings, lg = s.results.lg; for (let r = roundsDone(lg); r < 3; r++) { const no = allByes(pairs(lg, r)); openRound(lg, r, set); lg.rt = [...lg.rt, no ? 0 : at]; if (!no) at += TIME.po + (r === 2 ? 900 : 0); } lg.fin = at;
      const t = table(lg.days), rows = lg.pl.map((p, i) => ({ id: p.id, ...(lg.cup ? cupGames(lg, i) : { w: t.w[i], l: DAYS - t.w[i] }), s: lg.s[i], seed: lg.seeds.indexOf(i) + 1, r: reached(lg, i) })).sort((a, b) => b.r - a.r || a.seed - b.seed), duo = lg.duo ? duoTable(lg, rows) : null; if (duo) { const at_ = id => duo.findIndex(d => d.ids.includes(id)); rows.sort((a, b) => at_(a.id) - at_(b.id)); } const champ = rows[0].id;   // 2 v 2: the pairs in order, teammates next to each other
      s.phase = 'done'; s.deadline = null; s.po = null; const gp = tipped(lg), top = Math.max(0, ...Object.values(gp).map(x => x.p));
      s.results = { ...s.results, rows, ties: [], champ, order: rows.map(x => x.id), ...(duo ? { duo } : {}), ...(Object.keys(gp).length ? { gp, gw: Object.keys(gp).filter(id => gp[id].p === top && top >= GMIN) } : {}) }; (duo ? duo[0].ids : [champ]).forEach(id => s.tally = { ...s.tally, [id]: (s.tally[id] || 0) + 1 });
    }
    async rematch() { return this.start(); }
    async lobby(settings) { this.s.phase = 'lobby'; if (settings) this.s.settings = { ...this.s.settings, ...settings }; this.emit(); }
    async setSettings(x) { this.s.settings = { ...this.s.settings, ...x }; this.emit(); }
    async leave() { this.close(); }
    react() { } send() { }
    tick() {
      const s = this.s, now = this.now();
      if (s.phase === 'po') { if (s.deadline && now > s.deadline) { const late = this.alive().filter(i => this.owes(i) && !this.guesses(i)); s.po = { ...s.po, ride: { ...s.po.ride, ...Object.fromEntries(late.map(i => [i, 1])) } }; this.playNext(); this.emit(); } return; }   // whoever runs out of time lets the staff call the series
      if (s.phase === 'bid') return this.bidTick(now); if (s.phase === 'dunk') return this.dunkTick(now);
      if (s.phase === 'three') { const th = s.th; if (!this.pass && th.go && th.ok[this.me] && now > th.go + th.secs * 1000 + 1900) { this.threeOver(); this.emit(); } return; }
      if (s.phase === 'moment') { if (s.deadline && now > s.deadline) { s.ms = { ...s.ms, ok: { ...Object.fromEntries(s.players.map(p => [p.id, 0])), ...s.ms.ok } }; this.momentDone(); return this.emit(); } for (const p of s.players) if (p.bot && this.s.phase === 'moment' && !(p.id in this.s.ms.ok)) this.moment(moment(s.results.lg, s.results.lg.pl.findIndex(q => q.id === p.id), s.settings.mode === 'col').fit === Math.random() < .8 ? 1 : 0, p.id); return; }
      if (s.phase === 'trade') { if (s.deadline && now > s.deadline) { s.tr = { ...s.tr, ask: [], done: Object.fromEntries(s.players.map(p => [p.id, 1])) }; this.tradeDone(); this.emit(); return; } for (const p of s.players) if (p.bot && this.s.phase === 'trade' && !this.s.tr.done[p.id]) this.botTrade(p, now); return; }
      if (['ban', 'system', 'coach', 'staff', 'draft'].includes(s.phase)) {
        if (s.deadline && now > s.deadline) { const r = s.round, ph = s.phase; for (const p of [...s.players]) { if (s.phase !== ph || s.round !== r) break; ph === 'ban' ? this.ban(null, p.id) : ph === 'draft' ? this.auto(p.id) : this.autoPlan(p); } return; }
        const r = s.round, ph0 = s.phase; for (const p of s.players) if (p.bot) { if (s.round !== r || s.phase !== ph0) break; this.bot(p, now); }
      }
    }
    botTrade(p, now) { // takes the best of its offers, or asks four other teams, if it likes what it sees
      const s = this.s, pl = this.plans[p.id] ||= { at: Math.max(now, s.tr.at) + 1500 + Math.random() * 6000 }; if (now < pl.at && s.players.some(q => !q.bot && !s.tr.done[q.id])) return; const i = s.results.lg.pl.findIndex(q => q.id === p.id); if (s.tr.sh?.[p.id] == null && !s.tr.n[p.id]) { pl.at = now + 400; this.trade('shop', {}, p.id); return; } const lg = s.results.lg, n = lg.pl.length, ask = [...Array(TEAMS - n).keys()].sort(() => Math.random() - .5).slice(0, 4).flatMap(k => Object.values(lg.ai[k].roster).flatMap(y => Object.values(lg.pl[i].roster).filter(x => keptFor(s.tr, p.id, y) == null && takes(lg, i, n + k, x, y, s.settings) > 0).map(x => [this.likes(i, n + k, x, y), 'ai', { k: n + k, x, y }])));
      const best = [...s.tr.of[p.id].map((o, k) => [this.likes(i, o.j, o.x, o.y), 'deal', { k }]), ...ask].sort((a, b) => b[0] - a[0])[0];
      if (best && best[0] > .8 && !s.tr.n[p.id]) { pl.at = now + 1500; this.trade(best[1], best[2], p.id).catch(() => this.trade('done', {}, p.id)); } else this.trade('done', {}, p.id);
    }
    bot(p, now) {
      const s = this.s, pl = this.plans[p.id] ||= { at: now + 1200 + Math.random() * 3500 }; if (now < pl.at) return;
      if (s.phase === 'staff') return this.autoPlan(p);
      if (s.phase === 'ban') { if (p.ban === undefined) { const best = Object.values(P).filter(x => x.mode === s.settings.mode).sort((a, b) => b.ovr - a.ovr).slice(0, 25); this.ban(pickOne(best).id, p.id); } return; }
      if (s.phase === 'system') { if (p.sys === undefined) this.system(rand(8), p.id); return; }
      if (s.phase === 'coach') {
        if (p.coach) return; const h = this.hired(); if (!p.cs || p.cs.c.every(c => h.has(c))) { this.coachSpin(p.id); pl.at = now + 2500 + Math.random() * 4000; return; }
        const sg = s.settings.tank ? -1 : 1, o = p.cs.c.filter(c => !h.has(c)).map(c => [sg * COACH[c].rate[p.sys] + (Math.random() - .5) * 40, c]).sort((a, b) => b[0] - a[0]);
        if (o[0][0] < 60 && p.rc && p.cs.n < 2) { this.coachSpin(p.id); pl.at = now + 2500 + Math.random() * 2500; return; } this.hire(o[0][1], p.id); return;
      }
      if (have(p) >= s.round) return;
      if (!p.spin) { this.spin(p.id); pl.at = now + 2600 + Math.random() * 5000; return; }
      const sign = s.settings.tank ? -1 : 1, mine = Object.values(p.roster), bn = benchOn(s.settings), care = [0, 0, 0, .15, .3, .6, .6][s.round] * 5; // bots start caring about team fit late in the draft
      const fit = i => care ? notesFor([...mine, i], s.settings.mode, p.sys).reduce((a, n) => a + n[0], 0) + (p.sys == null ? 0 : asks(place(p, i, bn).l, p.sys, s.settings.mode).reduce((a, k) => a + 2.5 * Math.min(1, k.have / k.need) * (k.ok ? 1.15 : 1), 0)) : 0, val = i => sign * (P[i].ovr + care * fit(i) + (p.sys === undefined ? 0 : +P[i].fit[p.sys] * .8)) + (Math.random() + Math.random() - 1) * 5;
      const all = this.open(p.id, comboOf(s.settings.mode, p.spin.t, p.spin.e)), fits = count(p.roster) < 5 ? all.filter(i => seat(p.roster, i)) : all;   // starters first, then the best sixth man
      if (fits.length && count(p.roster) === 5 && !p.six) { // could he start? Or does he come off the bench?
        const top = fits.flatMap(i => [p.roster, ...SLOTS.filter(x => fitsSlot(i, x) && p.roster[x] !== RIV).map(x => ({ ...p.roster, [x]: i }))].map(ro => { const six = ro === p.roster ? i : Object.values(p.roster).find(z => !Object.values(ro).includes(z)); return [strength(Object.values(ro), s.settings.mode, { ...p, roster: ro, six }).s + Math.random() * 3.5, i, ro]; })).sort((a, b) => b[0] - a[0])[0]; this.pick(top[1], top[2], p.id); return;
      }
      const o = (fits.length ? fits : all).map(i => [val(i), i]).sort((a, b) => b[0] - a[0]);
      if (!o.length) { this.respin('free', p.id); pl.at = now + 2500; return; }
      if (p.steal && s.round > 2 && Math.random() < .35) {
        let best = null; s.players.forEach(v => { if (v !== p) v.picks.forEach(k => { const l = !k.stolen && ![...Object.values(p.roster), p.six].some(i => i && P[i].person === P[k.id].person) && count(p.roster) < 5 && seat(p.roster, k.id); if (l && sign * (P[k.id].ovr - P[o[0][1]].ovr) > 5 && (!best || sign * (P[k.id].ovr - P[best.id].ovr) > 0)) best = { v: v.id, id: k.id, l }; }); });
        if (best) { this.steal(best.v, best.id, best.l, p.id); return; }
      }
      if (!s.settings.tank && P[o[0][1]].ovr < 84 && (p.rt || p.re) && p.spin.n < 3) { const n = p.spin.n; this.respin(p.rt ? 'team' : 'era', p.id).catch(() => { }); if (p.spin.n !== n) { pl.at = now + 2200 + Math.random() * 2500; return; } }
      this.pick(o[0][1], place(p, o[0][1], bn).l, p.id);
    }
  }
  /* Pass and play: 2 to 8 people on one phone, with bots if they want. Same rules as a solo room, but people go one at a time in a
     snake order (1 2 3, then 3 2 1), and the timer only runs for whoever is holding the phone.
     up = the holder is on the clock. s.nx = who gets the phone next. s.cover = the "pass it to" screen is showing. */
  const PLAY = ['ban', 'system', 'coach', 'staff', 'draft', 'moment', 'trade', 'three', 'po'], TURN = { po: 30, trade: 90, moment: 25 }, turn = (ph, t) => Math.max(TURN[ph] || 0, t + (ph === 'staff' ? STAFFTIME : 0)) * 1000;   // how long somebody gets, in milliseconds
  class PassRoom extends LocalRoom {
    constructor(names, settings, bots) {
      super({ id: 'h0', name: '' }, settings, bots); this.pass = true; this.up = false; this.live = 0;
      this.s.players = [...names.map((n, i) => ({ ...(n.name ? n : { name: n }), id: 'h' + i, human: true })), ...this.s.players.slice(1)];
    }
    dl() { return null; }
    waiting(p) { const s = this.s; return s.phase === 'moment' ? !(p.id in s.ms.ok) : s.phase === 'three' ? s.th.in.includes(p.id) && !s.th.ok[p.id] : s.phase === 'po' ? this.owes(p.id) : s.phase === 'trade' ? !s.tr.done[p.id] || s.tr.ask.some(q => q.t === p.id) : s.phase === 'staff' ? !p.staff : s.phase === 'ban' ? p.ban === undefined : s.phase === 'system' ? p.sys === undefined : s.phase === 'coach' ? !p.coach : s.phase === 'draft' && have(p) < s.round; }
    async start() { this.up = false; this.key = ''; this.flip = true; this.fresh = true; return super.start(); }
    emit() { this.settle(); super.emit(); }
    clock() { const s = this.s; this.up = true; s.nx = null; s.cover = false; s.deadline = s.settings.timer && s.phase !== 'three' ? this.now() + turn(s.phase, s.settings.timer) : null; }
    poDl(at) { return this.s.phase === 'po' && !this.waits() ? at + TIME.call : null; }
    async play(act, v, uid) { // people take turns on a shared phone, so every live ending and every shot starts when the one before it is over
      const s = this.s, was = s.po, one = v => v?.lv ? Object.keys(v.lv.ok).length : v?.sh ? -Object.keys(v.sh.u).length : 0; await super.play(act, v, uid); const po = this.s.po; if (act === 'to' || act === 'call' || !po?.st || po.st !== was?.st || one(po) === one(was)) return;
      const at = this.now() + 700; this.s.po = po.lv ? { ...po, lv: { ...po.lv, at, go: undefined } } : { ...po, sh: { ...po.sh, at } }; this.emit();
    }
    trDl() { return null; } msDl() { return null; }
    settle() { // whose turn is it now?
      const s = this.s; if (!PLAY.includes(s.phase)) { if (s.phase === 'done') { this.me = null; this.up = false; s.nx = null; s.cover = false; } return; }
      const po = s.phase === 'po', key = s.game + s.phase + (po ? s.po.r + '.' + s.po.g : s.phase === 'three' ? s.th.r : s.round), turned = key !== this.key; if (turned) { this.key = key; if (!po || !s.po.g) this.flip = !this.flip; if (po) { this.up = false; s.cover = false; } }
      const cur = this.p(this.me); if (this.up && cur && this.waiting(cur)) { if (turned) this.clock(); return; }
      const order = s.players.filter(p => p.human); if (this.flip) order.reverse(); const n = order.find(p => this.waiting(p)), open = n && po && this.live === s.game && !this.duel(n.id); if (open) this.me = n.id;   // once the playoffs are going, the phone only gets covered when two people play each other
      if (open || n && n.id === this.me && !s.cover && !this.fresh && !(po && turned)) this.clock(); else { this.up = false; if (n || !po) s.deadline = null; s.nx = n ? n.id : null; if (n && this.fresh) s.cover = true; } if (n) this.fresh = false;
    }
    duel(id) { const lg = this.s.results.lg, i = lg.pl.findIndex(p => p.id === id), m = roundOf(lg, this.s.po.r).find(m => m.a === i || m.b === i); return !!m && this.human(m.a) && this.human(m.b); }
    openAuction() { this.up = true; this.s.nx = null; this.s.cover = false; super.openAuction(); }   // the phone lies in the middle and everybody bids at once
    endAuction() { this.up = false; this.fresh = true; super.endAuction(); }
    async cover() { if (this.s.nx) { this.s.cover = true; this.emit(); } }
    async take() { const s = this.s; if (!s.nx) return; this.me = s.nx; if (s.phase === 'po') this.live = s.game; this.clock(); this.emit(); }
    need(uid) { if (uid === this.me && !this.up) throw Error('Pass the phone first'); return super.need(uid); }
    tick() {
      if (this.s.phase === 'bid' || this.s.phase === 'dunk') return super.tick(); const s = this.s, p = this.p(this.me); if (s.deadline && this.now() > s.deadline && (this.up || s.phase !== 'po')) { s.deadline = null; if (p && this.up && this.waiting(p)) { s.phase === 'po' ? this.guesses(p.id) ? this.guess([], p.id) : this.move(null, true, p.id) : s.phase === 'trade' ? (s.tr = { ...s.tr, ask: s.tr.ask.filter(q => q.t !== p.id) }, this.trade('done', {}, p.id)) : s.phase === 'moment' ? this.moment(0, p.id) : s.phase === 'ban' ? this.ban(null, p.id) : s.phase === 'draft' ? this.auto(p.id) : this.autoPlan(p); return; } }
      super.tick();
    }
  }
  /* Games on this device are saved as they go, so a locked phone or a reload doesn't lose them. */
  LocalRoom.prototype.save = function () { return { v: 2, s: this.s, me: this.me, pass: !!this.pass, up: this.up, key: this.key, flip: this.flip }; };
  function restore(d) {
    const r = d.pass ? new PassRoom(['x', 'y'], d.s.settings, 0) : d.s.dyn ? new DynastyRoom({ id: d.me, name: '' }, d.s.settings) : d.s.gt ? new GauntletRoom({ id: d.me, name: '' }, d.s.settings) : new LocalRoom({ id: d.me, name: '' }, d.s.settings, 0);
    if (d.s.dyn && d.s.phase === 'summer' && !benchOn(d.s.settings)) d.s.settings = { ...d.s.settings, bench: true };
    if (d.s.dyn?.riv) makeRiv(d.s.dyn.riv); if (d.s.dyn?.me) { const y = d.s.dyn, q = d.s.sum?.me; makeMe(q ? { ...y.me, k: train(y.me.k, q.f, y.men[ME].a, q, y.me) } : y.me); y.me = catchUp(y.me); }
    if (d.s.gt?.hero) makeHero(d.s.gt.hero); r.s = d.s; r.me = d.me; r.up = d.up; r.key = d.key; r.flip = d.flip; if (r.s.phase === 'bid') { r.s.au.at = r.now() + 1200; r.s.deadline = r.s.au.at + lotTime(r.s.settings); } else if (r.s.deadline && r.s.phase !== 'three' && r.s.phase !== 'dunk') r.s.deadline = r.now() + turn(r.s.phase, r.s.settings.timer) + 800; return r;
  }

  /* ---------- dynasty mode ----------
     One team, up to 10 seasons, alone against three rival GMs and twelve real squads. Every man has an age, a contract and a rating that moves each summer.
     s.dyn = { z: its own number, y: the season, men: {id: {a: age, c: years left, m: pay in millions, t: seasons with you, d: rating change since he came, p: his ceiling}}, trust: 0 to 4, hist: one line a season }
     With your own player it goes on until he retires: from 37 you choose every summer, and 40 is his last season, unless he's still rated 85 or better. Then he can play one more, up to 43. If the owner fires you, another team signs you both and you start again with him (d.sack).
     His life off the ball is d.st = { f: fame, b: the locker room (both 0 to 100), seen: {choice: last season it came up}, now: the choice in front of him { k, at, and once he's chosen: o, ok, t, e } }. The choices are in js/career.js.
     What they do to the team is p.sv, in rating points, and it lasts until the season is over.
     d.riv is your rival, see newRival().
     In the summer s.sum = { ch: {id: what you decided}, was: {id: how much he changed this summer}, out: who retired, co: the coaches on offer, as: the assistants on offer (c) and the two you had (own) } */
  /* Your own player. He starts out as a 19-year-old rookie and gets better at five things. His stats come from those, and his rating from his stats, with the
     same formula as everybody else (tools/build_data.py). d.me = { n: name, at: position 0 to 4, kind, ht: inches, no: jersey number, k: his five skills, log: one line a season }.
     He's only in the player list on this phone, under the number ME, so he can't show up in any other game. */
  const ME = 90001, RIV = 90002, STAR = 90003, SKILLS = ['Shooting', 'Inside', 'Passing', 'Rebounding', 'Defense'], KINDS = [
    { n: 'Shooter', d: 'Threes all day', k: [70, 48, 48, 42, 46] }, { n: 'Slasher', d: 'Gets to the rim', k: [48, 72, 48, 47, 48] }, { n: 'Playmaker', d: 'Runs the offense', k: [54, 54, 75, 41, 47] },
    { n: 'Big man', d: 'Points and boards inside', k: [30, 70, 32, 70, 50] }, { n: 'Stopper', d: 'Locks people up', k: [52, 50, 46, 52, 75] }];
  /* Archetypes: four for every position, ARCH[position * 4 + 0 to 3]. The five in KINDS are what careers from before these had. c.arc = the ones he has (the first is his main one),
     c.leg = 1 once his main one is its Legend version (l). He adds one at every rating in STEPS and becomes the Legend at TOP, see arcSlots().
     k = the skills he starts with. m = the two he learns fastest. w = his weak skill, which stops at WEAK until another archetype covers it. u = how fast he grows, so that no type is simply better.
     s = his signature move and what it does. v(t, q, x) = what it's worth to the team's rating: t = the other four, q = him, x = { plan, low: the team's biggest problem }. An added archetype is worth SIDE of that, a Legend LEG times.
     The rest is for the playoffs: run = how often he gets a fast break, fly = what his dunk is worth, clutch = help on the last shot, ball = the last shot is his, po = log-odds in every game (a number, or (him, the other five) => number),
     lock = how much better he guards their star, free = how much harder he is to guard, wall and hawk = extra blocks and steals when two styles meet, back = how often he puts back a last shot that didn't go in */
  const STEPS = [85, 90, 94], TOP = 97, WEAK = 58, SIDE = .4, LEG = 2.3, many = (t, f, n, v) => v * Math.min(n, t.filter(f).length);
  const ARCH = [
    { n: 'Floor General', l: 'The Maestro', d: 'Makes everybody better', m: [2, 0], w: 1, k: [56, 46, 74, 44, 50], u: 0.84, s: ['Conductor', 'everybody around him plays better, #.6 to your team\'s rating'], v: t => .15 * t.length },
    { n: 'Deep Threat', l: 'The Flamethrower', d: 'Pulls up from the logo', m: [0, 2], w: 4, k: [72, 49, 57, 41, 41], u: 0.87, s: ['Logo range', 'the last shot is his, and it\'s a lot easier to hit'], v: () => .4, clutch: .35, ball: 1 },
    { n: 'Shot Creator', l: 'Unguardable', d: 'Gets his own bucket', m: [1, 0], w: 2, k: [62, 70, 46, 41, 47], u: 0.83, s: ['Isolation', 'better in every playoff game, when defenses get serious'], v: () => .3, po: .16 },
    { n: 'Pest', l: 'The Thief', d: 'Steals and full-court pressure', m: [4, 2], w: 0, k: [48, 54, 62, 50, 77], u: 0.84, s: ['Pickpocket', 'a lot more fast breaks, and trouble for teams that live on threes'], v: () => .4, run: 1.5, hawk: 1.2 },
    { n: 'Sniper', l: 'Dead Eye', d: 'Never needs a second look', m: [0, 4], w: 1, k: [75, 46, 48, 46, 52], u: 0.87, s: ['Catch and shoot', 'up to #.75 rating with three teammates who average 5 or more assists, and an easier last shot'], v: t => many(t, p => p.ast >= 5, 3, .25), clutch: .3 },
    { n: 'Slasher', l: 'Freight Train', d: 'Lives at the rim', m: [1, 4], w: 0, k: [46, 73, 48, 48, 48], u: 0.87, s: ['Downhill', 'up to #.8 rating with four shooters next to him, and more fast breaks'], v: t => many(t, p => p.shoot, 4, .2), run: 1.35, fly: 1.2 },
    { n: 'Bucket Getter', l: 'The Closer', d: 'Mid-range killer', m: [0, 1], w: 2, k: [67, 65, 45, 44, 47], u: 0.84, s: ['Takes over', 'the last shot is his, and he\'s better in every playoff game'], v: () => .3, clutch: .2, ball: 1, po: .08 },
    { n: 'Lockdown', l: 'The Cage', d: 'Shuts their best guard down', m: [4, 3], w: 1, k: [55, 47, 51, 55, 77], u: 0.87, s: ['Clamps', 'put him on their star before a playoff game, and it counts for a lot more'], v: () => .4, lock: 1.6 },
    { n: 'Point Forward', l: 'The Engine', d: 'Runs the offense from the wing', m: [2, 3], w: 0, k: [44, 57, 68, 54, 47], u: 0.8, s: ['Drive and kick', 'up to #.8 rating with four teammates who score 20 or more'], v: t => many(t, p => p.pts >= 20, 4, .2) },
    { n: 'High Flyer', l: 'The Air Show', d: 'Puts people on posters', m: [1, 3], w: 2, k: [47, 71, 42, 53, 51], u: 0.78, s: ['Poster', 'his fast-break dunks lift the team a lot more, and a miss hurts less'], v: () => .4, run: 1.3, fly: 1.7 },
    { n: '3-and-D', l: 'The Blueprint', d: 'Hits threes, guards everybody', m: [0, 4], w: 2, k: [66, 45, 42, 50, 66], u: 0.77, s: ['Perfect partner', 'up to #.75 rating with three teammates rated 90 or more, and he\'s good against their star'], v: t => many(t, p => p.ovr >= 89.5, 3, .25), lock: .8 },
    { n: 'All-Around', l: 'Mr. Everything', d: 'A bit of everything, every night', m: [3, 2], w: -1, k: [55, 56, 55, 56, 55], u: 0.74, s: ['Glue', 'he takes away half of your team\'s biggest problem'], v: (t, q, x) => .45 + Math.min(1, x.low / 2) },
    { n: 'Stretch Four', l: 'The Skyline', d: 'A big man who shoots threes', m: [0, 3], w: 1, k: [67, 44, 41, 58, 44], u: 0.75, s: ['Pick and pop', 'up to #.75 rating with three teammates who live at the rim, and an easier last shot'], v: t => many(t, p => tendLv(1, p.id) >= .4, 3, .25), clutch: .15 },
    { n: 'Bruiser', l: 'The Wrecking Ball', d: 'Moves people out of the way', m: [1, 3], w: 0, k: [32, 70, 40, 60, 49], u: 0.8, s: ['Bully ball', 'better in every playoff game, and a lot better against smaller teams'], v: () => .35, po: (q, o) => o.reduce((a, p) => a + p.tall, 0) / 5 <= 79 ? .2 : .06 },
    { n: 'Lob Threat', l: 'Zero Gravity', d: 'Finishes everything above the rim', m: [1, 4], w: 0, k: [34, 71, 40, 56, 58], u: 0.78, s: ['Above the rim', 'up to #.7 rating with two teammates who average 6 or more assists, and better fast breaks'], v: t => many(t, p => p.ast >= 6, 2, .35), run: 1.15, fly: 1.4 },
    { n: 'Glass Cleaner', l: 'The Vacuum', d: 'Every rebound is his', m: [3, 4], w: 0, k: [33, 57, 42, 73, 57], u: 0.78, s: ['Second chances', 'when your last shot misses, he sometimes puts it back'], v: () => .45, back: .3 },
    { n: 'Post King', l: 'The Landlord', d: 'Scores with his back to the basket', m: [1, 3], w: 0, k: [33, 71, 41, 57, 45], u: 0.72, s: ['Drop step', 'up to #.88 rating with four shooters next to him'], v: t => many(t, p => p.shoot, 4, .22) },
    { n: 'Rim Protector', l: 'The Great Wall', d: 'Nothing gets past him', m: [4, 3], w: 2, k: [34, 52, 32, 62, 70], u: 0.7, s: ['No fly zone', 'he blocks more, and teams that live at the rim have a bad night'], v: () => .45, wall: 1.7 },
    { n: 'Passing Hub', l: 'The Brain', d: 'The whole offense goes through him', m: [2, 3], w: 4, k: [47, 55, 63, 57, 39], u: 0.72, s: ['Everything runs through him', '#.75 rating if your coach is 75 or better at your system, #.3 if he isn\'t'], v: (t, q, x) => COACH[x.plan?.coach]?.rate[x.plan.sys] >= 75 ? .75 : .3 },
    { n: 'Unicorn', l: 'The Cheat Code', d: 'Seven feet tall and shoots threes', m: [0, 4], w: 3, k: [62, 52, 40, 46, 54], u: 0.67, s: ['Mismatch', 'nobody can guard him: better in every playoff game, and moving a defender onto him barely works'], v: () => .35, po: .1, free: 1.2, clutch: .1 }];
  /* Where every archetype likes to shoot from: SHOTS = shares of his shots as [threes, rim, paint, mid-range, how many of all are dunks]. SIG = what the commentators know him for (see js/calls.js), 1 = as much as somebody who's famous for it.
     His main archetype counts the most, and what he can really do decides the rest: a Sniper who can't shoot yet doesn't live on threes. None of this changes his rating */
  const SHOTS = [[.27, .3, .18, .25, .01], [.62, .14, .08, .16, .01], [.23, .28, .15, .34, .03], [.2, .46, .16, .18, .03], [.62, .13, .07, .18, .01], [.09, .62, .17, .12, .13], [.17, .2, .15, .48, .03], [.28, .38, .16, .18, .05], [.15, .4, .23, .22, .06], [.12, .6, .15, .13, .24],
    [.62, .2, .06, .12, .04], [.24, .35, .18, .23, .06], [.56, .18, .08, .18, .04], [.02, .47, .41, .1, .16], [.01, .75, .2, .04, .38], [.02, .6, .31, .07, .2], [.02, .32, .51, .15, .12], [.02, .66, .26, .06, .27], [.12, .37, .32, .19, .08], [.42, .28, .12, .18, .14]];
  const SIG = [{ dime: 1.8, pull: .4 }, { logo: 1.35, step: .7, turn: .7, move: .4, clutch: .5 }, { cross: 1.8, step: .7, pull: .7, shake: .5 }, { pick: 1.2, lock: .6, break: .8, drive: .4 }, { logo: 1, move: 1, corner: .5, turn: .4 }, { drive: 1.1, euro: .9, air: .6, line: .4 }, { pull: 1.1, fade: .9, jab: .6, clutch: 1 }, { lock: 1.1, pick: .8, chase: .5 }, { dime: 1.6, break: .7, euro: .5, drive: .4 }, { air: 1.8, break: .8, lob: .5 },
    { corner: 1.4, lock: 1, move: .4 }, { pull: .5, euro: .5, glass: .5, dime: .4 }, { move: .6, fade: .5, corner: .7, one: .4 }, { power: 1.2, post: .8, putb: .7, glass: .5 }, { lob: 1.4, air: 1, swat: .4, putb: .4 }, { glass: 1.6, putb: 1.4, charge: .5 }, { post: 1.3, hook: 1, up: .7, shake: .6, power: .4 }, { swat: 1.4, wag: .6, chase: .4, glass: .4, lob: .4 }, { dime: 1.8, hook: .6, post: .4 }, { over: 1.2, swat: .7, logo: .35, fade: .5 }];
  function habits(c, t3, rim, dunk) { // [threes, rim, dunks, mid-range] and what he's known for. What comes in is what his skills alone would say
    const base = [t3, rim, (1 - t3 - rim) * .45, (1 - t3 - rim) * .55], [sh, ins] = c.k; if (!c.arc?.length) return { z: [t3, rim, dunk, base[3]] }; const w = c.arc.map((_, j) => j ? .3 : 1), all = w.reduce((a, b) => a + b, 0), mix = k => c.arc.reduce((a, x, j) => a + SHOTS[x][k] * w[j], 0) / all, can = (v, lo, hi) => Math.max(0, Math.min(1, (v - lo) / (hi - lo)));
    const far = mix(0) * can(sh, 44, 72), rest = 1 - mix(0), want = [far, ...[1, 2, 3].map(k => mix(k) * (1 - far) / rest)], y = want.map((v, k) => (k ? .3 : .18) * base[k] + (k ? .7 : .82) * v), sum = y.reduce((a, b) => a + b, 0), z = y.map(v => v / sum), sig = {}, d = .4 * dunk + .6 * mix(4) * can(ins, 48, 80) * (1 + .5 * tallFor(c));
    c.arc.forEach((a, j) => Object.entries(SIG[a]).forEach(([t, v]) => sig[t] = Math.min(2, (sig[t] || 0) + v * (j ? .5 : c.leg ? 1.25 : 1)))); if (sig.logo) sig.logo *= can(sh, 60, 80); if (sig.air) sig.air *= can(ins, 50, 75); return { z: [z[0], z[1], Math.min(d, z[1] * .8), z[3]], sig };
  }
  /* His body, 5 to 99: how often he gets hurt. It starts from how he plays (going to the rim costs the most, threes cost nothing) and how tall he is from 6'10" on. Every injury takes something off for good and coming back early a lot more
     (c.bd = all of that together), and a summer of work on it puts some back. */
  const BODY = 5, FRAIL = { hurt: 4, early: 8, again: 6, tough: 5 }, clampB = b => Math.max(5, Math.min(99, Math.round(b)));
  function bodyBase(c) { const w = (c.arc || []).map((_, j) => j ? .3 : 1), all = w.reduce((a, b) => a + b, 0), hit = all ? c.arc.reduce((a, x, j) => a + (SHOTS[x][1] + SHOTS[x][2] / 2) * w[j], 0) / all : .45; return 86 - 62 * hit - (c.ht > 81 ? 1 + 2 * (c.ht - 81) : 0); }
  const bodyOf = c => clampB(bodyBase(c) + (c.bd || 0)), bodyUp = b => Math.max(3, Math.round(15 * (1 - (b / 115) ** 2))), bodyLv = b => b >= 85 ? 4 : b >= 66 ? 3 : b >= 32 ? 2 : b >= 14 ? 1 : 0;
  const bodyPlus = (c, n) => ({ ...c, bd: Math.round(clampB(bodyBase(c) + (c.bd || 0) + n) - bodyBase(c)) });   // never further than the scale goes
  const moveSize = (c, j) => j ? SIDE : c.leg ? LEG : 1, moveText = (a, z) => ARCH[a].s[1].replace(/#(\.\d+)/g, (_, x) => '+' + r1(x * z)), oldArc = (kind, at) => { const l = [0, 1, 2, 3].map(j => at * 4 + j); return l.find(a => ARCH[a].m[0] === kind) ?? l.find(a => ARCH[a].m[1] === kind) ?? l[3]; };   // what the old types are closest to
  const bestYet = c => Math.max(0, ...(c.log || []).map(x => x.o)), arcSlots = c => 1 + STEPS.filter(x => Math.round(bestYet(c)) >= x).length;   // how many he can have, from the best rating he's played a season with
  const arcPool = c => ARCH.map((_, a) => a).filter(a => !c.arc?.includes(a) && (a >> 2 === c.at || (c.arc?.length || 0) > 1 && Math.abs((a >> 2) - c.at) === 1));   // his own position's, and from the third one on also those of the positions next to it
  const arcName = c => c.arc?.length ? c.leg ? ARCH[c.arc[0]].l : ARCH[c.arc[0]].n : KINDS[c.kind]?.n || '', mainSkill = c => c.arc?.length ? ARCH[c.arc[0]].m[0] : (k => k.indexOf(Math.max(...k)))(KINDS[c.kind].k);
  const startSkills = c => (c.arc?.length ? ARCH[c.arc[0]] : KINDS[c.kind]).k.map((v, i) => v + (c.dad?.up[i] || 0));
  const legendNow = c => c.arc?.length && !c.leg && Math.round(bestYet(c)) >= TOP ? { ...c, leg: 1 } : c;
  function addArc(c, a) { // one more archetype. He's worked on it already, so those two skills go up right away
    const k = [...c.k], [x, y] = ARCH[a].m; if (c.arc?.length) { k[x] = Math.max(k[x], Math.min(95, k[x] + 6)); k[y] = Math.max(k[y], Math.min(95, k[y] + 3)); } return legendNow({ ...c, k, arc: [...(c.arc || []), a] });
  }
  function learning(c) { // [how fast he learns each skill, where each one stops]
    if (!c?.arc?.length) return [[1, 1, 1, 1, 1], [99, 99, 99, 99, 99]]; const A = c.arc.map(a => ARCH[a]), w = A[0].w, open = A.slice(1).some(x => x.m.includes(w));   // an archetype that covers his weak skill takes the limit away, any other one moves it up a bit
    return [SKILLS.map((_, i) => A[0].u * (i === A[0].m[0] ? 1.2 : i === A[0].m[1] ? 1.08 : A.slice(1).some(x => x.m[0] === i) ? 1.12 : A.slice(1).some(x => x.m[1] === i) ? 1.02 : i === w ? .7 : .9)), SKILLS.map((_, i) => i === w && !open ? WEAK + 6 * (A.length - 1) : 99)];
  }
  function movesOf(c, up) { // everything his signature moves do outside of the team's rating
    const o = { arc: c.arc, leg: c.leg ? 1 : 0, run: 1, fly: 1, clutch: 0, lock: 0, free: 0, wall: 0, hawk: 0, back: 0 }; c.arc.forEach((a, j) => { const A = ARCH[a], z = moveSize(c, j); ['run', 'fly'].forEach(k => o[k] += ((A[k] || 1) - 1) * z); ['clutch', 'lock', 'free', 'wall', 'hawk', 'back'].forEach(k => o[k] += (A[k] || 0) * z); if (A.ball && !j) o.ball = 1; }); o.run *= 1 - .6 * up; return o;
  }
  const poOf = (five, opp) => five.reduce((a, i) => { const q = P[i]; return q.arc ? a + q.arc.reduce((b, x, j) => { const f = ARCH[x].po; return f ? b + (typeof f === 'function' ? f(q, opp.map(i => P[i])) : f) * moveSize(q, j) : b; }, 0) : a; }, 0);
  function sigNotes(ids, plan, notes) { // his signature moves on the list of what makes the team better
    const l = ids.filter(i => P[i].arc); return l.flatMap(i => { const q = P[i], t = ids.filter(x => x !== i).map(x => P[x]), low = -Math.min(0, ...notes.map(n => n[0])); return q.arc.map((a, j) => [r1(ARCH[a].v(t, q, { plan, low }) * moveSize(q, j)), ARCH[a].s[0], `${q.name}, ${j || !q.leg ? ARCH[a].n : ARCH[a].l}: ${moveText(a, moveSize(q, j))}`, 1]); }).filter(n => n[0]);
  }
  /* Height: a tall man for his position rebounds, blocks and sees over people, but he's a step slower. A short one is quick: more steals, more points, more fast breaks, but he gets shot over (hold()). */
  const MENPOS = [3, 6, 12, 24, 24], MENHT = [[70, 79], [73, 80], [76, 82], [78, 84], [80, 88]], tallFor = c => (c.ht - (MENHT[c.at][0] + MENHT[c.at][1]) / 2) / 12, ability = c => { // skills to numbers
    const [sh, ins, pa, re, de] = c.k.map(x => x / 100), i = c.at / 4, g = 1 - i, off = .62 * Math.max(sh, ins) + .38 * Math.min(sh, ins), up = tallFor(c), n = c.arc?.length ? 1 : 0;   // careers from before archetypes keep the old, smaller difference until he picks one
    return { pts: r1((2 + 31 * off ** 1.6) * (1 - n * up * (.06 + .16 * i))), reb: r1((1.2 + 11.5 * re ** 1.5) * (.55 + .6 * i + (n ? .42 : .2) * up)), ast: r1((1.2 + 9.5 * pa ** 1.7) * (.75 + .35 * g) * (1 + n * .12 * up)), stl: r1(.3 + 1.9 * de ** 1.6 * (.6 + .5 * g) * (1 - n * .5 * up)), blk: r1(.1 + 3 * de * de * i ** 1.3 * (1 + (n ? .8 : .5) * up) + .3 * de * (1 + n * up)), shoot: sh >= .6 };
  };
  let nbaMen = null;
  function likeHim(q) { // how well he suits every system: about as well as the eight men in the game whose numbers are closest to his
    nbaMen ||= Object.values(P).filter(p => p.mode === 'nba'); const gap = p => ((p.pts - q.pts) / 7) ** 2 + ((p.reb - q.reb) / 3) ** 2 + ((p.ast - q.ast) / 2.4) ** 2 + ((p.stl - q.stl) / .5) ** 2 + ((p.blk - q.blk) / .6) ** 2 + ((p.tall - q.tall) / 4) ** 2 + (p.shoot === q.shoot ? 0 : 3) + (p.mask & q.mask ? 0 : 4);
    const l = nbaMen.map(p => [gap(p), p]).sort((a, b) => a[0] - b[0]).slice(0, 8); return SYSTEMS.map((_, s) => Math.max(0, Math.min(9, Math.round(l.reduce((a, [, p]) => a + +p.fit[s], 0) / 8))));
  }
  /* How good he can get: c.pot, 93 to 99. Nobody sees the number, scouts only give a range that gets smaller as he grows (c.sc = where in the range it sits).
     It lifts his rating as he develops, so he only gets there if his skills do: FULL = the rating his numbers need for that. */
  const FULL = 92.5, rollPot = (lift = 0) => { const u = Math.random() + lift; return u < .2 ? 93 + rand(2) : u < .8 ? 95 + rand(3) : 98 + rand(2); };
  /* Scouts say how good somebody can get. n = name, m = what they cost a season (in millions, out of the salary cap), w = how wide their range is for a new man, after one year with you and after that,
     x = how often a report on a new man is simply wrong. After two years with you nobody is wrong about him any more. d.sc = who works for you now (0 to 3). Nobody on file = a dynasty from before scouts,
     and that works like a pro who costs nothing until the next summer. Same numbers as rtt.fd_books() in setup.sql. */
  const SCOUTS = [{ n: 'No scouts', m: 0, d: 'Every ceiling is a question mark' }, { n: 'Local scout', m: 2, w: [8, 6, 3], x: .3, d: 'A wide range, and 3 in 10 reports are wrong' }, { n: 'Pro scout', m: 5, w: [5, 3, 1], x: .08, d: 'A decent range, and only 1 in 12 reports is wrong' }, { n: 'Elite scout', m: 10, w: [2, 1, 0], x: 0, d: 'A tight range that\'s never wrong. Every summer he finds one young star who signs for 40% less' }];
  const SLEEP = .6;   // the part of his price your scout's sleeper signs for
  const range = (p, sc, w, lo, hi) => { const a = Math.max(lo, Math.min(hi - w, Math.round(p) - Math.round(sc * w))); return [a, a + w]; };
  const scoutMe = (c, age, by = 2) => { if (!c.pot || by === 0) return null; const w = (age < 22 ? 3 : age < 25 ? 2 : age < 27 ? 1 : 0) + [0, 2, 0, -1][by]; return range(c.pot, c.sc || 0, Math.max(0, w), 93, 99); };   // by = which scout is looking at your own player. They see him every day, so they're never wrong about him
  function talent(a, base, pot) { // his numbers and his rating with his talent on top
    const o = r1(Math.min(pot, base + (pot - FULL) * Math.max(0, Math.min(1, (base - 76) / (FULL - 76))) ** 1.15)), raw = q => -27.5 * Math.log((100 - q) / 64), m = (raw(o > 93 ? 93 + (o - 93) * .45 : o) / raw(base)) ** .9, top = { pts: 39, reb: 15.5, ast: 12.5, stl: 3.2, blk: 4.2 }; return [o, Object.fromEntries(Object.entries(top).map(([k, v]) => [k, r1(Math.min(v, a[k] * m))]))];
  }
  const FAMED = { MVP: 5, 'Finals MVP': 3, 'Defensive Player of the Year': 4, 'Scoring champ': 3, 'Rookie of the Year': 4, 'All-NBA First Team': 2, 'All-NBA Second Team': 1 };   // what awards do for his fame
  /* How he plays this season: c.hw, chosen every summer. m = what it does to his numbers. His rating stays the same, because what he gives up is worth about as much as what he gets.
     Points, rebounds and assists the way they are after that also count for the team: what the system asks for, who shoots too much, the awards. */
  const WAYS = [{ n: 'Balanced', d: 'Whatever the game gives him', m: {} }, { n: 'Shoot first', d: 'More points and threes, fewer assists and rebounds', m: { pts: 1.12, reb: .92, ast: .82, stl: .95 } }, { n: 'Run the offense', d: 'More assists, fewer points', m: { pts: .9, reb: .97, ast: 1.12 } },
    { n: 'Crash the boards', d: 'More rebounds, fewer points and assists', m: { pts: .92, reb: 1.12, ast: .95 } }, { n: 'Lock people up', d: 'More steals and blocks, fewer points', m: { pts: .87, ast: .94, stl: 1.3, blk: 1.25 } }];
  const MOST = { pts: 41, reb: 16.5, ast: 13.5, stl: 3.8, blk: 4.8 };
  function numbers(c, q) { // his averages the way he plays now. A guard who really works on his rebounding gets more of them than his height says, and so does a big man with his passing: that's what makes a triple-double possible
    const up = (v, lo) => Math.max(0, Math.min(1, (v - lo) / (99 - lo))), w = WAYS[c.hw || 0].m, more = c.arc?.length ? { reb: 1 + (c.at ? 0 : .18) * up(c.k[3], 70), ast: 1 + (c.arc[0] === 18 ? .11 : 0) * up(c.k[2], 70) } : {}; return Object.fromEntries(Object.entries(q).map(([k, v]) => [k, k in MOST ? Math.max(Math.min(v, 1), r1(Math.min(MOST[k], v * (more[k] || 1) * (w[k] || 1)))) : v]));
  }
  const madeThrees = (pts, far, sh, ins) => { const p3 = .26 + .17 * sh / 100, p2 = .44 + .14 * ins / 100, shots = pts / (3 * far * p3 + 2 * (1 - far) * p2 + .17); const n = shots * far * p3; return r1(n > 4 ? 4 + (n - 4) * .7 : n); };   // how many threes he makes a game, from his points and where he shoots from
  const makeMe = (c, color) => makeMan(c, ME, 'ME', 'Your own player', color || '#e8590c', color), makeRiv = c => makeMan(c, RIV, 'RV', 'Your rival', '#4b2a86');
  function makeMan(c, id, code, label, plain, color) { // puts him in the player list
    const a = ability(c), [sh, ins, , , de] = c.k, raw = .97 * a.pts + 1.17 * a.reb + 1.38 * a.ast + 3 * a.stl + 3 * a.blk, lim = (v, n) => Math.max(0, Math.min(n, Math.round(v))), big = c.at > 2, t3 = a.shoot ? .16 + (sh - 60) / 40 * .4 : .02, rim = (1 - t3) * (.22 + Math.max(0, ins - 40) / 60 * .4), dunk = ins < 55 ? 0 : (ins - 50) / 50 * (big ? .24 : .15), { z, sig } = habits(c, t3, rim, dunk);
    if (color) D.teams['nba:' + code] = [label, color, '#ffffff']; D.teams['nba:' + code] ||= [label, plain, '#ffffff'];
    const base = 100 - 64 * Math.exp(-raw / 27.5), [ovr, more] = c.pot ? talent(a, base, c.pot) : [r1(base), {}], q = { id, me: 1, no: c.no, person: ME - id - 1, combo: { i: -1, mode: 'nba', team: code, era: '2020', name: id === ME ? 'Made by you' : label, short: 'Rookies', ids: [id], coach: 0, sys: 0, real: 0, best: 0 }, mode: 'nba', team: code, era: '2020', name: c.n, mask: MENPOS[c.at], ...(n => ({ ...n, t3: madeThrees(n.pts, z[0], sh, ins) }))(numbers(c, { ...a, ...more })), est: false, star: false, season: 2026, ht: c.ht, tall: c.ht, ovr,
      ...(sig ? { sig } : {}), ...(c.nk ? { nk: c.nk } : {}), ...(c.cl != null ? { cl: c.cl } : {}), tend: [lim(z[0] / .72 * 24, 23), lim(z[1] / .84 * 24, 23), lim(z[2] / .45 * 9, 8), lim(z[3] / .72 * 24, 23), lim(ins / 18, 5) * 6 + lim((sh - 25) / 13, 5), (sh > 75 ? 1 : 2) * 12 + ((c.arc?.length ? c.k[2] > 66 : c.kind === 2) ? 0 : 1) * 4 + 1], dfn: lim((de - 14) / 9, 9), ...(b => ({ bod: b, dur: bodyLv(b), worn: 10 * 4 ** ((50 - b) / 50) }))(bodyOf(c)), ...(c.arc?.length ? movesOf(c, tallFor(c)) : {}) };
    q.fit = likeHim(q); Object.defineProperty(P, id, { value: q, enumerable: false, configurable: true, writable: true }); seenLook.clear(); window.Calls?.forget?.(id); return q;   // not enumerable, so lists of all players leave him out
  }
  const WON = [0, 0, .4, .9, 1.6], train = (k, f, age, q, c) => { const [G, C] = learning(c); return k.map((v, i) => { const room = Math.max(0, 1 - (v / 114) ** 3), y = age < 22 ? 1.2 : age < 25 ? 1 : age < 28 ? .85 : age < 32 ? .6 : .4, old = Math.max(0, Math.min(9, age - 31)) * WEAR[i] * (f === BODY ? .8 : 1); return Math.max(20, Math.min(99, Math.round(Math.min(Math.max(v, C[i]), v + ((i === f ? 12 : 2.5) * y + q.l[i] * 1.3 + (WON[q.r] || 0)) * room * G[i]) - old))); }); };   // one summer of work on skill f (BODY = on his body: nothing else gets the extra work, but it slows his decline a bit). q.l = his luck this summer, q.r = how far the team went: deep runs make him better. From 32 on his body slows down, faster every year until he's 40
  /* Your rival (d.riv): drafted right after you, as old as you, and just as talented. He's always on the same rival GM's team (g), he trains whatever makes him better, and he retires between 37 and 40 too, or a bit later if he's still that good.
     vs = [your wins, his wins] in the season, du = duels the same way (one game a season comes down to who scores more), po = playoff series the same way, t = his titles, out = the season he stopped after. */
  const RIVALS = ['Zeke Marlowe', 'Kofi Duval', 'Tariq Vance', 'Dez Holloway', 'Malik Stormont', 'Remy Castellane', 'Jaxon Okoro', 'Theo Blackwood', 'Cassius Rowe', 'Idris Fontaine', 'Marlon Ashby', 'Nico Valdane'];
  function newRival(me, age = 19) {
    const at = pickOne([0, 1, 2, 3, 4].filter(x => x !== me.at)), a0 = at * 4 + rand(4), kind = ARCH[a0].m[0], n = pickOne(RIVALS.filter(x => !x.includes(me.n))); let c = { n, no: pickOne([1, 3, 5, 9, 11, 13, 21, 24, 35, 44].filter(x => x !== me.no)), at, kind, arc: [a0], ht: Math.round((MENHT[at][0] + MENHT[at][1]) / 2), k: [...ARCH[a0].k], pot: 94 + rand(6), sc: Math.random(), g: 'bot' + rand(DYN.bots), log: [], vs: [0, 0], po: [0, 0], t: 0, stop: 37 + rand(4) };
    for (let a = 20; a <= age; a++) c = { ...c, k: workHard(c, a, rand(4)) }; return c;
  }
  function workHard(c, a, r) { // the summer of a man nobody has to tell what to do
    const q = { r, l: SKILLS.map(() => bell() + .3) }; let top = null; for (let f = 0; f < 5; f++) { const k = train(c.k, f, a, q, c), v = makeRiv({ ...c, k }).ovr + (f === mainSkill(c) ? .4 : 0); if (!top || v > top[0]) top = [v, k]; } makeRiv({ ...c, k: top[1] }); return top[1];
  }
  function rivalGrows(c) { // he adds archetypes at the same ratings as your own player
    let r = legendNow(c); if (!r.arc) r = { ...r, arc: [oldArc(r.kind, r.at)] }; while (r.arc.length < arcSlots(r)) { const l = arcPool(r), own = l.filter(a => a >> 2 === r.at); r = addArc(r, pickOne(own.length && Math.random() < .7 ? own : l)); } return legendNow(r);
  }
  const WEAR = [.55, .95, .5, .9, 1];   // how much of every skill goes each year after 31, for every year he's past it. Touch lasts longer than legs
  const SIXLUCK = 4;   // how picky a rival GM is about his sixth man: the higher, the less
  const DYN = { years: 10, cap: 165, six: 15, min: 3, trust: 2, top: 4, bots: 3, may: 37, late: 40, good: 85, old: 43 };   // may = from this age your own player can retire, late = from this age he only goes on if he played the season at least this good, old = his last season whatever he's rated
  const capOf = x => DYN.cap + (benchOn(x) ? DYN.six : 0);   // with a sixth man there's one more salary to pay
  const lastYear = (a, o) => a >= DYN.old || a >= DYN.late && Math.round(o) < DYN.good, yearsOf = d => d.me ? DYN.old - 18 : DYN.years;   // with your own player it lasts his whole career
  const market = o => Math.round(Math.max(DYN.min, Math.min(55, 3 + 49 * Math.max(0, (o - 74) / 22) ** 1.7)));   // what a man with this rating costs a season
  /* Everybody else has a ceiling too (m.p). The younger he is, the more room he has, but most of them don't get far and only a few become stars. He gets closer to it every summer until 28.
     Scouts give a range before you sign him, and the longer he's with you, the smaller it gets. */
  const ROOM = a => Math.max(0, 29 - a) * .62, ceil = (now, a, u) => r1(Math.min(99, now + ROOM(a) * -Math.log(1 - .93 * u) * 1.05)), CLOSER = a => a < 23 ? .3 : a < 26 ? .34 : .42;
  const GROW = [[31, -.6, 1.5], [34, -2, 1.8], [99, -3.5, 2]];   // from 29 on, up to this age: how much he usually changes in a summer, and how much that varies
  const bell = () => (Math.random() + Math.random() + Math.random() - 1.5) * 2;
  function termsOf(d, id, y = d.y) { // his age and what he'd sign for. The same all year, so it's what you see before you pick him
    const k = d.z + '.' + y + '.' + id, a = 20 + Math.floor(15 * mix(k + 'a') ** 1.15), v = .85 + .3 * mix(k + 'm'), q = mix(k + 'c'); return { a, c: a > 32 ? 1 + (q > .5) : q < .15 ? 1 : q < .45 ? 2 : q < .75 ? 3 : 4, p: ceil(P[id].ovr, a, mix(k + 'p')), m: Math.max(DYN.min, Math.round(market(P[id].ovr) * (y === 1 ? .6 : v))) };
  }
  /* The games behind his averages: his best night of the season in every stat, and how many triple-doubles he had. x = a line of his log. { hi: [points, threes, rebounds, assists, steals, blocks], td } */
  const BOX = ['pts', 't3', 'reb', 'ast', 'stl', 'blk'], some = m => { let n = 0, p = Math.exp(-m), s = p; const u = Math.random(); while (u > s && n < 60) { p *= m / ++n; s += p; } return n; };   // some = a count that is m on average
  const spread = v => 2.6 + .19 * v;
  function season82(x) {
    const hi = [0, 0, 0, 0, 0, 0]; let td = 0; for (let g = x.g ?? 82; g > 0; g--) {
      const m = 1 + .1 * bell(), n = BOX.map(k => k === 'pts' ? 0 : k === 't3' ? Array.from({ length: Math.round((x.t3 || 0) / .42 * (1 + .14 * bell()) + Math.random() - .5) }).filter(() => Math.random() < .42).length : some((x[k] || 0) * m)); n[0] = Math.max(3 * n[1], Math.round(x.pts * m + spread(x.pts) * (bell() + (Math.random() < .03 ? 1.4 * Math.random() : 0))), 0); n.forEach((v, i) => hi[i] = Math.max(hi[i], v)); if ([0, 2, 3, 4, 5].filter(i => n[i] > 9).length > 2) td++;
    } return { hi, td };
  }
  function catchUp(c) { // seasons from before threes, steals and blocks were counted get an estimate, from what he does now and how good he was then. c = your own player, who's in the player list already
    const q = P[ME]; if (!c.log?.some(x => !x.hi)) return c; return { ...c, log: c.log.map(x => { if (x.hi) return x; if (x.stl != null) return { ...x, ...season82(x) }; const z = Math.max(.4, Math.min(1.15, (x.o - 58) / Math.max(12, q.ovr - 58))); const y = { ...x, t3: r1(q.t3 * z * Math.min(1.2, x.pts / Math.max(5, q.pts * z))), stl: r1(q.stl * z), blk: r1(q.blk * z) }; return { ...y, ...season82(y) }; }) };
  }
  const STARS = 24, bounce = i => { const big = P[i].mask & 24 && !(P[i].mask & 7), v = (tendLv(2, i) * 23 + .5) / (big ? 9 : 4.5); return Math.max(0, Math.min(1, v)); };   // how good a dunker he is, 0 to 1, from how often he dunked for his size
  /* Big nights: once or twice a season a normal game stops with five minutes left, because your own player is after something: 60 points, 10 threes, 20 rebounds, a triple-double. You watch the end
     live (js/live.js), and halfway through you decide what matters more, his night or the game. The game was drawn with the rest of the season, and the two decisions can still turn it around.
     s.nt = { n: the day (from 0), d1: where this part of the season ends, ms: how long the days after it take, rest: their results, to: what comes after (half or po), at, j: the other team, w: 1 if you win as it was drawn,
     k: what he's after, box: what he has with five minutes left, goal: { stat: how many }, trip: it's a triple-double, best: it would be a career high, st: ask, live or end, lv: like in the playoffs, acts: what you did, r: how it ended }.
     d.nts = the ones from this season. WANT = what every archetype goes after */
  const NIGHT = .8, WANT = [{ ast: 3, td: 1, pts: .6 }, { t3: 3, pts: 1.5 }, { pts: 3, ast: .4 }, { stl: 3, ast: .8, td: .5 }, { t3: 3, pts: 2 }, { pts: 3, stl: .4 }, { pts: 3.5 }, { stl: 2.5, pts: .8, reb: .4 }, { td: 3, ast: 1.6, reb: 1 }, { pts: 2.4, reb: 1, blk: .6 },
    { t3: 2, stl: 1.6 }, { td: 3, pts: 1, reb: .8 }, { t3: 2, reb: 1.4, pts: 1 }, { reb: 2, pts: 2 }, { reb: 1.6, blk: 1.6, pts: 1 }, { reb: 4 }, { pts: 3, reb: 1.5 }, { blk: 4, reb: 1 }, { ast: 2.4, td: 2.4, reb: .6 }, { blk: 2, t3: 1.4, pts: 1.4 }];
  const LEAST = { pts: 0, t3: 1.4, reb: 5, ast: 5, stl: 1.3, blk: 1.4 }, FLOOR = { pts: 30, t3: 7, reb: 12, ast: 13, stl: 5, blk: 5 }, SHORT = { pts: [6, 9], t3: [1, 2], reb: [3, 4], ast: [2, 4], stl: [1, 3], blk: [2, 3] };   // what he has to average for it, the least that's worth stopping for, and how much is missing with five minutes left
  /* Injuries in a dynasty. In the season about 3 teams in 10 lose a starter for a while: lg.inj = [{ id, n: the first game he misses (0 = game 1), g: how many, k: what it is (ILLS), f: 1 if he plays anyway, but worse, b: 1 if it's the second time }].
     Everybody is back before the playoffs. The sixth man starts for him. When it's your own player you can bring him back early: PAIN off his rating until it's healed, and if it goes again (EARLY), he's out even longer and SCAR worse until the season is over */
  /* Your own player's contract: d.me.ct = the last season on it. When it's up (s.sum.free), he signs for another YEARS with you, or you both leave: s.sum.free = { of: the teams that want him, r: stay or go }.
     An offer is { n, c: name and color, k: what kind of team, men: [[id, terms]], t: how patient the owner is }. If you go, your men stay behind, one of the rival GMs takes over your old team with them (d.ex), and titles with two teams count extra in the end. d.tm = how many times you moved */
  const YEARS = 4, LATEYEARS = 2;
  const SICK = .3, SICKEST = .62, HEAL = [1.35, 1.15, 1, .9, .8], GONE = 17, PAIN = 4, SCAR = 2, EARLY = .35, ILLS = [['a sprained ankle', 5, 9], ['a sore knee', 5, 10], ['a bad back', 6, 13], ['a sprained wrist', 6, 11], ['a strained calf', 7, 13], ['a pulled hamstring', 8, 15], ['a broken finger', 10, 17]];
  const byOdds = l => { let t = Math.random() * l.reduce((a, x) => a + x[1], 0); return (l.find(x => (t -= x[1]) < 0) || l[0])[0]; };
  class DynastyRoom extends LocalRoom {
    constructor(me, settings, man) { super(me, { ...settings, mode: 'nba', timer: 0, eras: [], league: true, coach: true, tank: false, cup: false, dupes: false, ban: false, steal: false, luck: 'real', respins: 1, stats: true, bench: true }, DYN.bots); this.man = man; }   // man = your own player, if you bring him
    async start() { if (!this.s.dyn) { this.s.dyn = { z: rand(1e6), y: 1, men: {}, trust: DYN.trust, hist: [], sc: SCOUTS[this.sc0] ? this.sc0 : 2, ...(this.man ? { me: { ...this.man, k: startSkills(this.man), pot: rollPot(this.man.dad?.lift), sc: Math.random(), log: [], ct: YEARS } } : {}) }; if (this.man) { makeMe(this.s.dyn.me); makeRiv(this.s.dyn.riv = newRival(this.man)); } } return super.start(); }
    round(n) { // your own player is your first pick
      super.round(n); const s = this.s, d = s.dyn, p = this.p(this.me); if (n > 1 || d.y > 1 || !d.me || have(p)) return; const o = d.riv && this.p(d.riv.g); if (o) { o.roster = { [SLOTS[d.riv.at]]: RIV }; o.picks = [{ id: RIV, r: 1 }]; this.log('pick', o.id, RIV); } const x = SLOTS[d.me.at]; p.roster = { [x]: ME }; p.picks = [{ id: ME, r: 1 }]; s.dyn = { ...d, men: { [ME]: { a: 19, c: 9, m: DYN.min, t: 0, d: 0 } } }; this.log('pick', this.me, ME);
    }
    grown(f = this.s.sum.me.f) { const d = this.s.dyn, q = this.s.sum.me; return train(d.me.k, f, d.men[ME].a, q, d.me); }   // his skills after a summer of work on f
    async learn(a) { // one more archetype, or the first one for careers from before them
      const s = this.s, d = s.dyn; if (s.phase !== 'summer' || !d.me || !arcPool(d.me).includes(a) || (d.me.arc?.length || 0) >= arcSlots(d.me)) return; const leg = d.me.leg; s.dyn = { ...d, me: addArc(d.me, a) }; if (s.dyn.me.leg && !leg) s.sum = { ...s.sum, leg: 1 }; this.workOut(); this.emit();
    }
    async named(nk, cl) { // what the commentator calls him, and what he shouts
      const s = this.s, d = s.dyn; if (!d?.me) return; const { nk: _, cl: __, ...me } = d.me; s.dyn = { ...d, me: { ...me, ...(nk ? { nk } : {}), ...(cl != null ? { cl } : {}) } }; if (s.phase === 'summer' && s.sum.me) this.workOut(); else makeMe(s.dyn.me); this.emit();
    }
    async way(k) { const s = this.s, d = s.dyn; if (s.phase !== 'summer' || !s.sum.me || !WAYS[k]) return; s.dyn = { ...d, me: { ...d.me, hw: k } }; this.workOut(); this.emit(); }   // how he plays next season
    async work(f) { const s = this.s; if (s.phase !== 'summer' || !s.sum.me || !SKILLS[f] && !(f === BODY && injOn(s.settings))) return; s.sum = { ...s.sum, me: { ...s.sum.me, f } }; this.workOut(); this.emit(); }
    after() { const c = { ...this.s.dyn.me, k: this.grown() }; return this.s.sum.me.f === BODY ? bodyPlus(c, bodyUp(bodyOf(c))) : c; }   // him after this summer
    workOut() { const s = this.s, d = s.dyn, q = makeMe(this.after()); s.sum.was = { ...s.sum.was, [ME]: r1(q.ovr - s.sum.me.o) }; d.men = { ...d.men, [ME]: { ...d.men[ME], m: Math.max(DYN.min, Math.round(market(q.ovr) * .5)) } }; }   // he plays for his own team, so he costs half of what he's worth
    terms(id, y = this.s.dyn.y) { const d = this.s.dyn, t = termsOf(d, id, y), k = this.frail(id); return y === d.y && id && (id === d.slp || id === d.slpd) ? { ...t, c: Math.max(3, t.c), m: Math.max(DYN.min, Math.round(t.m * k * SLEEP)) } : k < 1 ? { ...t, m: Math.max(DYN.min, Math.round(t.m * k)) } : t; }   // nobody else has heard of your scout's sleeper, so he signs for less
    frail(id) { return injOn(this.s.settings) && id < ME ? [.85, .93][durable(id)] ?? 1 : 1; }   // nobody pays a man full price when he might not be there
    scouts(id, m = this.s.dyn.men[id]) { // [low, high]: how good they think he can get, or null once he's 27
      m ||= { ...this.terms(id), t: 0, d: 0 }; const d = this.s.dyn, S = SCOUTS[d.sc ?? 2]; if (id === ME || m.a > 26 || m.p == null || !S.w) return null; const now = Math.round(P[id].ovr + m.d), k = d.z + '.s' + (d.who || '') + id;   // who = in a dynasty with friends everybody's scouts have their own opinion
      const off = d.sc != null && m.t < 2 && mix(k + 'x') < S.x ? (mix(k + 'y') < .65 ? 1 : -1) * (3 + 4 * mix(k + 'v')) : 0, p = Math.max(now, Math.min(99, m.p + off)); const w = S.w[Math.min(2, m.t)]; return range(p, mix(k), w, Math.min(now, Math.min(94, 99 - w)), 99);
    }
    blind(id, m) { m ||= this.terms(id); return this.s.dyn.sc === 0 && id !== ME && m.a < 27; }   // he could still get better, but nobody has looked at him
    get canScout() { const s = this.s; return ['system', 'coach', 'staff'].includes(s.phase) && s.dyn.y === 1 || s.phase === 'summer'; }
    async eyes(k) { // hire scouts: before the first draft, and every summer for the season after it
      const s = this.s; if (!this.canScout || !SCOUTS[k]) return; if (s.phase === 'summer') s.sum = { ...s.sum, sc: k }; else s.dyn = { ...s.dyn, sc: k }; this.emit();
    }
    eyesFee() { const d = this.s.dyn, k = this.s.sum?.sc ?? d.sc ?? 2; return { k, m: SCOUTS[k].m, off: d.y === 1 && d.sc != null && k !== d.sc ? Math.round(SCOUTS[d.sc].m / 2) : 0 }; }   // off = the scouts from the first draft are paid from the first summer on. Letting them go before that costs half, the same as releasing a man
    /* The elite scout's man for this summer (d.slp): young, good already, going to be a star, and he fits your system. You can go straight to his team instead of spinning */
    findSleeper() {
      const p = this.p(this.me), taken = new Set(this.s.players.flatMap(q => this.squad_(q)).filter(i => P[i]).map(i => P[i].person)), b = this.budget(), l = Object.values(P).filter(q => q.mode === 'nba' && q.ovr >= 86 && q.ovr < 93 && +q.fit[p.sys] > 6 && !taken.has(q.person) && place(p, q.id, benchOn(this.s.settings))).filter(q => { const t = this.terms(q.id); return t.a < 26 && t.p >= 94 && t.m * SLEEP <= b; }); return l.length ? pickOne(l).id : null;
    }
    check(p, lineup, id) { const out = super.check(p, lineup, id); if (out === ME || out === RIV) throw Error(`${P[out].name} doesn't come off the bench`); return out; }
    async sleeper() {
      const s = this.s, p = this.need(this.me), q = P[s.dyn.slp]; if (!q || s.phase !== 'draft') return; s.dyn = { ...s.dyn, slp: null, slpd: q.id }; if (!this.open(this.me, comboOf('nba', q.team, q.era)).includes(q.id)) { s.dyn.slpd = null; this.emit(); throw Error('You can\'t sign him any more'); } p.spin = { t: q.team, e: q.era, n: (p.spin?.n || 0) + 1, k: 'both' }; this.emit();
    }
    now_(id) { return r1(P[id].ovr + (this.s.dyn.men[id]?.d || 0)); }   // his rating today
    sign(id) { this.s.dyn.men = { ...this.s.dyn.men, [id]: { ...this.terms(id), t: 0, d: 0 } }; }
    budget() { const p = this.p(this.me), n = roundsIn(this.s.settings) - have(p), d = this.s.dyn; return this.s.dyn.y === 1 ? 999 : this.cap - (d.dead || 0) - (d.sc == null ? 0 : SCOUTS[d.sc].m) - this.squad_(p).reduce((a, i) => a + (d.men[i]?.m || 0), 0) - DYN.min * Math.max(0, n - 1); }
    get cap() { return capOf(this.s.settings); }
    squad_(p = this.p(this.me)) { return [...Object.values(p.roster), ...(p.six ? [p.six] : [])]; }   // the five and the sixth man   // the most you can offer one man and still fill the other spots
    open(uid, c) { const l = super.open(uid, c); if (uid !== this.me || this.s.dyn.y === 1) return l; const b = this.budget(); return l.filter(i => this.terms(i).m <= b); }
    async pick(id, lineup, uid = this.me, auto) {
      if (uid === this.me && this.terms(id).m > this.budget()) throw Error('You can\'t afford him'); if (uid === this.me) { const old = this.s.dyn.men; this.sign(id); try { return await super.pick(id, lineup, uid, auto); } catch (e) { this.s.dyn.men = old; throw e; } } return super.pick(id, lineup, uid, auto);
    }
    rookies() { // who's in his first season: you and your rival at the start of your career, and every year the 20-year-olds who aren't stars yet
      const d = this.s.dyn, lg = this.s.results.lg, one = d.y === 1, top = one && d.me ? P[ME].ovr + 3 : 88; return [...lg.pl, ...lg.ai].flatMap(t => Object.values(t.roster)).filter(id => id === ME || id === RIV ? one : (d.men[id] || this.terms(id)).a === 20 && P[id].ovr <= top);
    }
    honor() { // the awards for you and your rival, kept with their seasons. Winning them makes him famous
      const s = this.s, d = s.dyn, X = window.Extra, lg = s.results.lg; if (!X?.yearFor) return; const rk = this.rookies(), put = (log, id) => { const { aw, rc } = X.yearFor(lg, id, rk); return [...log.slice(0, -1), { ...log.at(-1), aw, rc: rc.map(([a, k, w]) => [a, k, w === RIV ? 1 : 0, P[w].name]) }]; };
      d.me = { ...d.me, log: put(d.me.log, ME) }; if (d.riv?.log.at(-1)?.y === d.y) d.riv = { ...d.riv, log: put(d.riv.log, RIV) }; const f = d.me.log.at(-1).aw.reduce((a, x) => a + (FAMED[x] || 0), 0); if (f) this.fans(Math.min(8, f));
    }
    bot(p, now) { const pl = this.plans[p.id] ||= { at: now + 500 }; pl.at = Math.min(pl.at, now + 700); super.bot(p, now); }   // the rivals draft fast: nobody should wait on them in a long game
    endLeague(at) { // the owner has his say
      super.endLeague(at); const s = this.s, d = s.dyn = { ...s.dyn }, x = s.results.rows.find(x => x.id === this.me), lg = s.results.lg, opp = [...lg.po].reverse().find(m => m.a === 0 || m.b === 0); const got = x.r === 4 ? 2 : x.r === 3 ? 1 : x.r === 2 ? (d.trust < DYN.trust ? 1 : 0) : x.r === 1 ? 0 : x.w < 30 ? -2 : -1;
      d.trust = Math.max(d.y > 1 ? 0 : 1, Math.min(DYN.top, d.trust + got));   // nobody gets fired after one season
      d.hist = [...d.hist, { ...(d.tm ? { tm: d.tm, tn: this.p(this.me).tn } : {}), y: d.y, w: x.w, l: x.l, r: x.r, s: lg.s[0], got, five: Object.values(lg.pl[0].roster), ...(opp && x.r < 4 ? { by: opp.a === 0 ? opp.b : opp.a } : {}) }]; if (d.me) d.me = { ...d.me, log: [...d.me.log, { y: d.y, ...(y => ({ ...y, ...this.withNights(season82(y)) }))(this.yearOf(ME, lg.pl[0], d.men[ME].a)), ...(d.aw?.y === d.y ? (({ y, ra, ...x }) => x)(d.aw) : {}) }] }; const rv = d.riv, g = rv && !rv.out ? lg.pl.findIndex(p => p.id === rv.g) : -1; if (g > 0) { const v = table(lg.days).vs, m = lg.po.find(m => m.a === 0 && m.b === g || m.a === g && m.b === 0), w = m ? won(m) === 0 : null; d.riv = { ...rv, log: [...rv.log, { y: d.y, w: v[0][g], l: v[g][0], ...(m ? { po: +w } : {}), ...(won(lg.po[6]) === g ? { t: 1 } : {}), ...(d.aw?.y === d.y && d.aw.ra ? { as: 1 } : {}), ...this.yearOf(RIV, lg.pl[g], d.men[ME].a) }], vs: [rv.vs[0] + v[0][g], rv.vs[1] + v[g][0]], po: m ? [rv.po[0] + w, rv.po[1] + !w] : rv.po, t: rv.t + (won(lg.po[6]) === g) }; }
      if (d.me) this.honor(); if (d.me) this.keepBest(); if (d.me && Career.seasons?.(s.dyn.me.log).some(x => x.now && x.place === 1 && x.was !== 1)) this.fans(5);   // the best season since 1980 makes the front pages
      const D_ = s.dyn, h = D_.hist.at(-1); if (h.by != null) { const t = inLg(lg, h.by); h.by = t.name || `the ${eraLabel(t.e)} ${comboOf('nba', t.t, t.e).short}`; } if (d.me) { if (lastYear(d.men[ME].a, P[ME].ovr)) D_.over = 'old'; else if (d.bye === d.y) D_.over = 'bye'; else if (!d.trust) { D_.sack = 1; h.sack = 1; } } else if (!d.trust || d.y >= DYN.years) D_.over = d.trust ? 'done' : 'fired';   // D_: an award makes him more famous, and that makes a new s.dyn
    }
    get mayQuit() { const d = this.s.dyn; return this.s.phase === 'done' && !!d.me && !d.over && d.men[ME].a + 1 >= DYN.may; }
    async retire() { if (this.mayQuit) { this.s.dyn = { ...this.s.dyn, over: 'quit' }; this.emit(); } }
    keepBest() { // his best team, for later: d.best = { s: its rating (a title counts for more), y, w, l, r, ro, dy, sys, co, k: his skills that year, o: his rating }
      const s = this.s, d = s.dyn, lg = s.results.lg, t = lg.pl[0], h = d.hist.at(-1), v = lg.s[0] + (h.r === 4 ? 4 : 0) + P[ME].ovr * .15; if (d.best && d.best.s >= v) return; d.best = { s: r1(v), y: d.y, w: h.w, l: h.l, r: h.r, ro: t.roster, dy: t.dy || {}, sys: t.sys, co: t.coach, k: d.me.k, o: P[ME].ovr };
    }
    withNights({ hi, td }) { const l = (this.s.dyn.nts || []).filter(x => x.y === this.s.dyn.y); return { hi: hi.map((v, i) => Math.max(v, ...l.map(x => x.line[BOX[i]] || 0))), td: td + l.filter(x => x.td).length }; }   // the big nights you watched count too
    yearOf(id, t, a) { // his season in numbers, on average: five scorers share the ball, the same way as in the awards, and older men miss more games
      const q = P[id], x = this.lineOf(id, t), hurt = t.dy?.[id] < -2 && id === ME ? 9 : 0, ill = (this.s.results.lg.inj || []).filter(x => x.id === id && !x.f), out = ill.reduce((n, x) => n + x.g, 0), rest = hurt + Math.floor(11 * Math.random() ** 1.4) + (a > 35 ? 10 : a > 32 ? 5 : 0); return { o: r1(q.ovr + (hurt ? t.dy[id] : 0)), ...Object.fromEntries(Object.entries(x).map(([k, v]) => [k, r1(v)])), g: 82 - (out ? Math.max(out, Math.min(GONE, rest)) : rest), ...(out ? { out, ill: ill[0].k } : {}) };
    }
    toll() { // what this season's injuries took off his body
      const lg = this.s.results?.lg, l = (lg?.inj || []).filter(x => x.id === ME); return l.reduce((a, x) => a + (x.f ? FRAIL.early : x.b ? FRAIL.again : FRAIL.hurt), 0) + Object.values(lg?.ph || {}).filter(q => q === TOUGH).length * FRAIL.tough;
    }
    async summer(team) { // everybody gets a year older. team = {n, c}: who signs you if you were fired
      const s = this.s, d = s.dyn = { ...s.dyn }, p = this.p(this.me); if (s.phase !== 'done' || d.over) return; if (d.me) { if (!d.me.ct) d.me = { ...d.me, ct: Math.ceil(d.y / YEARS) * YEARS }; if (d.sack) { d.me = { ...d.me, ct: d.y + YEARS }; d.tm = (d.tm || 0) + 1; } } const was = {}, out = [], men = {}, sack = d.sack; let early, crown; if (!benchOn(s.settings)) s.settings = { ...s.settings, bench: true };   // dynasties from before the sixth man sign one this summer
      if (sack) { delete d.sack; d.trust = DYN.trust; p.roster = { [SLOTS.find(x => p.roster[x] === ME)]: ME }; p.six = null; d.men = { [ME]: d.men[ME] }; if (team) { p.tn = team.n; p.tc = team.c; } }
      for (const id of this.squad_(p)) {
        if (id === ME) { men[ME] = { ...d.men[ME], a: d.men[ME].a + 1, t: d.men[ME].t + 1 }; continue; }
        const m = { ...(d.men[id] || { ...this.terms(id), t: 0, d: 0 }) }, old = this.now_(id); m.p ??= ceil(old, m.a, mix(d.z + '.p' + id)); const [, mean, sd] = GROW.find(g => m.a <= g[0]), v = r1(Math.max(62, Math.min(m.p, m.a < 29 ? old + (m.p - old) * CLOSER(m.a) + .9 * bell() : old + mean + sd * bell()))); was[id] = r1(v - old); m.d = r1(v - P[id].ovr); m.a++; m.t++; m.c--; men[id] = m; m.l = (d.hist.at(-1)?.r || 0) < 2 ? (m.l || 0) + 1 : 0; if (m.a > 38 || m.a > 34 && Math.random() < .22) out.push(+id);   // m.l = seasons in a row without winning a playoff series
      }
      const worn = d.me && injOn(s.settings) ? this.toll() : 0; if (worn) d.me = bodyPlus(d.me, -worn);
      if (d.me && !d.me.pot) d.me = { ...d.me, pot: rollPot(), sc: Math.random() };   // careers from before potential
      if (d.me) { const h = d.hist.at(-1), was = d.me.leg, y = men[ME].a - 1; if (y < 25 && !d.me.up && d.me.pot < 99 && (h?.r === 4 || d.me.log.at(-1)?.aw?.includes('MVP'))) { d.me = { ...d.me, pot: d.me.pot + 1, up: d.y }; early = 1; } d.me = legendNow(d.me); if (d.me.leg && !was) crown = 1; }   // a title or an MVP before 25 lifts his ceiling by one, once
      if (d.me) { const a = men[ME].a, rv = d.riv; if (!rv) { if (a < 34) makeRiv(d.riv = newRival(d.me, a)); } else if (!rv.out) { const lg = s.results.lg, g = lg.pl.findIndex(p => p.id === rv.g), was_ = P[RIV].ovr; if (a > rv.stop && !(rv.stop === DYN.late && !lastYear(a - 1, P[RIV].ovr))) d.riv = { ...rv, out: d.y }; else { const r_ = rivalGrows(rv), k = workHard(r_, a, g < 0 ? 0 : reached(lg, g)); d.riv = { ...r_, k, ...(r_.arc.length > (rv.arc?.length || 1) ? { add: r_.arc.at(-1), ay: d.y } : {}), ...(r_.leg && !rv.leg ? { ly: d.y } : {}), up: r1(P[RIV].ovr - was_) }; } } }
      d.men = men; d.dead = 0; s.sum = { ch: Object.fromEntries(Object.keys(men).map(i => [i, men[i].c > 0 ? 'k' : 0])), was, out, co: null, moved: 0, ...(sack ? { sack: 1 } : men[ME] && d.me.ct <= d.y ? { free: {} } : {}), ...(men[ME] ? { ...(early ? { pot: 1 } : {}), ...(crown ? { leg: 1 } : {}), me: { f: (() => { const m = mainSkill(d.me), k = d.me.k, [G, C] = learning(d.me); return k[m] < 92 ? m : k.map((v, i) => [v > 95 || v >= C[i] ? -99 : G[i] * 60 - v / 3, i]).sort((a, b) => b[0] - a[0])[0][1]; })(), o: P[ME].ovr, r: d.hist.at(-1)?.r || 0, l: SKILLS.map(bell), ...(worn ? { hb: worn } : {}) } } : {}) }; s.phase = 'summer'; s.deadline = null; if (men[ME]) { if (d.st) d.st = { ...d.st, f: Math.round(d.st.f * .9), b: Math.round(50 + (d.st.b - 50) * .72), now: null }; const h = d.hist.at(-1), up = [0, 1, 3, 6, 12][h.r] + Math.max(0, (P[ME].ovr - 84) * .6); d.st = { f: 10, b: 50, seen: {}, ...d.st }; d.st.f = Math.min(100, Math.round(d.st.f + up * (100 - d.st.f) / 80)); d.st.b = Math.min(100, d.st.b + [-6, 0, 2, 4, 10][h.r]); this.workOut(); this.tell('sum'); } if (!sack) this.fedUp(); this.emit();
    }
    get term() { return this.s.dyn.men[ME].a > 33 ? LATEYEARS : YEARS; }
    async free(act, v) { // look = see who wants him (v = three names and colors), go = sign with number v.k (v.old = what your old team is called from now on), stay
      const s = this.s, u = s.sum, f = u?.free, d = s.dyn, p = this.p(this.me); if (s.phase !== 'summer' || !f || f.r) return; const st = { f: 10, b: 50, seen: {}, ...d.st };
      if (act === 'stay') { s.dyn = { ...d, me: { ...d.me, ct: d.y + this.term }, st: { ...st, b: Math.min(100, st.b + 8) } }; s.sum = { ...u, free: { ...f, r: 'stay', n: this.term } }; } else if (act === 'look' && !f.of) s.sum = { ...u, free: { of: this.suitors(v) } };
      else if (act === 'go' && f.of?.[v.k]) {
        const o = f.of[v.k], bot = s.players.filter(q => q !== p && q.id !== d.riv?.g).sort((a, b) => !!a.tn - !!b.tn)[0], ex = { y: d.y + 1, n: p.tn || v.old.n, q: bot.id, men: this.squad_(p).filter(i => i !== ME && !u.out.includes(i)).map(i => [i, d.men[i]?.d || 0]) }; Object.assign(bot, { tn: ex.n, tc: p.tn ? p.tc ?? v.old.c : v.old.c });
        let ro = { [SLOTS.find(x => p.roster[x] === ME)]: ME }; for (const [i] of o.men) ro = seat(ro, i) || ro; Object.assign(p, { tn: o.n, tc: o.c, roster: ro, six: null }); const men = { [ME]: d.men[ME], ...Object.fromEntries(o.men.map(([i, t]) => [i, { ...t, t: 0, d: 0 }])) };
        s.dyn = { ...d, men, dead: 0, trust: o.t, tm: (d.tm || 0) + 1, ex, me: { ...d.me, ct: d.y + this.term }, st: { ...st, b: 50, f: Math.max(0, Math.min(100, st.f + (o.k === 'home' ? 4 : -6))) } }; s.sum = { ...u, free: { ...f, r: 'go', k: v.k, ex: ex.n, by: bot.name }, out: [], ask: null, glad: null, ch: Object.fromEntries(Object.keys(men).map(i => [i, 'k'])), was: { ...Object.fromEntries(Object.keys(men).map(i => [i, 0])), [ME]: u.was[ME] } };
      } else return; this.emit();
    }
    suitors(names) { // three teams: one that wants to win now, one with two talents, and one that has wanted him since he was a kid
      const s = this.s, d = s.dyn, p = this.p(this.me), no = new Set(this.squad_(p).map(i => P[i].person)), at = { [SLOTS.find(x => p.roster[x] === ME)]: ME }, T = i => this.terms(i, d.y + 1), all = Object.values(P).filter(q => q.mode === 'nba' && q.id < ME && q.ovr > 79 && !no.has(q.person)).sort(() => Math.random() - .5);
      const two = (f, g) => { const a = all.find(q => !no.has(q.person) && f(q, T(q.id)) && seat(at, q.id)); if (!a) return []; no.add(a.person); const ro = seat(at, a.id), b = g && all.find(q => !no.has(q.person) && g(q, T(q.id)) && seat(ro, q.id)); if (b) no.add(b.person); return [a, b].filter(Boolean).map(q => [q.id, { ...T(q.id), c: Math.max(2, T(q.id).c) }]); }, cut = (l, x) => l.map(([i, t]) => [i, { ...t, m: Math.max(DYN.min, Math.round(t.m * x)) }]);
      return [{ k: 'win', t: 2, men: cut(two((q, t) => q.ovr > 93 && q.ovr < 97.5 && t.a > 25 && t.a < 32, (q, t) => q.ovr > 86 && q.ovr < 91 && t.m < 26), .9) }, { k: 'kids', t: 3, men: cut(two((q, t) => t.a < 23 && t.p > 94 && q.ovr > 83, (q, t) => t.a < 24 && t.p > 91 && q.ovr > 80), .9) }, { k: 'home', t: DYN.top, men: cut(two((q, t) => q.ovr > 88 && q.ovr < 92 && t.a < 31), .5) }].map((o, i) => ({ ...o, ...names[i] }));
    }
    /* A star who wants out: one of your best men, still under contract, who keeps losing (why = lose) or earns a lot less than he's worth (pay), or who asked last summer and didn't get his way (mad).
       You talk him round (p), pay him, trade him for one of three men, or say no. Saying no costs the locker room, and he plays worse until you win something.
       s.sum.ask = { id, why, p, m: what he'd earn, of: the men you can get, fail: talking didn't work, r: how it ended (talk, raise, trade or no), n: who came }, s.sum.glad = somebody who took it back */
    fedUp() {
      const s = this.s, d = s.dyn, h = d.hist.at(-1), b = d.st?.b ?? 50, w = b >= 70 ? .6 : b <= 35 ? 1.3 : 1, u = s.sum, l = Object.keys(d.men).map(Number).filter(i => i !== ME && i !== this.p(this.me).six && !u.out.includes(i)).sort((x, y) => this.now_(y) - this.now_(x));
      for (const id of l) if (d.men[id].mad && h.r > 2) { const { mad, ...m } = d.men[id]; d.men = { ...d.men, [id]: m }; u.glad = id; }
      for (const id of l.slice(0, 3)) {
        const m = d.men[id], o = this.now_(id), due = Math.round(market(o) * this.frail(id) * .95), why = !(m.c > 0) ? '' : m.mad ? Math.random() < .9 ? 'mad' : '' : o >= 86 && (m.l > 1 || h.r === 0) && Math.random() < .65 * w ? 'lose' : o >= 86 && due - m.m >= 8 && Math.random() < .55 * w ? 'pay' : ''; if (!why) continue;
        u.ask = { id, why, m: due, p: Math.round(100 * Math.max(.1, Math.min(.85, .38 + (b - 50) / 120 + (d.trust - 2) * .06 - (why === 'mad' ? .15 : 0)))) / 100, of: this.returns(id) }; return;
      }
    }
    returns(id) { // what you'd get for him: somebody for now, somebody for later and somebody cheap
      const s = this.s, d = s.dyn, p = this.p(this.me), o = this.now_(id), mine = new Set(this.squad_(p).map(i => P[i]?.person)), out = [], T = i => this.terms(i, d.y + 1), all = Object.values(P).filter(q => q.mode === 'nba' && q.id < ME && q.ovr > o - 8 && q.ovr <= o - .4 && !mine.has(q.person) && swapIn(p.roster, id, q.id));
      for (const f of [q => q.ovr > o - 4 && q.ovr < o - 1, q => T(q.id).a < 24 && T(q.id).p >= Math.min(97, o), q => q.ovr > o - 6 && T(q.id).m < d.men[id].m * .65]) { const l = all.filter(q => f(q) && !out.includes(q.id) && !out.some(i => P[i].person === q.person)); if (l.length) out.push(pickOne(l).id); } return out;
    }
    async answer(act, k) { // talk, raise, trade (k = the man you get) or no
      const s = this.s, d = s.dyn, u = s.sum, a = u?.ask; if (s.phase !== 'summer' || !a || a.r) return; const id = a.id, m = d.men[id]; let ask = { ...a };
      if (act === 'talk' && !a.fail) { if (Math.random() < a.p) ask.r = 'talk'; else ask.fail = 1; }
      else if (act === 'raise' && a.why === 'pay') { d.men = { ...d.men, [id]: { ...m, m: a.m } }; ask.r = 'raise'; }
      else if (act === 'trade' && a.of.includes(+k)) { const p = this.p(this.me), ro = swapIn(p.roster, id, +k, p.six); if (!ro) return; const { [id]: _, ...men } = d.men, { [id]: c_, ...ch } = u.ch, { [id]: w_, ...was } = u.was, t = this.terms(+k, d.y + 1); p.roster = ro; d.men = { ...men, [k]: { ...t, c: Math.max(2, t.c), t: 0, d: 0 } }; u.ch = { ...ch, [k]: 'k' }; u.was = { ...was, [k]: 0 }; ask = { ...ask, r: 'trade', n: +k }; }
      else if (act === 'no') { d.men = { ...d.men, [id]: { ...m, mad: 1 } }; if (d.st) d.st = { ...d.st, b: Math.max(0, d.st.b - 14) }; ask.r = 'no'; } else return;
      if (ask.r && ask.r !== 'no' && m.mad && ask.r !== 'trade') { const { mad, ...x } = d.men[id]; d.men = { ...d.men, [id]: x }; } s.sum = { ...u, ask }; s.dyn = { ...d }; this.emit();
    }
    /* And somebody else's star: at the trade deadline the best man of a losing team may want to leave. Other teams are calling too, so you get one try: the better the man you offer, and the better you're doing, the likelier it works.
       s.tr.so = { j: his team, y: him, l: [[x: one of your men, p]], r: { x, ok } } */
    wantOut() {
      const s = this.s, lg = s.results.lg, w = table(lg.days).w, held = new Set(Object.values(s.tr.of).flat().map(o => o.y)); if (this.hush || Math.random() > .5) return;
      const l = [...lg.pl, ...lg.ai].flatMap((t, j) => { if (!j || w[j] > 19) return []; const y = Object.values(t.roster).sort((a, b) => P[b].ovr - P[a].ovr)[0]; return y >= ME || P[y].ovr < 89 || held.has(y) ? [] : [[j, y]]; }); if (!l.length) return; const [j, y] = pickOne(l), me = lg.pl[0], his = inLg(lg, j), f = s.dyn.st?.f || 0;
      const men = Object.values(me.roster).filter(x => x !== ME && P[y].ovr > P[x].ovr && swapIn(me.roster, x, y, me.six) && swapIn(his.roster, y, x, his.six)).map(x => [x, Math.round(100 * Math.max(0, Math.min(.9, .92 - (P[y].ovr - P[x].ovr) * .11 + (w[0] - 21) * .012 + f * .001))) / 100]).filter(x => x[1] >= .1).sort((a, b) => b[1] - a[1]); if (men.length) s.tr = { ...s.tr, so: { j, y, l: men } };
    }
    async steal(x) {
      const s = this.s, o = s.tr?.so, q = o?.l.find(q => q[0] === +x); if (s.phase !== 'trade' || !q || o.r || s.tr.done[this.me]) return; const lg = s.results.lg = { ...s.results.lg }, n = { ...s.tr.n }, there = Object.values(inLg(lg, o.j).roster).includes(o.y) && Object.values(lg.pl[0].roster).includes(q[0]); if (!there) throw Error('That deal is gone');
      const ok = Math.random() < q[1] && this.swap(0, o.j, q[0], o.y); s.tr = { ...s.tr, n, so: { ...o, r: { x: q[0], ok: ok ? 1 : 0 } } }; this.emit();   // it doesn't use up a trade
    }
    emit() { if (this.hush) this.s = { ...this.s, v: this.s.v + 1 }; else super.emit(); }
    /* Fast forward: the rest of this season in one go. The assistants make every call, so it goes about as well as for somebody who clicks through it.
       In the summer it first fills the open spots and starts the next season. */
    async sim() {
      if (this.hush || this.s.phase === 'done') return; const me = this.me, bots = this.s.players.filter(p => p.bot).map(p => p.id); this.hush = true;
      try {
        if (this.s.phase === 'summer') await this.nextSeason();
        for (let k = 0; k < 600 && this.s.phase !== 'done'; k++) {
          const s = this.s, ph = s.phase; if (['system', 'coach', 'staff'].includes(ph)) { for (const id of [me, ...bots]) if (this.s.phase === ph) await this.autoPlan(this.p(id)); }
          else if (ph === 'draft') { const r = s.round; for (const id of [me, ...bots]) if (this.s.phase === 'draft' && this.s.round === r && have(this.p(id)) < r) id === me ? await this.scoutPick() : this.auto(id); }
          else if (ph === 'night') { if (s.nt.st !== 'end') await this.night('skip'); await this.night('next'); } else if (ph === 'moment') { for (const id of [me, ...bots]) await this.moment(id === me ? 0 : rand(2), id); }
          else if (ph === 'trade') { this.s.tr = { ...s.tr, ask: [] }; for (const id of [me, ...bots]) if (this.s.phase === 'trade') await this.trade('done', {}, id); }
          else if (ph === 'dunk') { s.dk = null; s.phase = 'star'; s.asw = { ...s.asw, st: 'dunk' }; } else if (ph === 'star') { if (s.asw.st === 'vote') s.asw = { ...s.asw, st: 'dunk' }; await this.star('next'); }
          else if (ph === 'three') { const th = s.th; if (!th.ok[me]) th.bot = { ...th.bot, [me]: botThree(.36 + .22 * touch(P[th.man[me]], false), th.secs, th.racks) }; this.threeOver(); }
          else if (ph === 'po') { if (s.po.st === 'live') await this.play('ok'); else if (s.po.st === 'brk') await this.play('dunk', null); else if (s.po.st) await this.play('shot', null); else if (this.guesses(me)) await this.guess(null); else { if (this.owes(me)) await this.move(null, true); if (this.s.phase === 'po' && !this.s.po.st && !this.waits()) this.playNext(); } }
        }
        const s = this.s, lg = s.results?.lg; if (lg) { const t = this.now() - 1; lg.fin = t; lg.rt = lg.rt.map(() => 0); if (lg.at2) lg.at2 = t; s.results = { ...s.results, simmed: 1 }; }
      } finally { this.hush = false; } this.emit();
    }
    async scoutPick() { // the assistants sign somebody: the best man they can afford who fits
      const me = this.me, p = () => this.p(me), sys = p().sys, val = i => this.now_(i) * 1 + .8 * +P[i].fit[sys] + Math.max(0, 26 - this.terms(i).a) * .3; if (!p().spin) await this.spin();
      for (let k = 0; k < 9; k++) { const c = comboOf('nba', p().spin.t, p().spin.e), l = this.open(me, c).sort((a, b) => val(b) - val(a)); if (!l.length) { await this.respin('free'); continue; } if (P[l[0]].ovr < 84 && (p().rt || p().re) && k < 2) { try { await this.respin(p().rt ? 'team' : 'era'); continue; } catch { } } return this.pick(l[0], place(p(), l[0], benchOn(this.s.settings)).l, me, true); }
      this.auto(me);
    }
    rivals(m, it) { // are you and your rival both on the floor tonight? Then the game can come down to the two of you, once a series
      const s = this.s, d = s.dyn, lg = s.results.lg; if (!d.me || !d.riv || d.riv.out || m.a && m.b || s.po.ride[this.me] || lg.rl?.some(b => b.a === m.a && b.b === m.b)) return false; const l = [m.a, m.b].map((i, q) => Object.values(stepIn(inLg(lg, i), it[6 + q]).roster)), q = m.a ? 1 : 0; return l[q].includes(ME) && l[1 - q].includes(RIV);
    }
    rivalShot(won_) { const d = this.s.dyn, x = d.riv.lp || [0, 0]; this.s.dyn = { ...d, riv: { ...d.riv, lp: [x[0] + won_, x[1] + !won_] } }; this.fans(won_ ? 4 : -2); }
    /* The fast break: once a series at most, your own player steals the ball and you finish it with the dunk contest's controls. The harder the dunk and the cleaner it is, the more it's worth,
       a layup is always good for a little, and a miss costs you. s.po.bk = { k: the series, n: the game }, lg.bk = all of them with what they were worth */
    playNext() {
      const s = this.s, lg = s.results.lg, k = lg.po.findIndex((m, j) => j >= FIRST[s.po.r] && !over(m) && (m.a === 0 || m.b === 0)), m = lg.po[k]; if (!this.hush && s.dyn.me && m && clutchOn(s.settings) && !s.po.brk && !s.po.ride[this.me] && !lg.bk?.some(b => b.k === k)) {
        const n = m.g.length, q = hurt(lg, 0, s.po.r, n) || Math.floor((s.po.mv[this.me] || 0) / 1000); if (Object.values(stepIn(inLg(lg, 0), q).roster).includes(ME) && Math.random() < Math.min(.95, (big(m) ? .6 : .3) * (P[ME].run || 1))) { s.po = { ...s.po, st: 'brk', bk: { k, n } }; s.deadline = null; return; }
      } super.playNext();
    }
    async play(act, v, uid = this.me) { // v = the dunk he did, or nothing for a layup
      const s = this.s; if (s.phase === 'night' && act === 'shot') return this.night('shot', v); if (s.po?.st !== 'brk') return super.play(act, v, uid); if (act !== 'dunk') return; const lg = s.results.lg, fl = P[ME].fly || 1, x = v ? v.m ? r1(100 * fl * (.1 + .1 * DUNKS[v.k].d + .16 * DUNKS[v.k].d * (.5 * v.b + .25 * (1 - Math.abs(v.a)) + .25 * (1 - Math.abs(v.c))) + .04)) / 100 : r1(-12 / fl) / 100 : .08;
      s.results = { ...s.results, lg: { ...lg, bk: [...(lg.bk || []), { ...s.po.bk, v: x, ...(v ? { d: v.k, m: v.m } : {}) }] } }; if (v?.m && s.dyn.st) s.dyn = { ...s.dyn, st: { ...s.dyn.st, f: Math.min(100, s.dyn.st.f + 1 + Math.round(4 * DUNKS[v.k].d)) } }; s.po = { ...s.po, st: undefined, bk: undefined, brk: 1 }; super.playNext(); this.emit();
    }
    /* All-Star weekend: every season, after the trade deadline. The STARS best men in the league are All-Stars, and fans count too: fame is worth up to 3.5 rating points in the votes.
       He's always welcome in the dunk contest, All-Star or not. Or he stays at home and rests, which is good for the team.
       The two men with the most votes are the captains. They pick their teams from everybody else who was voted in: first the other eight starters, one each, then the bench, where the second captain goes first.
       If he's a captain you do the picking. The better team wins more often (starFive()).
       s.asw = { v: the All-Stars, best first: [[id, team, votes]], me, riv: their places in the vote, st: vote, dunk (it's over), cap (the captains pick) or game, d: { t: both teams in the order they were picked, captains first, log: [[side, id]] }, dk: how the contest ended, man: who dunked for every GM, g: the game }
       d.aw = this season for his career: { y, as: an All-Star, ra: his rival was one, dc: won the dunk contest, am: MVP of the game } */
    contest(at) { const s = this.s, d = s.dyn; if (!d.me || d.aw?.y === d.y) return super.contest(at); this.vote(); s.tr = null; if (this.hush) { if (s.dyn.aw.as) { this.captains(); while (this.capPool().length) this.capPick(this.capBest()); this.allStarGame(); } this.s.asw = null; return super.contest(at); } s.phase = 'star'; s.deadline = null; s.po = null; }
    fans(n) { const d = this.s.dyn, st = { f: 10, b: 50, seen: {}, ...d.st }, f = Math.max(0, Math.min(100, Math.round(n > 0 ? st.f + n * Math.min(1, (100 - st.f) / 65) : st.f + n))); this.s.dyn = { ...d, st: { ...st, f } }; return f - st.f; }
    vote() {
      const s = this.s, d = s.dyn, lg = s.results.lg, all = [...lg.pl, ...lg.ai].flatMap((t, i) => Object.values(t.roster).map(id => { const o = P[id].ovr + (t.dy?.[id] || 0); return [id, i, o + bell() * .9 + (id === ME ? (d.st?.f || 10) * .035 : id === RIV ? Math.min(3, .5 + d.riv.t * .6 + Career.count(d.riv.log, 'MVP') * .6) : 0)]; })).sort((a, b) => b[2] - a[2]), top = all[0][2], at = id => { const k = all.findIndex(x => x[0] === id); return k < 0 ? null : k + 1; };
      const v = all.slice(0, STARS).map(([id, i, x]) => [id, i, Math.round(4100 * Math.exp((x - top) / 4.2) + Math.random() * 20) * 1000 + Math.floor(Math.random() * 1000)]).sort((a, b) => b[2] - a[2]), me = v.findIndex(x => x[0] === ME) + 1 || at(ME), riv = d.riv && !d.riv.out ? v.findIndex(x => x[0] === RIV) + 1 || at(RIV) : null;
      s.asw = { v, me, riv, st: 'vote' }; s.dyn = { ...d, aw: { y: d.y, ...(me <= STARS ? { as: 1 } : {}), ...(riv && riv <= STARS ? { ra: 1 } : {}) } }; s.asw.f = me <= STARS ? this.fans(4) : 0;
    }
    async star(act) { // dunk = he's in the contest, no = he only watches, rest = he stays at home, next = go on
      const s = this.s, a = s.asw; if (s.phase !== 'star') return; const over_ = () => { s.asw = null; super.contest(this.now()); };
      if (act === 'dunk' && a.st === 'vote') { // every GM sends somebody. For you and your rival's GM it's the two of you
        const lg = s.results.lg, man = {}; for (const p of s.players) { const t = lg.pl.find(q => q.id === p.id).roster, l = Object.values(t); man[p.id] = p.id === this.me ? ME : l.includes(RIV) ? RIV : l.sort((x, y) => bounce(y) - bounce(x))[0]; p.dsk = p.bot ? .3 + .62 * bounce(man[p.id]) : undefined; }
        s.phase = 'dunk'; s.dk = { z: rand(1e6), r: 0, n: 2, man, in: s.players.map(p => [Math.random(), p.id]).sort((x, y) => x[0] - y[0]).map(x => x[1]), k: 0, hist: [] }; this.dunkTurn();
      } else if (act === 'rest' && a.st === 'vote') { if (s.dyn.aw.as) this.fans(-3); this.feel(.5, 0); over_(); }
      else if (act === 'no' && a.st === 'vote' || act === 'next' && a.st === 'dunk') { if (s.dyn.aw.as) this.captains(); else over_(); }
      else if (a.st === 'cap' && act === 'auto') { while (this.capPool().length) this.capPick(this.capBest()); this.capDone(); } else if (a.st === 'cap' && act === 'next' && !this.capPool().length) { this.allStarGame(); s.asw = { ...s.asw, st: 'game' }; }
      else if (a.st === 'cap' && this.capMine && this.capPool().includes(+act)) { this.capPick(+act); this.capBots(); } else if (act === 'next' && a.st === 'game') over_(); else return; this.emit();
    }
    dunkEnd(R) { const s = this.s, k = R.order.indexOf(this.me), f = this.fans([9, 4, 1, 0][k] || 0); s.asw = { ...s.asw, st: 'dunk', dk: { ...R, man: s.asw.man }, f }; if (!k) s.dyn = { ...s.dyn, aw: { ...s.dyn.aw, dc: 1 } }; s.phase = 'star'; }
    dunkNext() { if (this.s.dk?.man) this.s.asw = { ...this.s.asw, man: this.s.dk.man }; super.dunkNext(); }
    starRate(id) { const a = this.s.asw, i = a.v.find(x => x[0] === id)[1], lg = this.s.results.lg; return P[id].ovr + ([...lg.pl, ...lg.ai][i].dy?.[id] || 0); }
    starFive(l) { const r = l.map(id => this.starRate(id)).sort((x, y) => y - x), av = q => q.reduce((x, y) => x + y, 0) / Math.max(1, q.length); return r1(r.length > 5 ? av(r.slice(0, 5)) * .65 + av(r.slice(5)) * .35 : av(r)); }   // how good an All-Star team is: the five best count the most
    captains() { const s = this.s, a = s.asw, l = a.v; s.asw = { ...a, st: 'cap', f: 0, d: { t: [[l[0][0]], [l[1][0]]], log: [], hate: Math.random() } }; this.capBots(); }
    get capSide() { const n = this.s.asw.d.log.length; return n < 8 ? n % 2 : (n + 1) % 2; }
    get capMine() { const a = this.s.asw; return a?.st === 'cap' && this.capPool().length > 0 && a.d.t[this.capSide][0] === ME; }
    capPool() { const a = this.s.asw, d = a.d, in_ = new Set(d.t.flat()), l = a.v.map(x => x[0]); return (d.log.length < 8 ? l.slice(2, 10) : l.slice(10)).filter(id => !in_.has(id)); }
    capPick(id) { const a = this.s.asw, d = a.d, k = this.capSide; this.s.asw = { ...a, d: { ...d, t: d.t.map((l, i) => i === k ? [...l, id] : l), log: [...d.log, [k, id]] } }; }
    capBest() { // who a captain takes: somebody good, a teammate if he can, and he has feelings about his rival
      const a = this.s.asw, d = a.d, c = d.t[this.capSide][0], team = a.v.find(x => x[0] === c)[1], v = ([id, i]) => this.starRate(id) + (i === team ? 2.5 : 0) + bell() * 1.3 + (c === RIV && id === ME || c === ME && id === RIV ? d.hate < .35 ? 6 : -9 : 0), in_ = this.capPool(); return a.v.filter(x => in_.includes(x[0])).map(x => [v(x), x[0]]).sort((x, y) => y[0] - x[0])[0][1];
    }
    capBots() { while (this.capPool().length && !this.capMine) this.capPick(this.capBest()); if (!this.capPool().length) this.capDone(); }
    capDone() { // everybody has a team. Going first is good for his name, going last isn't, and he remembers it in the game
      const a = this.s.asw, d = a.d, k = d.log.findIndex(x => x[1] === ME), c = k < 0, last = k === 7 || k === 21, x = c ? d.log.some(([i, id]) => id === RIV && d.t[i][0] === ME) ? 2 : 0 : k ? last ? -1 : 0 : 3; this.s.asw = { ...a, d: { ...d, k, ...(last ? { chip: 1 } : {}) }, f: x ? this.fans(x) : 0 };
    }
    allStarGame() {
      const s = this.s, a = s.asw, l = a.v, t = a.d.t, k = l.findIndex(x => x[0] === ME), side = +t[1].includes(ME), r = t.map(x => this.starFive(x)), w = Math.random() < 1 / (1 + Math.exp((r[1] - r[0]) * .6)) ? 0 : 1, hi = 172 + rand(28), lo = hi - 1 - rand(14), pts = (i, k) => Math.max(4, Math.round((k < 10 ? 15 : 10) + (P[i].pts - 18) * .6 + Math.random() * 16 + (i === ME ? 2 + (s.dyn.aw.dc ? 2 : 0) + (a.d.chip ? 6 : 0) : 0))), line = { pts: pts(ME, k), reb: Math.round(2 + Math.random() * P[ME].reb * .8), ast: Math.round(1 + Math.random() * P[ME].ast * .9) };
      const box = l.map(([id], i) => [id, id === ME ? line.pts : pts(id, i)]).filter(x => t[w].includes(x[0])).sort((x, y) => y[1] - x[1]), mvp = box[0][0]; s.asw = { ...a, g: { cap: [t[0][0], t[1][0]], w, side, hi, lo, line, mvp, mp: box[0][1] }, f: this.fans(mvp === ME ? 8 : 0) }; if (mvp === ME) s.dyn = { ...s.dyn, aw: { ...s.dyn.aw, am: 1 } };
    }
    async shooter(id) { // who shoots in the three-point contest: your best shooter, or your own player
      const s = this.s, th = s.th; if (s.phase !== 'three' || !th.half || th.go || th.ok[this.me] || !Object.values(this.p(this.me).roster).includes(id)) return; s.th = { ...th, man: { ...th.man, [this.me]: id } }; this.emit();
    }
    /* the story: what's going on in his life. at = sum, mid (the trade deadline) or po (before the playoffs) */
    ctx() {
      const s = this.s, d = s.dyn, p = this.p(this.me), l = Object.values(p.roster).filter(i => i !== ME && P[i]), by = f => [...l].sort((a, b) => f(b) - f(a))[0], h = d.hist.at(-1) || {}, mate = by(i => this.now_(i)), kid = by(i => (i === mate ? -99 : 0) - (d.men[i]?.a || 30)), nm = i => i ? Career.last(P[i].name) : '';
      return { n: d.me.n, a: d.men[ME]?.a || 19, o: P[ME].ovr, y: d.y, r: h.r ?? -1, w: h.w || 0, title: h.r === 4, mate: nm(mate), kid: kid === mate ? '' : nm(kid), co: p.coach ? Career.last(COACH[p.coach].name) : 'The coach', f: d.st.f, b: d.st.b, ...(d.riv && !d.riv.out ? { riv: Career.last(d.riv.n) } : {}), ...(z => z ? { shoe: z.n } : {})(d.sho?.[(d.st?.now?.sh ?? d.sho.length) - 1]), ...(d.me.dad ? { dad: d.me.dad.n } : {}), ...(d.ex ? { ex: d.ex.n } : {}) };
    }
    tell(at, odds = 1) { // maybe something comes up
      const d = this.s.dyn; if (!d.me || this.hush || Math.random() > odds && !(at === 'mid' && d.ex?.y === d.y)) return; const st = { f: 10, b: 50, seen: {}, ...d.st }; this.s.dyn = { ...d, st }; const k = at === 'mid' && d.ex?.y === d.y && !(st.seen.back >= d.y) && 'back' || at === 'sum' && this.shoeCall() || Career.next(at, this.ctx(), st.seen); st.now = k ? { k, at } : null; if (k) st.seen = { ...st.seen, [k]: d.y };
    }
    worthIt(e) { const st = this.s.dyn.st, up = (v, x = 0) => Math.round(Math.max(0, x > 0 ? v + x * Math.min(1, (100 - v) / 65) : v + x)) - v; return { ...e, f: up(st.f, e.f), b: up(st.b, e.b) }; }   // the higher it already is, the less it goes up
    /* His own shoe. d.sho = every one he made: the design (see js/shoe.js) with y: the season, a: his age, r: how it did (0 to 3) and k: thousands of pairs. d.shw = the season he told them to wait */
    shoeCall() { // does the shoe company call this summer? They don't forget that you said later, a flop can try again after a big season, and anything else gets a new one after four years
      const d = this.s.dyn, z = d.sho?.at(-1), h = d.hist.at(-1); if (d.shw) return 'shoew'; if (!z || !window.Shoe) return null; if (!z.r) return h.r > 2 || d.me.log.at(-1)?.aw?.includes('MVP') ? 'shoea' : null; return d.y - z.y < 4 || Math.random() > .6 ? null : z.r > 2 ? 'shoe2' : 'shoen';
    }
    shoeFor() { const d = this.s.dyn, z = d.sho?.at(-1); return { f: d.st.f, r: d.hist.at(-1)?.r ?? 1, aw: d.me.log.at(-1)?.aw || [], ...(z?.r > 2 ? { v: 1 } : z && !z.r ? { bad: 1 } : {}) }; }   // what decides how well it sells
    async release(x) { // his design comes out now. Nothing = not this year
      const s = this.s, d = s.dyn, now = d.st?.now, o = now && !now.t ? Career.find(now.k).o.findIndex(o => o.shoe) : -1; if (o < 0) return; if (!x) { s.dyn = { ...d, shw: d.y, st: { ...d.st, now: { ...now, o, ok: true, t: 'Not this year. They\'ll call you again next summer.', e: {} } } }; return this.emit(); }
      if (!window.Shoe.fine(x)) throw Error('Give your shoe a name'); const z = window.Shoe.drop(x, this.shoeFor()), e = this.worthIt(z.e), sho = [...(d.sho || []), { n: x.n.trim().slice(0, 16), c: [...x.c], t: x.t, b: x.b, p: x.p, y: d.y, a: d.men[ME].a, r: z.r, k: z.k }];
      s.dyn = { ...d, sho, shw: 0, st: { ...d.st, f: d.st.f + e.f, b: d.st.b + e.b, now: { ...now, o, ok: z.r > 1, t: z.t, e, sh: sho.length - 1 } } }; this.emit();
    }
    async choose(i) { // he picks option i
      const s = this.s, d = s.dyn, st = d.st, now = st?.now; if (!now || now.t) return; if (Career.find(now.k).o[i]?.shoe) return; const r = Career.decide(now.k, i, this.ctx()); if (!r) return; const e = r.e = this.worthIt(r.e);
      s.dyn = { ...d, ...(now.k === 'shoew' ? { shw: 0 } : {}), trust: Math.max(1, Math.min(DYN.top, d.trust + (e.o || 0))), st: { ...st, f: st.f + e.f, b: st.b + e.b, now: { ...now, o: i, ...r } } }; if (e.g && s.sum?.me) { s.sum = { ...s.sum, me: { ...s.sum.me, l: s.sum.me.l.map(v => v + e.g) } }; this.workOut(); }
      if (e.t || e.h) this.feel(e.t || 0, e.h || 0); this.emit();
    }
    feel(t, h) { // change the team's rating by t and his own by h until the season is over. In the summer it's for next season
      const s = this.s, p = this.p(this.me); if (s.phase === 'summer') { s.dyn = { ...s.dyn, st: { ...s.dyn.st, t: (s.dyn.st.t || 0) + t, h: (s.dyn.st.h || 0) + h } }; return; }
      p.sv = r1((p.sv || 0) + t); if (h) p.dy = { ...p.dy, [ME]: r1((p.dy?.[ME] || 0) + h) }; const lg = s.results?.lg; if (!lg) return; const pl = lg.pl.map(q => q.id === this.me ? { ...q, sv: p.sv, ...(p.dy ? { dy: p.dy } : {}) } : q), i = pl.findIndex(q => q.id === this.me); s.results = { ...s.results, lg: { ...lg, pl, ...(s.phase === 'po' ? { s: lg.s.map((x, k) => k === i ? rateOf(pl[i], s.settings.mode) : x) } : {}) } };
    }
    finishLeague() { this.fresh_ = true; super.finishLeague(); const s = this.s; if (s.nt && s.phase === 'moment') { const at = s.ms.at; s.ms = null; this.pause('ms', at); } }
    season_(lg) { // what's going to happen this season: who gets hurt, and when
      const s = this.s, d = s.dyn, all = [...lg.pl, ...lg.ai]; this.fresh_ = false; if (injOn(s.settings)) this.illness(lg, all);
      const g = d.me && d.riv && !d.riv.out ? lg.pl.findIndex(p => p.id === d.riv.g) : -1, l = g < 0 ? [] : Array.from({ length: DAYS - QUARTER - 3 }, (_, i) => QUARTER + 2 + i).filter(n => this.foe_(n)[1] === g && n !== HALF && !this.illOn(ME, n) && !this.illOn(RIV, n) && !lg.inj?.some(x => x.n === n)); if (l.length) lg.du = pickOne(l);   // the night you and your rival have it out
      if (d.me && d.bye === d.y) this.goodbye(lg, all);
    }
    /* His last season, if you announce it in the summer (s.sum.bye, then d.bye = the season). d.gifts = [{ n: the game, w: who from, g: what }]. The very last game goes live, and the last shot is his (nt.bye, d.byeR = how it went). After that season he's done, whatever happens */
    goodbye(lg, all) {
      const d = this.s.dyn, seen = new Set(), out = []; for (const n of Array.from({ length: 76 }, (_, i) => 3 + i).sort(() => Math.random() - .5)) { const j = this.foe_(n)[1], t = all[j], who = t.t || t.id; if (out.length > 8 || seen.has(who) || out.some(x => Math.abs(x.n - n) < 5)) continue; seen.add(who); out.push({ n, w: t.name || `the ${eraLabel(t.e)} ${comboOf('nba', t.t, t.e).short}`, g: Career.gift(t.t) }); }
      lg.bye = 1; d.gifts = out.sort((a, b) => a.n - b.n);
    }
    async bye(on) { const s = this.s; if (s.phase !== 'summer' || !this.mayBye) return; s.sum = { ...s.sum, bye: on ? 1 : 0 }; this.emit(); }
    get mayBye() { const s = this.s, a = s.dyn.men[ME]?.a; return s.phase === 'summer' && !!s.dyn.me && a >= DYN.may && a < DYN.old; }   // at DYN.old it's his last one anyway
    illness(lg, all) {
      const s = this.s, d = s.dyn; lg.ag = Object.fromEntries(all.flatMap(t => Object.values(t.roster)).map(i => [i, i === ME || i === RIV ? d.men[ME]?.a ?? 25 : (d.men[i] || this.terms(i)).a]));
      lg.inj = all.flatMap(t => { const l = Object.values(t.roster), w = l.map(i => wornOf(i) * AGED(lg.ag[i])); if (Math.random() > Math.min(SICKEST, SICK * w.reduce((a, v) => a + v, 0) / 50)) return []; const id = byOdds(l.map((i, j) => [i, w[j]])), k = rand(ILLS.length), [, lo, hi] = ILLS[k], g = Math.round((lo + rand(hi - lo + 1)) * HEAL[durable(id)]); let n = 3 + rand(DAYS - 6 - g); if (n === QUARTER || n === HALF) n++; return [{ id, n, g, k }]; });
    }
    illOn(id, day) { return this.s.results.lg.inj?.find(x => x.id === id && !x.f && x.n <= day && day < x.n + x.g); }   // is he out that day?
    days(d0, d1) { // the games from one day to another, split up wherever somebody gets hurt or comes back
      const s = this.s, lg = s.results.lg; if (this.fresh_) this.season_(lg); const inj = (lg.inj || []).filter(x => x.n < d1 && x.n + x.g > d0); if (!inj.length) return super.days(d0, d1); const all = [...lg.pl, ...lg.ai], cut = [...new Set([d0, d1, ...inj.flatMap(x => [x.n, x.n + x.g])])].filter(x => x >= d0 && x <= d1).sort((a, b) => a - b);
      return cut.slice(1).map((b, h) => { const a = cut[h], T = all.map(t => inj.filter(x => x.n <= a && a < x.n + x.g).reduce((t, x) => { const k = SLOTS.findIndex(z => t.roster[z] === x.id); return k < 0 ? t : x.f || !t.six ? { ...t, dy: { ...t.dy, [x.id]: r1((t.dy?.[x.id] || 0) - (x.f ? PAIN : 9)) } } : stepIn(t, 11 + k); }, t)); return playDays(this.odds(T, T.map((t, i) => t === all[i] ? lg.s[i] : rateOf(t, s.settings.mode))), s.settings.luck, a, b); }).join('');
    }
    foe_(n) { for (let k = 0; k < 8; k++) { const m = match(n, k); if (m.includes(0)) return [k, m[0] ? m[0] : m[1], m[0] ? 1 : 0]; } }   // who you play on day n: [which game of the day, the other team, are you the second team]
    /* The season stops when one of your men gets hurt, and for a big night. stops() says when, first one first */
    stops(d0, d1) {
      const s = this.s, d = s.dyn, lg = s.results.lg, mine = Object.values(lg.pl[0].roster), out = (lg.inj || []).filter(x => !x.f && mine.includes(x.id) && x.n > d0 && x.n < d1).map(x => ({ n: x.n, hurt: x.id, ...(x.b ? { b: 1 } : {}) }));
      const duel = d.me && window.Live?.nightCall && lg.du > d0 && lg.du < d1 && !this.illOn(ME, lg.du) && !this.illOn(RIV, lg.du); if (duel) out.push({ n: lg.du, duel: 1 });
      if (d.me && window.Live?.nightCall && d1 - d0 > 14 && (d0 || !momentsOn(s.settings)) && Math.random() < (duel ? NIGHT / 2 : NIGHT)) {
        const g = d.riv && !d.riv.out ? lg.pl.findIndex(p => p.id === d.riv.g) : -1, days = Array.from({ length: d1 - d0 - 7 }, (_, i) => d0 + 5 + i).filter(n => !this.illOn(ME, n) && !out.some(x => Math.abs(x.n - n) < 2)), big = days.filter(n => this.foe_(n)[1] === g); if (days.length) out.push({ n: big.length && Math.random() < .4 ? pickOne(big) : pickOne(days) });
      } if (lg.bye && d1 === DAYS && window.Live?.nightCall) out.push({ n: DAYS - 1, bye: 1 }); return out.sort((a, b) => a.n - b.n);
    }
    stretch(d0, d1, at) { // s.nt = the next stop: what's still to come (rest, and more = the stops after it) is held back until it's over
      const end = super.stretch(d0, d1, at), s = this.s, lg = s.results.lg; if (this.hush) { if (lg.inj?.some(x => x.b && x.n >= d0 && x.n < d1)) this.feel(0, -SCAR); return end; } const l = this.stops(d0, d1); if (!l.length) return end; const n = l[0].n, ms = STRETCH[d1 - d0], left = Math.round(ms * (d1 - n) / (d1 - d0));
      s.nt = { ...l[0], d1, ms: left, rest: lg.days.slice(n * 2), more: l.slice(1) }; lg.days = lg.days.slice(0, n * 2); lg.seg = [...lg.seg.slice(0, -1), [at, d0, n, ms - left]]; return at + ms - left;
    }
    pause(to, end) { // the screen has caught up with the next stop
      const s = this.s, nt = s.nt; if (nt.hurt) { s.nt = { ...nt, to, at: end + 300, st: 'hurt' }; s.phase = 'night'; s.deadline = null; this.plans = {}; return; }
      if (nt.j == null) { const [k, j, b] = this.foe_(nt.n); s.nt = { ...nt, j, kk: k, w: (parseInt(nt.rest.slice(0, 2), 16) >> k & 1) === (b ? 0 : 1) ? 1 : 0 }; } this.nightfall(to, end);
    }
    resume() { // on with the season, up to the next stop
      const s = this.s, lg = s.results.lg = { ...s.results.lg }, nt = s.nt, at = this.now() + 500; let rest = nt.rest; if (nt.r && nt.r.w !== nt.w) rest = (parseInt(rest.slice(0, 2), 16) ^ 1 << nt.kk).toString(16).padStart(2, '0') + rest.slice(2); const more = (nt.more || []).filter(x => x.hurt || !this.illOn(ME, x.n) && !(x.duel && this.illOn(RIV, x.n))), x = this.hush ? null : more[0];
      if (x) { const ms = Math.round(nt.ms * (x.n - nt.n) / (nt.d1 - nt.n)), c = (x.n - nt.n) * 2; lg.days += rest.slice(0, c); lg.seg = [...lg.seg, [at, nt.n, x.n, ms]]; s.nt = { ...x, d1: nt.d1, ms: nt.ms - ms, rest: rest.slice(c), more: more.slice(1) }; return this.pause(nt.to, at + ms); }
      if (this.hush && more.some(y => y.b)) this.feel(0, -SCAR); const L = s.results.lg; L.days += rest; L.seg = [...L.seg, [at, nt.n, nt.d1, nt.ms]]; s.nt = null; if (nt.to === 'ms') { s.phase = 'moment'; s.ms = { at: at + nt.ms + 400, ok: {} }; s.deadline = this.msDl(s.ms.at); this.plans = {}; } else nt.to === 'half' ? this.halfway(at + nt.ms) : this.playoffs(at + nt.ms + TIME.gap);
    }
    early() { // he doesn't want to wait until it's healed
      const s = this.s, lg = s.results.lg = { ...s.results.lg }, nt = s.nt, x = lg.inj.find(x => x.id === ME && !x.f && x.n === nt.n); if (!x || x.b) return; const b = Math.max(2, Math.ceil(x.g / 2)), at = nt.n + b, bad = Math.random() < EARLY, more = [...(nt.more || [])], add = []; let z = at + 1 + rand(Math.max(1, x.g - b - 1)); if (z === HALF) z++;
      if (bad) { const g = Math.min(GONE - b, x.g - b + 4, DAYS - 2 - z); add.push({ id: ME, n: at, g: z - at, k: x.k, f: 1 }, { id: ME, n: z, g, k: x.k, b: 1 }); if (z < nt.d1) { more.push({ n: z, hurt: ME, b: 1 }); more.sort((p, q) => p.n - q.n); } } else add.push({ id: ME, n: at, g: x.g - b, k: x.k, f: 1 });
      lg.inj = [...lg.inj.filter(y => y !== x), { ...x, g: b }, ...add]; const st = { f: 10, b: 50, seen: {}, ...s.dyn.st }; s.dyn = { ...s.dyn, st: { ...st, b: Math.min(100, st.b + 5) } }; s.nt = { ...nt, more: more.filter((y, i) => y.hurt || !more.some(q => q.hurt && Math.abs(q.n - y.n) < 2)), rest: this.days(nt.n, nt.d1) };
    }
    /* In the playoffs: he's hurt, and you let him play. PAIN off his rating for the game, and EARLY is how often he misses the next one because of it */
    get mayTough() { const s = this.s, q = s.phase === 'po' && !s.po.st && s.dyn.me ? this.hurtNow() : 0; return q > 10 && q < TOUGH && s.results.lg.pl[0].roster[SLOTS[q - 11]] === ME; }
    hurtNow() { const s = this.s, lg = s.results.lg, m = roundOf(lg, s.po.r).find(m => !over(m) && (m.a === 0 || m.b === 0)); return m ? hurt(lg, 0, s.po.r, m.g.length) : 0; }
    async tough() {
      const s = this.s; if (!this.mayTough) return; const q = this.hurtNow(), lg = s.results.lg, m = roundOf(lg, s.po.r).find(m => m.a === 0 || m.b === 0), g = m.g.length, bad = Math.random() < EARLY; s.results = { ...s.results, lg: { ...lg, ph: { ...lg.ph, [`0.${s.po.r}.${g}`]: TOUGH, [`0.${s.po.r}.${g + 1}`]: bad ? q : 0 }, ...(bad ? { pb: q } : {}) } }; this.fans(2); this.emit();
    }
    played() { // if he made it worse and the series is over, he misses the first game of the next one
      const s = this.s, lg = s.results.lg, r = s.po.r, m = roundOf(lg, r).find(m => m.a === 0 || m.b === 0); if (lg.pb && m && lg.ph[`0.${r}.${m.g.length - 1}`] === TOUGH) s.results = { ...s.results, lg: { ...lg, pb: 0, ...(over(m) && won(m) === 0 ? { ph: { ...lg.ph, [`0.${r + 1}.0`]: lg.pb } } : {}) } }; super.played();
    }
    lineOf(id, t) { // his averages on this team: five scorers share the ball
      const q = P[id], k = Math.min(1, 100 / Object.values(t.roster).reduce((n, i) => n + P[i].pts, 0)) ** .7; return { pts: q.pts * k, reb: q.reb * (.55 + .45 * k), ast: q.ast * (.3 + .7 * k), t3: (q.t3 || 0) * k, stl: q.stl, blk: q.blk };
    }
    nightfall(to, end) { // the season has played up to that day
      const s = this.s, d = s.dyn, lg = s.results.lg, set = s.settings, nt = s.nt, t = lg.pl[0], o = inLg(lg, nt.j), sh = coachShift(set), av = this.lineOf(ME, t), X = r3(edge(lg.s[0], set.mode, sh) - edge(lg.s[nt.j], set.mode, sh) + upper(lg, t, o, set.mode)); let L = X; for (let i = 0; i < 400 && (i < 1 || (X - L >= 0) !== !!nt.w || Math.abs(X - L) < .02); i++) { const u = Math.random(); L = r3(Math.log(u / (1 - u))); } if ((X - L >= 0) !== !!nt.w) L = r3(X - (nt.w ? .6 : -.6));
      if (nt.bye) { // one point either way, and the last shot is his
        const u = (a, b) => a + (b - a) * Math.random(), box = Object.fromEntries(BOX.map(k => [k, Math.max(0, Math.round(av[k] * u(.6, 1.05) * .88))])); box.pts = Math.round(av.pts * u(.85, 1.2)); box.t3 = Math.min(box.t3, Math.floor(box.pts / 4)); s.nt = { ...nt, to, at: end + 400, k: 'pts', box, goal: {}, st: 'ask', X, L: r3(X + .1 + .1 * Math.random()), acts: [] }; s.phase = 'night'; s.deadline = null; this.plans = {}; return;
      }
      if (nt.duel) { // both of them have a good night going. Whoever is far behind gets a bit closer
        const his = this.lineOf(RIV, o), u = (a, b) => a + (b - a) * Math.random(), b_ = (q, f) => Object.fromEntries(BOX.map(k => [k, Math.max(0, Math.round(q[k] * u(.55, 1.05) * f))])), box = b_(av, .88), box2 = b_(his, .88); box.pts = Math.round(av.pts * u(.85, 1.15)); box2.pts = Math.round(his.pts * u(.85, 1.15)); const lo = box.pts < box2.pts ? box : box2, hi = Math.max(box.pts, box2.pts); lo.pts = Math.max(lo.pts, hi - rand(7)); [box, box2].forEach(q => q.t3 = Math.min(q.t3, Math.floor(q.pts / 4)));
        s.nt = { ...nt, to, at: end + 400, k: 'pts', box, box2, goal: {}, st: 'ask', X, L, acts: [] }; s.phase = 'night'; s.deadline = null; this.plans = {}; return;
      }
      const had = (d.nts || []).filter(x => x.y === d.y).map(x => x.k), arcs = d.me.arc?.length ? d.me.arc : [oldArc(d.me.kind, d.me.at)], w = {}; arcs.forEach((a, i) => Object.entries(WANT[a]).forEach(([k, v]) => w[k] = (w[k] || 0) + v * (i ? .45 : 1))); Object.entries([{}, { pts: 1.5, t3: .8 }, { ast: 1.6, td: .8 }, { reb: 1.6, td: .8 }, { stl: 1.4, blk: 1.4 }][d.me.hw || 0]).forEach(([k, v]) => w[k] = (w[k] || 0) + v);
      const l = Object.entries(w).map(([k, v]) => [k, had.includes(k) ? v * .25 : v]).filter(([k]) => (k === 'td' ? av.reb >= 5 && av.ast >= 5 && av.pts >= 9 && Math.min(av.reb, av.ast) < 9.6 : av[k] >= LEAST[k])), k = l.length ? byOdds(l) : 'pts', hi = i => Math.max(0, ...d.me.log.map(x => x.hi?.[i] || 0), ...(d.nts || []).map(x => x.line[BOX[i]] || 0)), int = (a, b) => a + rand(b - a + 1), u = (a, b) => a + (b - a) * Math.random(), box = Object.fromEntries(BOX.map(k => [k, Math.max(0, Math.round(av[k] * u(.55, 1.05) * .88))])); let goal, best = 0;
      if (k === 'td') { const [a, b] = pickOne([[1, 2], [2, 1], [2, 2], [3, 1], [1, 3], [3, 2]]); goal = { reb: 10, ast: 10 }; box.reb = 10 - a; box.ast = 10 - b; box.pts = Math.max(11, Math.round(av.pts * u(.75, 1.15))); }
      else {
        const v = av[k], sd = k === 'pts' ? spread(v) : k === 't3' ? Math.sqrt(v * .62) : Math.sqrt(v), far = Math.max(FLOOR[k], v + sd * u(1.9, 2.8)), top = hi(BOX.indexOf(k)); let z = k === 'pts' ? far > 37 ? 10 * Math.round(far / 10) : 5 * Math.round(far / 5) : Math.round(far); if (d.me.log.length && top >= far * .92 && top <= far * 1.1 && top + 1 > z - 2) { z = top + 1; best = 1; }
        goal = { [k]: z }; box[k] = z - int(...SHORT[k]); if (k === 'pts') box.t3 = Math.min(Math.floor(box.pts / 4), Math.round(box.pts / Math.max(8, av.pts) * av.t3)); else if (k === 't3') box.pts = Math.round(box.t3 * 3 + av.pts * u(.3, .5)); else box.pts = Math.max(box.pts, box.t3 * 3); if (k !== 'reb') box.reb = Math.min(box.reb, 9); if (k !== 'ast') box.ast = Math.min(box.ast, 9); }
      s.nt = { ...nt, to, at: end + 400, k, box, goal, ...(k === 'td' ? { trip: 1 } : {}), ...(best ? { best: 1 } : {}), st: 'ask', X, L, acts: [] }; s.phase = 'night'; s.deadline = null; this.plans = {};
    }
    nightLg() { const s = this.s, lg = s.results.lg, nt = s.nt; return { ...lg, z: lg.z + '.n' + nt.n, po: [{ a: 0, b: nt.j, g: '', x: nt.st === 'shot' ? [[0, 0, -1, -1, this.nightTale().f, 0, 0, 0, 0, nt.X, nt.L]] : [], n: 1 }], ...(nt.st === 'shot' ? { rl: [{ a: 0, b: nt.j, n: 0 }] } : {}) }; }
    nightTale() { // the last five minutes, with everything you did in them
      const nt = this.s.nt, lg = this.s.results.lg, E = window.Live.tale({ ...lg, z: lg.z + '.n' + nt.n, po: [{ a: 0, b: nt.j, g: '', x: [], n: 1 }] }, 0, 0, false, [nt.X, nt.L], { ...(nt.bye ? { who: () => 0 } : {}), big: { p: P[ME], box: nt.box, ...(nt.bye ? { bye: 1 } : {}), goal: nt.duel || nt.bye ? { pts: 999 } : nt.goal, trip: nt.trip, ...(nt.duel ? { foe: { p: P[RIV], box: nt.box2 } } : {}) } }); nt.acts.forEach(a => E.act(...a)); return E;
    }
    async night(act, v) { // watch or skip it, to = the timeout, call = him (0) or the team (1), ok = it's over, next = on with the season
      const s = this.s, nt = s.nt, lv = nt?.lv; if (s.phase !== 'night') return; if (nt.st === 'hurt') { if (act === 'early') this.early(); if (nt.b) this.feel(0, -SCAR); this.resume(); return this.emit(); }   // somebody's hurt: sit (wait until it's healed) or early
      if (act === 'watch' && nt.st === 'ask') s.nt = { ...nt, st: 'live', lv: { at: this.now() + 500, u: [this.me], to: {}, ok: {}, ca: {}, d: { 0: [nt.X, nt.L, [0, 0, -1, -1, 0, 0, 0, 0]] } } };
      else if (act === 'to' && nt.st === 'live' && !(this.me in lv.to)) s.nt = { ...nt, acts: [...nt.acts, [v.n, 0, 'to', !!v.good]], lv: { ...lv, to: { [this.me]: v.good ? 1 : 0 } } };
      else if (act === 'call' && nt.st === 'live' && !(this.me in lv.ca)) s.nt = { ...nt, acts: [...nt.acts, [window.Live.HALT - 1, 0, 'feed', !!v.team, !!(v.team && v.out)]], lv: { ...lv, ca: { [this.me]: v.team ? 1 : 0 }, go: this.now() + READING } };
      else if (act === 'ok' && nt.st === 'live' && nt.bye) s.nt = { ...nt, st: 'shot', lv: null, sh: { at: this.now() + 500 } }; else if (act === 'shot' && nt.st === 'shot') this.nightOver(v == null ? Math.random() < AUTO : !!v);
      else if (act === 'ok' && nt.st === 'live' || act === 'skip' && nt.st !== 'end') this.nightOver(nt.bye && Math.random() < .5); else if (act === 'next' && nt.st === 'end') this.morning(); else return; this.emit();
    }
    nightOver(hit) { // what he did, and what it does for him. hit = the last shot of his last home game
      const s = this.s, nt = s.nt, d = s.dyn, E = this.nightTale(), B = window.Live.BEATS - 1, [u0, them] = E.at(B), us = u0 + (nt.bye && hit ? 2 : 0), line = E.box(B); if (nt.bye && hit) line.pts += 2; const won_ = us > them, his = nt.duel ? E.box2(B) : 0, ok = nt.duel ? line.pts > his : Object.entries(nt.goal).every(([k, v]) => line[k] >= v), feed = nt.acts.find(a => a[2] === 'feed'), him = feed && !feed[3] && !nt.bye, tops = BOX.filter((k, i) => d.me.log.length && line[k] > Math.max(0, ...d.me.log.map(x => x.hi?.[i] || 0), ...(d.nts || []).map(x => x.line[k] || 0))), trip = ['pts', 'reb', 'ast', 'stl', 'blk'].filter(k => line[k] > 9).length > 2, b = him ? won_ ? 0 : -5 : feed ? won_ ? 3 : 2 : 0, f = this.fans(nt.bye ? hit ? 10 : 6 : ok ? nt.best || line.pts > 59 ? 6 : 4 : nt.duel && line.pts < his ? -1 : won_ ? 1 : 0); if (nt.duel && line.pts !== his) { const [a, c] = d.riv.du || [0, 0]; this.s.dyn = { ...this.s.dyn, riv: { ...this.s.dyn.riv, du: [a + ok, c + !ok] } }; }
      if (b) { const st = { f: 10, b: 50, seen: {}, ...this.s.dyn.st }; this.s.dyn = { ...this.s.dyn, st: { ...st, b: Math.max(0, Math.min(100, st.b + b)) } }; }
      this.s.dyn = { ...this.s.dyn, nts: [...(d.nts || []).filter(x => x.y === d.y), { y: d.y, k: nt.k, line, ...(trip ? { td: 1 } : {}) }] }; if (nt.bye) this.s.dyn = { ...this.s.dyn, byeR: { hit: hit ? 1 : 0, pts: line.pts } }; s.nt = { ...nt, st: 'end', lv: null, r: { ...(nt.bye ? { hit: hit ? 1 : 0 } : {}), us, them, w: won_ ? 1 : 0, line, ok: ok ? 1 : 0, ...(nt.duel ? { his } : {}), tops, ...(trip ? { td: 1 } : {}), f, b, ...(him ? { him: 1 } : feed ? { team: 1 } : {}) } };
    }
    morning() { return this.resume(); }
    playoffs(at) { if (this.s.nt) return this.pause('po', at); const lg = this.s.results.lg; lg.s = lg.s.map((v, i) => i ? v : rateOf(lg.pl[0], this.s.settings.mode)); super.playoffs(at); }
    halfway(end) { if (this.s.nt) return this.pause('half', end); super.halfway(end); if (this.s.phase === 'trade') { this.wantOut(); this.tell('mid', .7); } }
    openPo(r, at) { const ok = super.openPo(r, at); if (ok && !r && this.alive().includes(this.me)) this.tell('po', .55); return ok; }
    asks(id, n) { // what he wants a season to sign again for n years. Staying with you is worth something to him, old men pay for safety and young ones know they're getting better
      const m = this.s.dyn.men[id]; return Math.max(DYN.min, Math.round(market(this.now_(id)) * this.frail(id) * (1 - .05 * Math.min(3, m.t)) * (m.mad ? 1.25 : 1) * (1 + (n - 1) * (m.a < 26 ? .04 : m.a > 30 ? -.06 : 0))));
    }
    books() { // next season's money
      const s = this.s, d = s.dyn, u = s.sum, stay = [], pay = Object.keys(d.men).reduce((a, i) => { const c = u.ch[i], m = d.men[i]; if (u.out.includes(+i)) return a; if (c === 'k') { stay.push(+i); return a + m.m; } if (c === 'r') return a + Math.round(m.m / 2); if (c) { stay.push(+i); return a + this.asks(i, c); } return a; }, 0) + (d.sc == null && d.who ? 0 : (f => f.m + f.off)(this.eyesFee())), open = roundsIn(s.settings) - stay.length; return { pay, stay, open, room: this.cap - pay, ok: pay + DYN.min * open <= this.cap };
    }
    async deal(id, v) { const s = this.s, m = s.dyn.men[id]; if (s.phase !== 'summer' || !m || +id === ME || s.sum.out.includes(+id) || !(m.c > 0 ? ['k', 'r'] : [0, 1, 2, 3, 4]).includes(v)) return; s.sum = { ...s.sum, ch: { ...s.sum.ch, [id]: v } }; this.emit(); }
    async lift(x) { // in the summer: the sixth man starts for man x from now on, and x comes off the bench
      const s = this.s, p = this.p(this.me), ro = p.six && swapIn(p.roster, +x, p.six); if (s.phase !== 'summer' || !p.six) return; if (!ro) throw Error('He can\'t play there'); p.six = +x; p.roster = ro; this.emit();
    }
    async newSystem(k) { if (this.s.phase !== 'summer' || !SYSTEMS[k]) return; this.p(this.me).sys = k; this.emit(); }
    async newCoach(id) { // nothing = look for four, once a summer. id = hire one of them
      const s = this.s, p = this.p(this.me); if (s.phase !== 'summer') return; if (id == null) { if (s.sum.co) return; s.sum = { ...s.sum, co: coachRoll('nba', this.hired(), []) }; } else if (s.sum.co?.c.includes(id) && !s.sum.moved && !p.staff?.includes(id)) { p.coach = id; p.cs = { ...s.sum.co }; s.sum = { ...s.sum, moved: 1 }; } this.emit();
    }
    async newStaff(ids) { // nothing = six assistants to choose from, once a summer. ids = the two you want, out of those six and the two you have
      const s = this.s, p = this.p(this.me); if (s.phase !== 'summer' || !staffOn(s.settings)) return;
      if (!ids) { if (s.sum.as) return; const no = this.hired(); (s.sum.co?.c || []).forEach(c => no.add(c)); s.sum = { ...s.sum, as: { own: [...(p.staff || [])], c: Object.values(COACH).filter(c => c.mode === 'nba' && !no.has(c.id)).map(c => [Math.random(), c.id]).sort((a, b) => a[0] - b[0]).slice(0, 6).map(x => x[1]) } }; }
      else { const all = [...(s.sum.as?.own || []), ...(s.sum.as?.c || [])]; if (ids.length !== 2 || ids[0] === ids[1] || !ids.every(i => all.includes(i) && i !== p.coach)) throw Error('Pick two of these'); p.staff = [...ids]; } this.emit();
    }
    async nextSeason() {
      let s = this.s; const p = this.p(this.me); if (s.phase !== 'summer') return; if (s.sum.free && !s.sum.free.r) { await this.free('stay'); s = this.s; } const q_ = s.sum.ask; if (q_ && !q_.r && s.sum.ch[q_.id] !== 'r' && s.sum.ch[q_.id]) { if (this.hush) { const k_ = this.books(); await this.answer(q_.why === 'pay' && k_.pay + q_.m - s.dyn.men[q_.id].m + DYN.min * k_.open <= this.cap ? 'raise' : 'talk'); if (!this.s.sum.ask.r) await this.answer('no'); } else await this.answer('no'); } s = this.s; if (this.hush) for (const i of Object.keys(s.dyn.men).sort((x, y) => s.dyn.men[y].m - s.dyn.men[x].m)) if (+i !== ME && !this.books().ok) s.sum.ch = { ...s.sum.ch, [i]: s.dyn.men[i].c > 0 ? 'r' : 0 }; const b = this.books(), fee = this.eyesFee(), d = s.dyn = { ...s.dyn }; if (!b.ok) throw Error('You\'re over the salary cap'); const men = {}; if (s.sum.me) d.me = this.after();
      d.dead = Object.keys(d.men).reduce((a, i) => a + (s.sum.ch[i] === 'r' && !s.sum.out.includes(+i) ? Math.round(d.men[i].m / 2) : 0), 0) + fee.off; d.sc = fee.k; d.slp = d.slpd = null; for (const i of b.stay) { const c = s.sum.ch[i], m = d.men[i]; men[i] = c === 'k' ? m : { ...m, c, m: this.asks(i, c) }; }
      d.gone = s.sum.sack ? [] : Object.keys(d.men).map(Number).filter(i => i !== ME && !b.stay.includes(i) && !s.sum.out.includes(i)).map(i => ({ id: i, a: d.men[i].a, d: d.men[i].d, m: d.men[i].c > 0 ? d.men[i].m : this.asks(i, 1), ...(d.men[i].c > 0 ? { r: 1 } : {}) })); d.four = s.sum.co?.c || [];   // for Run it back: who you let go, and which coaches you looked at
      const hurt_ = d.st?.h || 0, sulk = b.stay.filter(i => d.men[i].mad); let ro = {}; for (const x of SLOTS) if (b.stay.includes(p.roster[x])) ro[x] = p.roster[x]; d.men = men; d.y++; if (d.me && (s.sum.bye || men[ME].a >= DYN.old)) { d.bye = d.y; d.gifts = []; } s.game++; s.results = null; s.sum = null; s.log = []; s.po = null; s.th = null; s.ms = null; s.tr = null;
      s.players.forEach(q => Object.assign(q, { spin: null, rt: 1, re: 1, xr: 0, r0: undefined, fm: undefined, hot: undefined, mo: undefined, sv: undefined, six0: undefined, picks: [] })); p.roster = ro; if (!b.stay.includes(p.six)) p.six = null; if (d.st) { p.sv = r1((d.st.b - 50) / 40 + (d.st.t || 0)); d.st = { ...d.st, now: null, t: 0, h: 0 }; } if (sulk.length && !d.st) p.sv = r1((p.sv || 0) - .4); p.dy = Object.fromEntries(b.stay.map(i => [i, r1(men[i].d - (sulk.includes(i) ? 1.5 : 0))])); if (hurt_) p.dy[ME] = hurt_; s.players.forEach(q => { if (q !== p) Object.assign(q, { roster: {}, six: null, dy: undefined, sys: undefined, coach: undefined, staff: undefined }); });
      for (const q of [...s.players].sort((a, b) => (b.id === d.ex?.q) - (a.id === d.ex?.q))) if (q !== p) this.rebuild(q); s.phase = 'draft'; const n = have(p); if (n === roundsIn(s.settings)) this.finish(); else { if (d.sc === 3) s.dyn = { ...s.dyn, slp: this.findSleeper() }; this.round(n + 1); } this.emit();
    }
    rebuild(q) { // a rival GM starts over: a new system, a coach who suits it, and the best of three men every round
      const s = this.s, rv = s.dyn.riv, his = rv && !rv.out && rv.g === q.id; if (his) { q.roster = { [SLOTS[rv.at]]: RIV }; q.picks = [{ id: RIV, r: 1 }]; } q.sys = rand(8); q.cs = { ...coachRoll('nba', this.hired(), []), n: 1 }; q.coach = [...q.cs.c].sort((a, b) => COACH[b].rate[q.sys] - COACH[a].rate[q.sys])[0]; if (staffOn(s.settings)) { this.dealStaff(q); q.staff = bestPair(q.as.c); } s.phase = 'draft';
      const ex = s.dyn.ex?.q === q.id && s.dyn.ex.y === s.dyn.y && !his ? s.dyn.ex.men.filter(([i]) => !this.taken(q.id).has(P[i].person)) : []; if (ex.length) { q.dy = Object.fromEntries(ex); for (const [i] of ex.sort((a, b) => P[b[0]].ovr + b[1] - P[a[0]].ovr - a[1])) { const ro = count(q.roster) < 5 && seat(q.roster, i); if (ro) q.roster = ro; else if (!q.six) q.six = i; else continue; q.picks = [...q.picks, { id: i, r: q.picks.length + 1 }]; } }   // the men you left behind
      for (let k = count(q.roster) + 1; k < 6; k++) { s.round = k; const mine = Object.values(q.roster), val = i => { const ro = seat(q.roster, i); return P[i].ovr + +P[i].fit[q.sys] * .8 + (k > 2 ? .4 * strengthOf([...mine, i], ro, q.sys) : 0) + (Math.random() + Math.random() - 1) * 4; }; let top = null; for (let z = 0; z < 1 + k % 2 || !top && z < 60; z++) { const c = pickOne(this.choices(q.id, () => true)); if (!c) continue; for (const i of super.open(q.id, c)) { if (!seat(q.roster, i)) continue; const v = val(i); if (!top || v > top[0]) top = [v, i]; } } q.roster = seat(q.roster, top[1]); q.picks = [...q.picks, { id: top[1], r: k }]; }
      if (benchOn(s.settings) && !q.six) { s.round = 6; let top = null; for (let z = 0; z < 1 || !top && z < 60; z++) { const c = pickOne(this.choices(q.id, () => true)); if (!c) continue; for (const i of super.open(q.id, c)) { const v = (benchOf({ ...q, six: i })?.v || 0) + Math.random() * SIXLUCK; if (!top || v > top[0]) top = [v, i]; } } if (top) { q.six = top[1]; q.picks = [...q.picks, { id: top[1], r: 6 }]; } }
    }
  }
  /* A dynasty with friends lives in the database (rtt.fd_*() in setup.sql). s.fd = { z, y, n: how many seasons, men: like d.men with u = whose he is, hist: [{id: [wins, how far]}], pts: {id: points}, dead, gone, four, over: who won it }.
     This is one person's side of it in the same shape as a dynasty of your own, so it has the same rules and the same screens. ch = what he has decided so far this summer */
  function friendSide(s, me, ch = {}) {
    const f = s.fd, u = s.sum, men = Object.fromEntries(Object.entries(f.men).filter(([, m]) => m.u === me)), dyn = { z: f.z, y: f.y, men, dead: f.dead?.[me] || 0, gone: f.gone?.[me] || [], four: f.four?.[me] || [], who: me + '.', ...(f.sc ? { sc: f.sc[me] ?? 2 } : {}), slp: f.slp?.[me] || null, slpd: f.slpd?.[me] || null }, r = Object.create(DynastyRoom.prototype); r.me = me;
    r.s = { ...s, dyn, ...(u ? { sum: { ch: Object.fromEntries(Object.keys(men).map(i => [i, (men[i].c > 0 ? ['k', 'r'] : [0, 1, 2, 3, 4]).includes(ch[i]) ? ch[i] : men[i].c > 0 ? 'k' : 0])), was: u.was, out: u.out.filter(i => men[i]), co: u.co?.[me] || null, as: u.as?.[me] || null, moved: u.mv?.[me] || 0, ...(f.sc ? { sc: SCOUTS[ch.sc] ? +ch.sc : f.sc[me] ?? 2 } : {}) } } : {}) }; return r;
  }
  const strengthOf = (ids, ro, sys) => notesFor(ids, 'nba', sys).reduce((a, n) => a + n[0], 0) + asks(ro, sys, 'nba').reduce((a, k) => a + 2.5 * Math.min(1, k.have / k.need), 0);

  /* ---------- the gauntlet ----------
     Draft a team, then beat ten legendary teams in a row, one game each. After every win you can take one of their players. One loss ends the run.
     The '96 Bulls are always the tenth. Whoever beats them too can play one more: the Dream Team, number DT.
     s.gt = { l: the ten teams (their place in data/legends.js), n: how many you've beaten, loot: 1 while you can still take somebody from the last one, got: [{k: which team, y: who you took, x: who made room}] } */
  const LEGENDS = (window.RTT_LEGENDS || []).map(([gn, t, e, rec, men], i) => { const c = comboOf('nba', t, String(e)), id = men.split('|').map(n => c?.ids.find(i => P[i].name === n)), [w, l] = rec.split('-').map(Number); return { i, gn, t, e: String(e), rec, w: w / (w + l), c, roster: Object.fromEntries(SLOTS.map((x, k) => [x, id[k]])), six: id[5] || null }; }).filter(t => SLOTS.every(x => t.roster[x]));
  const DT = 99, DREAM = (() => { const [gn, rec, co, men] = window.RTT_DREAM || []; if (!gn) return null; D.teams['nba:USA'] ||= ['United States', '#1b3a8c', '#ffffff']; const id = men.split('|').map(m => { const [, n, t, e] = m.match(/^(.+) (\w+) (\d+)$/); return comboOf('nba', t, e)?.ids.find(i => P[i].name === n); }), coach = Object.values(COACH).find(c => c.mode === 'nba' && c.name === co)?.id || 0; return id.every(Boolean) ? { i: DT, gn, t: 'USA', e: '1990', rec, w: 1, c: { coach, sys: 0 }, roster: Object.fromEntries(SLOTS.map((x, k) => [x, id[k]])), six: id[5] } : null; })();
  const legendNo = i => i === DT ? DREAM : LEGENDS.find(t => t.i === i);
  const GT = { n: 10, rate: [85, 93, 99, 102.6, 104.6, 106, 107.1, 108.1, 109, 110, 112.5] };   // how good the team on every rung is. The players and the record decide who comes when, this decides how hard it gets
  function legendAt(k, i) { // legendary team number i on rung k, ready to play
    const L = legendNo(i), coach = L.c.coach || 0, t = { t: L.t, e: L.e, gn: L.gn, rec: L.rec, roster: L.roster, ...(L.six ? { six: L.six } : {}), coach }; t.sys = bestSys(t.roster, coach, 'nba', coach ? COACH[coach].prime : L.c.sys); t.real = r1(GT.rate[k] - rateOf(t, 'nba')); return t;
  }
  const makeHero = h => makeMan(h, STAR, 'ST', 'Your legend', '#b8860b');
  class GauntletRoom extends LocalRoom {
    constructor(me, settings, hero) { // hero = one of your retired players, who's already on the team: { n, no, at, kind, ht, k: his skills at his best, pot }
      super(me, { ...settings, mode: 'nba', timer: 0, eras: [], league: true, cup: true, bo: 1, coach: true, staff: true, bench: true, inj: false, moves: true, clutch: true, guess: false, trade: false, contest: false, moments: false, tank: false, dupes: false, ban: false, steal: false, auction: false, duo: false, luck: 'real', respins: 1, stats: true }, 0); this.hero = hero; }
    round(n) { // a hero is your first pick
      const g = this.s.gt, p = this.p(this.me); if (n === 1 && g.hero && !have(p)) { makeHero(g.hero); p.roster = { [SLOTS[g.hero.at]]: STAR }; p.picks = [{ id: STAR, r: 1 }]; this.log('pick', this.me, STAR); n = 2; } super.round(n);
    }
    async start() { // nine of them, the famous ones more often, and never two versions of the same team
      const big = new Set(window.RTT_BIG || []), boss = LEGENDS.find(t => t.gn === "'96 Bulls"), seen = new Set(), l = LEGENDS.filter(t => t !== boss).map(t => [Math.random() ** (big.has(t.gn) ? .42 : 1), t]).sort((a, b) => b[0] - a[0]).map(x => x[1]).filter(t => !seen.has(t.t + t.e) && seen.add(t.t + t.e)).slice(0, GT.n - 1).sort((a, b) => a.w - b.w); this.s.gt = { l: [...l, boss].map(t => t.i), n: 0, loot: 0, got: [], ...(this.hero ? { hero: this.hero } : {}) }; return super.start();
    }
    finish() { this.s.phase = 'gate'; this.s.deadline = null; }
    legend(k = this.s.gt.n) { return legendAt(k, this.s.gt.l[k]); }
    async fight() { // one game against the next team
      const s = this.s, set = s.settings; if (s.phase !== 'gate' || s.gt.loot) return; const { id, name, tn, tc, roster, six, sys, coach, staff } = this.p(this.me), pl = [{ id, name, tn, tc, roster, ...(six ? { six } : {}), sys, coach, staff }], ai = [this.legend()], at = this.now() + 300, rate = [...pl, ...ai].map(t => rateOf(t, 'nba'));
      s.results = { at, lg: { z: rand(1e6), days: '', s: rate, ai, pl, mx: 2, gd: 1, nt: 1, po: [], cup: 1, gt: s.gt.n + 1, seeds: rate[0] >= rate[1] ? [0, 1] : [1, 0], rt: [] } }; this.openPo(0, at); this.emit();
    }
    endLeague(at) {
      const s = this.s, lg = s.results.lg, g = s.gt = { ...s.gt }, ok = won(lg.po[6]) === 0; lg.fin = at; if (ok) g.n++; s.po = null; s.deadline = null; if (ok && (g.n < GT.n || g.n === GT.n && DREAM)) { g.loot = 1; if (g.n === GT.n) g.l = [...g.l, DT]; s.phase = 'gate'; return; }
      s.phase = 'done'; s.results = { ...s.results, rows: [{ id: this.me, w: g.n, l: ok ? 0 : 1, s: lg.s[0], seed: 1, r: ok ? 4 : 0 }], ties: [], champ: this.me, order: [this.me] };
    }
    async stop() { // all ten beaten, and no thanks to the secret game
      const s = this.s, g = s.gt; if (s.phase !== 'gate' || g.loot || g.n !== GT.n) return; s.gt = { ...g, l: g.l.slice(0, GT.n) }; s.phase = 'done'; s.results = { ...s.results, rows: [{ id: this.me, w: g.n, l: 0, s: s.results.lg.s[0], seed: 1, r: 4 }], ties: [], champ: this.me, order: [this.me] }; this.emit();
    }
    six_() { const p = this.p(this.me); return [...Object.values(p.roster), ...(p.six ? [p.six] : [])]; }
    fits(y) { // what happens if you take man y, for everybody who could make room: [{x, v: rating change, ro, six}], best first. x = who leaves
      const p = this.p(this.me), all = this.six_(), now = rateOf(p, 'nba'); return all.filter(x => x !== STAR).map(x => { const left = all.filter(i => i !== x); if (left.some(i => P[i].person === P[y].person)) return null; let top = null; for (const b of [y, ...left]) { const ro = solve({}, [...left, y].filter(i => i !== b), p.roster); if (!ro) continue; const v = rateOf({ ...p, roster: ro, six: b }, 'nba'); if (!top || v > top.v + 1e-9) top = { x, v, ro, six: b }; } return top && { ...top, v: r1(top.v - now) }; }).filter(Boolean).sort((a, b) => b.v - a.v);
    }
    async take(y, x) { // nothing = keep the team as it is
      const s = this.s, g = s.gt; if (s.phase !== 'gate' || !g.loot) return; const k = g.n - 1, L = legendNo(g.l[k]); if (y != null) { if (![...Object.values(L.roster), L.six].includes(y)) throw Error('He didn\'t play for them'); const o = this.fits(y).find(o => o.x === x); if (!o) throw Error('That leaves you without a full lineup'); Object.assign(this.p(this.me), { roster: o.ro, six: o.six }); }
      s.gt = { ...g, loot: 0, got: [...g.got, y == null ? { k } : { k, y, x }] }; this.emit();
    }
    async system(k, uid) { if (this.s.phase !== 'gate') return super.system(k, uid); if (SYSTEMS[k]) { this.p(this.me).sys = k; this.emit(); } }   // you can change systems between games
  }

  /* "Beat my player": a retired star and his best team, packed into a link. Whoever opens it drafts a team of their own and plays them in a best of three. Nothing is sent to the database.
     Everything in the link is checked, because anybody can write one. */
  const NAME = /^[\p{L}\p{N} '.-]{2,18}$/u;
  function packStar(l) { // l = one of your retired players
    const b = l.best; if (!b) return null; const five = SLOTS.map(x => b.ro[x] === ME ? 0 : b.ro[x] || -1); if (five.filter(i => i > 0).length !== 4 || !five.includes(0)) return null;
    const s = JSON.stringify([l.arc?.length ? 2 : 1, l.n, String(l.no), l.at, l.kind, l.ht, b.k, l.pot || 93, five, SLOTS.map(x => r1(b.dy[b.ro[x]] || 0)), b.sys, b.co, [l.t, l.mvp, l.y, l.v, Math.round(l.top)], [b.w, b.l, b.r === 4 ? 1 : 0], ...(l.arc?.length ? [l.arc, l.leg ? 1 : 0] : [])]);
    return btoa(String.fromCharCode(...new TextEncoder().encode(s))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }
  function unpackStar(code) { // null if anything about it is off
    try {
      if (String(code).length > 700) return null; const [v, n, no, at, kind, ht, k, pot, five, dy, sys, co, tot, rec, arc, leg] = JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(String(code).replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0)))), int = (x, a, b) => Number.isInteger(x) && x >= a && x <= b;
      if (v !== 1 && v !== 2 || v === 2 && (!Array.isArray(arc) || !arc.length || arc.length > 4 || new Set(arc).size !== arc.length || !arc.every((a, i) => int(a, 0, 19) && Math.abs((a >> 2) - at) <= (i > 1 ? 1 : 0)) || !int(leg, 0, 1)) || !NAME.test(n) || !/^\d{1,2}$/.test(no) || !KINDS[kind] || !int(at, 0, 4) || !int(ht, ...MENHT[at]) || k.length !== 5 || !k.every(x => int(x, 20, 99)) || !int(pot, 93, 99) || five.length !== 5 || dy.length !== 5 || !dy.every(x => Number.isFinite(x) && Math.abs(x) < 40) || !SYSTEMS[sys] || COACH[co]?.mode !== 'nba' || tot.length !== 5 || !tot.every((x, i) => int(x, 0, [40, 40, 40, 4, 99][i])) || rec.length !== 3 || !int(rec[0], 0, 82) || rec[0] + rec[1] !== 82) return null;
      const ro = {}, w = {}; if (five.filter(i => i === 0).length !== 1) return null; const man = { n, no, at, kind, ht, k, pot, ...(v === 2 ? { arc, ...(leg ? { leg } : {}) } : {}) }; makeMan(man, STAR, 'ST', 'A legend', '#b8860b'); five.forEach((i, s) => { if (i && P[i]?.mode !== 'nba') throw 0; const id = i || STAR; ro[SLOTS[s]] = id; w[id] = dy[s]; }); if (!legal(ro) || new Set(Object.values(ro).map(i => P[i].person)).size !== 5) return null;
      return { man, ro, dy: w, sys, co, t: tot[0], mvp: tot[1], y: tot[2], v: tot[3], top: tot[4], w: rec[0], l: rec[1], ring: rec[2] };
    } catch { return null; }
  }
  class StarRoom extends GauntletRoom {
    constructor(me, settings, star) { super(me, settings); this.s.settings.bo = 3; this.star = star; }
    async start() { const c = this.star; makeMan(c.man, STAR, 'ST', 'A legend', '#b8860b'); this.s.gt = { l: [0], n: 0, loot: 0, got: [], star: { n: c.man.n, no: c.man.no, v: c.v } }; return LocalRoom.prototype.start.call(this); }
    legend() { // his team. How hard it is depends on how good he was, not on how many years he had to build it
      const c = this.star, t = { t: 'ST', e: '2020', gn: c.man.n + "'s team", rec: `${c.w}-${c.l}`, roster: c.ro, dy: c.dy, coach: c.co, sys: c.sys }; t.real = r1(98.5 + Math.max(0, c.top - 90) * .35 + Math.min(10, c.t) * .15 + (c.ring ? .5 : 0) - rateOf(t, 'nba')); return t;
    }
    endLeague(at) {
      const s = this.s, lg = s.results.lg, ok = won(lg.po[6]) === 0; lg.fin = at; s.gt = { ...s.gt, n: +ok }; s.po = null; s.deadline = null; s.phase = 'done'; s.results = { ...s.results, rows: [{ id: this.me, w: +ok, l: +!ok, s: lg.s[0], seed: 1, r: ok ? 4 : 0 }], ties: [], champ: this.me, order: [this.me] };
    }
  }

  /* Daily challenge: same five spins for everyone, no timer, no respins */
  class DailyRoom extends LocalRoom {
    constructor(me, day, saved, submit, wk) { // wk = {week, n} for a draft of the weekly challenge
      const d = wk ? weekly(wk.week, wk.n) : daily(day); super(me, { mode: d.mode, respins: 0, timer: 0, league: false, bench: false }, 0);
      this.day = day; this.spins = d.spins; this.four = d.coaches; this.submit = submit; this.s.daily = day; if (wk) this.s.wk = wk; this.start();
      const p0 = this.s.players[0]; if (saved?.sys != null) { p0.sys = saved.sys; this.next('system'); } if (saved?.coach) { p0.coach = saved.coach; this.next('coach'); }
      if (saved?.coach && saved.picks) for (const k of saved.picks) { const p = this.s.players[0]; p.roster = seat(p.roster, k) || p.roster; p.picks.push({ id: k, r: p.picks.length + 1 }); if (this.s.round < 5) this.round(this.s.round + 1); }
      if (saved?.coach && saved.roster) this.s.players[0].roster = saved.roster;
      if (count(this.s.players[0].roster) === 5) this.finish();
    }
    async spin() { const p = this.need(this.me); if (p.spin) return; const d = this.spins[this.s.round - 1]; p.spin = { t: d.team, e: d.era, n: 1, k: 'both' }; this.emit(); }
    async coachSpin() { const p = this.p(this.me); if (p.cs) throw Error('No respins in this one'); p.cs = { ...this.four, n: 1 }; this.emit(); }
    async respin() { throw Error('No respins in this one'); }
    async finish() {
      let s = this.s; const p = s.players[0], ids = p.picks.map(k => k.id), st = strength(ids, s.settings.mode, p); s.phase = 'saving'; s.deadline = null;
      let res; try { res = await this.submit?.(ids, p.roster, p.sys, p.coach); } catch (e) { this.err = e.message; }
      await null; s = this.s; // emit() swaps the state object while we wait
      const g = res?.mine?.g || seasonFixed(st.s, s.settings.mode, Math.random, coachShift(s.settings)), w = g.split('W').length - 1;
      s.phase = 'done'; s.results = { at: this.now() + 700, rows: [{ id: p.id, g, w, l: 82 - w, s: +st.s.toFixed(1) }], ties: [], champ: p.id, order: [p.id], ...(s.wk ? { b: themeBonus(s.wk.week, ids) } : {}) }; this.emit();
    }
  }
  /* "Beat my team": the same five spins and the same four coaches as somebody else. Their team joins at the end, and both records
     are worked out the same way with no luck, so it only comes down to the picks. The whole challenge fits in the link. */
  const b36 = n => n.toString(36), un = x => parseInt(x, 36);
  function packTeam(p, tank) { // ids in the order they were drafted, where each one plays, system, coach, the four coaches on offer
    const five = Object.values(p.r0 || p.roster), ids = p.picks.map(k => k.id).filter(i => five.includes(i)); if (ids.length !== 5) return null; const eras = erasFor(P[ids[0]].mode), cs = p.cs?.c?.includes(p.coach) ? p.cs : null; if (p.sys != null && !cs) return null;
    return ['1', ids.map(b36).join('-'), ids.map(i => SLOTS.findIndex(x => (p.r0 || p.roster)[x] === i)).join(''), tank ? 1 : 0, ...(p.sys == null ? [] : [p.sys, b36(p.coach), eras.indexOf(cs.e), cs.c.map(b36).join('-')])].join('.');
  }
  function unpackTeam(code) { // null if anything about it is off
    try {
      const [v, a, at, tank, sys, coach, era, four] = String(code).split('.'), ids = a.split('-').map(un), mode = P[ids[0]].mode, roster = {}; if (v !== '1' || ids.length !== 5 || new Set(ids.map(i => P[i].person)).size !== 5 || ids.some(i => P[i].mode !== mode)) return null;
      ids.forEach((id, k) => roster[SLOTS[+at[k]]] = id); if (count(roster) !== 5 || !legal(roster)) return null;
      const t = { mode, tank: tank === '1', roster, picks: ids.map((id, k) => ({ id, r: k + 1 })) }; if (sys === undefined) return t;
      const c = four.split('-').map(un), e = erasFor(mode)[+era]; if (!SYSTEMS[sys] || c.length !== 4 || !e || !c.includes(un(coach)) || c.some(i => COACH[i]?.mode !== coachMode(mode))) return null;
      return { ...t, sys: +sys, coach: un(coach), cs: { e, c, n: 1 } };
    } catch { return null; }
  }
  const fixedWins = (p, mode, tank) => { const st = strength(Object.values(p.roster), mode, p); return { s: +st.s.toFixed(2), w: Math.round(82 * winP(st.s, mode, coachShift({ mode, coach: p.sys != null, tank }))) }; };
  class BeatRoom extends LocalRoom {
    constructor(me, ch) { // ch = unpackTeam() plus the name of whoever sent it
      super(me, { mode: ch.mode, respins: 0, timer: 0, league: false, luck: 'none', tank: ch.tank, coach: ch.sys != null, moves: false, bench: false }, 0); this.ch = ch; this.s.beat = { name: ch.name, w: fixedWins(ch, ch.mode, ch.tank).w }; this.start();
    }
    async start() { this.s.players = this.s.players.filter(p => p.id !== 'rival'); return super.start(); }
    async spin() { const p = this.need(this.me); if (p.spin) return; const q = P[this.ch.picks[this.s.round - 1].id]; p.spin = { t: q.team, e: q.era, n: 1, k: 'both' }; this.emit(); }
    async coachSpin() { const p = this.p(this.me); if (p.cs) throw Error('No respins in a challenge'); p.cs = { ...this.ch.cs }; this.emit(); }
    async respin(what) { if (what !== 'free') throw Error('No respins in a challenge'); return super.respin(what); }
    finish() {
      const s = this.s, ch = this.ch, tank = ch.tank; s.players = [...s.players, { id: 'rival', name: ch.name, roster: ch.roster, picks: ch.picks, sys: ch.sys, coach: ch.coach, cs: ch.cs }]; s.phase = 'done'; s.deadline = null;
      const rows = s.players.map(p => { const f = fixedWins(p, ch.mode, tank); return { id: p.id, g: scatter(f.w, Math.random), w: f.w, l: 82 - f.w, s: f.s }; }).sort((a, b) => (b.w - a.w || b.s - a.s) * (tank ? -1 : 1) || (a.id === 'rival' ? 1 : -1));
      s.results = { at: this.now() + 1200, rows, ties: [], champ: rows[0].id, order: rows.map(r => r.id) };
    }
  }
  window.RTT = { BODY, FRAIL, bodyOf, bodyUp, WAYS, notesFor, duoOn, mates, pairUp, duoTable, AUC, aucOn, lotTime, going, benchOn, roundsIn, have, place, benchOf, D, P, SLOTS, combos, comboOf, teamInfo, eraLabel, seasonLabel, slotsOf, fitsSlot, count, seat, solve, legal, strength, winP, expected, coachShift, seasonFixed, DEFAULTS, PRESETS, erasFor, daily, hash, WEEKLY, weekOf, weekStart, themeOf, weekly, themeBonus, LocalRoom, PassRoom, DynastyRoom, friendSide, DYN, capOf, yearsOf, termsOf, ME, RIV, SKILLS, KINDS, ARCH, STEPS, TOP, WEAK, SIDE, LEG, moveSize, moveText, oldArc, arcSlots, arcPool, arcName, startSkills, SCOUTS, learning, train, addArc, tallFor, MENHT, makeMe, scoutMe, GauntletRoom, StarRoom, STAR, packStar, unpackStar, GT, LEGENDS, DREAM, DT, legendNo, legendAt, STARS, bounce, market, restore, DailyRoom, FIT, STYLES, feet, SYSTEMS, asks, askText, COACH, TEAMS, DAYS, match, edge, beat, table, reached, coachBoost, fitBoost, fitAvg, grade, BEATS, losesTo, matchup, upper, clash, clashWhy, styled, look, lookAvg, hits, bestSys, squad, rivals, playSeason, playDays, openRound, playGame, roundsDone, roundOf, over, pairs, seriesOdds, staffMove, guardOf, bestGuard, defense, durable, gain, hear, lean, sure, advisers, gameKey, manKey, takes, keptFor, gameLean, manLean, calls, swapIn, offers, rateOf, before, bestPair, tradeOn, staffOn, clutchOn, guessOn, contestOn, momentsOn, cupOn, injOn, hurt, ILLS, PAIN, SCAR, EARLY, TOUGH, GONE, stepIn, nightOf, canStart, winsFor, playing, moment, MOMENTS, momentText, SAFE, UPSIDE, DOWNSIDE, QUARTER, DUNKS, DK, dunkWorth, dunkScore, bestDunk, dunkSum, botDunk, THREE, threeStep, tallyThree, botThree, byRound, marksman, HOT, needs, series, CLOSE, DUEL, TIMEOUT, did, BRK, PAUSE, LIVE, SHOTCLOCK, BLOCK, HANG, big, shooter, touch, tipped, pay, PAYCAP, PAY, GP, GMIN, FORM, SWAPS, STAFFTIME, HALF, inLg, star, won, rank, TIME, EDGE, packTeam, unpackTeam, fixedWins, BeatRoom };
})();
