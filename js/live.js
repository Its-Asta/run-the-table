/* The last five minutes of a game that could knock somebody out: 22 possessions, one every BEAT milliseconds, and always the same for everyone in the room.
   Which story it tells depends on who's better and on the luck of the night (X and L, see playGame() in js/engine.js). A clear favourite mostly cruises or has to hold on, even teams mostly
   trade baskets, and an upset only comes when the night brings one. Timeouts and the big call change the plays from there on. The score with a few seconds left is always ends(), however late
   somebody made up his mind, and the box score shows the same one. */
(function () {
  const { P, SLOTS, hash, stepIn, inLg: teamAt, guardOf, CLOSE, did, BRK } = window.RTT;
  const rng = seed => () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const BEAT = 850, BEATS = 22, HALT = BRK / BEAT, five = t => SLOTS.map(x => P[t.roster[x]]), id = (lg, k, j) => lg.z + '.q' + k + '.' + j;   // the big call comes before possession HALT
  const SLOPE = 5.2, helped = f => [0, 1].map(i => did(f & (1 << 1 + i | 1 << 5 + i | 1 << 7 + i | 1 << 10 - i)) * (i ? -1 : 1));   // how much a and b were helped: by their own good decisions and by the other bench's mistakes
  const gap = M => { const a = Math.abs(M); if (a < CLOSE) return 1; const p = 3 + (a - CLOSE) * SLOPE; return Math.floor(p < WIDE ? p : WIDE + (p - WIDE) * .6); }, WIDE = 20;   // how many points are between them. No limit, but from 20 on every step is smaller, so 30 is a real blowout and 40 is rare

  /* ---------- which story ---------- */
  function story(X, L, r) { // q = the team it's about
    const M = X - L, w = M >= 0 ? 0 : 1, fav = X >= 0 ? 0 : 1, g = gap(M), s = Math.min(1, Math.abs(X) / 1.1), e = 1 - s, up = w !== fav;   // s = how clear the favourite is, up = the other team wins
    const W = g >= WIDE ? { cruise: 3, take: 1.6 } : g > 7 ? up ? { upset: .6 + 4 * s, take: 1.3, cruise: 1.2 * e, open: 2.4 * e } : { cruise: .8 + 5 * s, take: 1.4 - .5 * s, open: 2.4 * e }
      : g > 2 ? { scare: .5 + 2.6 * s, back: 1.3, swap: .2 + 2.6 * e, take: 1.3 - .4 * s, rock: .9, upset: up ? 2 * s : 0 }
      : { scare: .8 + 2 * s, back: 1.5, swap: .4 + 2.8 * e, rock: 1.2, take: .9 };
    let t = r() * Object.values(W).reduce((a, b) => a + b, 0); const kind = Object.keys(W).find(k => (t -= W[k]) < 0) || 'swap', h = r();
    return { kind, w, g, q: kind === 'scare' ? h < .5 + .5 * s ? fav : 1 - fav : kind === 'back' ? h < .5 + .25 * s ? fav : 1 - fav : kind === 'take' ? g > 6 || h < .68 ? w : 1 - w : w };
  }
  function ends(lg, k, j, col, X, L, f, who) { // the score with a few seconds left. f = what people did, who = the team with the last shot (0 or 1), if it comes to one
    const M = X + did(f) - L, M0 = X - L, r = rng(hash(id(lg, k, j)) * 13 + 7), H = Math.round((col ? 68 : 101) + r() * (col ? 10 : 15)) - (story(X, L, rng(hash(id(lg, k, j)) * 29 + 11)).kind === 'rock' ? col ? 11 : 15 : 0) + Math.round(Math.max(0, gap(M0) - WIDE + 1) * .5), dif = (M, w) => w >= 0 ? w ? 1 : -1 : M >= 0 ? gap(M) : -gap(M), d0 = dif(M0, -1), more = dif(M, who) - d0, [a, b] = helped(f).map(v => Math.round(v * SLOPE)), up = Math.max(a, b + more);   // what people do only ever adds points, for one team or the other. Points that people already saw can't be taken back
    return [H + Math.min(0, d0) + up, H - Math.max(0, d0) + up - more];
  }
  /* ---------- how it goes, seen from team q: how far they're ahead after every possession ---------- */
  const line = p => Array.from({ length: BEATS + 1 }, (_, n) => { const i = Math.max(0, p.findIndex((x, h) => h === p.length - 2 || n <= p[h + 1][0])), [a, u] = p[i], [b, v] = p[i + 1]; return u + (v - u) * Math.min(1, Math.max(0, (n - a) / (b - a))); });
  function arc(kind, D, r) {
    const u = (a, b) => a + (b - a) * r();
    if (D >= WIDE) { const s = D - (kind === 'take' ? u(10, 14) : u(-4, 8)); return kind === 'take' ? line([[0, s], [4, s - .5], [13, D - u(1, 4)], [BEATS, D]]) : line([[0, s], [7, s + u(-1.5, 1.5)], [14, (s + D) / 2 + u(-1.5, 1.5)], [BEATS, D]]); }   // a blowout: it's one already, or somebody turns it into one
    if (kind === 'cruise') { const s = Math.min(17, Math.max(9.5, D + u(-2, 3))); return line([[0, s], [7, s + u(-1.5, 1.5)], [14, (s + D) / 2 + u(-1.5, 1.5)], [BEATS, D]]); }
    if (kind === 'scare') return line([[0, u(8.5, 11)], [3, u(9.5, 11.5)], [17, D > 5 ? 4 : D > 0 ? u(.5, 2) : u(-1, .5)], [BEATS, D]]);
    if (kind === 'back') return line([[0, u(-7, -4.5)], [8, u(-10, -8.5)], [18, D > 0 ? u(-.5, 1.5) : u(-3, -1.5)], [BEATS, D]]);
    if (kind === 'take') return D > 0 ? (s => line([[0, s], [4, s - .5], [13, Math.min(s + 8, D + 3)], [BEATS, D]]))(Math.max(-6, Math.min(2, D - u(6, 9)))) : line([[0, -7.5], [4, -9], [13, u(-1.5, .5)], [BEATS, D]]);
    if (kind === 'upset') return line([[0, u(-1.5, 1)], [8, u(7.5, 9.5)], [16, Math.max(3, Math.min(D - 1, 6))], [BEATS, D]]);
    if (kind === 'old') return line([[0, -2], [2, -2], [8, 5], [11, 5], [17, -2], [BEATS, D]]);
    return line([[0, u(-2, 3)], [BEATS, D]]);
  }
  const DRY = { rock: .8, take: .42, swap: .34, open: .38 };   // how often a possession brings nothing
  /* Finds the plays that follow T as closely as basketball allows and end on the right score. at = the score so far, from = the first possession that's still open, goal = the final score, or only the gap */
  function fill(E, from, at, goal, gapTo) {
    const W = 36, all = W * W, n0 = BEATS - from, back = []; let cost = new Float64Array(all).fill(Infinity); cost[0] = 0; const V = [0, 1, 2, 3], usual = [0, .04, .65, .31];
    for (let i = 0; i < n0; i++) {
      const n = from + i, s = E.side(n), share = !s && E.share || usual, next = new Float64Array(all).fill(Infinity), b = new Int8Array(all).fill(-1), step = s ? 1 : W, dry = E.dry(n, s), lock = E.lock[n], c = V.map((v, h) => -Math.log(h ? (1 - dry) * share[h] : dry) - E.luck[n * 4 + h] + (lock === 'no' && h || lock === 'yes' && !h ? 60 : 0)), wt = E.tight(n);
      for (let x = 0; x < all; x++) { const c0 = cost[x]; if (c0 === Infinity) continue; const d0 = at[0] - at[1] + Math.floor(x / W) - x % W; for (let h = 0; h < 4; h++) { const y = x + V[h] * step; if (s ? x % W + V[h] >= W : y >= all) continue; const d = d0 + (s ? -V[h] : V[h]) - E.T[n + 1], z = c0 + c[h] + wt * d * d; if (z < next[y]) { next[y] = z; b[y] = h; } } }
      cost = next; back.push(b);
    }
    let top = -1, best = Infinity; for (let x = 0; x < all; x++) { if (cost[x] === Infinity) continue; const a = at[0] + Math.floor(x / W), b = at[1] + x % W, z = cost[x] + 200 * (goal ? Math.abs(a - goal[0]) + Math.abs(b - goal[1]) : Math.abs(a - b - gapTo)); if (z < best) { best = z; top = x; } }
    for (let i = n0 - 1; i >= 0; i--) { const n = from + i, h = back[i][top]; E.pts[n] = V[h]; top -= V[h] * (E.side(n) ? 1 : W); }
  }
  /* d = [X, L] of this game, or nothing when the database doesn't know about stories yet: then it's one run each and e is where it ends. who = f => the team that gets the last shot when people did f (-1 = nobody),
     on[i] = who team i put on the other team's star, nt[i] = team i's lineup tonight */
  function tale(lg, k, j, col, d, { who = () => -1, on = [], nt = [], e, big } = {}) { // big = { p: your own player, box: what he has with five minutes left, goal: what he's after, trip: it's a triple-double }: a big night, see DynastyRoom
    const m = lg.po[k], seed = hash(id(lg, k, j)), r = rng(seed * 17 + 3), N = [stepIn(teamAt(lg, m.a), nt[0]), stepIn(teamAt(lg, m.b), nt[1])], F = N.map(five), first = r() < .5 ? 0 : 1, side = n => (n + first) % 2;
    const S = d ? story(d[0], d[1], rng(seed * 29 + 11)) : { kind: 'old', q: r() < .5 ? 0 : 1 }, z = S.q ? -1 : 1, goal = f => d ? ends(lg, k, j, col, d[0], d[1], f, who(f)) : e, G0 = goal(1), D0 = G0[0] - G0[1], kind = S.kind, swap = kind === 'swap' || kind === 'open', till = kind === 'open' ? 12 : 15;
    let T = arc(kind, D0 * z, rng(seed * 41 + 23)).map(x => x * z); if (swap) { const lead = n => side(n) ? -1 : 1, end = line([[0, 0], [till, 0], [BEATS, D0]]); T = T.map((_, n) => n <= till ? n ? lead(n - 1) : -lead(0) : end[n]); }
    const lucky = rng(seed * 53 + 31), E = { kind, q: S.q, F, N, f: 1, T, side, pts: Array(BEATS).fill(0), lock: {}, heroes: [], luck: Array.from({ length: BEATS * 4 }, () => -Math.log(-Math.log(lucky() * .98 + .01)) * .75),
      dry: (n, s) => kind === 'take' && n >= 4 && n < 13 ? s === S.q ? .12 : .66 : DRY[kind] ?? .46, tight: n => swap && n < till ? .75 : kind === 'rock' ? .12 : .3 };
    const man = i => big && !i ? big.p : F[i].reduce((a, p) => p.pts > a.pts ? p : a); if (big) E.big = { ...big, ...(big.foe ? { foe: { ...big.foe, pull: n => n < HALT || E.fed == null ? .5 : E.fed ? .42 : .3 } } : {}), i: 0, from: HALT, pull: n => n < HALT ? PULL[0] : PULL[E.fed == null ? 1 : E.fed ? 3 : 2] }; if (kind === 'take') E.heroes.push({ i: S.q, from: 4, to: 12, p: man(S.q) });
    if (big && 't3' in big.goal) E.share = [0, .03, .47, .5];
    const c0 = Math.round(T[0]); fill(E, 0, [Math.max(0, c0), Math.max(0, -c0)], null, D0); const sum = to => { const x = [0, 0]; for (let n = 0; n <= to; n++) x[side(n)] += E.pts[n]; return x; }; E.start = sum(BEATS - 1).map((x, i) => G0[i] - x);
    const fix = []; E.at = n => sum(n).map((x, i) => x + E.start[i] + fix.reduce((a, q) => a + (n >= q.n ? q.v[i] : 0), 0));
    E.act = (n, i, what, good, out) => { // feed is the call on a big night: good = the team first, not good = everything for him, out = he sits down. team i did something after possession n: to (good = it stopped a run) or call (good = it was right)
      if (what === 'feed') { E.fed = !good; if (out) E.big.out = true; if (E.share && !good) E.share = [0, .02, .3, .68]; } E.f |= (what === 'to' ? good ? 2 : 32 : good ? 128 : 512) * (i + 1); const from = n + 1; if (from >= BEATS) return; const at = E.at(n), was = E.T, off = at[0] - at[1] - was[from], g = goal(E.f), last = g[0] - g[1] - was[BEATS], up = (good || what === 'to' ? 2.4 : what === 'feed' ? -.6 : -2) * (i ? -1 : 1), left = BEATS - from;
      E.T = was.map((x, h) => { if (h <= from) return x; const t = (h - from) / left; return x + off * (1 - t) + last * t + up * Math.min(1, (h - from) / 2) * (1 - t); });
      const next = (s, k = 1) => { for (let h = from; h < BEATS - 2; h++) if (side(h) === s && !--k) return h; }; const lock = (h, v) => { if (h != null) E.lock[h] = v; };
      if (what === 'to' && good) { lock(next(1 - i), 'no'); lock(next(1 - i, 2), 'no'); } else if (what === 'to') { const h = next(i); lock(h, 'yes'); if (h != null) E.heroes.push({ i, from: h, to: h, p: man(i) }); } else if (what === 'call') { lock(next(i), good ? 'yes' : 'no'); lock(next(1 - i), good ? 'no' : 'yes'); }
      E.heroes = E.heroes.map(x => what === 'to' && good && x.i !== i && x.to > n ? { ...x, to: n } : x); fill(E, from, at, g); ev = null; const end = E.at(BEATS - 1); if (end[0] !== g[0] || end[1] !== g[1]) fix.push({ n: from, v: g.map((v, h) => v - end[h]) });   // very rarely there aren't enough possessions left: then a point or two slips in while the whistle is on the screen
    };
    const guard = [0, 1].map(i => { if (!on[i]) return null; const us = N[i].roster, z = guardOf(us, N[1 - i].roster, on[i] - 1, col), l = [...F[i]]; [l[z.star], l[z.k]] = [l[z.k], l[z.star]]; return l; });
    let ev = null; E.late = () => { // the first possession with both benches on the floor, or 99. It's decided by then, and nothing they do can change who wins
      if (!d || big && E.fed) return 99; const L = n => { const [a, b] = E.at(n); return Math.abs(a - b); }; for (let n = HALT, ok = Math.min(...Array.from({ length: BEATS - HALT }, (_, x) => L(HALT + x))) >= 10; ok && n < BEATS - 2; n++) if (L(n - 1) >= (n < 15 ? OVER[0] : OVER[1])) return n; return 99;
    };
    Object.defineProperty(E, 'ev', { get: () => ev ||= window.Calls.plays(F, side, E.pts, E.start, hash(lg.z + '.c' + k + '.' + j) * 17 + 5, guard, E.heroes, E.big, { n: E.late(), six: N.map(t => P[t.six]) }) }); E.box = n => E.ev.slice(0, Math.max(0, n + 1)).reduce((a, x) => { for (const k in x.up) a[k] += x.up[k]; return a; }, { ...big?.box }); E.box2 = n => E.ev.slice(0, Math.max(0, n + 1)).reduce((a, x) => a + (x.up2?.pts || 0), big?.foe?.box.pts || 0); return E;
  }
  const OVER = [18, 15];   // a lead like this with two and a half minutes left, or a bit smaller one later on, and the starters sit down
  const PULL = [.55, .42, .25, 1];   // how often the ball finds him: in the first half of it, and then if you decide nothing, for the team or for him
  /* The big call on a big night: him or the team. The first answer is always him */
  const LIKE = { pts: ['Get him the ball every time', 'He takes every shot, and everybody knows it'], t3: ['Run him off every screen', 'He takes every shot, and they\'ll have two men on him'], reb: ['Everybody boxes out for him', 'Every rebound is his, but nobody gets back on defense'], ast: ['Everything goes through him', 'He passes every time, even when he\'s open himself'], stl: ['Let him gamble', 'He goes for every pass, and sometimes his man is all alone'], blk: ['Let him go for everything', 'He jumps at every shot, and sometimes he\'s late'] };
  function duelCall(E, nm, his) { // you against your rival: who has more, and what you do about it
    const n = HALT - 1, [a, b] = E.at(n), lead = a - b, x = E.box(n).pts, y = E.box2(n), up = lead > 0 ? `up ${lead}` : lead ? `down ${-lead}` : 'tied', word = x === y ? `${nm} and ${his} have ${x} each.` : `${his} has ${y}, ${nm} has ${x}.`;
    if (Math.abs(lead) > 15) return { q: `${word} And you're ${up}, so the game is over. Does he stay in?`, out: true, o: [['Finish the duel', 'He stays in until he has more. The others on the bench would like to play too'], ['Sit him down', 'The game comes first, and the game is decided. The benches get the last minutes']], why: ['Nobody leaves. Everybody wants to see this.', 'He sits down and never takes his eyes off the other bench.'] };
    return { q: `${word} You're ${up}. What do you do?`, o: [['Give me the ball', 'He goes at him every time. Your chance to win the game goes down a bit'], ['Put me on him', `He guards ${his} himself, so both of them score less. Your chance to win goes up a bit`]], why: ['He waves everybody out of the way.', 'He picks him up at half court.'] };
  }
  function nightCall(E, nm, his) {
    if (E.big.bye) { const [a, b] = E.at(HALT - 1); return { q: `His last home game. ${nm} has ${E.box(HALT - 1).pts}, and you're ${a > b ? `up ${a - b}` : a < b ? `down ${b - a}` : 'tied'}. How do you finish it?`, o: [['Every ball to him', 'That\'s what they all came for'], ['The way he always played', 'The open man gets the ball. It usually finds him anyway']], why: ['Twenty thousand people stand up, and nobody sits down again.', 'He points at the open man. Some things never change.'] }; }
    if (E.big.foe) return duelCall(E, nm, his); const n = HALT - 1, [a, b] = E.at(n), lead = a - b, x = E.box(n), g = E.big.goal, ks = Object.keys(g), left = ks.filter(k => x[k] < g[k]), N = window.Calls.NOUN, say = k => `${g[k] - x[k]} ${N[k][g[k] - x[k] === 1 ? 0 : 1]}`, up = lead > 0 ? `up ${lead}` : lead ? `down ${-lead}` : 'tied', list = left.map(say).join(' and '), k = left[0] || ks[0], trip = E.big.trip, have = trip ? 'a triple-double' : `${x[k]} ${N[k][x[k] === 1 ? 0 : 1]}`;
    const word = !left.length ? `${nm} has ${have}, and there are two and a half minutes left.` : trip ? `${nm} needs ${list} for a triple-double.` : `${nm} has ${have}. ${g[k] - x[k]} more for ${g[k]}.`;
    if (lead > 11) return { q: `${word} And you're up ${lead}. Does he stay in?`, out: true, o: [[left.length ? 'Leave him in' : 'One more minute', 'He keeps going for it. The others on the bench would like to play too'], ['Sit him down', 'His night is over. The bench gets the last minutes, and they love him for it']], why: ['He waves off the substitute. The crowd stands up.', 'He sits down with a towel over his head. The whole bench is on its feet.'] };
    return { q: `${word} You're ${up}. What do you do?`, o: [[LIKE[k][0], LIKE[k][1] + '. Your chance to win goes down a bit'], ['The game comes first', `${/reb|stl|blk/.test(k) ? 'Everybody does his own job' : 'The best shot wins, whoever takes it'}. Your chance to win goes up a bit`]], why: [left.length ? `Everybody in the building knows what's going on.` : 'He isn\'t finished yet.', 'He nods. First the game, then the numbers.'] };
  }
  /* What the number at the top says: how often team a really wins from here, worked out from 40,000 of these endings. A one-point lead is worth next to nothing */
  const KNOTS = [[-1, .52, .14], [5, .55, .18], [8, .52, .23], [11, .42, .33], [14, .37, .62], [17, .33, 1.65], [21, .17, 1.97]];
  function chance(X, f, lead, n) { const h = Math.max(1, KNOTS.findIndex(k => k[0] >= n)), [n0, a0, b0] = KNOTS[h - 1], [n1, a1, b1] = KNOTS[h], t = (n - n0) / (n1 - n0), d = Math.sign(lead) * Math.max(0, Math.abs(lead) - .8); return Math.max(.01, Math.min(.99, 1 / (1 + Math.exp(-(a0 + (a1 - a0) * t) * (X + did(f)) - (b0 + (b1 - b0) * t) * d)))); }

  /* ---------- the big call ----------
     Once a game, halfway through: a choice between two things, for team i. Which question comes up depends on the game, and the right answer on the two teams. Everything it depends on is on the buttons */
  const amount = (v, lo, hi) => v < lo ? 'not many' : v > hi ? 'a lot' : 'about average', add = (l, k) => l.reduce((a, p) => a + p[k], 0), many = ['None', 'Only 1', '2', '3', 'All 4'];
  function bigCall(E, i, n, X, { col, name, hide, doubled }) {
    const a = E.at(n), lead = a[i] - a[1 - i], us = E.F[i], them = E.F[1 - i], top = l => l.reduce((a, p) => p.pts > a.pts ? p : a), ev = E.ev.slice(0, n + 1), num = {}; ev.forEach(z => { if (z.i !== i) num[z.p.id] = (num[z.p.id] || 0) + z.v; });
    const hot = them.reduce((a, p) => (num[p.id] || 0) > (num[a.id] || 0) ? p : a), did_ = num[hot.id] || 0, quiet = ev.slice(-9).reduce((a, z) => a + z.v, 0) <= (E.kind === 'rock' ? 8 : 3), up = Math.abs(lead), by = `${up} point${up === 1 ? '' : 's'}`, r0 = x => Math.round(x);
    if (did_ >= 7) { const sh = them.filter(p => p !== hot && p.shoot).length, h = name(hot); return { k: 'hot', q: `${h} has ${did_} in the last three minutes. What do you do?`, good: sh < 2 ? 0 : 1, o: [['Double him', `${many[sh]} of the other four can shoot`], ['Live with it', 'One man on him, and nobody else gets a free look']],
      why: sh < 2 ? [`${h} has to give it up, and nobody else can hurt you.`, `${h} just keeps going. The others can't shoot, so you could have doubled him.`] : [`He finds the open man, and ${sh === 4 ? 'all four' : sh + ' of them'} can shoot.`, 'He gets his, but nobody else gets going.'] }; }
    if (quiet) { const [x, y] = [us, them].map(l => add(l, 'reb')), ok = x >= y; return { k: 'rock', q: 'Nobody can make a shot. Where do you get your points?', good: ok ? 0 : 1, o: [['Crash the boards', hide ? `You're the ${ok ? 'better' : 'weaker'} rebounding team` : `You get ${r0(x) === r0(y) ? x.toFixed(1) : r0(x)} rebounds a game, they get ${r0(x) === r0(y) ? y.toFixed(1) : r0(y)}`], ['Get back on defense', 'No second chances for you, no easy ones for them']],
      why: ok ? ['Second chances all over the place. You own the glass.', 'You leave points on the glass. You\'re the better rebounding team.'] : ['They get the rebound and run. They\'re bigger than you.', 'Everybody\'s back, and they get nothing easy.'] }; }
    const pre = r0(100 / (1 + Math.exp(-(i ? -X : X)))), best = pre >= 50;
    if (lead >= 5) return { k: 'up', q: `You're up ${by}. How do you finish it?`, good: best ? 1 : 0, o: [['Slow it down', 'Fewer shots left for both teams'], ['Go for the kill', `Keep playing. Your chance before the game was ${Math.max(1, Math.min(99, pre))}%`]],
      why: best ? ['You stop playing, and they get back into it. You were the better team, so keep going.', 'You\'re the better team, so more basketball is good for you.'] : ['The clock is your friend. They\'re the better team, and they\'re running out of time.', 'You run with the better team, and they like it.'] };
    if (lead <= -5) { const sh = us.filter(p => p.shoot).length, bl = add(them, 'blk'), three = sh - 2.5 > (4.2 - bl) / 1.5; return { k: 'down', q: `You're down ${by}. How do you get back?`, good: three ? 0 : 1, o: [['Let it fly from three', `${sh === 5 ? 'All' : sh || 'None'} of your five can shoot`], ['Attack the rim', hide ? `They block ${amount(bl, 3.5, 5)} shots` : `They block ${bl.toFixed(1)} shots a game, ${amount(bl, 3.5, 5)}`]],
      why: three ? ['Your shooters get going.', 'They were waiting for you at the rim. Your shooters were open.'] : [sh > 2 ? 'The threes don\'t fall, and the way to the rim was open.' : 'You don\'t have the shooters for that. The way to the rim was open.', 'You get to the rim, and they can\'t stop you there.'] }; }
    const s = top(us), as = add(us, 'ast'), v = (s.pts - (col ? 20.3 : 26.5)) / (col ? 2.5 : 3.5) - (doubled ? 2 : 0), w = (as - (col ? 14.9 : 24.3)) / (col ? 2.5 : 3.7), iso = v >= w, h = name(s);
    return { k: 'close', q: lead ? `You're ${lead > 0 ? 'up' : 'down'} ${by}. Who gets the ball?` : 'It\'s tied. Who gets the ball?', good: iso ? 0 : 1, o: [[`Give it to ${h}`, (hide ? 'He\'s your best scorer' : `${s.pts.toFixed(1)} points a game${s.pts > (col ? 23 : 30) ? ', one of the best' : s.pts < (col ? 18.5 : 23.5) ? ', not a lot for a star' : ''}`) + (doubled ? '. They have two men on him' : '')], ['Move the ball', hide ? `Your five get ${amount(as, col ? 13 : 22, col ? 17 : 27)} of assists`.replace('not many of', 'few').replace('a lot of', 'a lot of').replace('about average of', 'an average number of') : `Your five get ${r0(as)} assists a game, ${amount(as, col ? 13 : 22, col ? 17 : 27)}`]],
      why: iso ? [`${h} against anybody. That's what he's there for.`, `The ball goes everywhere but to ${h}.`] : [doubled ? 'Two men on him, and he has to force it.' : 'Everybody watches him, and the defense does too.', 'One more pass, and somebody\'s open.'] };
  }
  window.Live = { BEAT, BEATS, HALT, nightCall, story, ends, gap, tale, chance, bigCall };
})();
