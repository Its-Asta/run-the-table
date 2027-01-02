/* The life of your own player in dynasty mode: the choices he gets, what they do, the all-time lists he climbs, and how he'll be remembered. The rules of the mode itself are in js/engine.js. */
(function () {
  const pick = l => l[Math.floor(Math.random() * l.length)], clamp = (v, a, b) => Math.max(a, Math.min(b, v)), last = n => { const a = n.split(' '); return a.length < 2 ? n : a.slice(1).join(' ').replace(/ (Jr\.|Sr\.|II|III|IV)$/, ''); };

  /* ---------- the story ----------
     A choice every summer, and often one at the trade deadline and one before the playoffs. at = when it can come up, if = whether it makes sense now.
     Every option has a label l and an outcome w, or two of them: w if it works (p = how likely) and x if it doesn't. An outcome is [what happens, effects]:
     f fame (0 to 100), b the locker room (0 to 100), t points on the team's rating until the season is over, h points on his own rating until then, g better training this summer, o the owner's patience.
     c = { n: his name, a: age, o: rating, y: season, r: how far the team went, w: wins, title, mvp, mate: the best teammate, kid: the youngest one, co: the coach, riv: the rival, f: fame, b: locker room, dad } */
  const STORY = [
    // summer
    { k: 'shoe', at: 'sum', if: c => c.f > 14 && !c.shoe, q: c => `Two shoe companies want you. The big one offers more money. The small one says you can design your own.`, o: [
      { l: 'Take the big brand', w: ['Your face is on a billboard in every city. Kids know your shoes before they know your name.', { f: 10 }] },
      { l: 'Design your own shoe', shoe: 1, w: ['', {}] },
      { l: 'No shoes, just the gym', w: ['No photo shoots and no meetings. Just you and a rack of balls at 6 in the morning.', { g: 2 }] }] },
    // his own shoe (js/shoe.js). These come from shoeCall() in js/engine.js, never by chance
    { k: 'shoew', at: 'sum', if: () => false, q: () => 'The small shoe company is still waiting. They kept a machine free for you.', o: [
      { l: 'Design your shoe', shoe: 1, w: ['', {}] },
      { l: 'Not for me', w: ['They understand. They send you a pair of slippers anyway.', { g: 1 }] }] },
    { k: 'shoea', at: 'sum', if: () => false, q: c => `Everybody has forgotten about the ${c.shoe}. After a season like that, the company wants to try again.`, o: [
      { l: 'Design another one', shoe: 1, w: ['', {}] },
      { l: 'Once was enough', w: ['Your old pairs are collector\'s items now. For the wrong reasons.', { b: 3 }] }] },
    { k: 'shoen', at: 'sum', if: () => false, q: c => `The shelves are empty where the ${c.shoe} used to be. The company wants a new one.`, o: [
      { l: 'Design the next one', shoe: 1, w: ['', {}] },
      { l: 'One shoe is enough', w: ['You keep wearing the old ones. They fit like socks by now.', { g: 1 }] }] },
    { k: 'shoe2', at: 'sum', if: () => false, q: c => `People still queue for the ${c.shoe}. The company wants a second version.`, o: [
      { l: 'Design the second version', shoe: 1, w: ['', {}] },
      { l: 'Leave a classic alone', w: ['Some things don\'t need a sequel.', { f: 4 }] }] },
    { k: 'camp', at: 'sum', q: () => 'A retired champion runs private workouts every summer, and he just called you. It\'s the same week as the team\'s trip.', o: [
      { l: 'Work out with the champion', w: ['He makes you shoot until you can\'t lift your arms. Then he makes you do it again.', { g: 3, b: -5 }] },
      { l: 'Go on the team trip', w: ['Three days on a boat. By the end, everybody knows everybody\'s worst story.', { b: 12 }] }] },
    { k: 'rap', at: 'sum', if: c => c.f > 20, q: () => 'A producer heard you rapping in a warm-up video. He wants to put out a song.', o: [
      { l: 'Drop the single', p: .4, w: ['It\'s actually good. The arena plays it before every home game.', { f: 16, b: 3 }], x: ['The team plays it on the bus every morning. To laugh at you.', { f: 5, b: 2 }] },
      { l: 'Stick to basketball', w: ['Probably for the best. Your coach looks relieved.', { b: 3 }] }] },
    { k: 'court', at: 'sum', q: () => 'The court you grew up on is falling apart. No nets, one rim, and a hole in the middle.', o: [
      { l: 'Pay to rebuild it', w: ['New floor, new rims, lights that work. They painted your number at half court.', { f: 10, b: 4 }] },
      { l: 'Go back and play there all summer', w: ['Every teenager in the area wanted to beat you. One of them nearly did.', { f: 5, g: 1.5 }] }] },
    { k: 'country', at: 'sum', if: c => c.a < 36 && c.o > 84, q: () => 'Your country wants you for the summer tournament. That\'s six weeks without a break.', o: [
      { l: 'Play for your country', p: .6, w: ['You bring the gold home. There\'s a crowd waiting at the airport at 4 in the morning.', { f: 16, t: -.3 }], x: ['You lose the final by a point and come back tired.', { f: 6, t: -.6 }] },
      { l: 'Rest and train', w: ['The newspapers aren\'t happy, but your legs are.', { f: -5, g: 2 }] }] },
    { k: 'ball', at: 'sum', if: c => c.a > 21, q: c => `${c.co} wants to run more plays through ${c.mate} next season.`, o: [
      { l: 'Good for the team', w: [c => `${c.mate} finds you every time they double him. The locker room noticed what you did.`, { b: 12, t: .4, f: -3 }] },
      { l: 'It\'s my team', p: .5, w: ['The coach thinks about it for a week. Then he hands you the playbook.', { f: 8, t: .5 }], x: ['Somebody told the press. Now it\'s a story, and not a good one.', { b: -12, f: 2 }] }] },
    { k: 'film', at: 'sum', if: c => c.f > 30, q: () => 'A film crew wants to follow you for a whole season. Everywhere. Even the team bus.', o: [
      { l: 'Let them in', w: ['Millions watch it. Your teammates are tired of the microphones.', { f: 14, b: -7 }] },
      { l: 'Not this year', w: ['What happens on the bus stays on the bus.', { b: 5 }] }] },
    { k: 'game', at: 'sum', if: c => c.o < 90, q: c => `The new video game is out. They rated you ${Math.max(61, Math.round(c.o) - 9)}.`, o: [
      { l: 'Complain online', w: ['Your post gets more likes than the game does. They raise you by one point.', { f: 8 }] },
      { l: 'Print it and hang it in the gym', w: ['You look at that number before every workout.', { g: 2.5 }] }] },
    { k: 'lostfinal', at: 'sum', if: c => c.r === 3, one: 1, q: () => 'You keep seeing the last play of the final. You haven\'t slept well since.', o: [
      { l: 'Watch the whole game again', w: ['It hurts for two hours. Then you see it: you were a step late, every time. Not next year.', { g: 3 }] },
      { l: 'Take the team away for a week', w: ['Nobody mentions the final. By Friday everybody\'s laughing again.', { b: 13 }] }] },
    { k: 'parade', at: 'sum', if: c => c.title, one: 1, q: c => `A million people came to the parade, and somebody hands you the microphone.`, o: [
      { l: 'Promise them another one', p: .6, w: ['The whole street sings your name.', { f: 14, b: 3 }], x: ['Now everybody expects it. Including the owner.', { f: 10, t: -.3 }] },
      { l: 'Give it to your teammates', w: [c => `${c.mate} cries. ${c.kid} dances. It goes on for an hour.`, { b: 14, f: 3 }] }] },
    { k: 'boo', at: 'sum', if: c => c.r === 0 && c.y > 1, one: 1, q: () => 'No playoffs, and the fans booed you off the court in the last home game.', o: [
      { l: 'Write them a letter', w: ['Two sentences: "You deserved better. You\'ll get it." They print it on a shirt.', { f: 7, g: 1 }] },
      { l: 'Tell them to try it themselves', p: .35, w: ['Somehow they love it. The next home game sells out.', { f: 12 }], x: ['They don\'t love it.', { f: -10, o: -1 }] }] },
    { k: 'knees', at: 'sum', if: c => c.a > 32, q: () => 'Your knees tell you when it\'s about to rain. A doctor has a plan: no sugar, no late nights, ice baths every day.', o: [
      { l: 'Do everything he says', w: ['You feel 25 again. A hungry, bored 25.', { g: 4, b: -3 }] },
      { l: 'I\'ve earned my cake', w: ['The young ones come to your house every Sunday now. You\'ve become the best cook in the league.', { b: 12 }] }] },
    { k: 'mentor', at: 'sum', if: c => c.a > 29, q: c => `${c.kid} asks if he can train with you this summer. He asks a lot of questions.`, o: [
      { l: 'Teach him everything', w: [c => `He copies your footwork, your diet and your haircut. ${c.kid} is better for it, and so is the team.`, { b: 9, t: .7 }] },
      { l: 'Work alone', w: ['You get more done. The gym is very quiet.', { g: 3, b: -5 }] }] },
    { k: 'dadnum', at: 'sum', if: c => c.dad, one: 1, q: c => `Your father's jersey hangs in the rafters. People ask about ${c.dad} more than they ask about you.`, o: [
      { l: 'Ask him to train you', w: ['He\'s slower now, but he still knows exactly where you\'re going before you do.', { g: 4 }] },
      { l: 'Make your own name', p: .6, w: ['You change your number in the warm-ups. The crowd gets it.', { f: 12, b: 4 }], x: ['Everybody writes that you don\'t get along. Your mother calls.', { f: 6, b: -5 }] }] },
    // at the trade deadline
    { k: 'rumour', at: 'mid', q: c => `Your name is in the trade rumours. Your phone hasn't stopped all morning.`, o: [
      { l: 'Post "I\'m not going anywhere"', w: ['The fans make a banner out of it.', { f: 5, b: 6 }] },
      { l: 'Ask the owner to his face', p: .6, w: ['He laughs. "Trade you? They\'d burn the arena down."', { b: 5, t: .5 }], x: ['He doesn\'t like the question.', { o: -1 }] },
      { l: 'Say nothing', p: .5, w: ['By Friday they\'re talking about somebody else.', {}], x: ['It follows you around for weeks.', { b: -7, t: -.3 }] }] },
    { k: 'bench', at: 'mid', if: c => c.a < 34, q: c => `${c.co} sat you down for the whole fourth quarter last night. You lost.`, o: [
      { l: 'Talk to him alone', w: ['He explains, you explain. You start every fourth quarter from then on.', { b: 7, t: .3 }] },
      { l: 'Talk to the reporters', w: ['It\'s on every front page. The coach reads it at breakfast.', { f: 9, b: -13 }] },
      { l: 'Answer on the court', p: .55, w: ['You score 41 the next night and look at the bench after every basket.', { f: 10, t: .5 }], x: ['You try too hard, miss eleven in a row, and sit down again.', { b: -5, t: -.4 }] }] },
    { k: 'slump', at: 'mid', q: c => `${c.mate} has missed his last 19 threes. He's stopped looking at the basket.`, o: [
      { l: 'Stay late and rebound for him', w: ['At midnight he hits twelve in a row. Neither of you tells anybody.', { b: 11, t: .3 }] },
      { l: 'Tell him to wake up', p: .5, w: ['He\'s furious, and he takes it out on everybody else in the league.', { t: .9 }], x: ['He\'s furious. With you.', { b: -10, t: -.4 }] }] },
    { k: 'ankle', at: 'mid', q: () => 'You rolled your ankle in practice. The doctor wants two weeks. The next opponent is on national TV.', o: [
      { l: 'Take the two weeks', w: ['You watch in a suit. The ankle heals.', { t: -.3 }] },
      { l: 'Tape it and play', p: .5, w: ['30 points on one leg. They\'ll talk about that one.', { f: 13 }], x: ['It never gets better this season.', { h: -4, f: 4 }] }] },
    { k: 'allstar', at: 'mid', if: c => c.o > 87, q: () => 'You\'re an All-Star. Three days, a hundred parties and one game.', o: [
      { l: 'Go for the MVP of the game', p: .6, w: ['You throw one off the board to yourself and win it. The replay runs for a week.', { f: 14 }], x: ['You airball a dunk. Yes, a dunk.', { f: 5 }] },
      { l: 'Rest your legs', w: ['You sleep for eleven hours. Twice.', { t: .5, f: -2 }] }] },
    { k: 'kidcar', at: 'mid', if: c => c.a > 23, q: c => `${c.kid} keeps parking in your spot.`, o: [
      { l: 'Fill his car with popcorn', p: .75, w: ['He finds popcorn in it until June. So does everybody he gives a lift to.', { b: 9, f: 6 }], x: ['It was the coach\'s car.', { b: 5, o: -1 }] },
      { l: 'Give him the spot', w: ['He never forgets it. He\'d run through a wall for you now.', { b: 7 }] }] },
    { k: 'night', at: 'mid', if: c => c.a < 31, q: () => 'Your friends from home are in town for one night. There\'s a game tomorrow.', o: [
      { l: 'One dinner, one hour', p: .5, w: ['Home by ten. You play like you slept for a week.', { t: .3 }], x: ['It was not one hour.', { t: -.4, f: 4 }] },
      { l: 'Next time', w: ['They get it. They leave you a voice message at 3 in the morning. It\'s mostly singing.', { b: 2 }] }] },
    { k: 'back', at: 'mid', if: () => false, q: c => `You're back in the old arena for the first time since you left. ${c.ex} fans boo every time you touch the ball. They even boo the kid who hands you your water.`, o: [
      { l: 'Wave to all of them', w: ['Half of them stop. An old man in the front row stands up and claps, and then a lot of them do.', { f: 6, b: 4 }] },
      { l: 'Give them a reason to boo', p: .55, w: ['42 points, and a finger on your lips after the last one. It\'s very quiet on the way out.', { f: 12, t: .4 }], x: ['You miss nine in a row. They sing your name, and it isn\'t a nice song.', { f: -4, b: -4 }] },
      { l: 'Say nothing and play', w: ['You win by eleven. On the way out you touch the old logo at half court, when nobody\'s looking.', { b: 7 }] }] },
    { k: 'better', at: 'mid', if: c => c.riv, q: c => `A reporter asks who's better: you or ${c.riv}.`, o: [
      { l: '"Me. Next question."', w: [c => `${c.riv} answers the same way an hour later.`, { f: 11 }] },
      { l: '"Ask me in June."', w: ['It ends up on T-shirts. Your teammates all buy one.', { f: 6, b: 6 }] },
      { l: '"Him, for now."', w: ['Nobody expected that. You go straight back to the gym.', { t: .5 }] }] },
    // before the playoffs
    { k: 'shoulder', at: 'po', q: () => 'Your shoulder pops out in the warm-up. Game 1 is in an hour.', o: [
      { l: 'Put it back and play', p: .55, w: ['You can\'t lift your left arm, and it doesn\'t matter. The crowd stands for you in the fourth quarter.', { f: 14, t: .8, b: 6 }], x: ['It goes again in the second quarter. You play on anyway, at half speed.', { h: -5, f: 6 }] },
      { l: 'Play fewer minutes', w: ['Ice, tape and short shifts. You get through it.', { h: -1.5 }] }] },
    { k: 'soft', at: 'po', q: () => 'The best player on the other team said on TV that you\'re soft.', o: [
      { l: 'Go right at him', p: .55, w: ['First play of the game, you dunk on him. The rest is easy.', { f: 10, t: .9 }], x: ['Two quick fouls. He smiles at you all night.', { t: -.6 }] },
      { l: 'Laugh about it', w: ['The team relaxes. So do you.', { b: 5, t: .2 }] }] },
    { k: 'speech', at: 'po', q: () => 'It\'s quiet in the locker room before Game 1. Everybody\'s looking at you.', o: [
      { l: 'Say something', p: .6, w: ['You don\'t remember what you said. They ran out so fast that somebody broke the door.', { t: 1, b: 5 }], x: ['You mix up two metaphors and somebody giggles.', { t: -.2, b: 3 }] },
      { l: 'Play the old videos', w: ['Everybody\'s first game as a kid, one after the other. Nobody says a word.', { t: .4, b: 7 }] }] },
    { k: 'mum', at: 'po', q: () => 'Your mother flew in for the playoffs. She hates flying. She also wants to have dinner the night before Game 1.', o: [
      { l: 'Have dinner with her', w: ['She tells you to pass more. She\'s right.', { t: .6 }] },
      { l: 'Watch film with the coaches', w: ['You know every play they run. She leaves you a plate in the fridge.', { t: .5, b: 3 }] }] },
    { k: 'lastshot', at: 'po', if: c => c.a > 20, q: c => `${c.co} draws up the last play for a close game. It's for ${c.mate}, not for you.`, o: [
      { l: 'Set the screen for him', w: ['It\'s a good play. Everybody sees who made it work.', { b: 10, t: .3 }] },
      { l: '"Give me the ball"', p: .5, w: ['He rubs out the name and writes yours.', { f: 8, t: .7 }], x: ['The marker stays where it is. So does the silence.', { b: -8 }] }] }
  ];
  const txt = (x, c) => typeof x === 'function' ? x(c) : x, find = k => STORY.find(e => e.k === k);
  const names = (e, k) => [e.q, ...e.o.flatMap(o => [o.w[0], o.x?.[0]])].some(f => String(f).includes('c.' + k));   // does it talk about this man?
  function next(at, c, seen) { // the next choice: something that fits now, and that hasn't come up for as long as possible
    const l = STORY.filter(e => e.at === at && (!e.if || e.if(c)) && ['mate', 'kid'].every(k => c[k] || !names(e, k)) && !(seen[e.k] && c.y - seen[e.k] < (e.one ? 6 : 5))); if (!l.length) return null; const now = l.filter(e => e.one); return (now.length && Math.random() < .75 ? pick(now) : pick(l)).k;
  }
  function decide(k, i, c) { // what comes out of option i: { ok, t: what happens, e: effects }
    const o = find(k).o[i]; if (!o) return null; const ok = o.p == null || Math.random() < o.p, [t, e] = ok ? o.w : o.x; return { ok, t: txt(t, c), e };
  }
  /* ---------- the all-time lists ----------
     His totals are his averages times the games he played, next to the real totals in data/greats.js. log = one line a season: { y, o: rating, pts, reb, ast, t3: threes, stl, blk, g: games, aw: awards } */
  const GREATS = window.RTT_GREATS || {}, STATS = { pts: 'points', reb: 'rebounds', ast: 'assists', t3: 'threes', stl: 'steals', blk: 'blocks' }, total = (log, k, n = log.length) => log.slice(0, n).reduce((a, x) => a + Math.round((x[k] || 0) * (x.g ?? 82)), 0), OLD = { 'Scoring champ': 'Top scorer', 'Defensive Player of the Year': 'Best defender' }, count = (log, a) => log.filter(x => x.aw?.includes(a) || x.aw?.includes(OLD[a])).length;   // OLD = what two of the awards were called before
  function chase(log, k) { // { total, place: where he is, or null if he isn't on the list yet, next: [the man above him, his total], passed: [the men he passed this season] }
    const l = GREATS[k], t = total(log, k), was = total(log, k, log.length - 1), up = l.filter(x => x[1] >= t); return { k, total: t, place: up.length < l.length ? up.length + 1 : null, next: up.at(-1) || null, passed: l.filter(x => x[1] < t && x[1] >= was).map(x => x[0]), size: l.length };
  }
  /* his best nights: [{ k: which stat, v: the most he ever had, y: the season, now: he did it this season, rec: the most anybody ever had, who: him, top: he has at least as many }]. Everybody's first season is all career highs, so now only counts from the second one on */
  const BOX = ['pts', 't3', 'reb', 'ast', 'stl', 'blk'];
  function highs(log) {
    const l = log.filter(x => x.hi); if (!l.length) return []; return BOX.map((k, i) => { const b = l.reduce((a, x) => x.hi[i] > a.hi[i] ? x : a), [rec, who] = GREATS.one?.[k] || [999, '']; return { k, v: b.hi[i], y: b.y, now: l.length > 1 && b === l.at(-1), rec, who, top: b.hi[i] >= rec }; });
  }
  /* his best seasons next to the best since 1980: [{ k, v: his best, y: which season, now: it was this one, place: where that puts him or null, next: the one above him, [v, who, season], ever: the best one before 1980, if that was even better, was: his place before this season }] */
  const SEASON = ['pts', 't3', 'reb', 'ast', 'stl', 'blk', 'td'], inSeason = (x, k) => k === 't3' ? Math.round((x.t3 || 0) * (x.g ?? 82)) : k === 'td' ? x.td || 0 : (x.g ?? 82) > 57 ? Math.round((x[k] || 0) * 10) / 10 : 0;
  function seasons(log) {
    const at = (k, v) => { const l = GREATS.season?.[k] || [], n = l.filter(z => z[0] > v).length; return n < l.length && v ? n + 1 : null; }; return !log.length ? [] : SEASON.map(k => { const b = log.reduce((a, x) => inSeason(x, k) > inSeason(a, k) ? x : a), v = inSeason(b, k), l = GREATS.season?.[k] || [], e = GREATS.ever?.[k]; return { k, v, y: b.y, now: b === log.at(-1), place: at(k, v), next: l.filter(z => z[0] > v).at(-1) || null, was: at(k, Math.max(0, ...log.slice(0, -1).map(x => inSeason(x, k)))), ...(e && e[0] > v ? { ever: e } : {}) }; });
  }
  const trips = log => log.reduce((a, x) => a + (x.td || 0), 0);   // triple-doubles
  const equals = n => GREATS.mvp.filter(x => x[1] === n).map(x => x[0]);   // everybody with n MVPs
  /* how he'll be remembered. The higher he is on the lists and the more he won, the better. Points always count, and so does the other one he's best at, with a bit of the next one */
  const VERDICTS = [
    { t: 'A good career', s: n => `Not everybody gets a statue. But everybody who played with ${n} says the same thing: he never took a night off.` },
    { t: 'His number is retired', s: n => `Nobody on this team will ever wear it again. It went up during halftime, and ${n} waved exactly once.` },
    { t: 'Hall of Famer', s: n => `The jersey is in the rafters and the name is in the Hall of Fame. ${n} forgot to thank the coach, and then thanked him twice.` },
    { t: 'First-ballot Hall of Famer', s: n => `They didn't need to vote. ${n} spoke for eleven minutes, and nobody looked at the clock.` },
    { t: 'The greatest of all time', s: n => `There used to be an argument about who the greatest is. ${n} ended it.` }];
  function legacy(d) { // everything that's left of him when it's over. d = the dynasty
    const log = d.me.log, t = d.hist.filter(h => h.r === 4).length, mvp = count(log, 'MVP'), fm = count(log, 'Finals MVP'), dp = count(log, 'Defensive Player of the Year'), sc_ = count(log, 'Scoring champ'), nba = count(log, 'All-NBA First Team') + count(log, 'All-NBA Second Team'), top = Math.max(...log.map(x => x.o)), at = k => { const c = chase(log, k); return c.place || 99; }, pl = Object.fromEntries(Object.keys(STATS).map(k => [k, at(k)]));
    const won_ = new Set(d.hist.filter(h => h.r === 4).map(h => h.tm || 0)).size, moved = d.hist.some(h => h.tm), w = p => p === 1 ? 6 : p <= 5 ? 4.5 : p <= 10 ? 3.5 : p <= 25 ? 2.2 : p <= 50 ? 1.2 : 0, shoes = (d.sho || []).filter(x => x.r > 1).sort((a, b) => b.r - a.r || b.k - a.k), sc = mvp * 2.6 + fm * 1.4 + t * 1.3 + dp * 1 + sc_ * .4 + Math.min(1.5, shoes.reduce((a, x) => a + (x.r > 2 ? 1 : .3), 0)) + w(pl.pts) + [.7 * w(pl.reb), .7 * w(pl.ast), .7 * w(pl.t3), .5 * w(pl.stl), .5 * w(pl.blk)].sort((a, b) => b - a).slice(0, 2).reduce((a, v, i) => a + v * [1, .25][i], 0) + Math.max(0, top - 91) * .5 + (d.st?.f || 0) / 50 + Math.min(2, Math.max(0, won_ - 1)) * 2 + (!moved && log.length > 14 ? 1 : 0);   // titles with more than one team count extra, and so does staying with one
    const v = sc >= 44 && mvp > 4 && t > 4 ? 4 : sc >= 21 ? 3 : sc >= 11 ? 2 : sc >= 6 ? 1 : 0; return { z: d.z, n: d.me.n, ...(d.me.nk ? { nk: d.me.nk } : {}), ...(d.me.cl != null ? { cl: d.me.cl } : {}), no: d.me.no, at: d.me.at, kind: d.me.kind, ...(d.me.arc?.length ? { arc: d.me.arc, ...(d.me.leg ? { leg: 1 } : {}) } : {}), ht: d.me.ht, k: d.best?.k || d.me.k, gen: d.me.dad?.gen || 1, y: log.length, t, mvp, fm, dp, sct: sc_, nba, roy: count(log, 'Rookie of the Year'), ...(shoes[0] ? { shoe: shoes[0] } : {}), as: log.filter(x => x.as).length, dc: log.filter(x => x.dc).length, top, pl, hi: highs(log).map(x => x.v), td: trips(log), tot: Object.fromEntries(Object.keys(STATS).map(k => [k, total(log, k)])), ...(d.bye ? { bye: d.byeR?.hit ? 2 : 1 } : {}), tt: won_, ...(moved ? {} : { one: 1 }), v, sc: Math.round(sc * 10) / 10 };
  }
  /* His son: he starts with some of what his father was good at (up = points on each skill), and the better the father, the better the odds of a high ceiling (lift). gen = 2 for the son, 3 for the grandson */
  const SUFFIX = { 2: ' Jr.', 3: ' III', 4: ' IV', 5: ' V', 6: ' VI' };
  function heir(l) { // l = the father, from legacy(), with his skills k
    const by = l.k.map((v, i) => [v, i]).sort((a, b) => b[0] - a[0]).map(x => x[1]), plus = l.v > 2 ? 1 : 0, up = l.k.map((_, i) => plus + (by[0] === i ? 6 : by[1] === i ? 4 : 1)), gen = (l.gen || 1) + 1, base = l.n.replace(/ (Jr\.|III|IV|V|VI)$/, ''), n = base + (SUFFIX[gen] || '');
    return { n: n.length > 18 ? base : n, no: l.no, at: l.at, kind: l.kind, ...(l.arc?.length ? { arc: [l.arc[0]] } : {}), ht: l.ht, dad: { n: l.n, v: l.v, up, lift: [.04, .08, .13, .2, .28][l.v], gen } };
  }
  /* His last season: every team he visits has something for him */
  const GIFTS = { ATL: 'a peach tree, roots and all', BOS: 'a square of the old parquet floor', BKN: 'a street sign with his name on it', CHA: 'the door of a race car', CHI: 'a steel chair in the shape of his number', CLE: 'an electric guitar in his colors', DAL: 'a pair of cowboy boots, size 16', DEN: 'a snowboard with his face on it', DET: 'an engine block with his number on it', GSW: 'a piece of cable from the big bridge', HOU: 'a real astronaut helmet', IND: 'a lap in a race car. He drove three', LAC: 'a sailing boat. A small one', LAL: 'his own seat in the front row', MEM: 'a blues song about his jump shot', MIA: 'a jet ski', MIL: 'a wheel of cheese as big as a basketball', MIN: 'a wooden canoe', NOP: 'a trumpet, and a brass band that followed him to the bus', NYK: 'the roof light of a yellow taxi', OKC: 'a hand-made rocking chair', SEA: 'a salmon. They threw it to him', ORL: 'a lifetime pass for every roller coaster in town', PHI: 'a small bell with a crack in it', PHX: 'a cactus as tall as he is', POR: 'a rose garden for his mother', SAC: 'a cowbell. He begged them to stop ringing it', SAS: 'a saddle with his name on it', TOR: 'a hockey stick signed by the whole city', UTA: 'a pair of skis', WAS: 'the key to the city' }, ANY = ['a gold watch', 'a framed photo of his best dunk. On them', 'a book with every ball he stole from them', 'a cake with too many candles on it'];
  const gift = code => GIFTS[code] || pick(ANY);
  window.Career = { gift, highs, trips, seasons, SEASON, heir, STORY, last, txt, find, next, decide, clamp, pick, STATS, total, count, chase, equals, legacy, VERDICTS };
})();
