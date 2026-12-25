/* Screens */
(function () {
  const { P, SLOTS, combos, comboOf, teamInfo, eraLabel, seasonLabel, slotsOf, fitsSlot, count, seat, strength, expected, DEFAULTS, PRESETS, erasFor, LocalRoom, DailyRoom, daily, FIT, STYLES, feet, SYSTEMS, asks, askText, COACH, PassRoom, restore, TEAMS, DAYS, match, edge, beat, table, coachShift, coachBoost, fitBoost, fitAvg, grade, BEATS, losesTo, matchup, hits, seriesOdds, pairs, star, TIME, HALF, SWAPS, FORM, hear, gain, calls, gameKey, manKey, swapIn, rateOf, rank, roundsDone, roundOf, over: ended, tradeOn, staffOn, hash, packTeam, unpackTeam, fixedWins, before, BeatRoom } = window.RTT, X = window.Extra;
  const Net = window.Net, SFX = window.SFX, preview = !!window.RTT_CONFIG?.preview;
  const $ = (q, r = document) => r.querySelector(q), $$ = (q, r = document) => [...r.querySelectorAll(q)], app = $('#app'), over = $('#over');
  const esc = s => String(s ?? '').replace(/[&<>"']/g, c => '&#' + c.charCodeAt(0) + ';');
  const store = { get(k, d) { try { return JSON.parse(localStorage.getItem('rtt.' + k)) ?? d; } catch { return d; } }, set(k, v) { try { localStorage.setItem('rtt.' + k, JSON.stringify(v)); } catch { } } };
  const calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
  const MODES = { nba: 'NBA', col: 'College', star: 'All-Stars' };
  const ICON = { back: '<path d="M15 5l-7 7 7 7"/>', sound: '<path d="M4 9v6h4l5 4V5L8 9zM17 9a4 4 0 010 6"/>', mute: '<path d="M4 9v6h4l5 4V5L8 9zM17 9l4 6M21 9l-4 6"/>', user: '<circle cx="12" cy="8" r="4"/><path d="M4 21c1-5 4-7 8-7s7 2 8 7"/>', x: '<path d="M6 6l12 12M18 6L6 18"/>', help: '<circle cx="12" cy="12" r="9"/><path d="M9.5 9.5a2.5 2.5 0 114 2c-1 .8-1.5 1.2-1.5 2.5M12 17v.1"/>', out: '<path d="M10 4H5v16h5M14 8l4 4-4 4M18 12H9"/>', get: '<path d="M12 4v11M7 10.5l5 5 5-5M5 20h14"/>', cup: '<path d="M7 4h10v5a5 5 0 01-10 0zM7 6H3.5c0 3.5 1.5 5 4 5M17 6h3.5c0 3.5-1.5 5-4 5M12 14v4M8 20.5h8"/>' };
  const icon = (n, act, label) => `<button class="icon" data-act="${act}" aria-label="${label}"><svg viewBox="0 0 24 24">${ICON[n]}</svg></button>`;
  const soundBtn = () => icon(SFX.on ? 'sound' : 'mute', 'mute', SFX.on ? 'Turn sound off' : 'Turn sound on');
  const top = (title, act = 'home') => `<div class="top">${icon('back', act, 'Back')}<h2>${title}</h2></div>`;
  const toast = (m, bad) => { const d = document.createElement('div'); d.className = 'toast' + (bad ? ' bad' : ''); d.textContent = m; const t = $('#toasts'); while ($$('.toast', t).length > 2) $('.toast', t).remove(); t.append(d); setTimeout(() => d.remove(), 2700); };
  const sheet = html => { over.innerHTML = `<div class="sheet" data-act="close-bg"><div role="dialog" aria-modal="true">${html}</div></div>`; $('.sheet button,.sheet input', over)?.focus({ preventScroll: true }); };
  const closeSheet = () => { if (app.hidden) { app.hidden = false; stage(back); } over.innerHTML = ''; };
  let back = 'home';
  const INK = '#0c1330', on = h => { const [r, g, b] = [1, 3, 5].map(i => { const v = parseInt(h.slice(i, i + 2), 16) / 255; return v <= .04 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; }); return .2126 * r + .7152 * g + .0722 * b > .19 ? INK : '#f5f7ff'; };   // readable text for any team colour
  const colors = t => { const st = document.body.style; if (!t) return ['--t1', '--t2', '--on1'].forEach(k => st.removeProperty(k)); st.setProperty('--t1', t.c1); st.setProperty('--t2', t.c2); st.setProperty('--on1', on(t.c1)); };
  window.RTT.on = on; const tint = c => `--c:${c};--f:${on(c)}`;
  const stage = v => { if (document.body.dataset.view !== v) scrollTo(0, 0); document.body.dataset.view = v; };   // flies the camera to this screen's spot on the court
  function splash(t) { // the court floods with the colours of the team you landed on
    const e = $('#splash'); if (calm) return colors(t); e.style.background = t.c1; const a = e.animate([{ transform: 'scale(0)' }, { transform: 'scale(9)' }], { duration: 620, easing: 'cubic-bezier(.5,0,.3,1)' }); a.onfinish = () => { if (view === 'draft') colors(t); };
  }
  /* small moves: slam one thing in, or turn a row of cards over one by one */
  const OUT = 'cubic-bezier(.16,.9,.25,1)', pop = (el, delay = 0) => { if (el && !calm) el.animate([{ transform: 'scale(1.55)', opacity: 0 }, { transform: 'none', opacity: 1 }], { duration: 300, delay, easing: 'cubic-bezier(.3,0,.2,1)', fill: 'backwards' }); };
  const deal = (els, gap = 70) => { if (!calm) [...els].forEach((el, i) => el.animate([{ transform: 'perspective(800px) translateY(46px) rotateX(-42deg)', opacity: 0 }, { transform: 'perspective(800px)', opacity: 1 }], { duration: 430, delay: i * gap, easing: OUT, fill: 'backwards' })); };
  const bump = el => { if (el && !calm) el.animate([{ transform: 'scale(1.07)', filter: 'brightness(1.6)' }, { transform: 'none', filter: 'none' }], { duration: 260, easing: OUT }); };
  const fresh = (key, id) => { A.fr ||= new Set(); const k = key + id; if (A.fr.has(k)) return false; A.fr.add(k); return true; };
  const KIT = ['#e8590c', '#2f6bff', '#12855a', '#b3261b', '#7a4be0', '#0f7f9c', '#9a6a00', '#c23a78', '#111827', '#5b6b1f', '#6d3a1c', '#8fa3c7'], PAL = ['#e8590c', '#2f6bff', '#12855a', '#b3261b', '#7a4be0', '#0f7f9c', '#9a6a00', '#c23a78'], PARTY = ['#ff7a1f', '#f5f7ff', '#3f74ff', '#ffc247'];
  const ava = (name, id, c = '') => { const k = room ? room.s.players.findIndex(p => p.id === id) : -1, tc = k >= 0 ? room.s.players[k].tc : id === me().id ? team.c : null; return `<span class="av ${c}" style="--c:${tc != null ? KIT[tc] : PAL[k >= 0 ? k % 8 : [...String(id)].reduce((a, x) => (a * 31 + x.charCodeAt(0)) >>> 0, 7) % 8]}">${esc((name || '?')[0].toUpperCase())}</span>`; };   // everyone in a room gets their own colour
  const BALL = $('.ball svg').outerHTML, HOOP = $('#hoop').outerHTML, drib = `<span class="drib">${BALL}</span>`;
  const jersey = (p, letter) => { const t = teamInfo(p.mode, p.team); return `<svg viewBox="0 0 44 44" aria-hidden="true"><path d="M13 4c1 6 3 8 9 8s8-2 9-8l6 2c-1 8 0 11 4 14v21H3V20c4-3 5-6 4-14z" fill="${t.c1}" stroke="${t.c2}" stroke-width="2.4"/><text x="22" y="33" text-anchor="middle" font-family="Sofia,Impact,sans-serif" font-size="19" fill="${on(t.c1)}">${letter}</text></svg>`; };
  const short = n => { const a = n.split(' '); return a.length < 2 ? n : a.slice(1).join(' ').replace(/ (Jr\.|Sr\.|II|III|IV)$/, ''); };
  const tile = n => { const x = esc(short(n)); return x.length > 9 ? `<small class="tiny">${x}</small>` : x; };
  const busy = new Set();
  async function run(key, f) { if (busy.has(key)) return; busy.add(key); try { return await f(); } catch (e) { if (e.message === 'TAKEN' || e.message === 'HIRED') { SFX.taken(); toast(e.message === 'HIRED' ? 'Too late, someone just hired him' : 'Too late, he just got taken. Pick again!', true); } else if (!e.shown) toast(e.message, true); } finally { busy.delete(key); } }

  let off = false, hoop = null, team = store.get('team', { n: '', c: null }), crew = store.get('crew', null)?.map(x => typeof x === 'string' ? { n: x } : x) || null, pbots = store.get('pbots', 0);   // off = no connection right now
  let room = null, view = '', A = {}, settings = { ...DEFAULTS, ...store.get('settings', {}) }, bots = store.get('bots', 3);
  const who = () => Net.user?.name ? Net.user : off ? store.get('user', null) : null;   // offline, we still know who you are
  const me = () => ({ ...(who() ? { id: who().id, name: who().name } : { id: 'me', name: store.get('name', 'You') }), ...(team.n ? { tn: team.n } : {}), ...(team.c != null ? { tc: team.c } : {}) });
  const today = () => new Date().toISOString().slice(0, 10);   // the daily challenge flips at midnight UTC for everyone

  /* ---------- home ---------- */
  const MI = { pass: '<rect x="6.5" y="2" width="11" height="20" rx="2.4" fill="currentColor"/><path d="M9.5 12h5M12.5 9.5l2.5 2.5-2.5 2.5" stroke="#f5f7ff" stroke-width="1.9" fill="none" stroke-linecap="round" stroke-linejoin="round"/>', crew: '<g fill="currentColor"><circle cx="8" cy="8" r="4"/><circle cx="17.5" cy="9.5" r="3"/><path d="M1 21c0-5 3-8 7-8s7 3 7 8zM16.5 21h6.5c0-4-2-7-5.5-7-.8 0-1.5.2-2 .4 1 1.8 1.5 4 1 6.6z"/></g>', join: '<path fill="currentColor" d="M3 6h18v4a2 2 0 000 4v4H3v-4a2 2 0 000-4z"/><path d="M14 7.5v9" stroke="#f5f7ff" stroke-width="2" stroke-dasharray="2 2"/>', solo: '<path fill="currentColor" d="M11 2h2v3h5a3 3 0 013 3v9a3 3 0 01-3 3H6a3 3 0 01-3-3V8a3 3 0 013-3h5z"/><g fill="#f5f7ff"><circle cx="8.5" cy="11" r="2"/><circle cx="15.5" cy="11" r="2"/><path d="M8 15h8v2H8z"/></g>', fire: '<path fill="#ff7a1f" d="M13 1c1 5 7 7 7 14a8 8 0 01-16 0c0-4 2-6 4-9 0 3 1 4 2 4 2-1 3-5 3-9z"/><path fill="#ffc247" d="M12.5 12c.5 3 3 3.5 3 6a3.5 3.5 0 01-7 0c0-2 1.5-3 4-6z"/>', daily: '<path fill="currentColor" d="M6 2h3v2h6V2h3v2h3v17H3V4h3z"/><path d="M12 8.5l1.3 2.8 3 .4-2.2 2.1.6 3-2.7-1.5-2.7 1.5.6-3-2.2-2.1 3-.4z" fill="#f5f7ff"/>' };
  const mi = k => `<svg viewBox="0 0 24 24" aria-hidden="true">${MI[k]}</svg>`;
  function home() {
    room = null; view = 'home'; closeSheet(); colors(); stage('home'); store.set('room', null);
    if (!$('#hm')) { hoop = null; app.innerHTML = `<div class="home"><header id="hh"></header>${HOOP}<p class="tag" id="tag">Pick a system. Hire a coach. Draft five. Win it all.</p><div class="menu" id="hm"></div></div>`; }
    hoop ||= window.Hoop.attach($('#hoop'), { best: store.get('streak', 0), save: n => store.set('streak', n), burst, confetti }); $('#hm').removeAttribute('aria-hidden'); homeBits();
  }
  function homeBits() { // the parts of the home screen that change, without closing whatever is open on top
    if (!$('#hm')) return; const u = who(), invites = Net.box.requests || 0, mine = store.get('daily.' + today()), days = streak();
    paint('tag', learned() ? 'Pick a system. Hire a coach. Draft five. Win it all.' : '<button class="btn sm" data-act="guide">New here? Play a guided first game</button>');
    paint('hh', `${u?.name ? `<span class="row grow" style="gap:9px;padding-left:6px">${ava(u.name, u.id)}<b style="overflow:hidden;text-overflow:ellipsis">${esc(u.name)}</b></span>` : ''}${off ? '<b class="offl">Offline</b>' : ''}${canGet() ? icon('get', 'install', 'Add to Home Screen') : ''}${icon('cup', 'cups', 'Trophy room')}${icon('help', 'help', 'How to play')}${soundBtn()}${icon('user', 'account', 'Your account')}`);
    paint('hm', `<button class="btn go wide" data-act="new-room">${mi('crew')}Play with friends</button><button class="btn" data-act="join">${mi('join')}Join a room</button><button class="btn" data-act="pass">${mi('pass')}Pass and play</button>
      <button class="btn" data-act="solo">${mi('solo')}Solo</button><button class="btn" data-act="daily">${mi('daily')}Daily${mine?.w != null ? ` <b class="small">${mine.w}-${82 - mine.w}</b>` : days ? ` <b class="small days" aria-label="${days} days in a row">${mi('fire')}${days}</b>` : ''}</button><button class="btn" data-act="friends">${mi('crew')}Friends${invites ? ` <span class="dot">${invites}</span>` : ''}</button>`);
  }
  function streak() { // days in a row with a daily played, ending today or yesterday
    const day = b => new Date(Date.now() - b * 864e5).toISOString().slice(0, 10), did = b => store.get('daily.' + day(b), null)?.w != null; let n = 0, b = did(0) ? 0 : 1; while (did(b)) { n++; b++; }
    const srv = store.get('days', null); return Math.max(n, srv && who()?.id === srv.u && (srv.d === day(0) || srv.d === day(1)) ? srv.n : 0);
  }
  if (store.get('learned', null) === null) store.set('learned', !!(store.get('settings', null) || store.get('user', null) || store.get('crew', null) || store.get('bots', null)));   // somebody who has played before doesn't need the tips
  const learned = () => store.get('learned', false);
  function intro() { // the scoreboard counts up to a perfect season
    const el = $('#hl'), t0 = performance.now(); if (calm || !el) return; const f = t => { if (!el.isConnected || hoop?.shots) return; const x = Math.min(1, (t - t0) / 1300); el.textContent = Math.round(82 * (1 - (1 - x) ** 3)) + '-0'; if (x < 1) requestAnimationFrame(f); }; requestAnimationFrame(f);
  }
  const pickOne = a => a[Math.floor(Math.random() * a.length)];
  const HELP = `<div class="row"><h2 class="grow">How to play</h2>${icon('x', 'close', 'Close')}</div><p>Pick a system, hire a coach and two assistants, draft five players from random teams and eras, then try to win a 16-team league.</p><button class="btn go" data-act="guide">Play a guided game</button><div class="faq">${[
    ['The draft', 'You spin a random team and era, then take one player from it. Five rounds, one player at each position. Once a player is drafted, he\'s gone for the whole room. You get one team respin and one era respin per game, and if nobody left fits your lineup, the next spin is free. Tap two spots on the court to swap players.'],
    ['Systems', 'Each system asks your five for three things, like 4 shooters or 46+ points inside. Hit them for a boost, miss them and you pay. Every player also gets a grade from A to F for your system.'],
    ['Coaches', 'You land on an era and see four coaches. A coach\'s card lists every system he makes better. If yours isn\'t on it, he makes your team worse. You get one coach respin.'],
    ['Assistant coaches', 'You hire two of six. They don\'t change your rating. They give you advice at the trade deadline and before every playoff game. If a coach knows the other team\'s system 80 out of 100, he\'s right about 80% of the time. So hire two who know different systems, and when they disagree, trust the one who knows that system better. You can always ignore them both.'],
    ['Matchups', 'Every system beats two others and loses to two. At full strength that turns an even game into 58-42, but you only get all of it if your team hits all three of its demands.'],
    ['Bonuses and penalties', 'You get a boost for things like a playmaker, a shot blocker or 4 shooters. You lose points for no spacing, being too small, or five players who all need the ball. Tap any bonus on the results screen to see what it means.'],
    ['The league', 'The other teams are real squads like the 1990s Bulls, built from players nobody drafted and rated on how good that team really was. Everyone plays 82 games and the top 8 make the best-of-7 playoffs.'],
    ['Trade deadline', 'After 41 games, up to three teams call with an offer, and you can offer trades to anyone in the room. You can make two trades. The man you get might be hurt (3 rating points off for the rest of the year) or about to catch fire (1.5 on), and only your assistants have an idea which.'],
    ['Playoff games', 'You make a call before every game. On any night the other team might be tired (<b>push the pace</b>), looking to run (<b>slow it down</b>), leaning on one man (<b>double their star</b>) or ready for all of it (<b>play it straight</b>). The right trick turns an even game into about 67-33 for you, and the wrong one into 39-61. Playing it straight never hurts you. You can also <b>switch systems</b> for a game, which costs 1.5 rating points. In a hurry? Let your staff call the rest of the series.'],
    ['Challenge a friend', 'After a game, tap Challenge a friend. They get your five spins and your four coaches and try to beat your record. They don\'t need an account.'],
    ['Without internet', 'Solo, Pass and play, the daily, challenges and the hoop all work offline. Rooms with friends need a connection.'],
    ['The numbers', 'Stats are a player\'s best season for that team in that era. Steals and blocks weren\'t counted before 1973-74, so older players show an estimate marked with ~. Awards and playoff box scores are simulated from those numbers.']].map(([a, b]) => `<details><summary>${a}</summary><p>${b}</p></details>`).join('')}</div>`;

  /* ---------- offline and Home Screen ---------- */
  let ask = null; const web = !preview && /^http/.test(location.protocol), apple = /iPhone|iPad|iPod/.test(navigator.userAgent) || (/Mac/.test(navigator.platform) && navigator.maxTouchPoints > 1), asApp = matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;
  const canGet = () => web && !asApp && !!(ask || apple);
  addEventListener('beforeinstallprompt', e => { e.preventDefault(); ask = e; homeBits(); }); addEventListener('appinstalled', () => { ask = null; keep(); homeBits(); });
  async function keep() { try { if (web && navigator.storage?.persist && !(await navigator.storage.persisted())) await navigator.storage.persist(); } catch { } }   // ask the browser not to clear the saved copy
  async function install() {
    if (ask) { const a = ask; a.prompt(); if ((await a.userChoice).outcome === 'accepted') { ask = null; homeBits(); } return; }
    sheet(`<div class="row"><h2 class="grow">Add to Home Screen</h2>${icon('x', 'close', 'Close')}</div><ol class="steps"><li>Tap your browser's <b>Share</b> button.</li><li>Choose <b>Add to Home Screen</b>, then <b>Add</b>.</li><li>Open the game from its new icon once while you have internet. After that it works offline too.</li></ol><p class="dim small">The Home Screen version keeps its own sign-in, so you'll sign in once more there.</p>`);
  }
  const offSheet = () => sheet(`<div class="row"><h2 class="grow">You're offline</h2>${icon('x', 'close', 'Close')}</div><p>Rooms, friends and accounts need internet. Everything here still works:</p><button class="btn go" data-act="pass">Pass and play</button><button class="btn" data-act="solo">Solo vs bots</button><button class="btn line" data-act="retry">Try to connect again</button>`);
  async function connect() { // sign back in, or find out that there's no internet
    if (!Net.ready) return; try { await Net.boot(); off = false; if (Net.user?.name) { store.set('user', { id: Net.user.id, name: Net.user.name, guest: !!Net.user.guest }); teamSync(); } else store.set('user', null); sendDaily(); } catch (e) { if (e.off) off = true; else toast(e.message, true); }
    homeBits();
  }
  addEventListener('offline', () => { off = Net.ready; homeBits(); }); addEventListener('online', () => { if (off) connect(); });
  document.addEventListener('visibilitychange', () => { if (!document.hidden && off && navigator.onLine !== false) connect(); });
  async function sendDaily() { // a daily played without a connection goes on the leaderboard once there is one
    if (!Net.user?.name || Net.user.guest) return;
    for (const back of [0, 1]) { const d = new Date(Date.now() - back * 864e5).toISOString().slice(0, 10), k = 'daily.' + d, v = store.get(k, null); if (!v?.unsent || v.w == null) continue; try { await Net.rpc('daily_submit', { d, ids: v.picks, lineup: v.roster, sys: v.sys, coach: v.coach }); store.set(k, { ...v, unsent: false }); toast('Your daily score is on the leaderboard'); if (view === 'dailyb') dailyBoard(); } catch (e) { if (!e.off) store.set(k, { ...v, unsent: false }); } }
  }
  /* a solo or pass-and-play game is saved as it goes, so a reload doesn't lose it */
  const DATA = Object.keys(P).length + ':' + combos.length;
  const saveLocal = r => { if (r.solo && !r.s.daily && !r.s.beat) store.set('local', r.s.phase === 'done' || r.s.phase === 'lobby' ? null : { ...r.save(), data: DATA, at: Date.now() }); };
  const savedGame = () => { const d = store.get('local', null); return d && d.v === 2 && d.data === DATA && Date.now() - d.at < 432e5 ? d : null; };

  /* ---------- settings form ---------- */
  const seg = (k, opts, cur, dis) => `<div class="seg">${opts.map(([v, l]) => `<button data-set="${k}" data-v='${JSON.stringify(v)}' aria-pressed="${JSON.stringify(v) === JSON.stringify(cur)}" ${dis ? 'disabled' : ''}>${l}</button>`).join('')}</div>`;
  const MODEI = { nba: '<svg viewBox="0 0 40 40" aria-hidden="true"><circle cx="20" cy="20" r="17" fill="#e0601a"/><path d="M3 20h34M20 3v34M8 8c8 7 8 17 0 24M32 8c-8 7-8 17 0 24" stroke="#0c1330" stroke-width="2.4" fill="none"/></svg>', col: '<svg viewBox="0 0 40 40" aria-hidden="true"><path d="M7 3v34" stroke="#b4c0e8" stroke-width="4" stroke-linecap="round"/><path d="M9 7l29 9-29 10z" fill="#e5352b"/><path d="M14 12.5v8M19 14v5" stroke="#f5f7ff" stroke-width="2.6"/></svg>', star: '<svg viewBox="0 0 40 40" aria-hidden="true"><path d="M20 2l5.4 11.6 12.6 1.5-9.3 8.7 2.4 12.6L20 30.2 8.9 36.4l2.4-12.6L2 15.1l12.6-1.5z" fill="#ffc247"/><path d="M20 2l3.9 13.500L20 20zM20 20l9 16.4L20 30.2z" fill="#0c133033"/></svg>' };
  const RULES = ['stats', 'respins', 'timer', 'ban', 'steal', 'tank', 'dupes'];
  const presetOf = s => Object.keys(PRESETS).find(k => { const t = { ...DEFAULTS, ...PRESETS[k] }; return RULES.every(r => t[r] === s[r]); });
  function form(s, solo) {
    const o = (t, d, body) => `<div class="opt"><b>${t}<span>${d}</span></b>${body}</div>`, yn = [[false, 'Off'], [true, 'On']], er = s.eras || [], neu = 'staff' in s, lg = s.league !== false && !s.tank;   // neu is false on a database that hasn't been updated yet
    return o('Players', '', seg('mode', Object.entries(MODES).map(([k, v]) => [k, MODEI[k] + v]), s.mode)) +
      o('Style', { Classic: 'the normal rules', 'Ball Knowledge': 'no stats shown', 'No Mercy': 'no stats, no respins, 15 seconds', Chaos: 'bans, steals and unlimited respins', Tank: 'worst record wins' }[presetOf(s)] || 'your own mix', `<div class="seg">${Object.keys(PRESETS).map(k => `<button data-preset="${k}" aria-pressed="${presetOf(s) === k}">${k}</button>`).join('')}</div>`) +
      (solo === 'pass' ? o('Bots', 'to fill the room', seg('bots', [0, 1, 2, 4, 6].filter(n => n + crew.length <= 8).map(n => [n, n ? '' + n : 'None']), pbots)) : solo ? o('Bots', '', seg('bots', [[1, '1'], [3, '3'], [5, '5'], [7, '7']], bots)) : '') +
      o('Eras', er.length ? '' : 'all of them', `<div class="seg">${erasFor(s.mode).map(e => `<button data-era="${e}" aria-pressed="${er.includes(e)}">${eraLabel(e)}</button>`).join('')}</div>`) +
      `<details ${A.more ? 'open' : ''}><summary class="btn line sm" data-act="more">Change the rules</summary><div class="stack" style="gap:18px;padding-top:16px">` +
      o('Player stats', '', seg('stats', [[true, 'Shown'], [false, 'Hidden']], s.stats)) + o('Respins', 'per game, team and era', seg('respins', [[0, 'Off'], [1, '1 each'], [-1, 'Unlimited']], s.respins)) +
      o('Timer', solo === 'pass' ? 'per turn' : 'per round', seg('timer', [[15, '15s'], [30, '30s'], [60, '60s'], [0, 'Off']], s.timer)) + o('Systems and coaches', 'choose both before the draft', seg('coach', yn, s.coach)) + o('Ban phase', 'everyone bans one player first', seg('ban', yn, s.ban)) + o('Steal card', 'once a game, take someone else\'s pick', seg('steal', yn, s.steal)) +
      (s.tank ? '' : o('Season', s.league !== false ? '16 teams, then best-of-7 playoffs' : 'no games against each other', seg('league', [[true, 'League and playoffs'], [false, 'Best record']], s.league !== false)) + (lg && neu ? o('Trade deadline', 'offers after 41 games', seg('trade', yn, !!s.trade)) + o('Playoff games', s.moves !== false ? 'you make a call before each one' : 'they play themselves', seg('moves', [[true, 'Coach them'], [false, 'Just watch']], s.moves !== false)) + (s.coach && (s.trade || s.moves !== false) ? o('Assistant coaches', 'two men with advice, right or wrong', seg('staff', yn, !!s.staff)) : '') : '')) + o('Luck', { real: 'upsets happen', low: `the ${s.tank ? 'worse' : 'better'} team usually wins`, none: `the ${s.tank ? 'lowest' : 'highest'} rating always wins` }[s.luck], seg('luck', [['real', 'Realistic'], ['low', 'Low'], ['none', 'None']], s.luck)) + o('Tank mode', 'worst record wins', seg('tank', yn, s.tank)) + o('Drafted players', '', seg('dupes', [[false, 'Gone for everyone'], [true, 'Can repeat']], s.dupes)) + '</div></details>';
  }
  const summary = s => [MODES[s.mode], presetOf(s) || 'Custom rules', s.eras.length ? [...s.eras].sort().map(eraLabel).join(', ') : 'all eras', s.timer ? s.timer + ' seconds' : 'no timer', s.league && !s.tank ? 'league and playoffs' : 'best record wins', ...(s.coach ? [] : ['no coaches']), ...(tradeOn(s) ? ['trade deadline'] : []), ...({ low: ['low luck'], none: ['no luck'] }[s.luck] || [])].join(', ');
  function setup(solo) { view = 'setup'; A.solo = solo; colors(); stage('setup'); app.innerHTML = `<div class="page">${top(solo ? 'Solo vs bots' : 'New room')}<div id="kit">${kitRow()}</div><div class="stack" id="form" style="gap:20px">${form(settings, solo)}</div><button class="btn go" data-act="${solo ? 'go-solo' : 'go-room'}">${solo ? 'Tip off' : 'Create room'}</button></div>`; }
  /* team names and colours */
  const kitDot = (c, k) => `<i class="kit" style="--c:${c != null ? KIT[c] : PAL[k % 8]}"></i>`;
  const kitRow = () => `<button class="kitrow" data-act="kit">${kitDot(team.c, 0)}<span class="grow"><b>${esc(team.n || 'Name your team')}</b><br><span class="dim small">${team.n ? 'Your team' : 'It shows in the standings and the playoffs'}</span></span><span class="btn sm">Edit</span></button>`;
  const CITY = ['Lagos', 'Midnight', 'Harbor', 'Concrete', 'Island', 'Savannah', 'Thunder Road', 'Downtown', 'Northside', 'Mainland', 'Sunset', 'Backyard', 'Electric', 'Golden'], NICK = ['Bricklayers', 'Dribblers', 'Skywalkers', 'Night Owls', 'Bankers', 'Hustlers', 'Comets', 'Panthers', 'Outlaws', 'Storm', 'Ballers', 'Giants', 'Foxes', 'Legends'];
  function kitSheet(i) { // i = a person in pass and play, or nothing for you
    const t = i == null ? { n: team.n, c: team.c } : { n: crew[i].t || '', c: crew[i].c ?? null }; A.kit = { i, c: t.c };
    sheet(`<div class="row"><h2 class="grow">${i == null ? 'Your team' : esc(crew[i].n || 'Player ' + (+i + 1)) + '\'s team'}</h2>${icon('x', 'close', 'Close')}</div><form class="stack" data-form="kit"><label>Team name<div class="row"><input id="k-name" type="text" maxlength="20" value="${esc(t.n)}" placeholder="Lagos Bricklayers" autocomplete="off"><button type="button" class="btn" data-act="kit-any">Suggest</button></div></label><div class="fld"><span>Colour</span><div class="kits">${KIT.map((c, k) => `<button type="button" data-act="kit-c" data-c="${k}" aria-pressed="${t.c === k}" aria-label="Colour ${k + 1}" style="--c:${c}"></button>`).join('')}</div></div><p class="err" id="err" role="alert"></p><button class="btn go">Save</button></form>`);
  }
  async function saveKit() {
    const n = $('#k-name').value.replace(/\s+/g, ' ').trim(), { i, c } = A.kit; if (n && !/^[\p{L}\p{N} '&.-]{3,20}$/u.test(n)) throw Error('Use 3 to 20 letters, numbers or spaces');
    if (i != null) { crew[i] = { ...crew[i], t: n, c }; closeSheet(); return crewDone(); }
    if (Net.user?.name && !off) try { const r = await Net.rpc('set_team', { name: n, color: c, rid: room && !room.solo ? room.id : null }); Net.user.tn = n || null; Net.user.tc = c; if (r?.state) room.take(r.state); } catch (e) { if (!e.off && !/not set up/.test(e.message)) throw e; }
    team = { n, c }; store.set('team', team); closeSheet(); SFX.lock(); if ($('#kit')) $('#kit').innerHTML = kitRow();
  }
  function teamSync() { // your team follows your account from one phone to the next
    const u = Net.user; if (!u?.name || !('tn' in u)) return; if (u.tn || u.tc != null) { team = { n: u.tn || '', c: u.tc ?? null }; store.set('team', team); } else if (team.n || team.c != null) Net.rpc('set_team', { name: team.n, color: team.c, rid: null }).catch(() => { });
  }
  /* pass and play: who's playing on this phone */
  const crewHTML = () => crew.map((n, i) => `<div class="row"><button class="av" data-act="kit" data-i="${i}" aria-label="Team name and colour for player ${i + 1}" style="--c:${n.c != null ? KIT[n.c] : PAL[i]}">${i + 1}</button><input type="text" data-crew="${i}" value="${esc(n.n)}" maxlength="14" placeholder="Player ${i + 1}" aria-label="Player ${i + 1}" autocomplete="off">${crew.length > 2 ? `<button class="icon" data-act="crew-x" data-id="${i}" aria-label="Remove player ${i + 1}"><svg viewBox="0 0 24 24">${ICON.x}</svg></button>` : ''}</div>`).join('') + (crew.length + pbots < 8 ? '<button class="btn line sm" data-act="crew-add">Add a player</button>' : '');
  function passSetup() { closeSheet(); crew ||= [{ n: who()?.name || '', t: team.n, c: team.c }, { n: '' }]; pbots = Math.min(pbots, 8 - crew.length); view = 'setup'; A.solo = 'pass'; colors(); stage('setup'); app.innerHTML = `<div class="page">${top('Pass and play')}<p>Everyone shares this phone. Take your turn, then hand it over. No internet needed.</p><div class="stack card" id="crew" style="gap:10px">${crewHTML()}</div><p class="dim small" style="margin-top:-8px">Tap a number to give that person a team name and colour.</p><div class="stack" id="form" style="gap:20px">${form(settings, 'pass')}</div><button class="btn go" data-act="go-pass">Tip off</button></div>`; }
  function crewDone() { store.set('crew', crew); $('#crew').innerHTML = crewHTML(); $('#form').innerHTML = form(settings, 'pass'); }
  function crewNames() { const used = []; return crew.map((n, i) => { const b = n.n.trim() || 'Player ' + (i + 1); let x = b, k = 2; while (used.includes(x.toLowerCase())) x = b.slice(0, 12) + ' ' + k++; used.push(x.toLowerCase()); return { name: x, ...(n.t ? { tn: n.t } : {}), ...(n.c != null ? { tc: n.c } : {}) }; }); }
  async function changeSetting(ch) {
    const cur = room && !room.solo ? room.s.settings : settings, next = { ...cur, ...ch }; if (ch.mode && ch.mode !== cur.mode) next.eras = [];
    if (room) { if (room.s.phase === 'lobby') await run('set', () => room.setSettings(next)); } else { settings = next; store.set('settings', settings); $('#form').innerHTML = form(settings, A.solo); }
    SFX.pop(); Object.keys(ch).forEach(k => bump($(`[data-set="${k}"][aria-pressed=true]`)));
  }

  /* ---------- room plumbing ---------- */
  function enter(r) {
    room = r; A = { seen: r.s.log.at(-1)?.n || 0, sel: null, anim: 0, spinKey: '', roundBeep: 0 }; view = '';
    if (!r.solo) { store.set('room', r.s.code); r.reacts = flyReact; r.gone = () => { toast('That room closed or the host removed you', true); home(); }; if (history.replaceState && !preview) history.replaceState(null, '', location.pathname); }
    r.on(s => { if (room === r) { onState(s); if (r.solo) saveLocal(r); } });
    if (!r.solo && r.s.host === r.me && r.s.phase === 'lobby' && !('staff' in r.s.settings) && r.s.settings.moves) r.setSettings({ moves: false }).catch(() => { });   // a database that hasn't been updated yet only knows the old playoffs
  }
  async function leave() { const r = room; room = null; if (r?.solo) store.set('local', null); await r?.leave(); home(); }
  const isMe = id => room && id === room.me, mine = s => s.players.find(p => p.id === room.me), nameOf = (s, id) => isMe(id) ? 'You' : (s.players.find(p => p.id === id) || s.watchers.find(p => p.id === id))?.name || 'Someone';
  const paint = (id, html) => { const e = $('#' + id); if (e && e._h !== html) { e._h = html; e.innerHTML = html; } };
  function onState(s) {
    news(s);
    if (s.results?.lg && !s.results.lg.pl) s.results.lg.pl = s.players.map(({ id, name, roster, sys, coach }) => ({ id, name, roster, sys, coach }));   // a database that hasn't been updated yet
    const v = s.phase === 'saving' ? 'draft' : s.cover ? 'cover' : s.phase === 'po' || s.phase === 'trade' ? 'done' : s.phase;
    if (v !== view || s.game !== A.game) { const from = view; view = v; A.game = s.game; closeSheet(); stage(v); ({ lobby, ban: banView, system: systemView, coach: coachView, staff: staffView, draft: draftView, done: raceView, cover: coverView })[v](s, from); }
    ({ cover: () => { }, lobby: paintLobby, ban: paintBan, system: paintSystem, coach: paintCoach, staff: paintStaff, draft: paintDraft, done: paintDone })[v](s);
  }
  const up = () => !room.pass || room.up;   // on a shared phone, is the person holding it on the clock?
  const passBtn = s => room.pass && s.nx ? `<button class="btn go" style="width:100%" data-act="cover">Pass to ${esc(s.players.find(p => p.id === s.nx).name)}</button>` : '';
  function coverView(s) {
    colors(); stage('auth'); const p = s.players.find(x => x.id === s.nx), st = s.phase === 'draft' && s.log.filter(l => l.k === 'steal' && l.b === p.id).at(-1), lost = st && count(p.roster) < s.round && p.picks.length < s.round && !Object.values(p.roster).includes(st.a) && fresh('st', s.game + ':' + st.n);
    app.innerHTML = `<div class="page cover"><div class="top" style="margin:0"><h2></h2>${soundBtn()}${icon('out', 'quit', 'Leave the game')}</div>${drib}<h1>Pass to ${esc(p.name)}</h1><p>${lost ? `${esc(nameOf(s, st.u) === 'You' ? s.players.find(x => x.id === st.u).name : nameOf(s, st.u))} stole ${esc(P[st.a].name)} from you, so you pick again.` : { ban: 'Ban one player before the draft.', system: 'Pick the system your team will run.', coach: 'Spin for a coach.', staff: 'Hire two assistant coaches.', draft: `Round ${s.round} of 5. Spin and draft.`, trade: s.phase === 'trade' ? `Trade deadline. ${s.tr.ask.some(q => q.t === p.id) ? 'Somebody has an offer for you.' : 'See who\'s calling.'}` : '', po: s.phase === 'po' ? `${ROUND[s.po.r]}, Game ${s.po.g + 1} against ${esc(the(s, foe(s, p.id)))}.` : '' }[s.phase]}</p><button class="btn go" data-act="take">I'm ${esc(p.name)}</button></div>`; pop($('.cover h1')); SFX.pop();
  }
  function news(s) {
    if (!s.log.length) A.seen = 0;
    s.log.filter(l => l.n > A.seen).forEach(l => {
      A.seen = l.n; if (l.k === 'hire') { if (!isMe(l.u) && mine(s) && !mine(s).coach && mine(s).cs?.c.includes(l.a)) toast(`${nameOf(s, l.u)} hired ${COACH[l.a].name}`); return; } const p = P[l.a]; if (!p) return;
      if (l.k === 'deal') { SFX.pick(); return toast(isMe(l.u) ? `You got ${p.name}` : `${nameOf(s, l.u)} got ${p.name}${isMe(l.b) ? ' from you' : ''}`); } if (l.k === 'nodeal') { if (isMe(l.b)) { SFX.taken(); toast(`${nameOf(s, l.u)} said no`, true); } return; }
      if (l.k === 'steal') { SFX.steal(); toast(`${nameOf(s, l.u)} stole ${p.name} from ${isMe(l.b) ? 'you' : nameOf(s, l.b)}`, isMe(l.b)); }
      else if (l.k === 'ban' && !isMe(l.u)) toast(`${nameOf(s, l.u)} banned ${p.name}`);
      else if (l.k === 'pick' && !isMe(l.u)) { const m = mine(s), mySpin = m?.spin && comboOf(s.settings.mode, m.spin.t, m.spin.e); if (mySpin && !s.settings.dupes && mySpin.ids.some(i => P[i].person === p.person)) { SFX.taken(); toast(`${nameOf(s, l.u)} just took ${p.name}`, true); } }
    });
  }

  /* ---------- tips for a first game ---------- */
  function tip(k, html) { return learned() || A.tips?.[k] ? '' : `<div class="tp"><i>${BALL}</i><div><p>${html}</p><button data-act="tip-ok" data-k="${k}">Got it</button><button data-act="tip-off">No more tips</button></div></div>`; }
  const retip = () => { const s = room?.s; if (!s) return; if (view === 'system') paint('tp', ''); else if (view === 'coach') paintCoach(s); else if (view === 'staff') paintStaff(s); else if (view === 'draft') paintDraft(s); else if (view === 'done' && !A.final) { A.lp = null; } };
  function draftTip(s, m) { // what to look at in each round
    const r = s.round, left = m.sys == null ? [] : asks(m.roster, m.sys, s.settings.mode).filter(a => !a.ok).map(askText), want = left.length ? `${SYSTEMS[m.sys].n} still needs <b>${left.join('</b>, <b>').toLowerCase().replace(/\bpf\b|\bpg\b|\bsf\b|\bsg\b|\bc\b/g, x => x.toUpperCase())}</b>.` : m.sys != null ? `${SYSTEMS[m.sys].n} has everything it asked for. Now take the best player.` : '';
    if (!m.spin) return tip('spin' + r, r === 1 ? 'Spin to land on a random team and era. Then you take one of their players.' : r === 5 ? `Last pick. ${want}` : want);
    return tip('pick' + r, r === 1 ? `Tap a player to see him. The letter is how well he fits ${m.sys == null ? 'your team' : SYSTEMS[m.sys].n}, and orange numbers are the best on this team. Go for big numbers and an A or B.` : r === 2 ? 'Your five need one player at each position, so think about who can still fit.' : r === 3 ? 'Nobody good here? You can spin for a new team or a new era, once each per game.' : r === 4 ? 'Tap two of your players on the court to swap their spots. It can free up a position.' : want);
  }

  /* ---------- lobby ---------- */
  function lobby() { colors(); app.innerHTML = `<div class="page">${top('Room', 'leave')}<div class="code" role="img" aria-label="Room code ${esc(room.s.code)}">${[...String(room.s.code)].map(c => `<span>${esc(c)}</span>`).join('')}</div><div class="row"><button class="btn grow" data-act="copy">Copy invite link</button><button class="btn go grow" data-act="invite">Invite friends</button></div><div class="stack"><h3 id="pc"></h3><div class="seats" id="seats"></div><div class="people" id="people"></div></div><div class="stack" id="form" style="gap:20px"></div><div id="start"></div></div>`; }
  function paintLobby(s) {
    const host = s.host === room.me; paint('pc', `${s.players.length} of 8 players`); paint('seats', Array.from({ length: 8 }, (_, i) => s.players[i] ? ava(s.players[i].name, s.players[i].id) : '<span></span>').join(''));
    paint('people', [...s.players, ...s.watchers.map(w => ({ ...w, w: 1 }))].map(p => `<div>${ava(p.name, p.id, p.away ? 'off' : 'on')}<b class="grow">${esc(p.name)}${isMe(p.id) ? ' <span class="dim">(you)</span>' : ''}${p.tn ? `<br><span class="dim small">${esc(p.tn)}</span>` : ''}</b>${isMe(p.id) ? '<button class="btn sm" data-act="kit">Edit team</button>' : ''}<span class="dim small">${p.id === s.host ? 'Host' : p.guest ? 'Guest' : ''}${s.tally[p.id] ? ` ${s.tally[p.id]} won` : ''}</span>${host && !isMe(p.id) ? `<button class="btn sm bad line" data-act="kick" data-id="${esc(p.id)}">Remove</button>` : ''}</div>`).join(''));
    s.players.forEach((p, i) => { if (fresh('seat', s.game + p.id)) { pop($$('#seats>*')[i], 300); pop($$('#people .av')[i], 380); if (!isMe(p.id)) SFX.join(); } });
    paint('form', host ? form(s.settings) : `<p>${esc(summary(s.settings))}</p>`);
    paint('start', host ? `<button class="btn go" style="width:100%" data-act="start" ${s.players.length < 2 ? 'disabled' : ''}>${s.players.length < 2 ? 'Waiting for one more player' : 'Tip off'}</button>` : `<div style="text-align:center">${drib}<p style="padding-top:8px"><b>Waiting for ${esc(nameOf(s, s.host))} to start</b></p></div>`);
  }

  /* ---------- ban ---------- */
  function banView(s) { colors(); A.q = ''; app.innerHTML = `<div class="page"><div class="top" style="margin:0"><h2>Ban one player</h2><span class="led clock" id="clock"></span></div><p>Nobody can draft him this game, on any team.</p><input type="text" id="q" placeholder="Search players" autocomplete="off" aria-label="Search players"><div id="bl" class="people"></div><div id="bw"></div></div>`; }
  function paintBan(s) {
    const m = mine(s), done = !m || m.ban !== undefined || !up();
    paint('bw', passBtn(s) || (done ? `<p style="text-align:center;font-weight:700">Waiting for ${esc(s.players.filter(p => p.ban === undefined).map(p => p.name).join(', '))}</p>` : '<button class="btn line" style="width:100%" data-act="ban" data-id="0">Skip my ban</button>') + skipBtns(s, p => p.ban === undefined));
    if (done) { $('#q').hidden = true; paint('bl', s.players.map(p => `<div>${ava(p.name, p.id)}<b class="grow">${esc(p.name)}</b><span>${p.ban === undefined ? '<span class="dim">Choosing</span>' : p.ban ? esc(P[p.ban].name) : '<span class="dim">No ban</span>'}</span></div>`).join('')); return; }
    const q = A.q.trim().toLowerCase(), seen = new Set(), er = s.settings.eras; A.pool ||= {}; const all = A.pool[s.settings.mode + er] ||= Object.values(P).filter(p => p.mode === s.settings.mode && (!er.length || er.includes(p.era))).sort((a, b) => b.ovr - a.ovr);
    paint('bl', all.filter(p => !seen.has(p.person) && (!q || p.name.toLowerCase().includes(q)) && seen.add(p.person)).slice(0, 12).map(p => { const b = s.bans.includes(p.person); return `<div><b class="grow">${esc(p.name)}</b><button class="btn sm bad line" data-act="ban" data-id="${p.id}" ${b ? 'disabled' : ''}>${b ? 'Banned' : 'Ban'}</button></div>`; }).join('') || '<p class="dim">No player with that name in this mode</p>');
  }
  const skipBtns = (s, need) => !room.solo && s.host === room.me && !s.settings.timer ? s.players.filter(p => need(p) && !isMe(p.id)).map(p => `<button class="btn sm line" style="margin-top:8px;width:100%" data-act="skip" data-id="${esc(p.id)}">Pick for ${esc(p.name)}</button>`).join('') : '';

  /* ---------- system and coach ---------- */
  const planTop = t => `<div class="top" style="margin:0"><h2>${t}</h2><span class="led clock" id="clock"></span>${soundBtn()}${icon('out', 'quit', 'Leave the game')}</div>`;
  const signed = v => (v > 0 ? '+' : '') + v;
  const verdict = v => v >= 3 ? 'Perfect match' : v >= 1 ? 'He can make it work' : v > -1 ? 'Not really his thing' : v > -3 ? 'He\'s out of his depth' : 'This is going to be ugly';
  const waitFor = (s, need) => { const l = s.players.filter(need).map(p => p.name); return l.length ? `<p style="text-align:center;font-weight:700">Waiting for ${esc(l.join(', '))}</p>` : ''; };
  const PLAYS = [ // five spots, two cuts, the ball's route (a half court, 100 wide, hoop at the top)
    ['50,55 20,46 80,46 10,24 90,24', 'M20 41L15 18M80 41L85 18', 'M50 53L50 13'], ['50,53 17,40 83,40 8,16 92,16', '', 'M8 16L17 40L50 53L83 40L92 16'], ['50,52 24,38 76,38 30,16 70,16', 'M55 54Q73 54 76 43M73 33Q76 20 70 21', 'M50 52Q24 54 24 38Q24 24 30 16Q50 30 70 16Q80 28 76 38Q74 54 50 52'], ['14,16 40,24 27,47 68,48 86,24', 'M64 46Q56 38 45 27', 'M27 47L14 16L40 24L50 11'], ['37,20 15,40 50,54 84,40 66,20', 'M80 37Q72 30 69 25', 'M15 40L37 20L49 11'],
    ['34,22 50,27 66,22 41,41 59,41', '', 'M50 57L50 50L34 54L50 57', 1], ['22,52 42,44 58,44 78,52 50,24', 'M27 53L41 56M73 53L59 56', 'M50 57L43 45L50 13', 1], ['50,44 8,16 92,16 12,42 88,42', '', 'M50 44Q70 34 52 12']];
  const playSVG = (i, run) => { const [pts, cuts, ball, d] = PLAYS[i], q = pts.split(' ').map(x => x.split(',')); return `<svg viewBox="0 0 100 62" aria-hidden="true"><path d="M36 0h28v29H36z" fill="#c5472b"/><g fill="none" stroke="#eef2ff" stroke-opacity=".85" stroke-width="1.3"><path d="M36 0v29h28V0M39 29a11 11 0 0022 0M7 0v11C11 52 89 52 93 11V0M45 5h10"/><circle cx="50" cy="8.6" r="2.6"/></g><path d="${ball}" fill="none" stroke="#ffc247" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray=".1 3.8"/>${cuts ? `<path d="${cuts}" fill="none" stroke="#f5f7ff" stroke-width="1.7" stroke-linecap="round"/>` : ''}${q.map(([x, y], k) => d ? `<path d="M${x - 3.2} ${y - 3.2}l6.4 6.4m0-6.4l-6.4 6.4" stroke="#f5f7ff" stroke-width="2.4" stroke-linecap="round"/>` : `<circle cx="${x}" cy="${y}" r="${i === 7 && !k ? 5.6 : 3.7}" fill="${i === 7 && !k ? '#ffc247' : '#0c1330'}" stroke="#f5f7ff" stroke-width="1.7"/>`).join('')}<circle r="3.2" fill="#ff8a34" stroke="#0c1330" stroke-width="1.2" ${run && !calm ? `><animateMotion dur="1.7s" repeatCount="indefinite" path="${ball}"/></circle>` : `transform="translate(${ball.slice(1).split(/[LQ]/)[0]})"/>`}</svg>`; };
  const duels = s => s.settings.coach && s.settings.league && !s.settings.tank && !s.daily; // matchups only count when teams play each other
  const names = l => l.map(i => SYSTEMS[i].n).join(', '), versus = (a, b) => a == null || b == null ? 0 : b in BEATS[a] ? 1 : a in BEATS[b] ? -1 : 0;
  const tag = v => v ? `<i class="tg ${v > 0 ? 'up' : 'dn'}">${v > 0 ? 'You beat this' : 'Beats you'}</i>` : '';
  function systemView(s) { colors(); A.pick = null; app.innerHTML = `<div class="page">${planTop('Pick a system')}<div id="tp">${tip('sys', 'A system is how your team plays. The lines on each card are what it needs from your five players. Not sure? <b>Star Ball</b> is a good first one: get one big scorer, three shooters and one passer.')}</div><p>Each one asks your five for three things. Hit them for a boost, miss them and you pay for it.${duels(s) ? ' Every system beats two others and loses to two.' : ''}</p><div id="sl"></div><div id="sw" class="stick"></div></div>`; }
  function paintSystem(s) {
    const m = mine(s), done = !m || m.sys !== undefined && m.sys !== null || !up(), none = p => p.sys === undefined || p.sys === null;
    if (done) { paint('sl', `${s.players.some(none) ? drib : ''}<div class="people" style="margin-top:14px">${s.players.map(p => `<div>${ava(p.name, p.id)}<b class="grow">${isMe(p.id) ? 'You' : esc(p.name)}</b><span class="${none(p) ? 'dim' : ''}">${none(p) ? 'Choosing' : `${m && p.id !== m.id && duels(s) ? tag(versus(m.sys, p.sys)) : ''}${SYSTEMS[p.sys].n}`}</span></div>`).join('')}</div>`); return paint('sw', passBtn(s) || waitFor(s, none) + skipBtns(s, none)); }
    paint('sl', `<div class="sys">${SYSTEMS.map((x, i) => `<button data-act="sys" data-id="${i}" aria-pressed="${A.pick === i}">${playSVG(i, A.pick === i)}${duels(s) ? tag(versus(A.pick, i)) : ''}<b>${x.n}</b>${asks({}, i, s.settings.mode).map(a => `<span>${askText(a)}</span>`).join('')}</button>`).join('')}</div>`);
    if (fresh('sy', s.game)) deal($$('.sys button'), 45);
    paint('sw', A.pick == null ? '' : `<p>${SYSTEMS[A.pick].d}.${duels(s) ? `<br><b class="up">Beats</b> ${names(Object.keys(BEATS[A.pick]))}<br><b class="dn">Loses to</b> ${names(losesTo(A.pick))}` : ''}</p><button class="btn go" data-act="sys-go">Run ${SYSTEMS[A.pick].n}</button>`);
  }
  function coachView() { colors(); A.cKey = null; A.cAnim = 0; app.innerHTML = `<div class="page">${planTop('Hire a coach')}<div id="cp"></div><div class="board" id="cb" style="margin:0"></div><div id="cl"></div><div id="cw"></div></div>`; }
  function paintCoach(s) {
    const m = mine(s), hide = !s.settings.stats, free = c => s.settings.dupes || !s.players.some(p => p.coach === c), none = p => !p.coach;
    const cpText = !m ? 'You\'re watching. You\'ll be in the next game.' : `You're running <b>${SYSTEMS[m.sys].n}</b>. ${m.coach ? '' : 'The coaches you land on could know anything.'}`;
    const all = s.players.some(p => p.coach) ? `<div class="people">${s.players.filter(p => p.coach).map(p => { const v = coachBoost(COACH[p.coach].rate[p.sys]); return `<div>${ava(p.name, p.id)}<span class="grow"><b>${isMe(p.id) ? 'You' : esc(p.name)}</b><br><span class="dim small">${esc(COACH[p.coach].name)} running ${SYSTEMS[p.sys].n}</span></span>${hide ? '' : `<b class="${v < 0 ? 'neg' : ''}">${signed(v)}</b>`}</div>`; }).join('')}</div>` : '';
    if (!m || m.coach || !up()) {
      paint('cp', cpText); if (m?.coach) { const c = COACH[m.coach], q = c.rate[m.sys], v = coachBoost(q); paint('cb', `<div class="reel ${v < 0 ? 'badfit' : ''}" style="height:auto;padding:16px 10px"><span>${esc(c.name)}</span></div>${hide ? '' : `<span class="${v >= 1 ? 'ha' : v < 0 ? 'sa' : ''}">${drib}</span>`}<p style="text-align:center">${hide ? 'You find out how well he fits at the end.' : `<b>${verdict(v)}.</b> He's ${q} out of 100 at ${SYSTEMS[m.sys].n}, so your team gets <b class="${v < 0 ? 'neg' : ''}">${signed(v)}</b>.`}</p>${passBtn(s)}`); } else $('#cb').hidden = true;
      paint('cl', all); return paint('cw', room.pass && s.nx ? '' : waitFor(s, none) + skipBtns(s, none));
    }
    const cs = m.cs, key = cs ? cs.n + cs.e : '';
    if (key !== A.cKey) { A.cKey = key; if (cs) eraReel(cs, s); }
    if (Date.now() < A.cAnim) { paint('cp', cpText); paint('cl', ''); return paint('cw', ''); }
    if (!cs) { paint('cp', cpText + tip('era', 'Spin to land on an era. You\'ll get four coaches from it, and you hire one.')); paint('cb', '<div class="reel idle">Era</div><button class="btn go" data-act="cspin">Spin</button>'); paint('cl', all); return paint('cw', skipBtns(s, p => none(p))); }
    const stuck = !cs.c.some(free), bestC = cs.c.filter(free).sort((a, b) => COACH[b].rate[m.sys] - COACH[a].rate[m.sys])[0], bv = bestC ? coachBoost(COACH[bestC].rate[m.sys]) : 0; paint('cp', !bestC || hide ? cpText : cpText + tip('hire', bv > 0 ? `Look for ${SYSTEMS[m.sys].n} on their cards. <b>${esc(COACH[bestC].name)}</b> is your best match here, worth +${bv}.` : `None of these four know ${SYSTEMS[m.sys].n}. ${m.rc ? 'Try <b>New coaches</b> once. If that fails, take' : 'Take'} ${esc(COACH[bestC].name)}, who hurts you least.`));
    paint('cb', `<div class="reel">${eraLabel(cs.e)}</div>` + (stuck ? '<button class="btn go" data-act="cspin">All four are gone. Spin again free</button>' : s.settings.respins && !s.daily ? `<button class="btn sm" data-act="cspin" ${m.rc ? '' : 'disabled'}>New coaches${m.rc < 0 ? '' : ` (${m.rc})`}</button>` : ''));
    paint('cl', `<div class="coaches">${cs.c.map(i => { const c = COACH[i], ok = free(i), by = s.players.find(p => p.coach === i); return `<div class="${ok ? '' : 'gone'}"><div class="row"><h3 class="grow">${esc(c.name)}</h3>${ok ? `<button class="btn sm go" data-act="hire" data-id="${i}">Hire</button>` : `<span class="dim small">Hired by ${esc(by.name)}</span>`}</div>${hide ? '' : `<div class="fit">${c.rate.map((q, k) => [coachBoost(q), k]).filter(x => x[0] > 0).sort((a, b) => b[0] - a[0]).map(([v, k]) => `<span class="${k === m.sys ? 'yes' : ''}">${SYSTEMS[k].n}&nbsp;<b>+${v}</b></span>`).join('')}</div>`}</div>`; }).join('')}</div>${hide ? '<p class="dim small" style="margin-top:10px">Stats are hidden, so you have to know your coaches.</p>' : '<p class="dim small" style="margin-top:10px">If your system isn\'t on a coach\'s card, he makes your team worse.</p>'}`);
    if (fresh('co', s.game + '.' + key)) { deal($$('.coaches>div')); SFX.deal(); }
    paint('cw', all);
  }
  function eraReel(cs, s) {
    const dur = calm ? 100 : 1100, start = Date.now(), r = room, er = s.settings.eras.length ? s.settings.eras : erasFor(s.settings.mode); A.cAnim = start + dur; clearInterval(A.reel);
    const b = $('#cb'); b._h = ''; b.innerHTML = '<div class="reel" id="ce"></div>';
    const step = () => { const e = $('#ce'); if (room !== r || !e) return clearInterval(A.reel); if (Date.now() - start >= dur) { clearInterval(A.reel); A.cAnim = 0; SFX.lock(); if (view === 'coach') paintCoach(room.s); return; } e.innerHTML = `<span>${eraLabel(er[Math.floor(Math.random() * er.length)])}</span>`; e.classList.toggle('roll', !calm); SFX.tick(); };
    step(); A.reel = setInterval(step, 85);
  }

  /* ---------- assistant coaches ---------- */
  const oneOf = (l, k) => l[hash(k) % l.length], fill = (t, n) => t.replace('{s}', n), both = (l, w = 'and') => l.length < 2 ? l.join('') : l.slice(0, -1).join(', ') + ` ${w} ` + l.at(-1);
  const NIGHT = [ // what an assistant says before a game, by what he thinks is going on with the other team. The number is also the right move
    ['They\'ve watched all our tape. Leave the tricks at home.', 'I don\'t like how ready they look. Nothing fancy tonight.', 'They want us to overthink this one. Just play our game.'],
    ['{s} is forcing everything. Send two men at him.', 'It\'s all {s} tonight. Make somebody else beat us.', '{s} won\'t pass out of a double right now. Trap him early.'],
    ['They want a track meet. Walk it up and they\'ll get sloppy.', 'They\'re dying to run. Take the air out of the ball.', 'Keep it slow and ugly. They\'ve got no patience tonight.'],
    ['Heavy legs over there. Run on them.', 'They\'re worn out. Push it every chance we get.', 'Their legs are gone. Speed this thing up.']];
  const WAS = ['They were ready for tricks', '{s} was forcing it', 'They wanted to run', 'They had tired legs'];
  const MAN = [['{s}\'s knee is worse than they\'re saying.', '{s} has been limping at practice.', 'Something\'s off with {s}. I think he\'s hurt.'], ['{s} is healthy. What you see is what you get.', 'I asked around about {s}. He\'s fine.', 'Nothing wrong with {s}, nothing special coming either.'], ['{s} is about to catch fire.', 'Everyone says {s} looks unreal in practice.', '{s}\'s best basketball is right around the corner.']];
  const badge = (c, q) => `<i class="wh ${q == null ? '' : q >= 70 ? 'k' : q < 50 ? 'n' : ''}">${esc(COACH[c].name.split(' ').map(x => x[0]).slice(0, 2).join(''))}</i>`;
  const speak = (c, q, known, text, act = '', call = '') => `<${act ? `button ${act}` : 'div'} class="as">${badge(c, q)}<span><span><b>${esc(COACH[c].name)}</b>${known ? ` <small>${known}</small>` : ''}</span><q>${esc(text)}</q>${call ? `<em>${esc(call)}</em>` : ''}</span></${act ? 'button' : 'div'}>`;
  function staffView() { colors(); A.as = []; app.innerHTML = `<div class="page">${planTop('Hire assistants')}<div id="ap"></div><div id="al"></div><div id="aw" class="stick"></div></div>`; }
  function paintStaff(s) {
    const m = mine(s), set = s.settings, hide = !set.stats, none = p => !p.staff, gone = c => !set.dupes && s.players.some(p => p.staff?.includes(c)), nm = c => esc(COACH[c].name);
    paint('ap', !m ? '<p>You\'re watching. You\'ll be in the next game.</p>' : `<p>They talk to you ${set.trade ? `at the trade deadline${set.moves !== false ? ' and ' : ''}` : ''}${set.moves !== false ? 'before every playoff game' : ''}. The better a coach knows the other team's system, the more often he's right.</p>${m.staff || hide ? '' : tip('staff', 'You could face any system, so hire two who cover for each other. If one doesn\'t know <b>Motion</b>, make sure the other does.')}`);
    if (!m || m.staff || !up()) { paint('al', `<div class="people">${s.players.map(p => `<div>${ava(p.name, p.id)}<span class="grow"><b>${isMe(p.id) ? 'You' : esc(p.name)}</b><br><span class="dim small">${p.staff ? both(p.staff.map(nm)) : 'Choosing'}</span></span></div>`).join('')}</div>`); return paint('aw', passBtn(s) || waitFor(s, none) + skipBtns(s, none)); }
    const l = m.as.c, pk = A.as = A.as.filter(c => l.includes(c) && !gone(c)), left = l.filter(c => !gone(c)).length;
    paint('al', `${set.respins || left < 2 ? `<button class="btn sm" style="margin:0 auto 12px" data-act="as-new" ${m.ra || left < 2 ? '' : 'disabled'}>${left < 2 ? 'Too many are gone. New six, free' : `New six${m.ra < 0 ? '' : ` (${m.ra})`}`}</button>` : ''}<div class="asl">${l.map(c => { const k = COACH[c].rate.map((q, i) => [q, i]).sort((a, b) => b[0] - a[0]), good = k.filter(x => x[0] >= 70), bad = k.filter(x => x[0] < 50); return `<button data-act="as" data-id="${c}" aria-pressed="${pk.includes(c)}" ${gone(c) ? 'disabled' : ''}><b>${nm(c)}</b>${gone(c) ? '<small>Hired by somebody else</small>' : hide ? '' : `<span class="fit">${(good.length ? good : k.slice(0, 1)).map(([q, i]) => `<span>${SYSTEMS[i].n}&nbsp;<b>${q}</b></span>`).join('')}</span>${bad.length ? `<small>Doesn't know ${both(bad.map(x => SYSTEMS[x[1]].n), 'or')}</small>` : '<small>No blind spots</small>'}`}</button>`; }).join('')}</div>`);
    if (fresh('as', s.game + '.' + m.as.n + m.id)) { deal($$('.asl button'), 45); SFX.deal(); }
    const cover = SYSTEMS.map((_, i) => Math.max(...pk.map(c => COACH[c].rate[i]))), miss = cover.map((q, i) => [q, i]).filter(x => x[0] < 70).map(x => SYSTEMS[x[1]].n), names_ = pk.map(c => esc(short(COACH[c].name)));
    paint('aw', !pk.length ? '' : `${hide ? '' : `<p>${pk.length < 2 ? 'He knows' : 'Between them they know'} <b>${8 - miss.length} of 8</b> systems well.${pk.length > 1 && miss.length && miss.length < 5 ? ` Not ${both(miss, 'or')}.` : ''}</p>`}<button class="btn go" data-act="as-go" ${pk.length < 2 ? 'disabled' : ''}>${pk.length < 2 ? 'Pick one more' : `Hire ${both(names_)}`}</button>`);
  }

  /* ---------- draft ---------- */
  const COURT = '<svg viewBox="0 0 400 180" preserveAspectRatio="none" aria-hidden="true"><g fill="none" stroke="#fff3e0" stroke-width="2.5" vector-effect="non-scaling-stroke" opacity=".9"><path d="M140 180V92H260V180"/><path d="M162 92a38 30 0 0176 0"/><path d="M28 180V140C40 20 360 20 372 140V180"/></g></svg>';
  const SPOT = { PG: [50, 3], SG: [84, 22], SF: [16, 22], PF: [31, 57], C: [66, 57] };
  function draftView(s) {
    app.innerHTML = `<div class="game" id="g"><div class="bar"><h3 id="rd"></h3><div class="pips" id="pips"></div><span class="grow"></span><span class="led clock" id="clock"></span>${soundBtn()}${icon('out', 'quit', 'Leave the game')}</div>
      <div class="rivals" id="riv"></div><div class="board" id="board"></div><div class="list" id="list"></div><div class="floor">${COURT}<div id="spots"></div></div></div>${room.solo ? '' : REACT}`;
    if (s.phase === 'draft' && s.round === 1) SFX.lock();
  }
  const EMO = ['😂', '🔥', '😭', '💀', '👏', '🤡'], REACT = `<div class="react">${['💬', ...EMO].map((e, i) => i ? `<button data-act="react" data-e="${e}">${e}</button>` : `<button data-act="react-open" aria-label="Send a reaction">${e}</button>`).join('')}</div>`;
  function flyReact({ u, e }) { if (!room || !EMO.includes(e)) return; SFX.react(); const d = document.createElement('div'); d.className = 'fly'; d.innerHTML = esc(e) + `<small>${esc(nameOf(room.s, u))}</small>`; d.style.cssText = `left:${15 + Math.random() * 60}%;top:55%`; document.body.append(d); setTimeout(() => d.remove(), 2300); }
  const nums = [['PTS', 'pts'], ['REB', 'reb'], ['AST', 'ast'], ['STL', 'stl'], ['BLK', 'blk']];
  function paintDraft(s) {
    const m = mine(s), need = m && s.phase === 'draft' && count(m.roster) < s.round && up(), hide = !s.settings.stats;
    paint('rd', s.daily ? 'Daily' : 'Round ' + s.round); paint('pips', [1, 2, 3, 4, 5].map(i => `<i class="${i < s.round ? 'd' : i === s.round ? 'n' : ''}"></i>`).join(''));
    paint('riv', s.players.length < 2 && m ? '' : s.players.filter(p => !isMe(p.id)).map(p => { const n = count(p.roster), last = p.picks.at(-1); return `<button class="riv ${p.away ? 'away' : ''}" data-act="team" data-id="${esc(p.id)}"><b>${esc(p.name)}</b><span class="p">${[0, 1, 2, 3, 4].map(i => `<i class="${i < n ? 'd' : ''}"></i>`).join('')}</span><small>${n >= s.round ? 'Got ' + esc(short(P[last.id].name)) : p.away ? 'Disconnected' : p.spin ? esc(p.spin.t) + ' ' + eraLabel(p.spin.e) : p.human ? 'Waiting' : 'Spinning'}</small></button>`; }).join(''));
    const sp = need ? m.spin : null, key = sp ? s.round + ':' + sp.n + sp.t + sp.e : '';
    if (key !== A.spinKey) { A.spinKey = key; A.open = null; if (key && !(A.first === undefined && (A.first = 1) && s.round > 1)) reel(sp, s); }
    A.first = 1; const rolling = Date.now() < A.anim, c = sp && comboOf(s.settings.mode, sp.t, sp.e), t = c && teamInfo(c.mode, c.team);
    if (!rolling) colors(t);
    if (!need && passBtn(s)) paint('board', `<div class="reels" style="grid-template-columns:1fr"><div class="reel idle">${m?.picks.length ? 'You got ' + esc(short(P[m.picks.at(-1).id].name)) : 'Your turn is over'}</div></div>${passBtn(s)}`);
    else if (!need) paint('board', `<div class="reels" style="grid-template-columns:1fr"><div class="reel idle">${!m ? 'You\'re watching. You\'ll be in the next game.' : s.phase === 'saving' ? 'Lineup locked in' : 'Waiting for the others'}</div></div>${m && s.phase !== 'saving' ? drib : ''}`);
    else if (!sp) paint('board', '<div class="reels"><div class="reel idle">Team</div><div class="reel idle">Era</div></div><button class="btn go" data-act="spin">Spin</button>');
    else if (!rolling) {
      const left = n => n < 0 ? '' : ` (${n})`, open = room.solo || true ? openIds(s, m, c) : [];
      paint('board', `<div class="reels"><div class="reel ${c.name.length > 21 ? 'long' : ''}">${esc(c.name)}</div><div class="reel">${eraLabel(c.era)}</div></div>` + (!open.length ? '<button class="btn go" data-act="respin" data-w="free">Nobody left fits. Spin again free</button>' : s.settings.respins && !s.daily ? `<div class="row"><button class="btn sm" data-act="respin" data-w="team" ${m.rt ? '' : 'disabled'}>New team${left(m.rt)}</button><button class="btn sm" data-act="respin" data-w="era" ${m.re ? '' : 'disabled'}>New era${left(m.re)}</button></div>` : ''));
    }
    const L = $('#list'); L.classList.toggle('hide', hide);
    if (need && sp && !rolling) { paint('list', draftTip(s, m) + listHTML(s, m, c, hide)); if (!calm && fresh('ls', s.game + key)) $$('.pl', L).slice(0, 9).forEach((e, i) => e.animate([{ transform: 'translateX(60px)', opacity: 0 }, { transform: 'none', opacity: 1 }], { duration: 300, delay: i * 32, easing: 'cubic-bezier(.2,1.1,.4,1)', fill: 'backwards' })); } else if (!need || !sp) paint('list', need ? `<div class="wait">${draftTip(s, m)}${needs(s, m)}${teams(s, s.players.filter(p => p !== m && count(p.roster)))}${m.steal && s.players.some(p => p !== m && p.picks.some(k => !k.stolen)) ? '<button class="btn" data-act="steal-open">Use your steal card instead of spinning</button>' : ''}</div>` : `<div class="wait">${teams(s, s.players.filter(p => p !== m))}${skipBtns(s, p => count(p.roster) < s.round)}</div>`); else paint('list', '');
    paintFloor(s, m);
  }
  const owners = (s, person) => s.players.filter(p => Object.values(p.roster).some(i => P[i].person === person));
  function blocked(s, m, id) { const o = owners(s, P[id].person); if (s.bans.includes(P[id].person)) return 'Banned'; if (o.includes(m)) return 'Already on your team'; if (!s.settings.dupes && o.length) return 'Taken by ' + o[0].name; return ''; }
  const openIds = (s, m, c) => c.ids.filter(i => !blocked(s, m, i) && seat(m.roster, i));
  function listHTML(s, m, c, hide) {
    const best = {}; nums.forEach(([, k]) => best[k] = Math.max(...c.ids.map(i => P[i][k])));
    const ids = [...c.ids].sort((a, b) => hide ? short(P[a].name).localeCompare(short(P[b].name)) : P[b].pts - P[a].pts);
    return `<div class="lh"><i></i>${nums.map(n => `<span>${n[0]}</span>`).join('')}</div>` + ids.map(id => {
      const p = P[id], b = blocked(s, m, id), fit = !b && seat(m.roster, id), sel = A.open === id && fit;
      return `<button class="pl ${b ? 'no' : fit ? '' : 'nofit'} ${sel ? 'sel' : ''}" data-act="open" data-id="${id}" ${fit ? `aria-expanded="${!!sel}"` : 'disabled'}><span><b>${esc(p.name)}</b><small>${m.sys != null && !hide && !b ? `<i class="gr g${grade(+p.fit[m.sys])}">${grade(+p.fit[m.sys])}</i>` : ''}${b ? esc(b) : fit ? about(p, hide) : slotsOf(p.mask).join(' ') + ', no open spot'}</small></span>${hide ? '' : nums.map(([, k]) => `<span class="n ${p[k] === best[k] ? 'hi' : ''}">${p.est && (k === 'stl' || k === 'blk') ? '~' : ''}${p[k].toFixed(1)}</span>`).join('')}</button>` + (sel ? `<div class="spots">${hide ? '' : `<p class="small">These numbers are from ${seasonLabel(p.season)}${m.sys != null ? `. He's a${/[AF]/.test(grade(+p.fit[m.sys])) ? 'n' : ''} ${grade(+p.fit[m.sys])} for ${SYSTEMS[m.sys].n}` : ''}</p>`}${options(m.roster, id).map(o => `<button class="btn go" data-act="pick" data-id="${id}" data-slot="${o.slot}">Draft at ${o.slot}${o.moved ? `<small>${esc(o.moved)}</small>` : ''}</button>`).join('')}</div>` : '');
    }).join('');
  }
  const about = (p, hide) => slotsOf(p.mask).join(' ') + (p.ht > 0 ? ', ' + feet(p.ht) : '') + (hide ? ', ' + seasonLabel(p.season) : p.shoot ? ', <b class="sh">shooter</b>' : '');
  function options(roster, id) {
    return slotsOf(P[id].mask).map(slot => { const l = seat(roster, id, slot); if (!l) return null; const mv = SLOTS.filter(x => l[x] && l[x] !== id && roster[x] !== l[x]).map(x => short(P[l[x]].name) + ' to ' + x); return { slot, l, moved: mv.length ? 'moves ' + mv.join(', ') : '' }; }).filter(Boolean).sort((a, b) => a.moved.length - b.moved.length);
  }
  function needs(s, m) {
    const f = FIT[s.settings.mode], t = Object.values(m.roster).map(i => P[i]), n = t.filter(p => p.shoot).length, row = (on, l, r) => `<div><i class="${on ? 'on' : 'off'}"></i><span class="grow">${l}</span><b>${r}</b></div>`;
    const li = (k, w, u) => { const h = t.find(p => p[k] >= f[k]); return row(h, w, h ? esc(short(h.name)) : f[k] + '+ ' + u); };
    return (s.settings.tank ? '<p>Worst record wins, so draft the weakest five you can.</p>' : s.settings.stats ? (m.sys == null ? '' : `<div><h3>${SYSTEMS[m.sys].n} asks for</h3><div class="people">${asks(m.roster, m.sys, s.settings.mode).map(a => row(a.ok, askText(a), t.length ? (a.tall ? feet(a.have) : a.have) + (a.ok ? '' : ' so far') : '')).join('')}</div></div>`) + `<div><h3>${m.sys == null ? 'What your team needs' : 'Always helps'}</h3><div class="people">${li('ast', 'Playmaker', 'assists')}${li('reb', 'Rebounder', 'rebounds')}${li('blk', 'Shot blocker', 'blocks')}${li('stl', 'Ball hawk', 'steals')}${row(n > 1, 'Shooters', n + ', you want 2 or more')}${m.sys != null ? row(t.length && fitBoost(t.map(p => p.id), m.sys) >= 0, 'Fit for ' + SYSTEMS[m.sys].n, t.length ? grade(Math.floor(fitAvg(t.map(p => p.id), m.sys))) + ' so far' : 'draft A and B players') : ''}</div></div>` : '<p>Stats are hidden this game. You see everyone\'s numbers at the end.</p>') + '<button class="btn sm line" data-act="styles">All bonuses and penalties</button>';
  }
  function stylesSheet(id) {
    const s = room.s, f = FIT[s.settings.mode], p = id && s.players.find(x => x.id === id), got = p ? strength(Object.values(p.roster), s.settings.mode, p).notes.map(n => n[1]) : null, plan = p ? strength(Object.values(p.roster), s.settings.mode, p).notes.filter(n => n[3]) : [];
    const li = x => `<div><span class="grow"><b>${x.n}</b><br><span class="dim small">${x.d(f)}</span></span><b class="${x.v < 0 ? 'neg' : ''}">${x.v > 0 ? '+' : ''}${x.v}</b></div>`, list = (t, a) => a.length ? `<div><h3>${t}</h3><div class="people">${a.map(li).join('')}</div></div>` : '';
    sheet(`<div class="row"><h2 class="grow">${p ? (isMe(p.id) ? 'Your team' : esc(p.name)) : 'Bonuses and penalties'}</h2>${icon('x', 'close', 'Close')}</div><p>Your team rating is the average of your five players, plus these.</p>` + (plan.length ? `<div><h3>System and coach</h3><div class="people">${plan.map(n => `<div><span class="grow"><b>${n[1]}</b><br><span class="dim small">${esc(n[2])}</span></span><b class="${n[0] < 0 ? 'neg' : ''}">${signed(n[0])}</b></div>`).join('')}</div></div>` : '') + (p ? list('Got', STYLES.filter(x => got.includes(x.n))) + list('Did not get', STYLES.filter(x => !got.includes(x.n) && !(p.sys != null && SYSTEMS[p.sys].skip.includes(x.n)))) : list('Good', STYLES.filter(x => x.v > 0)) + list('Bad', STYLES.filter(x => x.v < 0))) + '<p class="dim small">A shooter hits at least one three a game at 33% or better. Before the mid 1990s, a guard or wing who makes 80% of his free throws counts too.</p>' + (s.settings.coach ? '<p class="dim small">With coaches on, every team is stronger, so it takes a higher rating to win the same number of games.</p>' : ''));
  }
  const teams = (s, list) => list.map(p => `<div class="mini"><b>${esc(p.name)}${isMe(p.id) ? ' (you)' : ''}</b><div class="five">${SLOTS.map(x => { const q = P[p.roster[x]]; if (!q) return `<span class="dim">${x}</span>`; const t = teamInfo(q.mode, q.team); return `<span class="f" style="${tint(t.c1)}">${tile(q.name)}</span>`; }).join('')}</div></div>`).join('');
  function paintFloor(s, m) {
    if (!m) return paint('spots', ''); const r = m.roster, now = Object.values(r), had = A.had?.g !== s.game ? [] : A.had.me === m.id ? A.had.ids : now; A.had = { g: s.game, me: m.id, ids: now }; const from = A.sel && r[A.sel] ? A.sel : (A.sel = null);
    paint('spots', SLOTS.map(x => { const p = P[r[x]], can = from && from !== x && swap(r, from, x); return `<button class="spot ${p ? '' : 'empty'} ${from === x ? 'sel' : ''} ${can ? 'can' : ''}" style="left:${SPOT[x][0]}%;top:${SPOT[x][1]}%" data-act="spot" data-s="${x}" aria-label="${x}: ${p ? esc(p.name) : 'empty'}">${p ? jersey(p, x) + `<b>${esc(short(p.name))}</b>` : `<i>${x}</i>`}</button>`; }).join(''));
    if (now.length > had.length && had.length + 1 === now.length) { const x = SLOTS.find(k => r[k] && !had.includes(r[k])), e = x && $(`.spot[data-s=${x}]`); if (e && !calm) { const t = teamInfo(P[r[x]].mode, P[r[x]].team), b = e.getBoundingClientRect(); $('svg', e).animate([{ transform: 'translateY(-150px) scale(2.1)', opacity: 0, easing: 'cubic-bezier(.6,0,.9,.5)' }, { transform: 'translateY(0) scale(.94)', opacity: 1, offset: .55, easing: 'ease-out' }, { transform: 'none' }], { duration: 420 }); $('.floor').animate([{ transform: 'none' }, { transform: 'translateY(5px)' }, { transform: 'translateY(-2px)' }, { transform: 'none' }], { duration: 230, delay: 225 }); setTimeout(() => burst(b.left + b.width / 2, b.top + 44, 22, [t.c2, '#f5f7ff', '#ffc247']), 230); } }
  }
  function swap(r, a, b) { const l = { ...r }; if (r[a] && !fitsSlot(r[a], b)) return null; if (r[b] && !fitsSlot(r[b], a)) return null; delete l[a]; delete l[b]; if (r[a]) l[b] = r[a]; if (r[b]) l[a] = r[b]; return l; }
  function reel(sp, s) { // slot machine: team and era tick over, then lock one after the other
    const dur = calm ? 150 : 1500, start = Date.now(), pool = combos.filter(c => c.mode === s.settings.mode), er = s.settings.eras.length ? s.settings.eras : erasFor(s.settings.mode), c = comboOf(s.settings.mode, sp.t, sp.e);
    A.anim = start + dur; const mv = { team: sp.k !== 'era', era: sp.k !== 'team' }, ti = teamInfo(c.mode, c.team); clearInterval(A.reel); const r = room; let locked = false;
    const b = $('#board'); b._h = ''; b.innerHTML = `<div class="reels"><div class="reel" id="rt">${esc(c.name)}</div><div class="reel" id="re">${eraLabel(c.era)}</div></div><div style="height:44px"></div>`;
    const paintTile = (el, i) => { el.style.background = i.c1; el.style.color = on(i.c1); }, set = (el, txt, roll) => { el.innerHTML = `<span>${esc(txt)}</span>`; el.classList.toggle('roll', roll && !calm); };
    const step = () => {
      if (room !== r || !$('#rt')) return clearInterval(A.reel); const t = Date.now() - start, a = $('#rt'), e = $('#re'), teamOn = mv.team && t < dur * .62, eraOn = mv.era && t < dur;
      if (teamOn) { const x = pool[Math.floor(Math.random() * pool.length)], xi = teamInfo(x.mode, x.team); set(a, x.name, 1); paintTile(a, xi); } else if (!locked) { locked = true; set(a, c.name); a.classList.toggle('long', c.name.length > 21); paintTile(a, ti); if (mv.team) { SFX.lock(); splash(ti); bump(a); } else colors(ti); }
      if (eraOn) set(e, eraLabel(er[Math.floor(Math.random() * er.length)]), 1); else set(e, eraLabel(c.era));
      if (t >= dur) { clearInterval(A.reel); SFX.lock(); bump($('#board')); A.anim = 0; $('#list').scrollTop = 0; if (view === 'draft') paintDraft(room.s); } else SFX.tick();
    }; step(); A.reel = setInterval(step, 85);
  }
  function teamSheet(id, stealing) {
    const s = room.s, p = s.players.find(x => x.id === id), m = mine(s); if (!p) return; const can = m && m.steal && s.phase === 'draft' && count(m.roster) < s.round;
    sheet(`<div class="row"><h2 class="grow">${esc(p.name)}</h2>${icon('x', 'close', 'Close')}</div>${p.coach ? `<p>${SYSTEMS[p.sys].n}, coached by ${esc(COACH[p.coach].name)}</p>` : ''}${can ? '<p>Your steal card takes one of these players instead of your pick this round.</p>' : ''}<div class="people">${SLOTS.map(x => { const q = P[p.roster[x]]; if (!q) return `<div><b style="width:34px">${x}</b><span class="dim">Empty</span></div>`; const k = p.picks.find(z => z.id === q.id), ok = can && !k?.stolen && !Object.values(m.roster).some(i => P[i].person === q.person) && seat(m.roster, q.id); return `<div><b style="width:34px">${x}</b><span class="grow"><b>${esc(q.name)}</b><br><span class="dim small">${esc(q.combo.name)}, ${eraLabel(q.era)}${k?.stolen ? ', stolen' : ''}</span></span>${can ? `<button class="btn sm bad line" data-act="steal" data-id="${q.id}" data-v="${esc(p.id)}" ${ok ? '' : 'disabled'}>${ok ? 'Steal' : k?.stolen ? 'Safe' : 'No spot'}</button>` : ''}</div>`; }).join('')}</div>`);
  }

  /* ---------- season reveal ---------- */
  if (calm) { TIME.race = 1500; TIME.po = 900; TIME.half = 900; } const RACE = TIME.race, TIE = calm ? 900 : 3400;
  const played = t => { const x = Math.max(0, Math.min(1, t / RACE)); return Math.floor(82 * (1 - Math.pow(1 - x, 1.55)) + .0001); };
  const ease = t => 1 - (1 - Math.max(0, Math.min(1, t / RACE))) ** 1.55;
  function roll(f) { const e = $('#trk'); if (!e || e.hidden) return; e.style.setProperty('--x', f.toFixed(4)); e.firstElementChild.style.transform = `translate3d(${f * (A.tw ||= e.clientWidth - 40)}px,0,0) rotate(${f * 1800}deg)`; }   // the ball rolls along as the season goes by, f from 0 to 1
  function raceView(s, from) {
    if (s.results.lg) return leagueView(s);
    closeSheet(); A.tw = 0; A.rh = Math.max(66, Math.min(118, Math.floor((innerHeight - 180) / s.results.rows.length))); colors(); A.final = false; A.roar = false; const over = room.now() > s.results.at + RACE + s.results.ties.length * TIE;
    app.innerHTML = `<div class="page" id="done"><div class="top" style="margin:0"><h2 id="rt2">The season</h2>${soundBtn()}${icon('out', 'quit', 'Leave')}</div><div class="trk" id="trk"><i>${BALL}</i></div><div class="race" id="race" style="height:${s.results.rows.length * A.rh}px;--rh:${A.rh}px"></div><div id="tie"></div></div>${room.solo ? '' : REACT}`;
    if (!over) { SFX.buzzer(); $('#race').innerHTML = s.players.map(p => `<div class="rr ${isMe(p.id) ? 'me' : ''}" data-id="${esc(p.id)}"><b>${esc(p.name)}</b><span class="led">0-0</span><canvas></canvas></div>`).join(''); A.last = -1; cancelAnimationFrame(A.raf); const r = room, step = () => { if (room !== r || view !== 'done' || A.final) return; race(room.s); A.raf = requestAnimationFrame(step); }; step(); } else final(s);
  }
  function race(s) {
    const R = s.results, t = room.now() - R.at, n = played(t), tank = s.settings.tank; roll(ease(t));
    if (n !== A.last) {
      if (n && n % 2 === 0 && n < 82) SFX.tick(); A.last = n;
      const now = R.rows.map(r => { const g = r.g.slice(0, n), w = g.split('W').length - 1; return { r, w, l: n - w }; }).sort((a, b) => (tank ? a.w - b.w : b.w - a.w) || (a.r.id < b.r.id ? -1 : 1));
      now.forEach((x, i) => { const el = $(`.rr[data-id="${CSS.escape(x.r.id)}"]`); if (!el) return; el.style.transform = `translateY(${i * A.rh}px)`; $('.led', el).textContent = x.w + '-' + x.l; el.classList.toggle('perfect', n > 25 && (tank ? x.w : x.l) === 0); bars($('canvas', el), x.r.g, n); });
      $('#rt2').textContent = n >= 82 ? 'Final standings' : n ? 'Game ' + n : 'The season';
      if (n === 82) { if (R.rows.some(r => (tank ? r.w : r.l) === 0)) { SFX.roar(); confetti(); } else SFX.crowd(); }
    }
    if (t > RACE) {
      const k = Math.floor((t - RACE - 900) / TIE), g = R.ties[k];
      if (R.ties.length && t - RACE > 900 && g) { const p = Math.min(1, ((t - RACE - 900) % TIE) / (TIE * .7)), sc = x => Math.round(x * p); const fresh = A.tk !== s.game + '.' + k; if (fresh) { A.tk = s.game + '.' + k; SFX.buzzer(); } paint('tie', `<h3 style="margin-bottom:10px">${tank ? 'Tied, so the loser of this one wins' : 'Tied! Head-to-head'}</h3><div class="tie"><b>${esc(nameOf(s, g.a))}</b><span class="led">${sc(g.sa)}</span><b>${esc(nameOf(s, g.b))}</b><span class="led">${sc(g.sb)}</span></div>`); if (fresh) $('#tie').scrollIntoView({ block: 'end', behavior: calm ? 'auto' : 'smooth' }); }
      if (t > RACE + 1400 + R.ties.length * TIE) final(s);
    }
  }
  function bars(c, g, n) { const w = c.clientWidth * devicePixelRatio, h = c.clientHeight * devicePixelRatio; if (c.width !== w) { c.width = w; c.height = h; } const x = c.getContext('2d'); x.clearRect(0, 0, w, h); const b = w / 82; for (let i = 0; i < 82; i++) { x.fillStyle = i >= n ? '#ffffff1f' : g[i] === 'W' ? '#4fdc94' : '#ff5a36'; x.fillRect(i * b, g[i] === 'L' && i < n ? h * .45 : 0, b * .72, g[i] === 'L' && i < n ? h * .55 : i >= n ? h : h * .55); } }
  const CUP = '<svg class="trophy" viewBox="0 0 150 120" aria-hidden="true"><path d="M33 20C6 14 6 52 46 56M117 20c27-6 27 32-13 36" fill="none" stroke="#e0a22a" stroke-width="7"/><path d="M28 12h94c0 38-18 56-39 60v14h16v10H51V86h16V72C46 68 28 50 28 12z" fill="#ffc247"/><path d="M28 12h94l-1 9H29z" fill="#ffe09a"/><path d="M99 21h22c-3 32-19 47-38 51V86h16v10H79V72c12-8 20-26 20-51z" fill="#c98a1c" opacity=".6"/><path d="M42 96h66v18H42z" fill="#0c1330"/><path d="M60 102h30v6H60z" fill="#ffc247"/></svg>';
  const guy = (mood, crown) => `<div class="cg ${mood} ${crown ? 'cup' : ''}">${BALL}${crown ? CUP : ''}</div>`;   // the mascot takes the result as hard as you do
  const bestHuman = s => s.players.find(p => p.id === s.results.order.find(id => s.players.find(q => q.id === id)?.human));
  const shareBest = s => room.pass ? `<button class="btn grow" data-act="card">Share ${esc(bestHuman(s).name)}'s team</button>` : '';
  function final(s) {
    if (A.final) return; if (s.results.lg) return leagueFinal(s); A.final = true; stage('final'); scrollTo(0, 0); const R = s.results, cr = R.rows.find(r => r.id === R.champ), top = s.players.find(p => p.id === R.champ), me_ = mine(s), solo = s.daily;
    if (top) { const b = SLOTS.map(x => P[top.roster[x]]).sort((a, b) => b.ovr - a.ovr)[0]; colors(teamInfo(b.mode, b.team)); }
    if ((isMe(R.champ) || top?.human) && !solo) { SFX.crowd(); if (!(s.settings.tank ? cr.w === 0 : cr.l === 0)) confetti(60); }
    const line = s.beat ? beatFinal(s).replace(/&#(\d+);/g, (_, c) => String.fromCharCode(c)) : s.daily ? dailyLine(cr) : isMe(R.champ) ? (s.settings.tank ? 'You tanked it perfectly' : cr.l === 0 ? 'You ran the table' : 'You win') : (top?.name || 'Someone') + ' wins';
    $('#done').innerHTML = `<div class="top" style="margin:0"><h2></h2>${soundBtn()}${icon('out', 'quit', 'Leave')}</div><div class="champ">${guy(s.daily ? (cr.w >= 41 ? 'ha' : 'sa') : isMe(R.champ) ? 'ha' : me_ ? 'sa' : 'ha', s.daily ? cr.w >= 70 : isMe(R.champ) || !!top?.human)}<h1>${esc(line)}</h1><span class="led">${cr.w}-${cr.l}</span>${s.beat ? `<p>${isMe(R.champ) ? esc(s.beat.name) : 'You'} went ${R.rows[1].w}-${R.rows[1].l}</p>` : ''}${R.ties.length ? `<p>${R.ties.map(g => `${esc(nameOf(s, g.a))} ${g.sa}, ${esc(nameOf(s, g.b))} ${g.sb}`).join('<br>')}</p>` : ''}</div>
      <div class="row">${me_ && R.rows.some(r => isMe(r.id)) ? '<button class="btn grow" data-act="card">Share my result</button>' : shareBest(s)}<div class="grow" id="again"></div></div>${beatBtn(s)}${s.daily ? `<p class="streak">${mi('fire')} ${streakLine()}</p>` : ''}${whyCard(s)}
      <div id="stands">${R.order.map(id => stand(s, R.rows.find(r => r.id === id), s.players.find(p => p.id === id))).join('')}</div>${s.daily ? '<div id="dboard"></div>' : '<div id="tally"></div><div id="below"></div>'}`;
    store.set('learned', true); if (s.daily) dailyBoard(); if (!room.solo && Net.user && !Net.user.guest) badgeCheck(); paintDone(s);
  }
  function stand(s, r, p, extra = '') {
    if (!r || !p) return ''; const lg = s.results.lg, st = strength(Object.values(p.roster), s.settings.mode, p);
    return `<div class="stand"><div class="row"><b class="grow">${isMe(p.id) ? 'You' : esc(p.name)}${p.tn ? `<br><span class="dim small">${esc(p.tn)}</span>` : ''}</b><span class="led">${r.w}-${r.l}</span></div>${extra}${s.daily || s.settings.luck === 'none' ? '' : `<p${lg ? ' class="dim"' : ''}>Expected ${Math.round(lg ? X.expWins(lg, s.settings, folk(s).findIndex(q => q.id === p.id)) : expected(st.s, s.settings.mode, coachShift(s.settings)))} wins, got ${r.w}</p>`}${p.coach ? `<p class="dim">${SYSTEMS[p.sys].n}, coached by ${esc(COACH[p.coach].name)}${p.staff ? ` with ${esc(both(p.staff.map(c => COACH[c].name)))}` : ''}</p>` : ''}<div class="five mini" style="display:contents"><div class="mini"><div class="five">${SLOTS.map(x => { const q = P[p.roster[x]], t = teamInfo(q.mode, q.team); return `<span class="f" style="${tint(t.c1)}">${tile(q.name)}<b>${Math.round(q.ovr)}</b></span>`; }).join('')}</div></div></div><div class="fit">${st.notes.map(n => `<button data-act="styles" data-id="${esc(p.id)}" class="${n[0] < 0 ? 'm' : ''}">${n[1]} ${n[0] > 0 ? '+' : ''}${n[0]}</button>`).join('') || '<span class="dim">No team bonuses</span>'}<span>Team rating ${r.s.toFixed(1)}</span></div>${room.pass && p.human ? `<button class="btn sm" data-act="why" data-id="${esc(p.id)}">${esc(p.name)}'s report</button>` : ''}</div>`;
  }
  /* ---------- league ---------- */
  const PO = TIME.po, PO0 = RACE + TIME.gap, ROUND = ['First round', 'Semifinals', 'Final'];
  const aiName = t => (t.e === 'LEG' ? t.n + ' Legends' : eraLabel(t.e) + ' ' + t.n), folk = s => s.results.lg.pl, ai = (s, i) => { const t = s.results.lg.ai[i - folk(s).length]; return { ...t, n: comboOf(s.settings.mode, t.t, t.e).short }; };
  const tName = (s, i) => { const p = folk(s)[i]; return p ? p.tn || (isMe(p.id) ? 'You' : p.name) : aiName(ai(s, i)); }, the = (s, i) => { const n = tName(s, i); return n === 'You' ? 'you' : i < folk(s).length ? n : 'the ' + n; };   // for the middle of a sentence
  const owner = (s, i) => { const p = folk(s)[i]; return p?.tn ? ` <small>${isMe(p.id) ? 'you' : esc(p.name)}</small>` : ''; }, side = (s, i) => { const p = folk(s)[i]; return p ? isMe(p.id) ? 'me' : 'pal' : ''; };
  const teamOf = (s, i) => folk(s)[i] || s.results.lg.ai[i - folk(s).length], kitOf = (s, i) => { const p = folk(s)[i]; return p ? p.tc != null ? KIT[p.tc] : 'var(--ink)' : teamInfo(s.settings.mode, s.results.lg.ai[i - folk(s).length].t).c1; };
  const foe = (s, id) => { const lg = s.results.lg, i = lg.pl.findIndex(p => p.id === id), m = roundOf(lg, s.po.r).find(m => m.a === i || m.b === i); return m ? m.a === i ? m.b : m.a : -1; };   // who somebody plays next
  const upper = (s, i, j) => s.results.lg.mx ? matchup(teamOf(s, i), teamOf(s, j), s.settings.mode) : 0; // > 0 when team i has the matchup edge over team j
  const slight = u => Math.abs(u) < .2; // the team with the better system hit only one of its three demands
  const whyEdge = (s, i, j) => { const a = teamOf(s, i).sys, b = teamOf(s, j).sys; return BEATS[a][b] || BEATS[b][a]; };
  const score = m => { const a = m.g.split('1').length - 1; return [a, m.g.length - a]; }, wonBy = m => m.g.at(-1) === '1' ? m.a : m.b;
  function leagueView(s) {
    closeSheet(); colors(); A.final = false; A.lw = null; A.tw = 0; A.fast ||= {}; if (A.lgAt !== s.results.at) { A.lgAt = s.results.at; A.sk = A.sk1 = false; A.fast = {}; A.mv = null; A.gm = {}; A.said = -1; A.lp = null; } if (leagueOver(s)) return final(s);
    A.lh = Math.max(21, Math.min(40, Math.floor((innerHeight - 196) / TEAMS))); const n = folk(s).length;
    app.innerHTML = `<div class="page" id="done" style="gap:10px"><div class="top" style="margin:0"><h2 id="rt2">The season</h2><span class="led clock" id="clock"></span>${soundBtn()}${icon('out', 'quit', 'Leave')}</div><div class="trk" id="trk"><i>${BALL}</i></div><div id="mv"></div><div id="po"></div><div class="lt" id="lt" style="height:${TEAMS * A.lh}px;--lh:${A.lh}px">${Array.from({ length: TEAMS }, (_, i) => `<div class="${side(s, i)}" style="--c:${kitOf(s, i)}"><i></i><b>${esc(tName(s, i))}${owner(s, i)}</b><span>0-0</span></div>`).join('')}<hr></div><div id="sk"></div></div>${room.solo ? '' : REACT}`;
    A.rows = $$('#lt>div'); if (racing(s)) SFX.buzzer(); cancelAnimationFrame(A.raf); const r = room, step = () => { if (room !== r || view !== 'done' || A.final) return; leagueStep(room.s); A.raf = requestAnimationFrame(step); }; step();
  }
  const reveal = (s, r) => s.results.lg.rt?.[r] ?? s.results.at + PO0 + r * PO, played_live = (s, r) => s.results.lg.rt?.[r] === 0;   // when round r starts playing out on screen, unless somebody played it live
  function racing(s) { // the stretch of the season that's playing out on screen right now, if there is one
    const L = s.results.lg, now = room.now(); if (s.phase === 'trade') return A.sk1 || now >= s.tr.at ? null : { at: s.results.at, dur: TIME.half, d0: 0, d1: HALF };
    if (A.sk || s.phase === 'po' && (s.po.r || s.po.g)) return null; const at = L.at2 || s.results.at, dur = L.at2 ? TIME.half : RACE; return now >= at + dur + TIME.gap ? null : { at, dur, d0: L.at2 ? HALF : 0, d1: DAYS };
  }
  const leagueOver = s => s.phase === 'done' && (A.fast?.[2] || room.now() > (s.results.lg.fin || reveal(s, 2) + PO + 900));
  function standings(s, day) { // moves the table on to this day
    const L = s.results.lg; if (!A.lw) { A.lw = Array(TEAMS).fill(0); A.ld = 0; A.placed = false; } if (day <= A.ld && A.placed) return false;
    for (; A.ld < day; A.ld++) { const x = parseInt(L.days.substr(A.ld * 2, 2), 16); for (let k = 0; k < 8; k++) { const m = match(A.ld, k); A.lw[x >> k & 1 ? m[0] : m[1]]++; } }
    const o = day >= DAYS ? L.seeds : day === HALF && s.phase === 'trade' ? rank(table(L.days), L.s) : A.lw.map((_, i) => i).sort((a, b) => A.lw[b] - A.lw[a] || a - b); A.placed = true;
    o.forEach((i, k) => { const el = A.rows[i], w = A.lw[i]; if (el._k !== k) { el._k = k; el.style.transform = `translate3d(0,${k * A.lh}px,0)`; el.children[0].textContent = k + 1; el.classList.toggle('out', k > 7); } if (el._w !== w + '-' + day) { el._w = w + '-' + day; el.children[2].textContent = w + '-' + (day - w); } }); return true;
  }
  const title = t => { const e = $('#rt2'); if (e.textContent !== t) e.textContent = t; }, showTable = on => { const e = $('#lt'); if (e.hidden === on) { e.hidden = !on; if (!on) scrollTo(0, 0); } };
  function leagueStep(s) {
    const now = room.now(), run_ = racing(s);
    if (run_) {
      const f = 1 - (1 - Math.max(0, Math.min(1, (now - run_.at) / run_.dur))) ** 1.55, day = run_.d0 + Math.floor((run_.d1 - run_.d0) * f + .0001); $('#trk').hidden = false; roll((run_.d0 + (run_.d1 - run_.d0) * f) / DAYS); showTable(true); paint('mv', ''); paint('po', ''); A.lp = null;
      if (standings(s, day)) { if (day && day % 2 === 0 && day < DAYS) SFX.tick(); title(day >= DAYS ? 'Final standings' : day ? 'Game ' + day : 'The season'); if (day === DAYS) SFX.crowd(); if (day === HALF && s.phase === 'trade') SFX.buzzer(); }
      return paint('sk', `<button class="btn line sm" style="width:100%" data-act="skip-season">${s.phase === 'trade' ? 'Skip to the trade deadline' : s.phase === 'po' ? 'Skip to the playoffs' : 'Skip to the results'}</button>`);
    }
    if (s.phase === 'trade') { const key = 't' + s.v; $('#trk').hidden = true; standings(s, HALF); showTable(true); title('Trade deadline'); if (key !== A.lp) { A.lp = key; tradeHTML(s); paint('sk', ''); if (fresh('tr', s.results.at)) scrollTo(0, 0); } return; }
    // the playoffs: rounds that people played are there already, the others show their games one by one
    $('#trk').hidden = true; showTable(false); title('Playoffs');
    const L = s.results.lg, n = roundsDone(L); let r = 0, g = 9; for (let k = 0; k < n; k++) { const live = played_live(s, k); if (live || A.fast[k] || now >= reveal(s, k)) { r = k + 1; g = live || A.fast[k] || now >= reveal(s, k) + PO ? 9 : Math.min(7, Math.floor((now - reveal(s, k)) / (PO * .78) * 7) + 1); } }
    const caught = r === n && g === 9, key = r * 10 + g + (caught ? s.phase + s.v + (A.mv?.pick ?? '') : '');
    if (key !== A.lp) {
      const auto = r && !played_live(s, r - 1); if (auto && g < 9 && A.said !== r) { A.said = r; SFX.buzzer(); scrollTo(0, 0); } else if (auto && g < 8 && A.lp) SFX.tick(); A.lp = key;
      const next = s.phase === 'po' && caught; paint('po', (next ? roundHTML(s, s.po.r, s.po.g) : '') + Array.from({ length: r }, (_, k) => r - 1 - k).map(k => roundHTML(s, k, k === r - 1 ? g : 9)).join(''));
      if (next) gameHTML(s); else paint('mv', s.phase === 'done' && !auto && r ? lastWord(s) : ''); recapPop(s); paint('sk', s.phase === 'done' && r ? '<button class="btn line sm" style="width:100%" data-act="skip-round">Skip ahead</button>' : ''); if (r && auto && fresh('rd', s.results.at + '.' + r)) deal($$('#po .rd:first-child .sr'), 45);
    }
    if (leagueOver(s)) final(s);
  }
  const boxes = (s, k) => (A.gm ||= {})[k + ':' + s.results.lg.po[k].g.length + ':' + s.results.at] ||= X.games(s.results.lg, k, s.settings.mode === 'col');
  function roundHTML(s, r, upto = 9) { // upto = how many games to show, 9 for all of them
    const L = s.results.lg, k0 = [0, 4, 6][r], list = roundOf(L, r);
    return `<div class="rd"><h3>${ROUND[r]}</h3>${list.map((m, k) => {
      const g = m.x ? m.g : m.g.slice(0, upto), a = g.split('1').length - 1, b = g.length - a, over = a === 4 || b === 4, u = upper(s, m.a, m.b), line = (i, w, won, e) => `<button data-act="lt" data-i="${i}" class="${side(s, i)} ${over && !won ? 'lost' : ''}"><i>${L.seeds.indexOf(i) + 1}</i><b>${esc(tName(s, i))}${owner(s, i)}${e ? '<em>edge</em>' : ''}</b><span>${w}</span></button>`; let say = '';
      if (over) say = X.moment(L, k0 + k, s.settings.mode === 'col'); else if (g.length) { const x = boxes(s, k0 + k)[g.length - 1], t = x.lines.filter(l => l.i === x.w).sort((p, q) => q.pts - p.pts)[0]; say = `Game ${g.length}: ${tName(s, x.w)} ${x.sw}-${x.sl}. ${X.short(t.p.name)} ${t.pts}`; } else if (u) say = `${slight(u) ? 'Slight edge' : 'Edge'} to ${the(s, u > 0 ? m.a : m.b)}. ${whyEdge(s, m.a, m.b)}`;
      return `<div class="sr">${line(m.a, a, a === 4, u > 0)}${line(m.b, b, b === 4, u < 0)}${say ? `<p class="mx">${esc(say)}</p>` : ''}</div>`; }).join('')}</div>`;
  }
  /* ---------- trade deadline ---------- */
  const at = (s, id) => folk(s).findIndex(p => p.id === id), nth = n => n + (n % 10 === 1 && n !== 11 ? 'st' : n % 10 === 2 && n !== 12 ? 'nd' : n % 10 === 3 && n !== 13 ? 'rd' : 'th'), SWAP = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 8h14M14 4l4 4-4 4M20 16H6M10 12l-4 4 4 4"/></svg>';
  const worth = (s, i, x, y) => { const t = teamOf(s, i), ro = swapIn(t.roster, x, y); return ro && rateOf({ ...t, roster: ro }, s.settings.mode) - rateOf(t, s.settings.mode); };
  const advice = (s, i, j, y, d) => (teamOf(s, i).staff || []).map(c => { const sys = teamOf(s, j).sys, q = COACH[c].rate[sys], k = hear(s.results.lg.z, manKey(y, i), c, q, 3), v = d + FORM[k], hide = !s.settings.stats; return speak(c, hide ? null : q, hide ? '' : `${SYSTEMS[sys].n}: ${q}`, `${fill(oneOf(MAN[k], c + '.' + y), short(P[y].name))} ${v >= .5 ? 'I\'d do it.' : v <= -.5 ? 'I\'d pass.' : 'Could go either way.'}`); }).join('');
  function dealHTML(s, i, j, x, y, head, foot) { // team i sends x to team j and gets y
    const d = worth(s, i, x, y), hide = !s.settings.stats, sys = teamOf(s, i).sys; if (d == null) return '';
    const man = (id, l) => { const p = P[id], g = sys == null ? '' : grade(+p.fit[sys]); return `<div><small>${l}</small><b>${esc(p.name)}</b><span>${g && !hide ? `<i class="gr g${g}">${g}</i>` : ''}${slotsOf(p.mask).join(' ')}${!hide && p.shoot ? ', shooter' : ''}</span>${hide ? '' : `<span class="st">${p.pts.toFixed(0)} pts, ${p.reb.toFixed(0)} reb, ${p.ast.toFixed(0)} ast</span>`}</div>`; };
    return `<div class="card deal"><h3>${head}</h3><div class="sw">${man(x, 'You send')}${SWAP}${man(y, 'You get')}</div>${hide ? '' : `<p>On paper your rating goes <b class="${d >= 0 ? 'up' : 'dn'}">${d >= 0 ? 'up' : 'down'} ${Math.abs(d).toFixed(1)}</b>.</p>`}${advice(s, i, j, y, d)}${foot}</div>`;
  }
  const dealsHTML = s => { const l = s.results.lg.tr; return l ? `<div class="card"><h3>Deals so far</h3>${l.map(d => `<p>${esc(tName(s, d.i))} got <b>${esc(P[d.y].name)}</b> from ${esc(the(s, d.j))} for <b>${esc(P[d.x].name)}</b>.</p>`).join('')}</div>` : ''; };
  function tradeHTML(s) {
    const lg = s.results.lg, tr = s.tr, id = room.me, i = at(s, id), wait = p => !p.bot && (!tr.done[p.id] || tr.ask.some(q => q.t === p.id)), asks = tr.ask.filter(q => q.t === id), sent = tr.ask.find(q => q.f === id), left = SWAPS - (tr.n[id] || 0), pal = q => esc(nameOf(s, q)); paint('po', dealsHTML(s));
    if (room.pass ? !room.up : i < 0 || !mine(s) || tr.done[id] && !asks.length) return paint('mv', `<div class="card">${room.pass ? '' : `<h3>${i < 0 ? 'Trade deadline' : 'You\'re done trading'}</h3>`}${passBtn(s) || waitFor(s, wait) + skipBtns(s, wait) || '<p>The other teams are finishing up.</p>'}</div>`);
    const w = table(lg.days).w[i], pos = rank(table(lg.days), lg.s).indexOf(i) + 1, calls_ = left > 0 ? (tr.of[id] || []).map((o, k) => dealHTML(s, i, o.j, o.x, o.y, `${esc(the(s, o.j)).replace(/^t/, 'T')} called`, `<button class="btn" data-act="tr-deal" data-k="${k}">Make this trade</button>`)).filter(Boolean) : [], pals = left > 0 ? s.players.filter(p => p.id !== id && SWAPS - (tr.n[p.id] || 0) > 0) : [];
    paint('mv', `<div class="mvs trd">${tip('trade', staffOn(s.settings) ? 'Read what your two assistants say about each man. The number is how well he knows that team\'s system out of 100, so trust the higher one. You don\'t have to trade at all.' : 'A trade only helps if the new man fits your system. You don\'t have to make one.')}
      <p>${room.pass ? `<b>${esc(mine(s).name)}</b>, you're` : 'You\'re'} <b>${w}-${HALF - w}</b> and ${nth(pos)} in the league. ${left > 1 ? 'You can make two trades.' : left ? 'You have one trade left.' : 'You\'ve made both your trades.'}</p>
      ${asks.map(q => dealHTML(s, i, at(s, q.f), q.y, q.x, `${pal(q.f)} has an offer`, `<div class="row"><button class="btn go grow" data-act="tr-yes" data-k="${q.id}" ${left > 0 ? '' : 'disabled'}>Take it</button><button class="btn line grow" data-act="tr-no" data-k="${q.id}">No thanks</button></div>`)).join('')}
      ${sent ? `<div class="card"><p>You offered <b>${esc(P[sent.x].name)}</b> to ${pal(sent.t)} for <b>${esc(P[sent.y].name)}</b>. ${room.pass ? 'They\'ll answer when they get the phone.' : 'Waiting for an answer.'}</p><button class="btn sm line" data-act="tr-no" data-k="${sent.id}">Take it back</button></div>` : ''}
      ${calls_.join('') || (left > 0 ? '<div class="card"><p>Nobody else is calling.</p></div>' : '')}
      ${pals.length ? `<div class="card"><h3>Trade with the room</h3><div class="people">${pals.map(p => `<div>${ava(p.name, p.id)}<span class="grow"><b>${esc(p.name)}</b>${p.sys != null ? `<br><span class="dim small">${SYSTEMS[p.sys].n}</span>` : ''}</span><button class="btn sm" data-act="tr-with" data-id="${esc(p.id)}">Make an offer</button></div>`).join('')}</div></div>` : ''}
      <button class="btn go" data-act="tr-done">${tr.n[id] || sent ? 'I\'m done trading' : 'Keep my team'}</button></div>`);
  }
  function tradeSheet(id) { // pick one of yours and one of theirs
    const s = room.s; A.trd = { id, x: null, y: null }; sheet(`<div class="row"><h2 class="grow">Trade with ${esc(nameOf(s, id))}</h2>${icon('x', 'close', 'Close')}</div><div id="tw"></div>`); paintTrade();
  }
  function paintTrade() {
    const s = room.s, w = A.trd; if (!w || s.phase !== 'trade') return closeSheet(); const i = at(s, room.me), j = at(s, w.id), sys = teamOf(s, i).sys, hide = !s.settings.stats, { x, y } = w, d = x && y ? worth(s, i, x, y) : null, ok = d != null && worth(s, j, y, x) != null;
    const col = (t, k, h) => `<div><h3>${h}</h3>${SLOTS.map(z => { const p = P[t.roster[z]], g = sys == null ? '' : grade(+p.fit[sys]); return `<button data-act="tw" data-k="${k}" data-id="${p.id}" aria-pressed="${w[k] === p.id}"><b>${esc(short(p.name))}</b><span>${z}${hide ? '' : ` ${g ? `<i class="gr g${g}">${g}</i>` : ''}${p.pts.toFixed(0)} pts`}</span></button>`; }).join('')}</div>`;
    paint('tw', `<div class="two">${col(teamOf(s, i), 'x', 'You send')}${col(teamOf(s, j), 'y', 'You get')}</div>${!x || !y ? '<p class="dim">Tap one of yours and one of theirs.</p>' : !ok ? '<p>That leaves somebody without a full lineup. Try another pair.</p>' : `${hide ? '' : `<p>On paper your rating goes <b class="${d >= 0 ? 'up' : 'dn'}">${d >= 0 ? 'up' : 'down'} ${Math.abs(d).toFixed(1)}</b>.</p>`}${advice(s, i, j, y, d)}<button class="btn go" data-act="tr-ask">Offer this trade</button>`}`);
  }

  /* ---------- playoff games ---------- */
  const starOf = (s, o) => short(star(teamOf(s, o).roster, s.settings.mode === 'col').p.name);
  function lastGame(s, i) { // team i's last playoff game: who won, what was going on, and who saw it coming
    const lg = s.results.lg, k = lg.po.findLastIndex(m => (m.a === i || m.b === i) && m.x?.length), m = lg.po[k]; if (!m) return null; const q = m.a === i ? 0 : 1, o = q ? m.a : m.b, n = m.x.length, x = m.x[n - 1], b = boxes(s, k)[n - 1], won = b.w === i, wins = [...m.g].filter(c => (c === '1') === !q).length;
    return { key: s.results.at + '.' + k + '.' + n, m, k, o, n, won, a: won ? b.sw : b.sl, b: won ? b.sl : b.sw, mv: x[q], was: x[2 + q], theirs: x[1 - q], saw: x[3 - q], w: wins, l: n - wins, over: ended(m), r: k < 4 ? 0 : k < 6 ? 1 : 2 };
  }
  function recap(s, i) {
    const z = i >= 0 && lastGame(s, i); if (!z) return ''; const lg = s.results.lg, st = starOf(s, z.o), sys = teamOf(s, z.o).sys, v = z.was < 0 ? 0 : gain(z.mv, z.was), did = X.moveName(lg, z.o, z.mv), low = did[0].toLowerCase() + did.slice(1);
    const why = z.was < 0 ? '' : `${fill(WAS[z.was], st)}${v > 0 ? `, and ${low} paid off.` : v < 0 ? `, so ${low} backfired.` : z.was ? z.mv ? '.' : ', and you let it slide.' : ', so you were right not to try anything.'}`, he = z.theirs ? ` They tried ${z.theirs === 1 ? `doubling ${starOf(s, i)}` : z.theirs === 2 ? 'slowing it down' : 'pushing the pace'}${z.saw < 0 ? '' : z.theirs === z.saw ? ', and it worked' : ', and it cost them'}.` : '';
    const men = z.was < 0 ? [] : (folk(s)[i].staff || []).map(c => [short(COACH[c].name), hear(lg.z, gameKey(z.r, z.n - 1, i), c, COACH[c].rate[sys], 4) === z.was]), yes = men.filter(x => x[1]).map(x => x[0]), no = men.filter(x => !x[1]).map(x => x[0]);
    return `<div class="rcp ${z.won ? 'w' : 'l'}"><div class="row"><b class="grow">${z.over ? (z.won ? `You beat ${esc(the(s, z.o))} <span class="nb">${z.w}-${z.l}</span>` : `${esc(the(s, z.o)).replace(/^t/, 'T')} beat you <span class="nb">${z.l}-${z.w}</span>`) : `You ${z.won ? 'won' : 'lost'} Game ${z.n}`}</b><span class="sc" data-a="${z.a}" data-b="${z.b}">${z.a}-${z.b}</span></div><p>${esc(why + he)}${men.length ? ` <b>${esc(!no.length ? `${both(yes)} both called it.` : !yes.length ? `${both(no)} both got it wrong.` : `${yes[0]} called it. ${no[0]} didn't.`)}</b>` : ''}</p></div>`;
  }
  const lastWord = s => { const i = at(s, room.pass ? bestHuman(s)?.id : room.me), z = recap(s, i); return z ? `<div class="card">${z}</div>` : ''; };   // stays up for a few seconds when somebody's playoffs are over
  function recapPop(s) { // the score of the last game runs up
    const e = $('.rcp .sc'), i = at(s, room.me); if (!e || !fresh('rc', (i >= 0 && lastGame(s, i)?.key) + '.' + i)) return; const { a, b } = e.dataset, t0 = performance.now(), won = +a > +b; won ? SFX.crowd() : SFX.taken(); if (calm) return; pop(e.closest('.rcp'));
    const f = t => { if (!e.isConnected) return; const x = Math.min(1, (t - t0) / 750), y = 1 - (1 - x) ** 3; e.textContent = Math.round(a * y) + '-' + Math.round(b * y); if (x < 1) requestAnimationFrame(f); }; requestAnimationFrame(f);
  }
  function gameHTML(s) {
    const lg = s.results.lg, set = s.settings, id = room.me, i = at(s, id), po = s.po, hide = !set.stats, col = set.mode === 'col', live = roundOf(lg, po.r).filter(m => !ended(m)).flatMap(m => [m.a, m.b]).map(k => folk(s)[k]).filter(p => p && !p.bot && s.players.some(q => q.id === p.id)), owes = p => live.some(q => q.id === p.id) && !(p.id in po.mv) && !po.ride[p.id], mine_ = live.some(p => p.id === id), last = recap(s, i);
    if (room.pass ? !room.up : !mine_ || !owes({ id })) {
      const ride = mine_ && po.ride[id], waits = s.players.filter(owes); return paint('mv', `<div class="card stack">${room.pass && passBtn(s) ? '' : last}${room.pass ? '' : ride ? '<p>Your staff is calling this series.</p><button class="btn sm line" data-act="mv-back">I\'ll take it from here</button>' : mine_ ? `<p><b>You're in.</b> ${esc(moveSay(s, i, po.mv[id]))}.</p>` : i >= 0 && !ended(lg.po.at(-1)) && lastGame(s, i)?.won ? '<p>You\'re through to the next round.</p>' : ''}${passBtn(s) || waitFor(s, p => waits.includes(p)) + skipBtns(s, p => waits.includes(p)) || (room.pass ? '<p>The staff is calling the rest.</p>' : '')}</div>`);
    }
    const o = foe(s, id), t = teamOf(s, o), q = teamOf(s, i), m = roundOf(lg, po.r).find(m => m.a === i || m.b === i), sd = m.a === i ? 0 : 1, g = [...m.g].map(c => (c === '1') === !sd), n = g.length + 1, w = g.filter(Boolean).length, l = g.length - w, st = star(t.roster, col), pc = Math.round(100 * beat((sd ? -1 : 1) * seriesOdds(lg, m.a, m.b, 0, 0, set), 0)); A.mv ||= { pick: null }; const pk = A.mv.pick, sw = pk >= 10;
    const card = (v, h, d, on = pk === v) => `<button data-act="mv" data-v="${v}" aria-pressed="${on}"><b>${h}</b><span>${d}</span></button>`, stn = esc(short(st.p.name)), LABEL = ['Play it straight', `Double ${short(st.p.name)}`, 'Slow it down', 'Push the pace'];
    const staff = (q.staff || []).map(c => { const r = COACH[c].rate[t.sys], k = hear(lg.z, gameKey(po.r, n - 1, i), c, r, 4), [a, b] = calls(lg, i, c); return speak(c, hide ? null : r, [hide ? '' : `${SYSTEMS[t.sys].n}: ${r}`, b ? `right ${a} of ${b}` : ''].filter(Boolean).join(', ').replace(/^r/, 'R'), fill(oneOf(NIGHT[k], c + '.' + po.r + n), short(st.p.name)), `data-act="mv" data-v="${k}" aria-pressed="${pk === k}"`, LABEL[k]); }).join('');
    paint('mv', `<div class="mvs">${last && !(room.pass && !po.g && !po.r) ? last : ''}<div class="card stack">${tip('po', staff ? 'Your assistants tell you what they see. Tap one to go with him, or make your own call below. The number is how well he knows this system out of 100, so if they disagree, trust the higher one.' : 'One big scorer and no shooters around him? Double him. If you\'re the underdog, slow it down.')}
      <h3>${room.pass ? esc(mine(s).name) + ', ' : ''}Game ${n} against ${esc(the(s, o))}</h3><div class="row dots">${Array.from({ length: 7 }, (_, k) => `<i class="${k < g.length ? g[k] ? 'w' : 'l' : k === g.length ? 'n' : ''}">${k < g.length ? g[k] ? 'W' : 'L' : ''}</i>`).join('')}<span>${w === l ? (w ? `Tied ${w}-${l}` : ROUND[po.r]) : w > l ? `You lead ${w}-${l}` : `You trail ${w}-${l}`}</span></div>
      <p>${hide ? 'Stats are hidden, so go with your gut.' : pc > 97 ? 'On paper you win <b>almost every game</b>.' : pc < 3 ? 'On paper you need <b>a miracle</b>.' : `On paper you win <b>${pc}%</b> of games.`}${t.sys != null ? ` They run <b>${SYSTEMS[t.sys].n}</b>. ${tag(versus(q.sys, t.sys)).replace('You beat this', 'You have the edge').replace('Beats you', 'They have the edge')}` : ''}</p>
      ${n === 1 ? `<div class="scout">${SLOTS.map(x => { const p = P[t.roster[x]]; return `<div class="${p === st.p && !hide ? 'hot' : ''}"><i>${x}</i><b>${esc(short(p.name))}</b>${hide ? '' : `<span>${p.pts.toFixed(0)} pts</span>${p.shoot ? '<small>shooter</small>' : ''}`}</div>`; }).join('')}</div>` : ''}${staff}</div>
      <div class="mvs2">${card(0, 'Play it straight', 'No tricks. It never backfires.')}${card(1, hide ? 'Double their star' : `Double ${stn}`, hide ? 'Risky if he has shooters around him.' : `He scores ${st.p.pts.toFixed(0)}, the next man ${st.next.pts.toFixed(0)}. ${st.sh || 'No'} ${st.sh === 1 ? 'shooter' : 'shooters'} around him.`)}${card(2, 'Slow it down', `Fewer possessions. Helps the underdog${hide || pc >= 47 ? '' : ', and that\'s you'}.`)}${card(3, 'Push the pace', `More possessions. Helps the favorite${hide || pc <= 53 ? '' : ', and that\'s you'}.`)}${q.sys != null ? card(sw ? pk : 10, sw ? `Switch to ${SYSTEMS[pk - 10].n}` : 'Switch systems', 'For this game. New plays cost 1.5 rating points.', sw).replace('<button', '<button class="wide"') : ''}</div>
      ${A.mv.open && q.sys != null ? `<div class="mvs2 sys2">${SYSTEMS.map((x, k) => k === q.sys ? '' : `<button data-act="mv" data-v="${10 + k}" aria-pressed="${pk === 10 + k}"><b>${x.n}</b>${t.sys != null ? tag(versus(k, t.sys)).replace('You beat this', 'Beats them').replace('Beats you', 'Loses to them') : ''}<span>${hide ? '' : `${hits({ ...q, sys: k }, set.mode)} of 3 demands, coach ${signed(coachBoost(COACH[q.coach].rate[k]))}`}</span></button>`).join('')}</div>` : ''}
      <button class="btn go" data-act="mv-go" ${pk == null || pk === 10 && !A.mv.sys ? 'disabled' : ''}>${pk == null ? 'Make a call' : `Play Game ${n}`}</button><button class="btn sm line" data-act="mv-ride">${q.staff ? 'Let my staff call the rest of this series' : 'Play out the rest of this series'}</button></div>`);
  }
  const moveSay = (s, i, v) => v === 1 ? `You're doubling ${starOf(s, foe(s, folk(s)[i].id))}` : v === 2 ? 'You\'re slowing it down' : v === 3 ? 'You\'re pushing the pace' : v >= 10 ? `You're switching to ${SYSTEMS[v - 10].n}` : 'You\'re playing it straight';
  function path(s, i) { // one line on how the year ended
    const L = s.results.lg; if (!L.seeds) { const w = table(L.days).w[i]; return `${w}-${L.days.length / 2 - w} so far`; } const sd = L.seeds.indexOf(i) + 1, mine_ = L.po.map((m, k) => [m, k]).filter(([m]) => m.a === i || m.b === i), last = mine_.at(-1); if (!last) return `Finished ${sd}th and missed the playoffs`;
    const [m, k] = last; if (!ended(m)) return `${sd} seed, still in it`; const sc = score(m), won = wonBy(m) === i, r = `${Math.max(...sc)}-${Math.min(...sc)}`, o = the(s, m.a === i ? m.b : m.a); return `${sd} seed. ` + (won ? `Won the title, beating ${o} ${r} in the final` : `Lost ${r} to ${o} in the ${['first round', 'semifinals', 'final'][k < 4 ? 0 : k < 6 ? 1 : 2]}`);
  }
  function tradeLine(s, i) { // how this person's trades turned out
    const p = folk(s)[i]; if (!p.r0) return ''; const now = Object.values(p.roster), old = Object.values(p.r0), got = now.filter(x => !old.includes(x)), gave = old.filter(x => !now.includes(x)), nm = l => both(l.map(x => P[x].name)); return got.length ? `<p>Traded ${esc(nm(gave))} for ${esc(nm(got))}.${got.map(x => p.fm?.[x] ? ` ${esc(short(P[x].name))} ${p.fm[x] < 0 ? 'played hurt' : 'caught fire'}.` : '').join('')}</p>` : '';
  }
  function rivalry(s, i) { // how this person's system matched up with everyone else's in the room
    const l = folk(s), n = l.length, by = v => l.map((_, j) => j).filter(j => j !== i && Math.sign(upper(s, i, j)) === v).map(j => `${esc(the(s, j))} (${SYSTEMS[l[j].sys].n})`), u = by(1), d = by(-1);
    return n < 2 || !u.length && !d.length ? '' : `<p>${u.length ? `<b class="up">Had the edge</b> over ${u.join(', ')}. ` : ''}${d.length ? `<b class="dn">At a disadvantage</b> against ${d.join(', ')}.` : ''}</p>`;
  }
  function h2hHTML(s, t) {
    const l = folk(s), n = l.length, nm = i => isMe(l[i].id) ? 'You' : l[i].name; if (n < 2) return '';
    if (n === 2) return `<div><h3 style="margin-bottom:8px">Head-to-head</h3><div class="tie"><b>${esc(nm(0))}</b><span class="led">${t.vs[0][1]}</span><b>${esc(nm(1))}</b><span class="led">${t.vs[1][0]}</span></div></div>`;
    return `<div><h3>Head-to-head</h3><p class="dim small" style="margin:3px 0 6px">Read across: each row's wins and losses against the others.</p><div class="scroll"><table class="hh"><tr><th></th>${l.map((_, i) => `<th>${esc(nm(i).slice(0, 4))}</th>`).join('')}</tr>${l.map((p, i) => `<tr class="${isMe(p.id) ? 'me' : ''}"><th>${esc(nm(i))}</th>${l.map((_, j) => i === j ? '<td class="dim">·</td>' : `<td class="${t.vs[i][j] > t.vs[j][i] ? 'up' : t.vs[i][j] < t.vs[j][i] ? 'dn' : ''}">${t.vs[i][j]}-${t.vs[j][i]}</td>`).join('')}</tr>`).join('')}</table></div></div>`;
  }
  function leagueFinal(s) {
    A.final = true; stage('final'); scrollTo(0, 0); const R = s.results, L = R.lg, pl = folk(s), t = table(L.days), top = wonBy(L.po[6]), n = pl.length, sc = score(L.po[6]), lost = top === L.po[6].a ? L.po[6].b : L.po[6].a, me_ = mine(s), mineTop = top < n && (isMe(pl[top].id) || !!pl[top].human), w = i => `${t.w[i]}-${DAYS - t.w[i]}`;
    const b = Object.values(teamOf(s, top).roster).map(i => P[i]).sort((a, c) => c.ovr - a.ovr)[0], col = s.settings.mode === 'col'; colors(); const nm = tName(s, top), first = R.order[0];
    app.innerHTML = `<div class="page" id="done"><div class="top" style="margin:0"><h2></h2>${soundBtn()}${icon('out', 'quit', 'Leave')}</div><div class="champ">${guy(mineTop || !me_ && !room.pass || isMe(first) && n > 1 ? 'ha' : R.rows.find(r => isMe(r.id))?.r > 1 ? '' : 'sa', mineTop)}<h1>${esc(nm)} won it all</h1><span class="led">${w(top)}</span><p>Beat ${esc(the(s, lost))} ${Math.max(...sc)}-${Math.min(...sc)} in the final</p><p>${esc(X.moment(L, 6, col))}</p>${top >= n && n > 1 ? `<p><b>${isMe(first) ? 'You' : esc(nameOf(s, first))} finished best in the room</b></p>` : ''}</div>
      <div class="row">${me_ ? '<button class="btn grow" data-act="card">Share my result</button>' : shareBest(s)}<div class="grow" id="again"></div></div>${beatBtn(s)}
      ${whyCard(s)}
      <div><h3 style="margin-bottom:8px">Awards</h3><div class="aw">${X.awards(L, col).map(([h, x, d]) => `<div style="${tint(teamInfo(x.p.mode, x.p.team).c1)}"><span class="f">${jersey(x.p, SLOTS.find(z => teamOf(s, x.i).roster[z] === x.p.id))}</span><span class="grow"><small>${h}</small><b>${esc(x.p.name)}</b><span class="dim small">${esc(tName(s, x.i))}. ${d}</span></span></div>`).join('')}</div></div>
      ${h2hHTML(s, t)}<div><h3 style="margin-bottom:8px">How everyone finished</h3>${R.order.map(id => { const i = pl.findIndex(p => p.id === id); return i < 0 ? '' : stand(s, R.rows.find(r => r.id === id), pl[i], `<p><b>${esc(path(s, i))}</b></p>${tradeLine(s, i)}${rivalry(s, i)}`); }).join('')}</div>
      <div><h3 style="margin-bottom:4px">Playoffs</h3>${[2, 1, 0].map(r => roundHTML(s, r)).join('')}</div>
      <div><h3 style="margin-bottom:8px">Final standings</h3><p class="dim small" style="margin-bottom:6px">Tap a team to see its players and coach.</p><div class="ft">${L.seeds.map((i, k) => `<button data-act="lt" data-i="${i}" class="${side(s, i)} ${k === 7 ? 'cut' : ''}"><i>${k + 1}</i><b>${esc(tName(s, i))}${owner(s, i)}</b><span>${w(i)}</span></button>`).join('')}</div></div><div id="tally"></div><div id="below"></div></div>${room.solo ? '' : REACT}`;
    colors(top < n && pl[top].tc != null ? { c1: KIT[pl[top].tc], c2: '#ffc247' } : teamInfo(b.mode, b.team)); if (mineTop) { SFX.roar(); confetti(); } else SFX.crowd();
    pop($('.champ h1'), 120); pop($('.champ .led'), 260);
    keepCup(s, top); store.set('learned', true); if (!room.solo && Net.user && !Net.user.guest) badgeCheck(); paintDone(s);
  }
  /* ---------- the report ---------- */
  const reportOf = (s, id) => { try { return X.report(s, id, i => the(s, i)); } catch { return null; } };
  function whyCard(s) { const r = mine(s) && reportOf(s, room.me); return r ? `<div class="card why"><h3>${r.head}</h3><p>${esc(r.sum)}</p>${r.tips[0] ? `<p><b>Next time:</b> ${esc(r.tips[0].t)}. ${esc(r.tips[0].d)}</p>` : ''}<button class="btn" data-act="why" data-id="${esc(room.me)}">Full report</button></div>` : ''; }
  function whySheet(id) {
    const s = room.s, r = reportOf(s, id); if (!r) return; const part = (h, l, c) => l.length ? `<div><h3>${h}</h3><div class="people wy ${c}">${l.map(x => `<div><span class="grow"><b>${esc(x.t)}</b><br><span class="dim small">${esc(x.d)}</span></span></div>`).join('')}</div></div>` : '';
    sheet(`<div class="row"><h2 class="grow">${isMe(id) ? r.head : esc(s.players.find(p => p.id === id)?.name || 'Report')}</h2>${icon('x', 'close', 'Close')}</div><p>${esc(r.sum)}</p>${part('Do this next time', r.tips, 'tp_')}${part('What hurt', r.bad, 'dn_')}${part('What helped', r.good, 'up_')}`);
  }
  /* ---------- trophy room ---------- */
  function keepCup(s, top) { // online titles are kept by the server. Everything else is kept on this device
    const L = s.results.lg, p = folk(s)[top]; if (!p || p.bot || !(isMe(p.id) || p.human) || !room.solo && !Net.user?.guest) return; const cups = store.get('cups', []), at = Math.round(s.results.at); if (cups.some(c => c.at === at)) return;
    const f = L.po[6], l = wonBy(f) === f.a ? f.b : f.a, o = teamOf(s, l); cups.unshift({ at, mode: s.settings.mode, w: table(L.days).w[top], roster: p.roster, sys: p.sys, coach: p.coach, team: p.tn || (p.human ? p.name : ''), tc: p.tc, k: p.human ? 'Pass and play' : room.solo ? 'Solo' : 'Online', beat: { ...(l < folk(s).length ? { n: tName(s, l) } : { t: o.t, e: o.e }), g: f.g.length } }); store.set('cups', cups.slice(0, 80)); toast('Added to your trophy room');
  }
  async function cups(who, name) {
    view = 'cups'; stage('profile'); colors(); let on = []; const draw = () => {
      const l = [...on.map(c => ({ ...c, k: 'Online' })), ...(who ? [] : store.get('cups', []))].filter(c => c.roster && SLOTS.every(x => P[c.roster[x]])).sort((a, b) => b.at - a.at), foe_ = b => b?.n || (b?.t ? `the ${eraLabel(b.e)} ${combos.find(c => c.team === b.t && c.era === b.e)?.short || ''}` : ''); if (view !== 'cups') return;
      app.innerHTML = `<div class="page">${top(name ? esc(name) + '\'s trophies' : 'Trophy room', who ? 'friends' : 'home')}${l.length ? `<p>${l.length} ${l.length === 1 ? 'title' : 'titles'}</p><div class="cups">${l.map(c => { const c1 = c.tc != null ? KIT[c.tc] : teamInfo(c.mode, P[SLOTS.map(x => c.roster[x]).sort((a, b) => P[b].ovr - P[a].ovr)[0]].team).c1; return `<div style="${tint(c1)}"><div class="shelf">${CUP}<span><b>${esc(c.team || 'Champions')}</b><span class="led">${c.w}-${82 - c.w}</span></span></div><div class="mini"><div class="five">${SLOTS.map(x => { const q = P[c.roster[x]]; return `<span class="f" style="${tint(teamInfo(q.mode, q.team).c1)}">${tile(q.name)}</span>`; }).join('')}</div></div><p class="dim small">${foe_(c.beat) ? `Beat ${esc(foe_(c.beat))} 4-${c.beat.g - 4} in the final. ` : ''}${c.sys != null ? SYSTEMS[c.sys].n + (c.coach && COACH[c.coach] ? ` with ${esc(COACH[c.coach].name)}` : '') + '. ' : ''}${MODES[c.mode]}, ${c.k.toLowerCase()}, ${new Date(c.at).toLocaleDateString(undefined, { day: 'numeric', month: 'short', year: 'numeric' })}.</p></div>`; }).join('')}</div>` : `<div class="empty">${CUP}<p>${who ? 'No titles yet.' : 'Win a league and that team goes on the shelf here.'}</p>${who ? '' : '<button class="btn go" data-act="solo">Go win one</button>'}</div>`}</div>`; };
    draw(); if (Net.user?.name && !Net.user.guest && !off) try { on = await Net.rpc('trophies_get', { who: who || null }); draw(); } catch { }
  }
  function facing(s, i) { const k = folk(s).findIndex(p => isMe(p.id)), u = k < 0 || k === i ? 0 : upper(s, k, i); return u ? `<p><b class="${u > 0 ? 'up' : 'dn'}">${u > 0 ? 'You' : 'They'} had ${slight(u) ? 'a slight' : 'the'} edge on ${u > 0 ? 'them' : 'you'}.</b> ${whyEdge(s, k, i)}.</p>` : ''; }
  function leagueTeam(i) {
    const s = room.s, L = s.results.lg, p = teamOf(s, i), n = folk(s).length, st = strength(Object.values(p.roster), s.settings.mode, p);
    sheet(`<div class="row"><h2 class="grow">${esc(tName(s, i))}</h2>${icon('x', 'close', 'Close')}</div>${p.sys != null ? `<p>${SYSTEMS[p.sys].n}, ${p.coach ? 'coached by ' + esc(COACH[p.coach].name) : 'run by an interim coach'}${p.staff ? `, with ${esc(both(p.staff.map(c => COACH[c].name)))}` : ''}</p>` : ''}<p>Team rating ${st.s.toFixed(1)}. ${esc(path(s, i))}.</p>${facing(s, i)}<div class="people">${SLOTS.map(x => { const q = P[p.roster[x]]; return `<div><b style="width:34px">${x}</b><span class="grow"><b>${esc(q.name)}</b>${i < n ? `<br><span class="dim small">${esc(q.combo.name)}, ${eraLabel(q.era)}</span>` : ''}</span><b>${Math.round(q.ovr)}</b></div>`; }).join('')}</div><div class="fit">${st.notes.map(z => `<span class="${z[0] < 0 ? 'm' : ''}">${z[1]} ${signed(z[0])}</span>`).join('')}</div>${p.real ? `<p class="dim small">${esc(st.notes.find(z => z[1] === 'Real-life strength')[2])}.</p>` : ''}`);
  }
  function paintDone(s) {
    if (!A.final) return; const host = s.host === room.me;
    if (s.daily) return paint('again', '<button class="btn go" style="width:100%" data-act="home">Done</button>');
    paint('again', room.solo || host ? `<button class="btn go" style="width:100%" data-act="rematch">${s.beat ? 'Try again' : 'Rematch'}</button>` : `<p class="dim">${esc(nameOf(s, s.host))} can start a rematch</p>`);
    const t = [...s.players, ...s.watchers].map(p => [nameOf(s, p.id), s.tally[p.id] || 0]).sort((a, b) => b[1] - a[1]);
    paint('tally', s.game > 1 ? `<h3 style="margin:6px 0 8px">Tonight's score</h3><p>${t.map(x => esc(x[0]) + ' ' + x[1]).join(', ')}</p>` : '');
    paint('below', s.beat ? '' : room.solo || host ? '<button class="btn line" style="width:100%;margin-top:6px" data-act="lobby">Change settings</button>' : '');
  }
  async function badgeCheck() { try { const b = (await Net.rpc('stats_get', { who: null })).badges, old = store.get('badges.' + Net.user.id, null); store.set('badges.' + Net.user.id, b); if (old) b.filter(x => !old.includes(x)).forEach((x, i) => setTimeout(() => { SFX.pick(); toast('New badge: ' + (BADGES[x]?.[0] || x)); }, 700 + i * 1500)); } catch { } }
  /* one small particle loop for everything that flies: confetti falls, bursts pop out from a point */
  let bits = [], fxOn = false;
  function fly(add) {
    if (calm) return; const c = $('#fx'), x = c.getContext('2d'); bits.push(...add); if (fxOn) return; fxOn = true; c.hidden = false; c.width = innerWidth; c.height = innerHeight; let last = performance.now();
    (function go(t) { const k = Math.min(3, Math.max(.2, (t - last) / 16.7)); last = t; x.clearRect(0, 0, c.width, c.height); bits = bits.filter(q => q.y < c.height + 20 && (q.life -= k) > 0); for (const q of bits) { q.vy = Math.min(q.max, q.vy + q.g * k); q.vx *= .985; q.x += (q.vx + (q.g < .1 ? Math.sin(q.a) : 0)) * k; q.y += q.vy * k; q.a += q.sp * k; const co = Math.cos(q.a), si = Math.sin(q.a); x.setTransform(co, si, -si, co, q.x, q.y); x.fillStyle = q.c; x.globalAlpha = Math.min(1, q.life / 14); if (q.o) { x.beginPath(); x.arc(0, 0, q.s / 2, 0, 7); x.fill(); } else x.fillRect(-q.s / 2, -q.s / 4, q.s, q.s / 2); } x.setTransform(1, 0, 0, 1, 0, 0); x.globalAlpha = 1; if (bits.length) requestAnimationFrame(go); else { fxOn = false; c.hidden = true; } })(last);
  }
  const confetti = (n = 170) => fly(Array.from({ length: n }, () => ({ x: Math.random() * innerWidth, y: -Math.random() * innerHeight * .8 - 10, vx: 0, vy: 2 + Math.random() * 3, g: .01, max: 6, s: 7 + Math.random() * 8, a: Math.random() * 6, sp: .08, life: 600, c: pickOne(PARTY), o: false })));
  const burst = (x, y, n = 20, cs = PARTY) => fly(Array.from({ length: n }, () => { const a = Math.random() * 6.3, v = 3 + Math.random() * 6; return { x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 3, g: .32, max: 14, s: 4 + Math.random() * 6, a, sp: .2, life: 26 + Math.random() * 16, c: pickOne(cs), o: Math.random() < .5 }; }));
  async function shareCard() {
    const s = room.s, p = mine(s) || bestHuman(s), r = s.results.rows.find(x => x.id === p.id), pl = s.results.order.indexOf(p.id) + 1, th = ['', '1st', '2nd', '3rd'][pl] || pl + 'th';
    const line = s.daily ? 'Daily challenge, ' + s.daily : s.results.lg ? ['Missed the playoffs', 'Made the playoffs', 'Reached the semifinals', 'Lost in the final', 'Won the title'][r.r] + ' in the ' + MODES[s.settings.mode] + ' league' : s.players.length > 1 ? (pl === 1 ? 'Won' : 'Finished ' + th + ' of ' + s.players.length) + ' in ' + MODES[s.settings.mode] + (s.settings.tank ? ' tank' : '') + ' mode' : MODES[s.settings.mode];
    const url = preview || location.protocol === 'file:' ? 'Can you go 82-0?' : location.host + location.pathname.replace(/\/(index\.html)?$/, ''), blob = await window.makeCard({ plan: p.coach ? SYSTEMS[p.sys].n + ', coached by ' + COACH[p.coach].name : '', name: p.tn || (p.name === 'You' ? 'My five' : p.name), color: p.tc != null ? KIT[p.tc] : null, ids: p.roster, w: r.w, l: r.l, line, sub: url }); A.blob = blob;
    let can = false; try { can = !preview && navigator.canShare?.({ files: [new File([blob], 'run-the-table.png', { type: 'image/png' })] }); } catch { }
    sheet(`<div class="row"><h2 class="grow">Your result</h2>${icon('x', 'close', 'Close')}</div><img src="${URL.createObjectURL(blob)}" alt="Result card: ${r.w}-${r.l}" style="width:100%;max-height:56dvh;object-fit:contain">${can ? '<button class="btn go" data-act="share-file">Share</button>' : ''}${preview ? '<p class="dim">Press and hold the picture to save it, or take a screenshot.</p>' : `<a class="btn" download="run-the-table.png" href="${URL.createObjectURL(blob)}">Save picture</a>`}`);
  }

  /* ---------- daily ---------- */
  const dailyLine = r => r.l === 0 ? 'You ran the table' : r.w >= 70 ? 'What a season' : r.w >= 55 ? 'Solid season' : r.w >= 41 ? 'Winning record' : 'Rough season';
  const streakLine = () => { const n = streak(), to = n < 7 ? 7 : n < 30 ? 30 : 0; return `<b>${n} ${n === 1 ? 'day' : 'days'} in a row</b>${to ? `. ${to - n} more for the ${BADGES['streak' + to][0]} badge` : ''}`; };
  async function openDaily() {
    const d = today(), saved = store.get('daily.' + d, {}), info = daily(d); let mineRow = null;
    if (Net.user && !Net.user.guest && Net.user.name) try { const b = await Net.rpc('daily_board', { d }); mineRow = b.mine; } catch { }
    if (saved.w == null && saved.coach === undefined) delete saved.picks;
    if (saved.w != null || mineRow) { view = 'dailyb'; const w = mineRow?.w ?? saved.w; colors(); stage('dailyb'); app.innerHTML = `<div class="page">${top('Daily challenge')}<div class="champ">${guy(w >= 41 ? 'ha' : 'sa', w >= 70)}<h1>Done for today</h1><span class="led">${w}-${82 - w}</span><p>New spins at midnight UTC</p></div><p class="streak">${mi('fire')} ${streakLine()}</p><div id="dboard"></div></div>`; return dailyBoard(); }
    if (saved.sys == null) return sheet(`<div class="row"><h2 class="grow">Daily challenge</h2>${icon('x', 'close', 'Close')}</div><p>Everyone gets the same four coaches and the same five spins today, in ${MODES[info.mode]} mode. No respins, no timer, one try. The same team always gets the same record, so it's all about your picks.</p><button class="btn go" data-act="go-daily">Start</button>`);
    startDaily(saved);
  }
  function startDaily(saved) {
    closeSheet(); const d = today(), key = 'daily.' + d, online = Net.user && !Net.user.guest && Net.user.name, r = new DailyRoom(me(), d, saved, online ? async (ids, lineup, sys, coach) => { const b = await Net.rpc('daily_submit', { d, ids, lineup, sys, coach }).catch(e => { if (e.off) { off = true; return null; } throw e; }); sent = !!b; return b; } : null); let sent = false;
    r.on(s => { const p = s.players[0], sv = { picks: p.picks.map(k => k.id), roster: p.roster, sys: p.sys, coach: p.coach }; if (s.results) { sv.w = s.results.rows[0].w; sv.unsent = !sent && !r.err; if (r.err) toast(r.err, true); } store.set(key, sv); }); enter(r);
  }
  async function dailyBoard() {
    const el = $('#dboard'); if (!el) return; if (off && Net.ready) { el.innerHTML = `<p>${who() && !who().guest ? 'You\'re offline. Your score goes on the leaderboard when you connect again today.' : 'You\'re offline. Connect and sign in today to put your score on the leaderboard.'}</p>`; return; } if (!Net.ready || !Net.user || Net.user.guest) { el.innerHTML = `<p class="dim">${Net.ready ? 'Sign in to put your score on the leaderboard.' : 'The leaderboard switches on once online play is set up.'}</p>`; return; }
    try { const b = await Net.rpc('daily_board', { d: today() }); if (b.streak != null) { store.set('days', { u: Net.user.id, d: today(), n: b.streak }); const l = $('.streak'); if (l) l.innerHTML = mi('fire') + ' ' + streakLine(); } el.innerHTML = `<h3 style="margin-bottom:6px">Today's leaderboard</h3><table>${b.top.map(x => `<tr class="${x.me ? 'me' : ''}"><td>${x.rank}</td><td><b>${esc(x.name)}</b>${x.friend ? ' <span class="dim small">friend</span>' : ''}</td><td class="led">${x.w}-${82 - x.w}</td></tr>`).join('')}</table>`; } catch (e) { el.innerHTML = `<p class="dim">${esc(e.message)}</p>`; }
  }

  /* ---------- beat my team ---------- */
  const HOME = 'https://its-asta.github.io/run-the-table/', here = () => preview || !/^http/.test(location.protocol) ? HOME : location.origin + location.pathname.replace(/index\.html$/, '');
  const beatOf = s => s.daily ? null : mine(s) || (room.pass ? bestHuman(s) : null), canBeat = (s, p) => p && !s.settings.dupes && packTeam(p, s.settings.tank);   // the daily stays out of it: a link would let people practise today's spins
  const beatBtn = s => canBeat(s, beatOf(s)) ? `<button class="btn" data-act="beat">${s.beat ? 'Send it back' : room.pass ? `Challenge a friend with ${esc(beatOf(s).name)}'s spins` : 'Challenge a friend'}</button>` : '';
  async function shareBeat() {
    const s = room.s, p = beatOf(s), code = canBeat(s, p); if (!code) return; const f = fixedWins(before(p), s.settings.mode, s.settings.tank), by = p.tn || (p.name === 'You' ? '' : p.name), url = here() + '?beat=' + code + (by ? '&by=' + encodeURIComponent(by) : '');
    const text = s.beat ? `I went ${f.w}-${82 - f.w} with your spins, you went ${s.beat.w}-${82 - s.beat.w}. Your turn.` : `My five is good for ${f.w}-${82 - f.w}. Same spins, same coaches. Can you ${s.settings.tank ? 'lose more' : 'beat it'}?`;
    try { if (navigator.share && /Mobi|Android/i.test(navigator.userAgent)) return await navigator.share({ title: 'Run The Table', text, url }); } catch (e) { if (e.name === 'AbortError') return; }
    try { await navigator.clipboard.writeText(text + ' ' + url); toast('Challenge copied. Paste it in your chat.'); } catch { sheet(`<div class="row"><h2 class="grow">Challenge a friend</h2>${icon('x', 'close', 'Close')}</div><p>${esc(text)}</p><input type="text" readonly value="${esc(url)}" aria-label="Challenge link"><p class="dim small">Press and hold the link to copy it.</p>`); }
  }
  let dare = null;   // the challenge somebody sent you
  function beatSheet(code, by) {
    const t = unpackTeam(code); if (!t) return toast('That challenge link is broken or from an older version', true); dare = { ...t, name: (by || '').replace(/[^\p{L}\p{N} '&._-]/gu, '').trim().slice(0, 20) || 'Your friend' }; const f = fixedWins(t, t.mode, t.tank);
    sheet(`<div class="row"><h2 class="grow">${esc(dare.name)} challenged you</h2>${icon('x', 'close', 'Close')}</div><div class="champ" style="padding:14px"><span class="led">${f.w}-${82 - f.w}</span></div><p>You get the same five spins${t.sys == null ? '' : ' and the same four coaches'}, in ${MODES[t.mode]} mode. ${t.tank ? 'It\'s tank mode, so the worst record wins.' : 'Draft a better team and beat that record.'} There's no luck in it and no timer. You'll see their five at the end.</p><button class="btn go" data-act="go-beat">Take the challenge</button><button class="btn line" data-act="close">Not now</button>`);
  }
  function beatFinal(s) { const [a, b] = s.results.rows, me_ = a.id === room.me, n = esc(s.beat.name); return a.w === b.w ? (me_ ? 'You edge it on rating' : `${n} edges it on rating`) : me_ ? `You beat ${n}` : `${n} still wins`; }

  /* ---------- account, friends, profile ---------- */
  const BADGES = { first_win: ['First win', 'Finish top of your room'], ring: ['League champion', 'Win the title in a league with friends'], perfect: ['Ran the table', 'Go 82-0'], seventy: ['70 club', 'Win 70 or more games'], no_stars: ['Role players', 'Win with no All-Stars'], full_house: ['Beat the room', 'Win a full 8-player game'], tank: ['Tank commander', 'Win in tank mode'], winless: ['Rock bottom', 'Go 0-82 in tank mode'], thief: ['Thief', 'Win with a stolen player'], photo: ['Photo finish', 'Win on a tiebreaker'], misfit: ['Against the grain', 'Win with a coach who is wrong for your system'], old_school: ['Old school', 'Win with nobody after the 1980s'], ten_wins: ['Dynasty', 'Win 10 games'], streak7: ['Week straight', 'Play the daily 7 days in a row'], streak30: ['Every single day', 'Play the daily 30 days in a row'] };
  const notReady = () => sheet(`<div class="row"><h2 class="grow">Online play isn't on yet</h2>${icon('x', 'close', 'Close')}</div><p>${preview ? 'This is the preview, so rooms, friends and accounts are switched off. They work on your own site after the Supabase setup.' : 'Whoever runs this site still has to connect Supabase. The steps are in the README.'}</p><button class="btn go" data-act="solo">Play solo vs bots</button>`);
  /* Sign in. The mascot hangs over the top of the form: he reads along while you type, covers his eyes for your password,
     and peeks when you ask to see it. */
  const EYE = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/></svg>', NOEYE = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 9c2 3 5 5 8 5s6-2 8-5M12 14v4M6 12.6L4 16M18 12.6l2 3.4"/></svg>';
  const MITT = '<path d="M-21 3c0-15 9-19 21-19s21 4 21 19c0 8-5 11-11 11h-20c-6 0-11-3-11-11z" fill="#f5f7ff" stroke="#0c1330" stroke-width="3.4"/><path d="M-7-3v10M7-3v10" stroke="#0c1330" stroke-width="3" stroke-linecap="round"/>';
  function auth(tab = 'in', next) {
    if (next !== undefined) A.next = next; const was = $('.auth'), f = (id, l, type, ac, x = '') => `<label>${l}<input id="${id}" type="${type}" autocomplete="${ac}" ${x} required></label>`, fresh_ = tab === 'up' || tab === 'pw';
    if (!was) { back = document.body.dataset.view; app.hidden = true; stage('auth'); }
    over.innerHTML = `<div class="auth"><div><div class="guy ${was ? '' : 'new'}"><div class="bd">${BALL}</div></div><svg class="hands ${was ? '' : 'new'}" viewBox="0 0 176 170" aria-hidden="true"><g class="hl"><g transform="translate(30 148)">${MITT}</g></g><g class="hr"><g transform="translate(146 148)">${MITT}</g></g></svg><div class="box" role="dialog" aria-modal="true" aria-label="Your account"><h2>${{ in: 'Welcome back', up: 'Join the league', guest: 'Join as a guest', forgot: 'Reset password', name: 'Pick a username', pw: 'New password' }[tab]}</h2>${icon('x', 'close', 'Close')}<form class="stack" data-form="${tab}">
      ${tab === 'up' || tab === 'name' ? f('f-user', 'Username', 'text', 'username', 'maxlength="16" autocapitalize="none" spellcheck="false"') : ''}${tab === 'guest' ? f('f-user', 'Your name', 'text', 'nickname', 'maxlength="14"') : ''}${['in', 'up', 'forgot'].includes(tab) ? f('f-email', 'Email', 'email', 'email') : ''}${['in', 'up', 'pw'].includes(tab) ? `<div class="fld"><label for="f-pass">Password</label><span class="pw"><input id="f-pass" type="password" autocomplete="${fresh_ ? 'new-password' : 'current-password'}" minlength="6" autocapitalize="none" autocorrect="off" spellcheck="false" required><button type="button" class="eye" data-act="eye" aria-label="Show password" aria-pressed="false">${EYE}<span>Show</span></button></span></div>` : ''}
      ${fresh_ ? '<p class="need small" id="pwn"><i></i>At least 6 characters</p>' : ''}${tab === 'up' ? '<p class="dim small">Friends find you by your username. Your email stays private.</p>' : ''}<p class="err" id="err" role="alert"></p><button class="btn go">${{ in: 'Sign in', up: 'Create account', guest: 'Join', forgot: 'Send reset email', name: 'Save username', pw: 'Save password' }[tab]}</button></form>
      ${tab === 'in' ? '<button class="btn line" data-act="auth" data-t="up">Create an account</button><button class="btn line sm" data-act="auth" data-t="forgot">Forgot password</button>' : tab === 'up' || tab === 'forgot' ? '<button class="btn line" data-act="auth" data-t="in">I have an account</button>' : tab === 'guest' ? '<button class="btn line" data-act="auth" data-t="up">Create an account instead</button>' : ''}</div></div></div>`;
    face();
  }
  let moodEnd = 0;
  function face(mood) { // what the mascot does right now
    const w = $('.auth>div'); if (!w || !mood && Date.now() < moodEnd) return; if (mood) moodEnd = Date.now() + 1100; const el = document.activeElement, i = el?.matches?.('.auth input') ? el : null, pass = i?.id === 'f-pass'; w.className = mood || (pass ? i.type === 'password' ? 'hide' : 'peek' : ''); if (mood) return;
    const pu = $('.guy .pu'); pu.style.transform = i ? `translate(${pass ? 0 : Math.min(5, i.value.length * .5 - 5)}px,${pass && i.type === 'password' ? 0 : 6}px)` : '';
  }
  function eye(b) {
    const i = $('#f-pass'), show = i.type === 'password', at = [i.selectionStart, i.selectionEnd]; i.type = show ? 'text' : 'password'; b.setAttribute('aria-pressed', show); b.setAttribute('aria-label', show ? 'Hide password' : 'Show password'); b.innerHTML = (show ? NOEYE : EYE) + `<span>${show ? 'Hide' : 'Show'}</span>`; i.focus({ preventScroll: true }); try { i.setSelectionRange(...at); } catch { } SFX.pop(); face();
  }
  async function submitForm(kind, f) {
    const v = id => $('#' + id, f)?.value.trim(), go = $('.btn.go', f), ps = $('#f-pass', f); if (ps?.type === 'text') eye($('.eye', f));
    go?.classList.add('load'); if ($('#err')) $('#err').textContent = ''; try { await run('form', async () => { try { if (preview && kind !== 'kit') throw Error('This is the preview, so accounts are off here. They work on your own site.');
      if (kind === 'kit') return saveKit();
      if (kind === 'join') { const c = v('f-code').toUpperCase(); if (c.length !== 5) throw Error('Room codes have 5 letters'); return joinCode(c); }
      if (kind === 'friend') { toast(await Net.rpc('friend_request', { name: v('f-friend') })); f.reset(); return friends(); }
      if (kind === 'forgot') { await Net.forgot(v('f-email')); closeSheet(); return toast('Reset email sent'); }
      if (kind === 'in') await Net.signIn(v('f-email'), $('#f-pass', f).value); if (kind === 'up') await Net.signUp(v('f-user'), v('f-email'), $('#f-pass', f).value); if (kind === 'guest') await Net.guest(v('f-user')); if (kind === 'name') await Net.setName(v('f-user')); if (kind === 'pw') await Net.newPassword($('#f-pass', f).value);
      if (Net.user && !Net.user.name) return auth('name'); document.activeElement?.blur(); face('yes ha'); SFX.swish(); if (!calm && $('.auth')) await new Promise(r => setTimeout(r, 650)); store.set('user', { id: Net.user.id, name: Net.user.name, guest: !!Net.user.guest }); teamSync(); sendDaily(); closeSheet(); const n = A.next; A.next = null; if (n) n(); else home();
    } catch (e) { const er = $('#err'); if (er) { er.textContent = e.message; e.shown = true; SFX.taken(); } face('no sa'); setTimeout(face, 1150); throw e; } }); } finally { go?.classList.remove('load'); }
  }
  const needUser = (next, guestOk) => { if (!Net.ready) return preview ? auth(guestOk ? 'guest' : 'in', next) : notReady(); if (off) return offSheet(); if (Net.user?.name && (guestOk || !Net.user.guest)) return next(); auth(Net.user && !Net.user.name ? 'name' : guestOk ? 'guest' : 'in', next); };
  const joinCode = code => needUser(() => run('join', async () => { const r = await Net.join(code); closeSheet(); enter(r); }), true);
  function joinSheet() { if (!Net.ready) return notReady(); if (off) return offSheet(); sheet(`<div class="row"><h2 class="grow">Join a room</h2>${icon('x', 'close', 'Close')}</div><form class="stack" data-form="join"><label>Room code<input id="f-code" type="text" maxlength="5" autocapitalize="characters" autocomplete="off" style="font:400 50px Sofia,sans-serif;text-align:center;letter-spacing:.12em;text-transform:uppercase"></label><button class="btn go">Join</button></form>`); }
  async function friends(pickForRoom) {
    const inRoom = pickForRoom || A.inviting; A.inviting = !!inRoom; if (!inRoom) { view = 'friends'; stage('friends'); if (!$('#fl')) app.innerHTML = `<div class="page">${top('Friends')}<form class="stack" data-form="friend"><label>Add by username<div class="row"><input id="f-friend" type="text" autocapitalize="none" autocomplete="off"><button class="btn go">Add</button></div></label></form><div id="fl" class="stack"></div></div>`; }
    let d; try { d = await Net.rpc('friends_list'); } catch (e) { return toast(e.message, true); }
    if (inRoom) return sheet(`<div class="row"><h2 class="grow">Invite friends</h2>${icon('x', 'close', 'Close')}</div><div class="people">${d.friends.map(p => `<div>${ava(p.name, p.id, p.online ? 'on' : '')}<b class="grow">${esc(p.name)}</b><button class="btn sm go" data-act="send-invite" data-id="${p.id}">Invite</button></div>`).join('') || '<p class="dim">No friends added yet. Copy the invite link instead, or add friends from the home screen.</p>'}</div><p class="dim small">They see it when the game is open. A green dot means they're here now.</p>`);
    const row = (p, b) => `<div>${ava(p.name, p.id)}<b class="grow">${esc(p.name)}</b>${b}</div>`, b = (a, l, id, c = 'line') => `<button class="btn sm ${c}" data-act="${a}" data-id="${id}">${l}</button>`;
    paint('fl', (d.incoming.length ? `<div><h3>Requests</h3><div class="people">${d.incoming.map(p => row(p, b('f-yes', 'Accept', p.id, 'go') + b('f-no', 'Decline', p.id) + b('f-block', 'Block', p.id, 'line bad'))).join('')}</div></div>` : '') +
      `<div><h3>Your friends</h3><div class="people">${d.friends.map(p => `<div>${ava(p.name, p.id, p.online ? 'on' : '')}<b class="grow">${esc(p.name)}</b>${b('f-stats', 'Stats', p.id)}<button class="btn sm line" data-act="f-cups" data-id="${p.id}" data-n="${esc(p.name)}">Trophies</button>${b('f-more', 'More', p.id)}</div>`).join('') || '<p class="dim" style="padding:10px 0">Nobody yet. Type a friend\'s username above to send a request.</p>'}</div></div>` +
      (d.sent.length ? `<div><h3>Waiting for an answer</h3><div class="people">${d.sent.map(p => row(p, b('f-no', 'Cancel', p.id))).join('')}</div></div>` : '') + (d.blocked.length ? `<div><h3>Blocked</h3><div class="people">${d.blocked.map(p => row(p, b('f-unblock', 'Unblock', p.id))).join('')}</div></div>` : ''));
  }
  async function profile(who) {
    const d = await run('stats', () => Net.rpc('stats_get', { who: who || null })); if (!d) return; view = 'profile'; stage('profile'); const n = (v, l) => `<div><span class="led">${v ?? '-'}</span>${l}</div>`;
    app.innerHTML = `<div class="page">${top(esc(d.name), who ? 'friends' : 'home')}${who ? '' : `<div id="kit">${kitRow()}</div>`}<div class="nums">${n(d.games, 'Games')}${n(d.wins, 'Wins')}${n(d.best, 'Best season')}${n(d.avg && Math.round(d.avg), 'Average')}</div>${d.fav && P[d.fav.id] ? `<p><b>Most drafted:</b> ${esc(P[d.fav.id].name)}, ${d.fav.n} ${d.fav.n === 1 ? 'time' : 'times'}</p>` : ''}
      ${d.versus.length ? `<div><h3>Against friends</h3><table>${d.versus.map(v => `<tr><td><b>${esc(v.name)}</b></td><td>${v.w} won, ${v.l} lost</td></tr>`).join('')}</table></div>` : ''}<div><h3 style="margin-bottom:10px">Badges</h3><div class="badges">${Object.entries(BADGES).map(([k, b]) => `<div class="${d.badges.includes(k) ? '' : 'no'}"><b>${b[0]}</b>${b[1]}</div>`).join('')}</div></div><p class="dim small">Only games against other people count here, not bots.</p>${who ? '' : '<button class="btn" data-act="cups">Trophy room</button><button class="btn line" data-act="signout">Sign out</button>'}</div>`;
  }

  /* ---------- clicks ---------- */
  const copyLink = async () => { const link = location.origin + location.pathname + '?room=' + room.s.code; try { if (navigator.share && /Mobi|Android/i.test(navigator.userAgent)) await navigator.share({ title: 'Run The Table', text: 'Join my room: ' + room.s.code, url: link }); else { await navigator.clipboard.writeText(link); toast('Link copied'); } } catch (e) { if (e.name !== 'AbortError') toast('Send them this code: ' + room.s.code); } };
  const toTop = () => { if (scrollY > 40) scrollTo({ top: 0, behavior: calm ? 'auto' : 'smooth' }); };
  const doPick = (id, l) => run('pick', async () => { await room.pick(id, l); SFX.pick(); A.sel = null; });
  const ACT = {
    home, close: closeSheet, eye, install, retry: () => run('retry', async () => { await connect(); if (off) toast('Still no connection', true); else { closeSheet(); toast('You\'re back online'); } }),
    pass: passSetup, 'go-pass': () => { keep(); const r = new PassRoom(crewNames(), settings, pbots); r.start(); enter(r); }, cover: () => room.cover(), take: () => { A.open = A.sel = null; SFX.lock(); room.take(); },
    'crew-add': () => { crew.push({ n: '' }); crewDone(); $$('#crew input').at(-1)?.focus(); }, 'crew-x': b => { crew.splice(+b.dataset.id, 1); crewDone(); },
    resume: () => { const d = savedGame(); closeSheet(); if (d) enter(restore(d)); }, 'no-resume': () => { store.set('local', null); closeSheet(); }, mute(b) { SFX.toggle(); $$('[data-act=mute]').forEach(x => x.outerHTML = soundBtn()); }, help: () => sheet(HELP), more: () => { A.more = !A.more; },
    beat: () => run('beat', shareBeat), 'go-beat': () => { if (!dare) return; closeSheet(); keep(); enter(new BeatRoom(me(), dare)); }, guide: () => { closeSheet(); keep(); store.set('learned', false); const r = new LocalRoom(me(), { ...DEFAULTS, timer: 0 }, 3); r.start(); enter(r); },
    'tip-ok': b => { (A.tips ||= {})[b.dataset.k] = 1; retip(); }, 'tip-off': () => { store.set('learned', true); retip(); },
    solo: () => { closeSheet(); setup(true); }, 'new-room': () => needUser(() => setup(false)), join: joinSheet, daily: () => run('daily', openDaily), 'go-daily': () => { keep(); startDaily({}); }, friends: () => { A.inviting = false; needUser(() => friends()); },
    account: () => { if (!Net.ready) return preview ? auth('in', null) : notReady(); if (off) return offSheet(); if (!Net.user?.name) return auth('in', null); if (Net.user.guest) return sheet(`<h2>${esc(Net.user.name)}</h2><p>You're playing as a guest. Make an account to add friends and save your stats.</p><button class="btn go" data-act="auth" data-t="up">Create account</button><button class="btn line" data-act="signout">Stop being a guest</button>`); profile(); },
    auth: b => auth(b.dataset.t), signout: () => run('out', async () => { await Net.signOut(); store.set('user', null); closeSheet(); home(); }),
    'go-solo': () => { keep(); const r = new LocalRoom(me(), settings, bots); r.start(); enter(r); }, 'go-room': () => run('create', async () => enter(await Net.create(settings))),
    leave: () => leave(), quit: () => { if (view === 'done' || !room.pass && !mine(room.s)) return leave(); sheet(`<h2>Leave this game?</h2><p>${room.s.daily ? 'Your picks are saved, so you can finish later today.' : room.solo ? 'This game will be lost.' : 'You lose your team and the others keep playing. If your phone just drops the connection, you can come back.'}</p><button class="btn bad" data-act="leave">Leave</button><button class="btn go" data-act="close">Keep playing</button>`); },
    copy: copyLink, invite: () => friends(true), 'send-invite': b => run('inv', async () => { await room.invite(b.dataset.id); b.textContent = 'Sent'; b.disabled = true; }),
    start: () => run('start', () => room.start()), rematch: () => run('start', () => room.rematch()), lobby: () => room.solo ? (room.close(), A.solo = room.pass, room = null, A.solo ? passSetup() : setup(true)) : run('lobby', () => room.lobby()), kick: b => run('kick', () => room.kick(b.dataset.id)), skip: b => run('skip', () => room.skip(b.dataset.id)),
    ban: b => run('ban', () => room.ban(+b.dataset.id || null)), spin: () => run('spin', () => room.spin()), respin: b => run('spin', () => room.respin(b.dataset.w)),
    open: b => { const id = +b.dataset.id, L = $('#list'), y = L.scrollTop; A.open = A.open === id ? null : id; paintDraft(room.s); L.scrollTop = y; const e = $('.spots'); e?.scrollIntoView({ block: 'nearest' }); $(`.pl[data-id="${id}"]`)?.focus({ preventScroll: true }); },
    pick: b => { const m = mine(room.s), id = +b.dataset.id, l = seat(m.roster, id, b.dataset.slot); if (l) doPick(id, l); },
    spot: b => { const m = mine(room.s), x = b.dataset.s, r = m.roster; if (room.s.phase !== 'draft') return; if (!A.sel) { if (r[x]) A.sel = x; } else if (A.sel === x) A.sel = null; else { const l = swap(r, A.sel, x), who = short(P[r[A.sel]].name); A.sel = null; if (!l) toast(`${who} can't play there, or the swap doesn't fit`, true); else { run('arr', () => room.arrange(l)); } } paintFloor(room.s, mine(room.s)); },
    team: b => teamSheet(b.dataset.id), 'steal-open': () => { const s = room.s; sheet(`<div class="row"><h2 class="grow">Steal from</h2>${icon('x', 'close', 'Close')}</div><div class="people">${s.players.filter(p => !isMe(p.id) && count(p.roster)).map(p => `<div><b class="grow">${esc(p.name)}</b><button class="btn sm" data-act="team" data-id="${esc(p.id)}">See team</button></div>`).join('')}</div>`); },
    steal: b => run('pick', async () => { const id = +b.dataset.id, l = seat(mine(room.s).roster, id); await room.steal(b.dataset.v, id, l); closeSheet(); }),
    'react-open': b => b.parentElement.classList.toggle('open'), react: b => { b.parentElement.classList.remove('open'); if (Date.now() - (A.rt0 || 0) > 700) { A.rt0 = Date.now(); room.react(b.dataset.e); } },
    styles: b => stylesSheet(b.dataset.id), lt: b => leagueTeam(+b.dataset.i), 'skip-season': () => { if (room.s.phase === 'done') return final(room.s); room.s.phase === 'trade' ? A.sk1 = true : A.sk = true; }, 'skip-round': () => { const n = roundsDone(room.s.results.lg); for (let k = 0; k < n; k++) A.fast[k] = true; }, why: b => whySheet(b.dataset.id), cups: () => cups(), 'f-cups': b => cups(b.dataset.id, b.dataset.n), kit: b => kitSheet(b.dataset.i), 'kit-any': () => { $('#k-name').value = pickOne(CITY) + ' ' + pickOne(NICK); SFX.pop(); }, 'kit-c': b => { A.kit.c = +b.dataset.c; $$('.kits button').forEach(x => x.setAttribute('aria-pressed', x === b)); SFX.pop(); },
    mv: b => { const v = +b.dataset.v, main = !b.closest('.sys2'); A.mv.open = v >= 10; if (v >= 10 && main && !A.mv.sys) A.mv.pick = 10; else A.mv.pick = v; if (v >= 10 && !main) A.mv.sys = true; if (v < 10) A.mv.sys = false; SFX.squeak(); gameHTML(room.s); if (v >= 10 && main) $('.sys2')?.scrollIntoView({ block: 'nearest' }); },
    'mv-go': () => run('mv', async () => { const v = A.mv?.pick; if (v == null) return; A.mv = null; (A.tips ||= {}).po = 1; await room.move(v); SFX.lock(); toTop(); }), 'mv-ride': () => run('mv', async () => { A.mv = null; await room.move(null, true); SFX.lock(); toTop(); }), 'mv-back': () => run('mv', () => room.move(null, false)),
    as: b => { const c = +b.dataset.id; A.as = A.as.includes(c) ? A.as.filter(x => x !== c) : [...A.as.slice(-1), c]; SFX.squeak(); paintStaff(room.s); }, 'as-new': () => run('plan', async () => { await room.staffSpin(); scrollTo(0, 0); }), 'as-go': () => run('plan', async () => { await room.staff(A.as); SFX.lock(); }),
    'tr-deal': b => run('tr', async () => { await room.trade('deal', { k: +b.dataset.k }); toTop(); }), 'tr-yes': b => run('tr', () => room.trade('yes', { k: +b.dataset.k })), 'tr-no': b => run('tr', () => room.trade('no', { k: +b.dataset.k })), 'tr-done': () => run('tr', async () => { (A.tips ||= {}).trade = 1; await room.trade('done'); SFX.lock(); toTop(); }),
    'tr-with': b => tradeSheet(b.dataset.id), tw: b => { const k = b.dataset.k, v = +b.dataset.id; A.trd[k] = A.trd[k] === v ? null : v; SFX.squeak(); paintTrade(); }, 'tr-ask': () => run('tr', async () => { const { id, x, y } = A.trd; await room.trade('ask', { who: id, x, y }); closeSheet(); if (room?.s.tr?.ask.some(q => q.f === room.me)) toast('Offer sent'); toTop(); }),
    sys: b => { A.pick = +b.dataset.id; SFX.squeak(); paintSystem(room.s); }, 'sys-go': () => run('plan', async () => { await room.system(A.pick); SFX.lock(); }),
    cspin: () => run('plan', () => room.coachSpin()), hire: b => run('plan', async () => { const id = +b.dataset.id, m = mine(room.s); await room.hire(id); if (!room.s.settings.stats || coachBoost(COACH[id].rate[m.sys]) >= 0) SFX.pick(); else SFX.taken(); }),
    card: () => run('card', shareCard), 'share-file': () => navigator.share({ files: [new File([A.blob], 'run-the-table.png', { type: 'image/png' })], text: 'Can you beat this?' }).catch(() => { }),
    'f-yes': b => run('fr', async () => { await Net.rpc('friend_respond', { who: b.dataset.id, yes: true }); Net.refresh?.(); friends(); }), 'f-no': b => run('fr', async () => { await Net.rpc('friend_respond', { who: b.dataset.id, yes: false }); closeSheet(); friends(); }), 'f-block': b => run('fr', async () => { await Net.rpc('friend_block', { who: b.dataset.id, block: true }); closeSheet(); friends(); }), 'f-unblock': b => run('fr', async () => { await Net.rpc('friend_block', { who: b.dataset.id, block: false }); friends(); }),
    'f-stats': b => profile(b.dataset.id), 'f-more': b => sheet(`<h2>Friend options</h2><button class="btn" data-act="f-no" data-id="${b.dataset.id}">Remove friend</button><button class="btn bad" data-act="f-block" data-id="${b.dataset.id}">Block</button><button class="btn line" data-act="close">Cancel</button>`),
    'join-invite': b => run('accept', async () => { const c = b.dataset.c; b.closest('.invite').remove(); if (room) await leave(); joinCode(c); }), 'no-invite': b => { const el = b.closest('.invite'); Net.rpc('invite_dismiss', { iid: +b.dataset.id }).catch(() => { }); el.remove(); }
  };
  document.addEventListener('click', e => {
    SFX.wake(); const b = e.target.closest('button,a,summary,.sheet'); if (!b) return;
    if (b.dataset.act === 'close-bg') { if (e.target === b) closeSheet(); return; }
    if (b.dataset.set) { const v = JSON.parse(b.dataset.v); if (b.dataset.set === 'bots') { if (A.solo === 'pass') { pbots = v; store.set('pbots', v); crewDone(); } else { bots = v; store.set('bots', v); $('#form').innerHTML = form(settings, true); } SFX.pop(); bump($('[data-set=bots][aria-pressed=true]')); } else changeSetting({ [b.dataset.set]: v }); return; }
    if (b.dataset.preset) { const t = { ...DEFAULTS, ...PRESETS[b.dataset.preset] }; return void changeSetting(Object.fromEntries(RULES.map(k => [k, t[k]]))); }
    if (b.dataset.era) { const cur = (room ? room.s.settings : settings), er = cur.eras.includes(b.dataset.era) ? cur.eras.filter(x => x !== b.dataset.era) : [...cur.eras, b.dataset.era]; return void changeSetting({ eras: er.length === erasFor(cur.mode).length ? [] : er }); }
    const f = ACT[b.dataset.act]; if (f) f(b);
  });
  document.addEventListener('submit', e => { const f = e.target.closest('form'); e.preventDefault(); if (f?.dataset.form) submitForm(f.dataset.form, f); });
  document.addEventListener('input', e => { if (e.target.dataset.crew) { crew[+e.target.dataset.crew].n = e.target.value; store.set('crew', crew); return; } if (e.target.id === 'q') { A.q = e.target.value; paintBan(room.s); } if (e.target.id === 'f-pass') $('#pwn')?.classList.toggle('ok', e.target.value.length > 5); face(); });
  document.addEventListener('focusin', () => face()); document.addEventListener('focusout', () => setTimeout(face, 60)); document.addEventListener('mousedown', e => { if (e.target.closest('.eye')) e.preventDefault(); });   // tapping Show keeps the keyboard open
  document.addEventListener('keydown', e => { if (e.key === 'Escape') closeSheet(); });
  setInterval(() => { // clock
    if (!room) return; if (room.lost !== A.lost) { A.lost = room.lost; if (room.lost) toast('Connection lost. Trying to get you back in.', true); else if (room.lost === false && A.wasLost) toast('You\'re back'); A.wasLost = room.lost; } const c = $('#clock'), S = room.s, d = S.deadline; if (!c) return; const lg = S.phase === 'po' || S.phase === 'trade', open = !lg || !!$('.mvs'), waits = lg && !open && $('#mv')?.textContent.includes('Waiting for'); if (!d || !open && !waits) { c.textContent = ''; return; }
    const left = Math.max(0, Math.min(S.settings.steal || lg ? 99 : S.settings.timer, Math.ceil((d - room.now()) / 1000))), m = mine(S), act = m && up() && (view === 'ban' ? m.ban === undefined : view === 'system' ? m.sys == null : view === 'coach' ? !m.coach : view === 'staff' ? !m.staff : view === 'done' ? open : count(m.roster) < S.round); if (c.textContent !== String(left)) { c.textContent = left; c.classList.toggle('hot', left <= 5); if (act && left <= 5 && left) SFX.clock(); if (act && !left && A.bz !== room.s.game + view + room.s.round) { A.bz = room.s.game + view + room.s.round; SFX.buzzer(); } }
  }, 150);

  /* ---------- start ---------- */
  if (Net.ready) {
    Net.onRecovery = () => auth('pw', null); const shown = new Set();
    Net.onInbox = b => { if (view === 'home') { const d = $('[data-act=friends] .dot'); if ((d ? +d.textContent : 0) !== b.requests) homeBits(); } b.invites.filter(i => !shown.has(i.id) && room?.s.code !== i.code).forEach(i => { shown.add(i.id); SFX.pick(); const d = document.createElement('div'); d.className = 'invite'; d.innerHTML = `<span>${esc(i.from)} invited you to ${MODES[i.mode]}</span><button class="btn sm" data-act="join-invite" data-c="${esc(i.code)}">Join</button><button class="icon" data-act="no-invite" data-id="${i.id}" aria-label="Dismiss" style="width:36px"><svg viewBox="0 0 24 24">${ICON.x}</svg></button>`; $('#toasts').append(d); setTimeout(() => d.remove(), 60000); }); };
  }
  window.__last = store.get('room', null); home(); intro(); window.__ready = performance.now();
  (async () => {
    const q = new URLSearchParams(location.search), code = q.get('room'), back = window.__last ?? store.get('room', null), old = savedGame(); ACT.rejoin = () => joinCode(back);
    if (old && !code && !q.get('beat')) sheet(`<h2>Finish your game?</h2><p>${old.pass ? 'Pass and play with ' + esc(old.s.players.filter(p => p.human).map(p => p.name).join(', ')) : 'Solo vs bots'}${old.s.phase === 'draft' ? `, round ${old.s.round} of 5` : old.s.phase === 'po' ? ', in the playoffs' : old.s.phase === 'trade' ? ', at the trade deadline' : ', before the draft'}.</p><button class="btn go" data-act="resume">Keep playing</button><button class="btn line" data-act="no-resume">Drop it</button>`);
    if (q.get('beat') && !code) { beatSheet(q.get('beat'), q.get('by')); if (history.replaceState && !preview) history.replaceState(null, '', location.pathname); connect(); return; }
    await connect(); if (!Net.ready || old && !code) return;
    if (code) joinCode(code); else if (off) return; else if (back && Net.user?.name) sheet(`<h2>Go back to your room?</h2><p>You were in room ${esc(back)}.</p><button class="btn go" data-act="rejoin">Rejoin</button><button class="btn line" data-act="close">No thanks</button>`); else if (Net.user && !Net.user.name) auth('name', null);
  })();
  if (web && 'serviceWorker' in navigator) addEventListener('load', () => navigator.serviceWorker.register('sw.js').then(() => navigator.serviceWorker.ready).then(() => { if (asApp) keep(); if (!store.get('saved', 0)) { store.set('saved', 1); toast('Saved to this device. You can play offline now.'); } }).catch(() => { }));
  window.__rtt = { get room() { return room; }, get view() { return view; }, get A() { return A; } };
})();
