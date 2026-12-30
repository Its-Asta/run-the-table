/* Everything that talks to Supabase. */
(function () {
  const cfg = window.RTT_CONFIG || {}, ready = !!(cfg.url && cfg.key);
  let sb = null, loading = null;   // the Supabase library loads after the page is up, and only if online play is set up
  const lib = () => loading ||= new Promise((ok, no) => { const s = document.createElement('script'); s.src = 'lib/supabase.js'; s.onload = () => { sb = window.supabase.createClient(cfg.url.trim().replace(/\/$/, ''), cfg.key.trim()); ok(); }; s.onerror = () => { loading = null; s.remove(); no(fail('Failed to fetch')); }; document.head.append(s); });
  const fail = m => Object.assign(Error(nice(m)), { off: /Failed to fetch|NetworkError|Load failed|fetch failed/i.test(m) });
  const nice = m => /Failed to fetch|NetworkError|Load failed/i.test(m) ? 'No connection. Check your internet.' : /Invalid login/i.test(m) ? 'Wrong email or password' : /already registered/i.test(m) ? 'That email already has an account. Sign in instead.' : /Anonymous sign-ins are disabled/i.test(m) ? 'Guest play is switched off in Supabase' : /Could not find the function|function public\.\w+\(.*does not exist/i.test(m) ? 'The database is not set up yet. Run setup.sql in Supabase.' : m;
  async function rpc(fn, args) { await lib(); const { data, error } = await sb.rpc(fn, args); if (error) throw fail(error.message); return data; }
  const Net = {
    ready, user: null, box: { invites: [], requests: 0 }, onInbox() { }, onRecovery() { },
    rpc,
    async boot() {
      if (!ready) return null; if (navigator.onLine === false) throw fail('Failed to fetch'); await lib();
      if (!Net.heard) Net.heard = sb.auth.onAuthStateChange((ev) => { if (ev === 'PASSWORD_RECOVERY') setTimeout(() => Net.onRecovery(), 0); });
      const { data, error } = await sb.auth.getSession(); if (data.session) await Net.load(); else if (error && /fetch|network/i.test(error.message)) throw fail('Failed to fetch'); return Net.user;
    },
    async load() {
      Net.user = await rpc('me');
      if (!Net.user) { const { data } = await sb.auth.getUser(); const n = data.user?.user_metadata?.username; if (n && !data.user.is_anonymous) try { Net.user = await rpc('set_username', { name: n }); } catch { } if (!Net.user) Net.user = { id: data.user?.id, name: null, guest: !!data.user?.is_anonymous }; }
      Net.watch(); return Net.user;
    },
    async signUp(username, email, password) {
      const bad = await rpc('username_check', { name: username }); if (bad) throw Error(bad);
      if (Net.user?.guest) await Net.signOut();
      const { data, error } = await sb.auth.signUp({ email, password, options: { data: { username }, emailRedirectTo: location.origin + location.pathname } }); if (error) throw fail(error.message);
      if (!data.session) throw Error('Check your email to confirm your account, then sign in');
      return Net.load();
    },
    async signIn(email, password) { await lib(); const { error } = await sb.auth.signInWithPassword({ email, password }); if (error) throw fail(error.message); return Net.load(); },
    async guest(name) { await lib(); if (!Net.user) { const { error } = await sb.auth.signInAnonymously(); if (error) throw fail(error.message); } Net.user = await rpc('set_guest', { name }); Net.watch(); return Net.user; },
    async forgot(email) { await lib(); const { error } = await sb.auth.resetPasswordForEmail(email, { redirectTo: location.origin + location.pathname }); if (error) throw fail(error.message); },
    async newPassword(password) { await lib(); const { error } = await sb.auth.updateUser({ password }); if (error) throw fail(error.message); return Net.load(); },
    async setName(name) { return Net.user = await rpc('set_username', { name }); },
    async signOut() { if (Net.push.can()) await Net.push.off().catch(() => { }); clearInterval(Net.beat); if (Net.ch) sb.removeChannel(Net.ch); Net.ch = null; await sb.auth.signOut(); Net.user = null; Net.box = { invites: [], requests: 0 }; },
    watch() {
      clearInterval(Net.beat); if (Net.ch) { sb.removeChannel(Net.ch); Net.ch = null; } if (!Net.user?.name) return;
      const go = async () => { if (document.hidden) return; try { Net.box = await rpc('inbox'); Net.onInbox(Net.box); } catch { } };
      go(); Net.beat = setInterval(go, 25000); Net.refresh = go;
      if (!Net.user.guest) Net.ch = sb.channel('inbox:' + Net.user.id).on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'invites', filter: 'to_id=eq.' + Net.user.id }, go).subscribe();
    }
  };
  /* Notifications. on() has to be called straight from a tap, because phones only ask for permission then */
  const bytes = k => Uint8Array.from(atob(k.replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0)), same = (a, b) => a && a.byteLength === b.length && new Uint8Array(a).every((v, i) => v === b[i]);
  Net.push = {
    can: () => ready && 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window,
    async sub() { const r = await navigator.serviceWorker.getRegistration(); return r ? r.pushManager.getSubscription() : null; },
    async on() {
      const yes = await Notification.requestPermission(); if (yes !== 'granted') throw Error(yes === 'denied' ? 'BLOCKED' : 'Your browser needs you to tap Allow');
      return Net.push.sync();
    },
    async sync() { // makes sure the database knows this phone
      const key = await rpc('push_key'); if (!key) throw Error('Notifications aren\'t set up on this site\'s database'); const k = bytes(key), r = await navigator.serviceWorker.ready;
      const c = await caches.open('push-conf'); await c.put('conf', new Response(JSON.stringify({ url: cfg.url.trim().replace(/\/$/, ''), key: cfg.key.trim() })));
      let s = await r.pushManager.getSubscription(); if (s && !same(s.options.applicationServerKey, k)) { await s.unsubscribe(); s = null; }
      s ||= await r.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: k }); if (!s.endpoint) throw Error('Your browser didn\'t give an address for notifications. Restart it and try again'); await rpc('push_on', { e: s.endpoint }); return true;
    },
    async off() { const s = await Net.push.sub(); if (!s) return; try { await rpc('push_off', { e: s.endpoint }); } finally { await s.unsubscribe(); } },
    async test() { const s = await Net.push.sub(); if (!s) throw Error('Turn notifications on first'); await rpc('push_test'); for (const w of [1500, 2500, 4000]) { await new Promise(r => setTimeout(r, w)); const q = await rpc('push_check', { e: s.endpoint }); if (q) return q; } return null; }
  };
  class OnlineRoom {
    constructor(r) {
      this.id = r.id; this.me = Net.user.id; this.s = r.state; this.off = r.now - Date.now(); this.f = []; this.live = false; this.reacts = this.plays = () => { }; this.gone = () => { };
      this.ch = sb.channel('room:' + r.id, { config: { broadcast: { self: true } } })
        .on('postgres_changes', { event: 'UPDATE', schema: 'public', table: 'rooms', filter: 'id=eq.' + r.id }, m => { if (m.new?.state) this.take(m.new.state); else this.poll(); })
        .on('broadcast', { event: 'react' }, m => this.reacts(m.payload)).on('broadcast', { event: 'play' }, m => this.plays(m.payload)).subscribe(st => { this.live = st === 'SUBSCRIBED'; });
      this.wake = () => { if (!document.hidden) this.poll(); }; document.addEventListener('visibilitychange', this.wake);
      this.loop();
    }
    now() { return Date.now() + this.off; }
    on(f) { this.f.push(f); f(this.s); }
    take(s) { if (this.dead || !s || s.v <= this.s.v) return; this.s = s; this.f.forEach(f => f(s)); }
    async poll() {
      if (this.dead) return; const t = Date.now();
      try { const r = await rpc('room_tick', { rid: this.id, have: this.s.v }); const lag = Date.now() - t; if (lag < 1500) this.off = r.now + lag / 2 - Date.now(); this.lost = false; this.take(r.state); }
      catch (e) { if (e.message === 'GONE') { this.close(); this.gone(); } else this.lost = true; }
    }
    loop() { // live updates come over the socket; this keeps the clock honest and covers for a dropped socket
      if (this.dead) return; const busy = ['ban', 'system', 'coach', 'staff', 'draft', 'bid', 'moment', 'trade', 'three', 'dunk', 'po'].includes(this.s.phase), d = this.s.deadline && busy ? this.s.deadline - this.now() + 850 : 1e9, base = !this.live ? 1300 : busy ? 5000 : 10000;
      this.t = setTimeout(async () => { await this.poll(); this.loop(); }, Math.max(350, Math.min(base, d)));
    }
    async act(fn, args = {}) { const r = await rpc(fn, { rid: this.id, ...args }).catch(e => { if (e.message === 'TAKEN' || e.message === 'HIRED') this.poll(); throw e; }); if (r?.state) this.take(r.state); return r; }
    start() { return this.act('room_start'); } rematch() { return this.act('room_start'); } lobby() { return this.act('room_lobby'); }
    setSettings(settings) { return this.act('room_settings', { settings }); }
    system(sys) { return this.act('room_system', { sys }); } coachSpin() { return this.act('room_coach_spin'); } hire(cid) { return this.act('room_hire', { cid }); }
    pair(k) { return this.act('room_pair', { k }); } spin() { return this.act('room_spin'); } bid(n, v = null) { return this.act('room_bid', { n, v }); } respin(what) { return this.act('room_respin', { what }); }
    pick(pid, lineup) { return this.act('room_pick', { pid, lineup }); } arrange(lineup) { return this.act('room_arrange', { lineup }); }
    steal(victim, pid, lineup) { return this.act('room_steal', { victim, pid, lineup }); } ban(pid) { return this.act('room_ban', { pid }); }
    skip(who) { return this.act('room_skip', { who }); } move(mv, ride) { return this.act('room_move', { mv, r: this.s.po?.r, g: this.s.po?.g, ride: !!ride }); } play(act, v = null) { return this.act('room_play', { r: this.s.po?.r, g: this.s.po?.g, act, v }); } guess(picks) { return this.act('room_guess', { r: this.s.po?.r, picks }); } staff(ids) { return this.act('room_staff', { ids }); } staffSpin() { return this.act('room_staff_spin'); }
    trade(act, { k = null, who = null, x = null, y = null } = {}) { return this.act('room_trade', { act, k, who, x, y }); } kick(who) { return this.act('room_kick', { who }); } invite(who) { return this.act('room_invite', { who }); }
    /* a dynasty with friends: the same questions a DynastyRoom answers, from the state in the database. this.mind = what I've decided about my men, sent when I'm ready */
    side() { const k = this.id + '.' + this.s.game; if (this.mindOf !== k) { this.mindOf = k; let d = null; try { d = JSON.parse(localStorage.getItem('rtt.fdch')); } catch { } this.mind = d?.k === k ? d.ch : {}; } return window.RTT.friendSide(this.s, this.me, this.mind); }
    terms(id) { return this.s.fd.slp ? this.side().terms(id) : window.RTT.termsOf(this.s.fd, id); } scouts(id, m) { return this.s.fd ? this.side().scouts(id, m) : null; } blind(id, m) { return this.s.fd ? this.side().blind(id, m) : false; } get canScout() { return !!this.s.fd?.sc && this.side().canScout; } eyesFee() { return this.side().eyesFee(); } budget() { return this.side().budget(); } books() { return this.side().books(); } now_(id) { return this.side().now_(id); } asks(id, n) { return this.side().asks(id, n); }
    async eyes(k) { return this.s.phase === 'summer' ? this.deal('sc', k) : this.dyn('eyes', k); } sleeper() { return this.dyn('slp'); }   // scouts: right away before the first draft, together with the contracts in the summer
    async deal(id, v) { this.side(); this.mind = { ...this.mind, [id]: v }; try { localStorage.setItem('rtt.fdch', JSON.stringify({ k: this.mindOf, ch: this.mind })); } catch { } this.f.forEach(f => f(this.s)); }
    dyn(act, v = null) { return this.act('room_dyn', { act, v }); } summer() { return this.act('room_summer'); } newSystem(k) { return this.dyn('sys', k); } newCoach(id) { return id == null ? this.dyn('look') : this.dyn('hire', id); } newStaff(ids) { return ids ? this.dyn('staff', ids) : this.dyn('scout'); }
    ready() { const u = this.side().s.sum; return this.dyn('ok', Object.fromEntries(Object.entries({ ...u.ch, ...(u.sc != null ? { sc: u.sc } : {}) }).map(([k, v]) => [k, String(v)]))); } unready() { return this.dyn('wait'); } nextSeason() { return this.dyn('go'); }
    moment(o) { return this.act('room_moment', { o }); } dunk(act, v = null) { return this.act('room_dunk', { r: this.s.dk?.r, k: this.s.dk?.k, act, d: act === 'try' ? v : null, v: act === 'vote' ? v : null }); }
    three(act, v = {}) { return this.act('room_three', { r: this.s.th?.r, act, p: v.p, m: v.m, s: v.s, n: v.n }); }
    send(p) { try { this.ch.send({ type: 'broadcast', event: 'play', payload: { u: this.me, ...p } }); } catch { } }   // for what happens too fast to save: shots in the air, jumps, live contest scores
    react(e) { this.ch.send({ type: 'broadcast', event: 'react', payload: { u: this.me, e } }); }
    close() { this.dead = true; clearTimeout(this.t); document.removeEventListener('visibilitychange', this.wake); sb.removeChannel(this.ch); }
    async leave() { this.close(); await rpc('room_leave', { rid: this.id }).catch(() => { }); }
  }
  Net.create = async settings => new OnlineRoom(await rpc('room_create', { settings }));
  Net.join = async code => new OnlineRoom(await rpc('room_join', { c: code }));
  window.Net = Net;
})();
