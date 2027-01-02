# Run The Table

Pick a system, hire a coach and two assistants, draft five players, and take your team through an 82-game league, a trade deadline and the playoffs. 2 to 8 players, or solo against bots.

| Way to play | Internet |
|---|---|
| Play with friends, each on their own phone | Needed |
| Pass and play: 2 to 8 people sharing one phone | Not needed |
| Solo against bots, and dynasty mode | Not needed |
| Daily and weekly challenge | Not needed to play. The score is sent to the leaderboard when you're back online |
| Challenge a friend with a link | Only to send the link |

Solo and Pass and play work as soon as the site is online. Friends, rooms and leaderboards need the Supabase setup below. It's all free and you don't need to install anything.

## Step 1: Create the database

1. Unzip this folder first. Don't work from inside the zip.
2. Go to supabase.com, sign up and press **New project**.
3. Give it a name, create a database password and save that password somewhere safe. Pick the region closest to your players. For Nigeria, choose **West Europe (London)**. Wait until the project has finished setting up.
4. Open **SQL Editor** in the left menu and start a new query.
5. Open `supabase/setup.sql` in Notepad or VS Code, select everything, copy it, paste it into the SQL Editor and press **Run**.
   - If it warns about a destructive operation, run it anyway. It only resets the game's own player list.
   - If it says the query is too large, run the two files in `supabase/only-if-setup-is-too-large` instead, 1 and then 2.
6. You should see **Run The Table is ready: 5593 players loaded**.

## Step 2: Set up sign-ins

1. In Supabase, go to **Authentication > Sign In / Providers**.
2. Under **Email**, turn **Confirm email** off and save. If you leave it on, your friends can't finish signing up, because Supabase's built-in email only sends to members of your own team.
3. Turn **Allow anonymous sign-ins** on and save. This lets guests join with a room code.

## Step 3: Connect the game to your database

1. Press **Connect** at the top of the Supabase dashboard. Copy the project URL, which looks like `https://abcdefgh.supabase.co`, and the publishable key, which starts with `sb_publishable_`. The key is also under **Settings > API Keys**.
2. Open `config.js` and paste both between the quotes:

        url: 'https://abcdefgh.supabase.co',
        key: 'sb_publishable_...'

3. Save the file. The publishable key is meant to be public. **Never put the secret or service_role key in here.**

## Step 4: Put it online with GitHub Pages

1. Go to github.com, sign in and create a **New repository**. Name it `run-the-table` and make it **Public**.
2. On the new repository's page, click **uploading an existing file** (or **Add file > Upload files**).
3. Open the unzipped `run-the-table` folder, select everything **inside** it and drag it onto the page. `index.html` has to end up at the top level, not inside another folder.
4. Press **Commit changes**.
5. Go to **Settings > Pages**. Under **Source** choose **Deploy from a branch**, then pick `main` and `/(root)`, and press **Save**.
6. Wait a few minutes and refresh. Your link looks like `https://YOUR-USERNAME.github.io/run-the-table/`.

Prefer Vercel? Do 1 to 4 above, then in Vercel choose **Add New > Project**, import the repository, set the framework to **Other**, leave the build settings empty and deploy.

## Step 5: Tell Supabase your link

In Supabase, go to **Authentication > URL Configuration**. Put your link in **Site URL**, add the same link under **Redirect URLs** and save.

## Step 6: Test it

1. Open the link on your computer and create an account.
2. Open it on your phone and create a second account.
3. Add each other, start a room, invite the other account and play one full game.

## Step 7: Check the keep-awake job

1. In your GitHub repository, open the **Actions** tab, choose **Keep database awake** and press **Run workflow**. It should get a green tick.
2. If it isn't there, the hidden `.github` folder didn't upload. Choose **Add file > Create new file**, type `.github/workflows/keep-awake.yml` as the name, paste in the contents of that file from this folder and commit.

## Good to know

**Free project pausing.** Supabase pauses free projects after about a week with very little activity. `.github/workflows/keep-awake.yml` pings the database every two days to help prevent that. GitHub switches scheduled jobs off after 60 days with no changes to a public repository, so turn it back on there if that happens. If the project still pauses, press **Resume project** in Supabase.

**Forgotten passwords.** The "Forgot password" button only works for your friends after you connect an email service under Supabase's Authentication email (SMTP) settings. Until then, you can set a new password for someone in the SQL Editor:

    update auth.users set encrypted_password = extensions.crypt('new-password-here', extensions.gen_salt('bf'))
    where email = 'friend@example.com';

**Guests.** Supabase allows 30 guest sign-ins per hour from one internet connection by default.

**Hidden stats** only hides the numbers on screen. Someone who digs through the site's files can still find them. Picks, spins, respins, bans, steals and results are checked by the database.

**Updating later.** When the rules or players change, run `setup.sql` again in the SQL Editor. It keeps accounts, friends and stats. Do it when nobody is in the middle of a game. `data/players.js`, `data/coaches.js`, `data/shop.js` and `supabase/setup.sql` belong together, so always replace all four.

## Playing offline

Open the site once with internet and wait for **Saved to this device**. After that it opens without internet, about 850 KB in total.

- **How long it lasts:** the site asks the browser to protect its saved copy. Browsers can say no, and clearing your browsing data always removes it. On iPhone, Safari can delete it after 7 days of using Safari without opening the site.
- **To make it last:** add it to the Home Screen. On iPhone, tap Share, then **Add to Home Screen**. On Android, use **Install app** in the browser menu. Open it once from there while you have internet, because the Home Screen version can keep its own copy.
- **Daily challenge:** a result played offline only counts if you reconnect the same day. Days change at midnight UTC. Weekly drafts count if you reconnect the same week.
- **Updates:** phones pick up a new version when the site is next opened with internet. If you edit a file yourself, players see the change the second time they open the site.

## Challenge a friend

After any game except the daily, tap **Challenge a friend**. It makes a link that holds your five spins, your four coaches and your record. Whoever opens it gets the same ones and tries to beat you. They don't need an account, and nothing is stored anywhere: the whole challenge is in the link. Both records are worked out with no luck, so it's only about the picks.

If you ever move the site to another address, change the address in `index.html` (the lines that start with `og:`) so shared links still show a picture.

## Team names, trophies and streaks

- **Team name and colour:** set them from Solo, New room, the lobby or your account. With an account they follow you to any phone. In Pass and play, tap a person's number.
- **Trophy room:** the cup on the home screen. Titles won online are kept on your account. Titles from solo and Pass and play stay on that device. Titles won before December 24, 2026 aren't in it.
- **Daily streak:** counts days in a row, with badges at 7 and 30.

## The hoop on the home screen

Swipe up to shoot. The direction of your swipe is your aim and its speed is your power, so the same swipe always gives the same shot. There's no luck in it. Every shot has backspin, and the ball can bank off the glass, bounce off the rim, or catch the rim and circle it before it drops in or spins out. After 5 makes in a row the hoop starts moving, and it gets faster as your streak grows. On a keyboard, hold Enter to build power and let go to shoot.

## Files

| File | What it does |
|---|---|
| `config.js` | Your Supabase URL and key. The only file you need to edit |
| `index.html`, `styles.css`, `img`, `fonts` | The page and its look |
| `js/engine.js` | Game rules, solo mode, pass and play, and bots |
| `js/ui.js` | All the screens |
| `js/shoe.js` | Your player's own shoe: the drawing and how well it sells |
| `js/live.js` | The last five minutes of a live game: which story it tells, the win chance and the big call |
| `js/hoop.js` | The hoop on the home screen, the last shot and the three-point contest |
| `js/dunk.js` | The dunk contest: the player, the court and the swipes |
| `js/career.js` | Your own player's career in dynasty mode: the choices he gets, the all-time lists and his place in history |
| `js/extra.js` | Awards, playoff box scores, live endings and the report after a game |
| `js/online.js` | Accounts, friends and live rooms |
| `js/looks.js` | Balls, outfits, jerseys, floors and celebrations from the shop |
| `js/sound.js`, `js/card.js` | Sound effects and the pictures you can share |
| `sw.js` | Keeps the offline copy. It has to stay next to `index.html` |
| `manifest.webmanifest` | Name and icon for the Home Screen |
| `lib/supabase.js` | Supabase's own code for talking to the database |
| `data/players.js` | Players and stats |
| `data/coaches.js` | Coaches and their systems |
| `data/legends.js` | The legendary teams in the gauntlet |
| `data/greats.js` | The real all-time leaders your own player chases |
| `data/shop.js` | What's in the shop and what it costs |
| `supabase/setup.sql` | Database, server-side rules and players |

## How ratings work

Each player uses his best season for that team in that era. Points, rebounds and assists are adjusted for how fast the league played that year, then combined with steals and blocks into a rating. Your team rating is the average of your five plus these. College uses lower numbers, shown in brackets.

| Playstyle | When you get it | Effect |
|---|---|---|
| Floor general | Someone averages 7+ assists (5+) | +1.5 |
| Glass cleaner | Someone averages 10+ rebounds (8+) | +1.5 |
| Rim protector | Someone averages 2+ blocks (1.8+) | +1.5 |
| Ball hawk | Someone averages 1.8+ steals | +1 |
| Splash zone | 4 or 5 shooters | +1.5 |
| Twin towers | Two players 6'11" or taller | +1 |
| Passing big | A center averaging 6+ assists (4+) | +1 |
| Old teammates | Two players from the same team and era, not in All-Stars mode | +1 |
| Small ball | Average height 6'6" (6'5") or less, with 4 or 5 shooters | +1 |
| Too small | Average height 6'6" (6'5") or less without 4 shooters | -2 |
| No spacing | No shooters | -3 |
| Tight spacing | Only one shooter | -1.5 |
| Nobody passes | Nobody averages 5+ assists (3.5+) | -2 |
| One ball problem | 4 players average 25+ points (20+) | -2 |
| Nobody shares | All 5 average 25+ points (20+) | -4 |

A shooter makes at least one three a game at 33% or better. Before 1994-95, a guard or wing who makes 80% of his free throws also counts. Some college heights are estimated from position, and the game doesn't show those.

Your team rating sets your chance of winning each game. The host picks how much luck there is: **Realistic** plays every game separately, **Low** halves the swing, and **None** gives every team exactly its expected record.

**The sixth man.** With this setting on (it is, except in a Quick game), there's a sixth round for a bench player. He can play any position, and you can put a man on the bench in any round. Tap him on the court to swap him with a starter. After the draft he can still start: for the rest of the year at the trade deadline (it doesn't use up a trade), or for one series before a playoff game. He plays behind the weakest starter at a position he can play: worth 1 point if he's as good as that man, up to 2 if he's better, down to 0 if he's a lot worse, and half a point more if he brings playmaking, rebounding, shot blocking, steals or shooting that the five don't have. The real teams get one too. Trades are for starters only. There's no bench in the daily and weekly challenges, tank mode, "Beat my team" links and dynasty mode. It's `benchOf()` in `js/engine.js` and `rtt.bench()` in `setup.sql`.

## Systems and coaches

Everyone picks one of 8 systems, then spins an era and hires one of four coaches. The era and the coaches are completely random, so sometimes you get the perfect man and sometimes nobody fits.

- **Coach:** his card lists every system he makes better and by how much, up to +4. If a system isn't on his card, he makes that team worse, down to -5. Behind that is a rating out of 100 in each system: what he's known for, or how close a system is to what he's known for. 62 is neutral.
- **System demands:** each system asks your five for three things. Every one you hit is worth +1, every one you miss costs 1.5.
- **System fit:** every player has a grade from A to F for each system. A team full of A players adds up to +2.9, and a team full of F players loses 5.

| System | Asks for (college numbers in brackets) | Not punished for |
|---|---|---|
| Seven Seconds | 3 shooters, one passer with 8+ assists (5.5+), 115+ points in total (90+) | Too small |
| Pace and Space | 4 shooters, a shooter at PF or C, 25+ assists in total (16+) | Too small |
| Motion | 28+ assists in total (17+), 4 players with 4+ assists (2.5+), 3 shooters | Too small |
| Triangle | 25+ points from the SG or SF (19+), 4+ assists from the PF or C (2.4+), 6'7" average height (6'6") | Tight spacing |
| Post-Centric | 46+ points from the PF and C (36+), 22+ rebounds from the PF and C (18+), 7+ assists from the PG or SG (4.5+) | Tight spacing, Too small |
| Grit and Grind | 40+ rebounds in total (33+), 12.5+ steals and blocks in total (12+), 3 players with 1.5+ steals or blocks | Tight spacing, Nobody passes |
| Run and Press | 7.5+ steals in total, 3 players with 1.5+ steals, 115+ points in total (90+) | Tight spacing, Too small |
| Star Ball | A 29+ point scorer (22+), 3 shooters, one passer with 8+ assists (5.5+) | One ball problem |

**Matchups.** Every system beats two others and loses to two. At full strength the edge turns an even game into 58-42. How much of it you get depends on how many of your own three demands you hit: all three gives the full edge, none gives nothing.

| System | Beats | Loses to |
|---|---|---|
| Seven Seconds | Triangle, Run and Press | Post-Centric, Grit and Grind |
| Pace and Space | Post-Centric, Grit and Grind | Run and Press, Star Ball |
| Motion | Run and Press, Star Ball | Triangle, Post-Centric |
| Triangle | Motion, Grit and Grind | Seven Seconds, Star Ball |
| Post-Centric | Seven Seconds, Motion | Pace and Space, Run and Press |
| Grit and Grind | Seven Seconds, Star Ball | Pace and Space, Triangle |
| Run and Press | Pace and Space, Post-Centric | Seven Seconds, Motion |
| Star Ball | Pace and Space, Triangle | Motion, Grit and Grind |

**Playing styles.** Every player has tendencies: how much he shoots at the rim, in the paint, from mid-range and from three. NBA seasons since 1997 come from real shot charts, three-point rates are real from 1980 on, and the rest is estimated and marked with a ~. They count when two teams meet:

- A team that lives at the rim struggles against shot blockers, and does well against a team that can't protect the rim.
- A team that lives on threes struggles against ball hawks (steals), and does well against a team that's slow to shooters.

A team is measured against the average of its own league, so the eras you pick don't favor anyone. At most a style edge turns an even game into 56-44. Over a season it nearly cancels out, so it matters most in the playoffs. The numbers are `clash()` in `js/engine.js` and `rtt.clash()` in `setup.sql`, and `tools/build_tend.py` makes the data.

Matchups and styles count in every league and playoff game, against people and AI teams alike. They don't count in the daily challenge, where nobody plays each other.

Coaches lift most teams, so with them switched on it takes a higher rating to win the same number of games.

## The league

By default every room plays a 16-team league. The people in the room take the first spots. The rest go to real squads like the 1990s Bulls: the best five of theirs that nobody drafted, with their own coach if he's free. They run whichever system suits their five and their coach best.

AI teams are also rated on how good that team really was, using its best three seasons in that era. That moves a squad up or down by at most 8 points, so the 1990s Bulls are a problem and the 1980s Heat aren't. Even the worst expansion team keeps a rating of about 76, so it wins a few. If you draft their stars, a great team loses that bonus. All-Star teams don't get this.

- 82 games, 5 or 6 against each team. The chance in each game depends on both teams' ratings.
- The top 8 make the playoffs. Every series is best of 7, or best of 3 if the host picks that. The better team's advantage counts for a fifth more there, because the best players play more.
- Ties in the standings go to head-to-head, then team rating.
- The room's winner is whoever goes furthest in the playoffs, then whoever has the better seed.

**Assistant coaches.** After the head coach, everyone hires two of six assistants. They don't change the team's rating. They give advice at the trade deadline and before every playoff game, and each man is right as often as his rating in the other team's system says: 80 out of 100 means about 80% of the time (never below 35% or above 97%). The picker is one chart: tap a coach and everyone else's number changes to how many new systems he'd add, with the best partner in gold. This step gets 15 seconds more than the room's timer.

**Season moments.** After 20 games every person gets one of eight events and a choice. The safe answer is always worth +0.5 rating. The gamble is worth +1.7 if it works and -1.1 if it doesn't, and it works 62% of the time if the team is built for it (say, three shooters for "let it fly") and 42% if not. The card says which it is. It counts for the rest of the year. Whoever runs out of time (20 seconds) plays it safe. AI teams don't get them. The events and tests are in `MOMENTS` in `js/engine.js` and `rtt.moment_odds()` in `setup.sql`, and both have to match.

**Trade deadline.** After 41 games everyone sees which of their system's three demands they're still missing. Up to three AI teams call (two if six or more people are playing), each wanting a different player. On paper their deals move your rating by -1.5 to +2. Each person also gets one search for players who fix a missing demand (up to +3, because a demand alone is worth 2.5). You can also trade with any other AI team, or a bot. They say yes if the man you send is rated within a point of the one you want and their rating drops by 2 at most, or if he's up to 4 points worse but makes them better. If the trade would lift you by more than 3, they want more. The screen runs the same check, so you see who they'd take before you ask. A man you have an offer for is held for you until you're done. Every deal shows both players' full stats, what it fixes, what it costs you, and what the assistants think. The deadline lasts 90 seconds. People can also offer trades to each other. Two trades each. Whoever you get is hurt (-3), fine, or about to get hot (+1.5), equally likely, and only the assistants have an idea which. The other 41 games and the playoffs are played with the new teams.

**Playoff games.** Before every game, each person still in it makes a call. On any night one of four things is going on with the other team, equally likely, and each has a move that fits it:

| What's going on | The right move | What the move does on its own |
|---|---|---|
| They're ready for tricks | Play it straight | Nothing. It never backfires |
| Their star is forcing it | Double their star | Takes 0.35 rating points off them for every point their top scorer averages over the next man (0.45 in college), up to 4.5. Shooters around him give points back: 0.5 for one, 1.2 for two, 2.4 for three and 3.8 for four |
| They want to run | Slow it down | Shrinks the favorite's edge to 70% |
| They're tired | Push the pace | Grows the favorite's edge to 120% |

The right trick turns an even game into about 67-33, the wrong one into 39-61. You can also switch systems for one game, at a cost of 1.5 rating points. The window for that lists all eight with how well the five fit, the coach's rating and the chance of winning on paper. AI teams and bots make a call half the time, going by their own coaches. If someone lets the staff call the series, or runs out of time, their two assistants decide.

What the assistants say comes from a number drawn at the start of the season, so every phone sees the same thing. What was really going on is only decided once the game is played, with the odds their advice left. So nobody can look it up in the browser.

**2 v 2.** Under Teams, for 4, 6 or 8 people in a league. Everybody has a team of their own, and a pair's score is every game both teams win, playoffs included. In a room people pick a pair in the lobby, and whoever hasn't picked fills the gaps. Teammates get two extra trades with each other. Both of them get the same place in the results, so there's no belt between them and both count as winners. The winners get 50 Buckets each.

**The auction.** Under Style. No spins: everybody has $100 and players come up one at a time, about 1.35 for every spot in the room, usually the best man still free on a random team. A lot is open for 9 seconds and a bid gives the others at least 5. He's sold as soon as nobody else can or wants to go higher. You always keep $1 for each empty spot. Whoever still has empty spots at the end gets free players from the bargain bin (rated 71 to 77 in NBA mode). On one phone everybody has their own row of buttons. The numbers are in `AUC` in `js/engine.js` and in `rtt.au_*` in `setup.sql`.

**Injuries.** Before each playoff game a normal team has a 7% chance that a starter gets hurt, and 35% of those last two games. The sixth man steps in. If it isn't a position he plays, that costs 1.5 rating. Who gets hurt comes from the season's own number, like the assistants' advice, so every phone and the database agree. Needs the sixth man, and has its own switch. How often it happens, and to whom, depends on their bodies (`WORN` in `js/engine.js`, `rtt.worn()` in the database): an iron man gets hurt a third as often as a normal man, an injury-prone one twice as often and one who's always hurt four times. Leagues with `ij: 1` started before that and treat everybody the same.

**Who guards who.** Before every game you can put any of your five on the other team's best scorer. His own man covers whoever is left. It's worth up to 3 rating points either way, and nothing if you leave it alone. The card shows all five with how well they defend and your chance to win with each of them, and after the game you hear what their star scored and on whom:

- **Defense.** Every man is rated 0 to 9 (`data/def.js`): All-Defense teams and defensive box plus-minus where they exist, defensive win shares before that, and steals and blocks for college. Every card in the draft, the auction and in trades says it in words, from poor to great.
- **Durability.** Every man also has a body, 0 (always hurt) to 4 (iron man), in `data/dur.js`. `tools/build_dur.py` counts the games he missed against a normal starter of the same seasons. His years on that team count the most, so Grant Hill is durable in Detroit and always hurt in Orlando. Seasons he missed for another reason, like Jordan's baseball, don't count: those are listed by hand at the top of the file. College players get the first years of their pro career. The cards say it in words when injuries are on, and nothing for a normal body.
- **Size.** Someone more than 4 inches shorter gets shot over, most of all by men who score at the rim. Someone more than 4 inches taller can't keep up, most of all with shooters and point guards.

The best choice adds about 3 percentage points to an even game on average, and up to 8. In about a third of games the man at the same position is already the best one. CPU teams pick the best man half the time, and so does your staff if you let them call the series. The star's points in the box score depend on who guarded him. The numbers are `hold()` and `guardOf()` in `js/engine.js` and `rtt.hold()` and `rtt.guards()` in `setup.sql`, and `tools/build_def.py` makes the ratings.

**Live games.** When a team is one win from going through, that game's last five minutes play out live in about 19 seconds. A blowout has no limit: the better team can win by 30, and every now and then by 40. How the night falls is drawn before anybody watches: `X` is the log-odds of the first team with everything counted, `L` is the luck. The first team wins when `X` plus what people do minus `L` is above 0, and how far it is from 0 decides how many points are between them. `js/live.js` picks a story that fits: cruise control, a big lead slowly eaten away, a comeback from 9 down, a lead change on nearly every basket, one star taking over, a game where nobody can score, or an underdog who hits first. A clear favorite cruises in about half of those games, and even teams mostly get the tight ones. Everyone in the room sees the same plays.

The win chance at the top is fitted to 40,000 of these endings, so when it says 80% that team wins about 80 of 100. Each person has one timeout. When the other team has scored at least 6 straight, it stops them and adds 0.3 to the log-odds, which turns an even game into about 57-43. At any other time it draws up a play for the star, which adds 0.12.

**The big call.** Halfway through every live game each person gets one question that fits what's happening: their star is on fire, you're up, you're down, it's close, or nobody can score. Which answer is right depends on the two teams (shooters, rebounds, blocks, assists, who's better), and the buttons say so. Right adds 0.25, wrong takes away 0.15. Alone or on a shared phone the game waits for you. Online everybody has 10 seconds. The questions are in `bigCall()` in `js/live.js`.

**Garbage time.** When a team leads by 18 with two and a half minutes left, or by 15 later on, the game is decided: the starters sit down, and both benches finish it. There's no big call and no timeout any more, and you can end the game. The sixth man has a name in the commentary, the others don't (`BENCH` in `js/calls.js`, `E.late()` in `js/live.js`). It changes nothing about who wins.

**Commentary.** Who shoots, how he scores and who stops him come from `data/tend.js`: real shot charts for NBA seasons since 1997 (threes, rim, dunks, mid-range, how often somebody sets him up), real three-point and free-throw rates since 1980, and estimates from a model for older seasons and college. `js/calls.js` turns that into plays and holds the signature moves, nicknames, famous pairs and all the lines. To add a line, put it in the right list in `S`. `{p}` is the scorer, `{d}` the defender, `{a}` the passer, `{r}` the rebounder, and a `*` at the start makes it a big moment. None of it changes who wins. Your own player can have a nickname and a call of his own (`CRIES`), which the commentator shouts on his big shots.

**Last shots.** A game that ends up within 0.32 of 0 on that same scale comes down to a last shot, so about one even game in six and fewer when one team is much better. The person swipes, and the ball decides it: in and you win by 1, out and you lose by 1. For somebody who hits half of them it changes nothing. Your top scorer takes it, or the next man if the other team doubled him. With a great shooter, a rough swipe can still drop. With a man who can't shoot, the swipe has to be nearly perfect. When two people play each other, whoever is behind gets the shot. If nobody shoots in time, he makes 45%. The swipe happens on the phone, so the database takes the phone's word for it: somebody who edits the page could cheat on it, but only in games that were close anyway.

**Blocking.** When two people play each other, the one on defense gets one jump, and he's in the air for 0.9 seconds. If the shot goes up in that time, the shooter's mistakes count more: somebody who hits 75% drops to about 60%. The shooter sees him jump, so he can wait for him to land, or press and hold the ball to fake him first. The jump and the flight of the ball go straight from phone to phone, so everyone in the room watches the same shot.

**Three-point contest.** After the trade deadline (or after 41 games if there are no trades) every person's best shooter takes one round. See below for the rules. The winner's shooter is hot for the rest of the year, which adds 1.5 to the team rating, and the winner gets 25 Buckets. AI teams don't take part.

**Predictions.** Anyone who isn't in a round picks who wins each series in it, for 1 point in the first round, 2 in the semifinals and 4 in the final. The best guesser gets an extra respin in the rematch, with at least 5 points. In solo and shared-phone games the bots who are out play along.

The host can switch each of these off. The **Quick** style does it in one tap: best of 3, no assistants, no trades, no season moments, no contest and 20 seconds a round, for a game of about 5 minutes. In a best-of-3 series only a deciding Game 3 plays out live.

## Three-point contest

It's part of a season, and it's also a game of its own from the home screen: a room with friends, pass and play, or against bots.

- Five racks of five balls in 30 seconds. The last ball on every rack is gold and counts double, so a perfect round is 30.
- After every rack the hoop moves to a new spot. With "Gets harder" on, it also sways from round 2.
- You can shoot the next ball while the last one is still in the air. A ball that has left your hand before the buzzer counts.
- **Most points:** 1, 3 or 5 rounds added up. Level at the top means a shoot-off: two racks in 12 seconds.
- **Knockout:** the lowest score goes home each round, and the bottom two while more than four are left.
- Level on points in a round? The longest streak wins, then the most shots made.
- Everybody shoots under the same conditions here. In a season, a better shooter gets away with a rougher swipe.
- A winner gets 15 Buckets with friends, up to 90 a day, and 3 against bots or on a shared phone.

Online, everyone shoots at the same time and sees the others' scores live. The shots happen on the phones, so the database takes their word for the score, as long as the numbers are possible. That's also why it pays little.

## Dunk contest

Under **Contests** on the home screen: a room with friends, pass and play, or against bots.

- Pick one of nine dunks. He runs by himself: tap when he gets to the patch and it turns green, swipe the arrows in the air, and tap again when the ring on the rim turns green. The picture tells you what to do.
- Everybody else judges with a card from 6 to 10. There are always at least two neutral judges, so two friends can't just trade tens. The average counts, out of 50.
- Harder and cleaner dunks are worth more to the neutral judges. They don't always agree, so a perfect windmill gets about 47, and a 50 takes at least a 360 and a very clean one. If two dunks get the same score, the harder one is the dunk of the night, and after that the cleaner one. A dunk you already did, or that somebody else did, is worth less.
- An early tap isn't a miss: he goes as soon as he gets to the patch, for fewer points.
- A miss gives you one more try. Two misses are worth 30.
- The first time, there's a practice dunk that stops at every step until you do it right. After that, **Practice** has every dunk at full speed and tells you what was early, late or slow. It never counts.
- 1, 2 or 3 dunks each. The lowest score dunks first in the next round. Level at the top means a dunk-off.
- The results screen makes a poster of your best dunk to share.

Phones show the picture a little late, and touches take time to arrive. So a tap counts from the moment the finger landed, on the picture it was aimed at, and the game slowly learns how much extra a phone needs (`dklate` in the browser's storage).

Online, the others see a replay of the dunk you really did, and the database adds up the cards. Buckets work as in the three-point contest.

## Run it back

On the results screen, change one thing and watch that season again. Everything else in the league stays the same. It can be one of your picks, your system, or your coach (one of the others you could have hired). When the report says another system or coach would have been better, there's a button to see it. **The perfect draft** finds the best six you could have taken from the teams you picked from (not the ones you spun away), with the same system and coach, and tells you how many you got right (`rbBest()`). For a pick, you can choose anybody who was there when you spun that team. You see the same cards as in the draft, with the numbers always showing, even after a game with hidden stats. If another team ended up with him, they get your man instead. At the end you can share a picture of it. You also see the average of 150 seasons for both teams, so you know whether it was the pick or the luck. There are no trades in it and nobody makes calls in the playoffs. Nothing is saved, and it doesn't touch anybody's record. In dynasty mode you can also see the season you'd have had if you'd kept a man you let go last summer: he takes the place of whoever you signed instead (`rbKeep()`). New signings have to fit under the cap there. It isn't there in the daily and weekly challenges or "Beat my team" links. The code is at the end of `js/extra.js`.

## Tournament

Pick **Tournament** under Style. Everybody drafts, there's no season, and the people in the room go straight into a knockout. It works for 2 to 8 people and it's best with 4 or more. The best team on paper is the first seed. With fewer than 8 teams, the top seeds skip the first round, and they can predict the other series while they wait. Games work like the playoffs: a call before each one, assistants, live endings, last shots and blocks. The host picks best of 7, best of 3 or one game a round. The bracket shows where everyone stands. A tournament counts for belts and wins, but not for the average wins or the best season on your profile.

## Dynasty mode

On the Solo screen. One team for up to 10 seasons (or a whole career with your own player), against three rival GMs who draft a new team every year and twelve real squads. This one is for one person (there's also one [with friends](#dynasty-with-friends)), it needs no database, it works offline, and it's saved on the device after every move (one dynasty at a time, plus a list of the best finished ones).

- **Ages.** Every man gets an age between 20 and 34 when he joins. Each summer his rating moves: up until 28, down after that, and faster past 32. Everybody has a hidden ceiling, up to 99. The younger he is, the more room he has, but most don't get far. Before you sign a man under 27, your scouts say how high it is, and they get more precise the longer he's with you. A change of 5 points moves the team rating by 1. From 35 on, a man can retire.
- **Contracts and the cap.** Salaries follow the rating. The players from the first draft are cheap (60% of their price), which is why the first few years are the easiest to pay for. When a contract is up, he asks for his price today, a little less for each year he's been with you. Long deals cost more for young men and less for men over 30. Everything has to fit under $180M (`DYN.cap` plus `DYN.six`. With friends there's no sixth man, so it's $165M there). Releasing somebody costs half his salary for a year.
- **The sixth man.** He has his own age, salary and contract, and he grows like everybody else. In the summer he can start for somebody, who then comes off the bench. What he's worth depends on his rating today, not on his card. Your own player and his rival always start. Dynasties from before he existed sign their first one the next summer.
- **Injuries.** About 3 times in 10 seasons a team loses a starter for 5 to 17 games, always back before the playoffs. The sixth man starts for him, and the games in between are played with the weaker team (`days()` in `DynastyRoom`). The season stops when it's one of yours. In the playoffs it works like in a normal league. With five iron men it's 1 season in 10, with five men who are always hurt 6 in 10, and those stay out longer (`HEAL`). One man who's always hurt misses about 13 games in every fourth season, an iron man 8 games in every 50th. Nobody pays full price for them either: 15% off for a man who's always hurt and 7% for an injury-prone one (`frail()`). Age counts a little: from about 1 in 70 playoff games for a man under 25 to 1 in 37 from 38 on (`AGED`). Your own player has a body from 5 to 99 (`bodyOf()`): it starts from how much he goes to the rim and how tall he is, so a Sniper starts at 76 and a Slasher at 42. An injury takes 4 off for good, coming back early 8 more, and a summer of work on it puts back up to 15, instead of a skill. From 32 on that also slows his decline a bit. If it's your own player, you can bring him back after half the time: he plays 4 points below his rating until it's healed, and 35% of the time it goes again. Then he's out even longer, and 2 points worse until the season is over. In the playoffs he can play hurt, with a 35% chance to miss the next game. Averages stay the same, but missed games are gone from the all-time lists. There's a switch before you start a dynasty.
- **Signing.** Empty spots are filled by spinning, with one team and one era respin a summer. Every man shows his age, price and contract length.
- **System, coach and assistants.** You can change system every summer, look at four new coaches once, and look at six new assistants once. You can keep both of your assistants, or swap one or both.
- **Scouts.** You choose them before the first draft and every summer. Nobody is free, and then every ceiling is a question mark. A local scout ($2M) gives a range of nine ratings, and 30% of his reports on new players are wrong by 3 to 7 points, usually too high. A pro ($5M) gives a range of six and is wrong 8% of the time. An elite scout ($10M) gives a range of three, is never wrong, and finds one sleeper every summer: under 26, rated 86 or more, a ceiling of at least 94, a good fit for your system, and 40% cheaper. You can go straight to his team instead of spinning. After two years with you, nobody is wrong about a man any more. Scouts are paid from the salary cap. The ones from the first draft are paid from the first summer on, and letting them go then costs half. The numbers are `SCOUTS` and `SLEEP` in `js/engine.js`. A dynasty from before scouts has a pro who costs nothing until its next summer.
- **The owner.** He starts with 2 out of 4 balls of patience. Winning the title gives two, losing the final one, and reaching the semifinals one if he has fewer than 2. Missing the playoffs costs one, or two with fewer than 30 wins. At zero you're fired, but never after the first season.

In 60 simulated dynasties, somebody who used trades, moments and last shots well won about 3 titles in 10 seasons, and somebody who mostly clicked through won less than 1. All of it is in `DynastyRoom` in `js/engine.js`, with the main numbers in `DYN` and `GROW`.

**Fast forward.** In the summer, **Sim it** fills the open spots and plays a whole season in one tap. The two arrows at the top do the same for the rest of a season you've already started. The assistants make the calls, without trades or gambles, so you win less often than when you play it yourself.

### Your own player

On the dynasty screen you can create a player: name, number, position, archetype and height. He joins as your first pick, a 19-year-old rookie. Every summer you choose which of his five skills he trains, and deep playoff runs make him better too. He also has a hidden potential from 93 to 99: 93 or 94 one time in five, 98 or 99 one time in five, and 95 to 97 the rest. He only gets there if his skills do. Your scouts are never wrong about him, but a better scout gives a smaller range. A title or an MVP before he's 25 lifts his potential by 1, once. He's at his best from about 27 to 32. From 37 you can retire him any summer, and 40 is his last season. If he plays that one as an 85 or better he can go on, one year at a time, until 43 (`lastYear()` in `js/engine.js`). If the owner fires you, a new team signs you both: you keep him and your coaches, and start again with four open spots. His skills turn into points, rebounds and so on, and his rating comes from those with the same formula as everybody else's. The rules are above `DYN` in `js/engine.js`. He only exists on that phone.

**Archetypes.** Every position has four of its own (`ARCH` in `js/engine.js`). Each one has the skills he starts with, two he learns faster, a weak one that stops at 58, and a signature move. Some moves are worth more with the right teammates, like a Sniper next to passers. Others change the playoffs: easier last shots, more fast breaks, putting back a missed last shot, or guarding their star. After a season at 85, 90 and 94 he can add another one. From the third one on it can also come from a position next to his. An added archetype has 40% of its signature move, and it takes the limit off his weak skill if it covers it. After a season at 97 his first archetype becomes its Legend version, with 2.3 times the move. Growth is tuned so that all twenty end up about equally good. Careers from before archetypes keep their skills, and you pick one in the next summer. His archetypes also decide where his shots come from (`SHOTS`) and what the commentators know him for (`SIG`): logo threes for a Deep Threat and a Sniper, posters for a High Flyer, broken ankles for a Shot Creator. His main one counts the most, and his skills decide how much of it he can do yet. The same goes for his rival.

**Height.** A tall man for his position rebounds, blocks and passes better, but he scores and steals a bit less and gets fewer fast breaks. A short one is the other way round, and he gets shot over when he guards somebody much taller.

**How he plays.** Every summer you also choose how he plays next season (`WAYS` in `js/engine.js`): balanced, shoot first, run the offense, crash the boards or lock people up. That moves about 10 to 30% of a stat up and others down, and his rating stays the same. The new numbers count for the team too: what the system asks for, too many scorers, the awards. A triple-double average is possible at every position, but for a center it mostly takes a Passing Hub, and it takes years of training for nothing but passing and rebounding.

**His story.** Every summer something comes up, and often something at the trade deadline and before the playoffs too: a shoe deal, trouble with the coach, a bad shoulder an hour before Game 1. There are 32 of these in `js/career.js`, each with two or three answers, and some answers are a gamble. They move his fame, the locker room, his training, the owner's patience, or the team's rating until the season is over. A locker room at 90 is worth a rating point a season, and one at 10 costs a point. On fast forward nothing comes up during the season.

**Fast breaks.** Once a series at most, he steals the ball and you finish it yourself, with the same controls as the dunk contest. You choose the dunk: a harder one lifts the team more that night, a miss costs you, and a layup is always worth a little. It counts for less than a timeout at the right moment.

**Big nights.** Once or twice a season a normal game stops with five minutes left, because he's after something: a round number, a career high, a triple-double. His archetypes and how he plays decide what it is (`WANT` in `js/engine.js`). The game was drawn with the rest of the season. You get your timeout and one call halfway through: everything for him, or the game first, and with a big lead you can take him out. Going for him costs 0.15 on the scale live games use, the game first is worth 0.25, and both can still change who wins. He gets there about two times in three if you go for it, and one time in three if you don't. Whatever he does counts for his career highs. On fast forward there are none.

**Duel night.** Once a season a game against his rival's team stops with five minutes left, and it's about who scores more (`lg.du`). Halfway through you choose: he takes every ball, or he guards his rival himself. The results screen keeps count for the whole career.

**All-Star weekend.** After the trade deadline the 24 best men in the league are voted in, and fame helps. He can always enter the dunk contest (two rounds, with your own swipes) against his rival and the best dunkers of the other two GMs. All-Stars also play the All-Star Game. The two men with the most votes are the captains, and they pick their teams from the other 22: first the eight starters, then the bench. If he's a captain, you do the picking. If he isn't, you see when he goes: first is good for his fame, last gives him something to prove. His rival can be a captain too, and then he either wants him or passes on him. The better team wins more often: half a rating point is worth about 57%. Or he stays home and rests, which is worth 0.5 to the team's rating but costs him some fame if he was voted in. You can also let him shoot in the three-point contest instead of your best shooter. It's in `DynastyRoom` in `js/engine.js` (`vote()`, `star()`, `captains()`, `allStarGame()`), and fast forward skips it.

**The farewell season.** From 37 on you can announce in the summer that the next season is his last. Nine teams have a present for him (`GIFTS` in `js/career.js`), and the very last game goes live: it always comes down to one point, and the last shot is his, with your swipe. After that season he retires, whatever happens. At 43 it's his last one anyway.

**His contract.** He signs for 4 seasons at a time, and for 2 from 34 on. When it's up, he stays or looks at three offers: a team with a star, a team with two talents, and his home town, where one good man is half price and the owner has the most patience. If he leaves, you and your coaches go with him. One of the rival GMs takes over your old team with the men you left behind, and the fans there get a scene of their own at the trade deadline. Titles with a second and a third team count extra in `legacy()`, and so do 15 seasons or more with only one. The code is `free()` and `suitors()` in `DynastyRoom`.

**His rival.** Somebody else goes right after him in the draft: as old, just as talented, with archetypes of his own that he adds at the same ratings, and always on the same rival GM's team. He trains, wins MVPs and titles, and retires between 37 and 40. The results screen keeps score between the two of them. He can't be traded for.

**Awards.** Every season ends with an MVP, a scoring champ, a Defensive Player of the Year and two All-NBA teams, and a dynasty also has a Rookie of the Year. The rankings are `ranks()` in `js/extra.js`, from the same numbers as the box scores. The defensive award counts steals, blocks and how good a defender he is (`data/def.js`), so guards and wings can win it too. The results screen says how close your player came, and it says so when his rival took one from him. Awards make him more famous.

**Stars who want out.** In the summer, one of your best three men can ask for a trade: because you keep losing, because he earns a lot less than he's worth, or because he asked last year and didn't get his way. You can talk him round (a better locker room helps), pay him, trade him for one of up to three men, or say no. Saying no costs 14 points of locker room, he plays 1.5 points worse, and he costs more to sign again, until you reach a final. At the trade deadline the best man of a losing team can want out too. You offer one of your own men and get one try, and the chance is on the button. It doesn't use up a trade. Both work without your own player as well. The code is `fedUp()`, `answer()`, `wantOut()` and `steal()` in `DynastyRoom`.

**His own shoe.** When a shoe company calls, he can design one: colors for the body, sole, stripe and laces, six patterns and a name. How it sells depends on his fame (the most), last season and his awards, the build and the price, never on the looks. The screen shows the chance of every result before he releases it, and he can wait a year. A classic gets a second version later and hangs next to his jersey when he retires. After a flop the company only comes back when he has a big season. The drawing and the numbers are in `js/shoe.js`.

**The last possession.** When the two of them meet in the playoffs, a game comes down to them if it ends up within 0.75 of 0 instead of 0.32, once a series at most. Whoever is behind takes the shot. If that's your player, his rival gets one jump and can be faked out of it. If it's the rival, you get the one jump, and good timing can block it. Winning one is worth some fame, and the results screen keeps count.

**The all-time lists.** After every season his career totals are put next to the real NBA leaders in points, rebounds, assists, threes, steals and blocks, and his MVPs next to everybody with two or more. Seasons from before threes, steals and blocks were counted get an estimate (`catchUp()` in `js/engine.js`). The numbers are in `data/greats.js` and are from 24 December 2026. When he retires, `legacy()` in `js/career.js` adds up his titles, MVPs, places on the lists, best rating and fame, and decides how he's remembered: from a good career, to a retired number, to the Hall of Fame. There's a picture of it to share.

**Best seasons.** His best season in every stat is put next to the ten best since 1980, one per player (`season` in `data/greats.js`, `seasons()` in `js/career.js`). Averages need 58 games. In the summer you see the real season he's closest to. The best season since 1980 is worth some fame.

**Career highs.** Behind every season average there are 82 simulated box scores (`season82()` in `js/engine.js`). The best night in every stat and the triple-doubles stay with him, next to the most anybody ever had in one regular season game.

**Beat my player.** From his last screen, or from the dynasty screen later, you can send a retired player to a friend as a link. The link holds him and his best team. The friend drafts a team and plays them in a best of three, without an account. How strong his team is depends on his best rating and his titles, so it's a fair fight. The code is `packStar()`, `unpackStar()` and `StarRoom` in `js/engine.js`, and everything in the link is checked before it's used.

**His son.** A retired player can have a son, and he can have one too. The son starts with extra points in what his father was best at, and with slightly better odds of a high ceiling (`heir()` in `js/career.js`). The last twelve retired players stay on the dynasty screen.

## Dynasty with friends

Online, for 2 to 8 people. In a new room, pick **Dynasty** under Style and choose 3, 5 or 10 seasons. Everybody drafts five and keeps them, with the ages, contracts and salary cap of the solo dynasty.

- **A season** works like any online game: trades with each other, playoffs, last shots. After it, the host opens the summer.
- **The summer** has no clock. Everybody sorts out contracts, system, coach and assistants on their own phone and taps **I'm ready**. The host can decide for somebody who doesn't show up (`rtt.fd_auto`: the best team that fits under the cap). Then everybody with open spots spins at the same time to sign new players. Nobody can offer more than what leaves room to fill his other spots.
- **Scouts** work like in the solo dynasty, but everybody's scouts have their own opinion, so two people can see different reports about the same man. The ceilings are in the room's data, so somebody who digs through it can find them.
- **Points.** After each season: 100 for the title, 45 for losing the final, 25 for the semifinals, 10 for the first round, and 1 for every 10 wins. The most points at the end wins the dynasty. Titles decide a tie.
- **Taking a break.** Everybody can close the game at any time. The dynasty waits under **Play with friends** for 30 days after the last move. After that the room is deleted. Ordinary rooms are deleted after a day.
- **Leaving for good.** His players become free again and the rest carry on. If the host leaves, somebody else becomes the host.

There's no sixth man, injuries, bans, steals, auction or 2 v 2 in it, and your own created player stays in the solo dynasty. The owner, the All-Star weekend and the story are solo only too.

The rules are the `rtt.fd_*` functions in `supabase/setup.sql`. They use the same numbers as `DYN` and `GROW` in `js/engine.js`, so change both. The room keeps contracts, ages and points in `state.fd`, and `friendSide()` in `js/engine.js` turns one person's part of it into a solo dynasty, so the summer screen is the same for both. It needs the newest `setup.sql`. Without it, **Dynasty** doesn't show under Style, and with the version from before scouts the reports are free and everybody sees the same kind. A dynasty that started before scouts goes on without them.

## The gauntlet

On the Solo screen: draft a team, then beat ten legendary teams in a row, one game each. After every win you can take one of their players. One loss ends the run. `data/legends.js` has 34 real teams with their record and lineup. Nine random ones come in order of their record, and the '96 Bulls are always last. The twelve most famous teams come up about twice as often as the others, and a run never has two versions of the same team. How good the team on each rung is comes from `GT.rate` in `js/engine.js`: somebody who always makes the best choice beats all ten about one run in four, and somebody who doesn't think about it wins two or three games. It runs in the browser, saves by itself and pays a few Buckets.

Somebody with a retired player in dynasty mode can bring him along (`s.gt.hero`). He's the first pick, with the skills from his best season, and he can't be the one who makes room for somebody else.

Whoever beats all ten unlocks a secret eleventh game against the 1992 Dream Team (`RTT_DREAM` in `data/legends.js`). You can also stop at 10-0. Losing it doesn't take the ten wins away.

## Weekly challenge

Five drafts a week, the same for everyone, one try at each, NBA mode, no respins and no luck. A draft scores one point for every win the team is good for, plus extra points for each player who fits the week's theme. The eight themes take turns, and the list is `WEEKLY` in `js/engine.js` and `rtt.themed()` in `setup.sql` (they have to match). Weeks run Monday to Sunday in UTC. The database works out every score itself from the picks. Two hours after a week ends, the next person to open the game settles it: whoever is first gets a badge, 100 Buckets and the laurel wreath, which can't be bought. It takes at least two people for there to be a winner. Nothing has to be started or reset by hand.

## Crews

A crew is a group of up to 20 people, on the Friends screen. You can be in 5. Ask friends from inside the game, or send anybody the link. In every online game with two or more of the crew in it, you get a point for each of them you finish ahead of, and 2 more if you win a title. Only games after you joined count, and leaving removes your points. The table starts again on the 1st of every month (UTC). Whoever was on top is the champion, and with at least 3 people playing he also gets 100 Buckets and a badge. In a room, "Invite everybody" calls the whole crew at once. The tables are `crews`, `crew_members` and `rtt.crew_champs`, and the points are worked out from `results` in `rtt.crew_table()`.

## Notifications

People with an account can turn on notifications under Friends or in their account. They get one when a friend or crew invites them to a room, when a game starts or ends while their phone is away (with any belt that changed hands), and for friend requests and crew invites.

There's no server and nothing to set up. `setup.sql` switches on Supabase's `pg_net` extension and makes a signing key inside the database (`rtt.vapid`, which the website can't read). `rtt.tell()` sends an empty push through it, and `sw.js` then asks `push_read()` what the news is. Don't delete `rtt.vapid`: a new key switches notifications off on every phone until the game is opened again. On an iPhone they only work after adding the game to the Home Screen. "Send me a test" shows what Google's or Apple's push service answered.

## The belt

Every pair of people with accounts plays for a belt. Whoever finishes ahead of the other in a game takes it, and keeps it until that changes. The game shows it in the lobby, before a playoff game against each other, on the results screen, in the friends list and on your profile, with the all-time record and how many in a row. It's worked out from the results the database already keeps, so games from before this update count too. Guests don't have belts. On a shared phone belts go by name and stay on that phone. The three-point contest on its own doesn't count.

## The front page

After a league or a tournament, `stories()` in `js/more.js` turns the season into headlines: the winner first, then the biggest of the blown leads, upsets, last shots, big nights, injuries, trades, gambles and auction prices. Nothing is made up, and it only uses what every phone in the room has, so everybody reads the same paper. `makePaper()` in `js/card.js` draws the picture.

## Record book

At the top of the trophy room: best season, highest rated team, most drafted players and an all-time five. The logic is in `js/more.js`. It lives in the browser, and `book_add()` merges it into `public.books` for people with an account. The first time, it starts from the titles on the phone and the online games in `public.results`. Tank, dynasty, challenge and shared-phone games don't count.

## Daily missions

Three a day from the lists in `js/more.js`: one easy, one normal, one hard, the same for everybody, new at midnight UTC. The phone counts and `mission_done()` pays 25 Buckets for each, once a day. Like solo games they can't be checked, so they're worth little.

## Reactions

In online rooms the 💬 button opens six emojis and six ready-made lines, different ones for the draft, the games and the results. They're sent live and never saved. Every phone checks them against its own list, so nobody can send anything else, and there's a mute button. The live ending and the wait during the draft show a few of them right away.

## Highlights

After a game the results screen lists its best moments: last shots that went in, big games, triple-doubles and the three-point contest. Each one has a picture to share or save. For a last shot you watched live, the picture shows how that ball really flew. The drawing code is in `js/card.js`.

## Buckets and the shop

Buckets only buy looks: balls, mascot outfits, jerseys, floors and win celebrations. Nothing in the shop changes a game.

| | With friends | Solo and shared phone |
|---|---|---|
| Winning the title | 100 | 40 |
| Making the playoffs | 30 | 10 |
| Each right prediction | 10 | 3 |
| Best predictions | 25 | 10 |
| Winning a room with no league | 50 | 15 |
| Winning the three-point contest in a season | 25 | 5 |
| Winning a contest on its own | 15 | 3 |
| Winning a tournament | 60 | 20 |
| Reaching the final of a tournament | 20 | 5 |
| Limit a day | 600, plus 90 for contests on their own | 100 |

The daily challenge pays 20, finishing all five weekly drafts pays 50, and winning the week pays 100. Games with friends are paid by the database. Solo games happen on the phone and can't be checked, so they pay less and stop at 100 a day. Without an account, up to 100 wait on the device until there is one. Some things can't be bought, only won with a badge.

The things for sale and their prices are in `data/shop.js`, and the drawings are in `js/looks.js`. After changing a price, run `python3 tools/build_sql.py` and then `setup.sql` again.

**Awards and box scores** are made up from each player's real averages. They don't change who wins.

The host can switch to **Best record** for a simple season with no league. Tank mode always uses that.

The coach ratings are opinions, not official numbers. To change one, edit `data/coaches.js` **and** the matching line near the end of `supabase/setup.sql`, then run `setup.sql` again.

Steals and blocks weren't recorded in the NBA before 1973-74, so those are estimates, marked with ~. A few old college seasons use estimates too.

## Credits

Fan project. Not connected to the NBA, the NCAA, any team or any school. Keep it free.

NBA stats: [sumitrodatta/bball-reference-datasets](https://github.com/sumitrodatta/bball-reference-datasets), from Basketball-Reference. NBA team strength comes from the same dataset and college team strength from sportsdataverse game results. College stats: [sportsdataverse](https://github.com/sportsdataverse), [sshleifer/nbaDraft](https://github.com/sshleifer/nbaDraft), [jlstewart12/ETL-Pros](https://github.com/jlstewart12/ETL-Pros), and Wikipedia for 10 legends. NBA coaching eras were checked against [sumitrodatta/nba-former-players-turned-head-coaches](https://github.com/sumitrodatta/nba-former-players-turned-head-coaches). Fonts: Sofia Sans Extra Condensed, Barlow and DSEG, all under the SIL Open Font License.
