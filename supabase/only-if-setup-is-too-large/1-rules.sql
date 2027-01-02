-- Part 1 of 2. Only use these two files if setup.sql is too large for the SQL Editor.
-- Run The Table: database setup for Supabase.
-- Paste this whole file into Supabase > SQL Editor and press Run. Safe to run again after an update: accounts, friends and stats stay.

create schema if not exists rtt;   -- private helpers, not reachable from the website

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null, guest boolean not null default false,
  last_seen timestamptz not null default now(), created_at timestamptz not null default now());
create unique index if not exists profiles_username on public.profiles (lower(username)) where not guest;
create table if not exists public.friendships (
  a uuid not null references public.profiles(id) on delete cascade, b uuid not null references public.profiles(id) on delete cascade,
  asked_by uuid not null, ok boolean not null default false, at timestamptz not null default now(), primary key (a,b), check (a<b));
create index if not exists friendships_b on public.friendships (b);
create table if not exists public.blocks (
  by_id uuid not null references public.profiles(id) on delete cascade, who uuid not null references public.profiles(id) on delete cascade, primary key (by_id,who));
create table if not exists public.rooms (
  id uuid primary key default gen_random_uuid(), code text not null unique, members uuid[] not null default '{}',
  v int not null default 1, state jsonb not null, updated_at timestamptz not null default now());
create table if not exists public.invites (
  id bigint generated always as identity primary key, room uuid not null references public.rooms(id) on delete cascade,
  code text not null, mode text not null, from_id uuid not null, from_name text not null, to_id uuid not null, at timestamptz not null default now());
create index if not exists invites_to on public.invites (to_id);
create table if not exists public.results (
  gid uuid not null, user_id uuid not null references public.profiles(id) on delete cascade, mode text not null, tank boolean not null,
  w int not null, place int not null, n int not null, ids int[] not null, at timestamptz not null default now(), primary key (gid,user_id));
create index if not exists results_user on public.results (user_id);
alter table public.results add column if not exists info jsonb;   -- for a title: the lineup, system, coach, team name and who they beat
alter table public.results add column if not exists cup boolean not null default false;   -- a tournament. w is the games they won there, so it stays out of the averages and records
alter table public.profiles add column if not exists team text;   -- team name and colour
alter table public.profiles add column if not exists color int;
alter table public.profiles add column if not exists coins int not null default 0;   -- Buckets, what they bought, and what they're wearing
alter table public.profiles add column if not exists owned text[] not null default '{}';
alter table public.profiles add column if not exists wear jsonb not null default '{}';
create table if not exists rtt.earned (user_id uuid not null references public.profiles(id) on delete cascade, day date not null, src text not null, n int not null default 0, primary key (user_id,day,src));   -- for the daily limits
create table if not exists public.badges (
  user_id uuid not null references public.profiles(id) on delete cascade, badge text not null, at timestamptz not null default now(), primary key (user_id,badge));
create table if not exists public.daily (
  day date not null, user_id uuid not null references public.profiles(id) on delete cascade, w int not null, s numeric not null, g text not null, ids int[] not null,
  at timestamptz not null default now(), primary key (day,user_id));
create table if not exists rtt.room_seen (room uuid not null references public.rooms(id) on delete cascade, uid uuid not null, at timestamptz not null default now(), primary key (room,uid));

alter table public.profiles enable row level security;   alter table public.friendships enable row level security;
alter table public.blocks enable row level security;     alter table public.rooms enable row level security;
alter table public.invites enable row level security;    alter table public.results enable row level security;
alter table public.badges enable row level security;     alter table public.daily enable row level security;
create table if not exists public.weekly (
  week text not null, n int not null, user_id uuid not null references public.profiles(id) on delete cascade, w int not null, b int not null, s numeric not null, g text not null, ids int[] not null,
  at timestamptz not null default now(), primary key (week,n,user_id));   -- w = wins, b = the bonus for the week's theme
create table if not exists rtt.weeks (week text primary key, winner uuid references public.profiles(id) on delete set null, score int, players int, at timestamptz not null default now());   -- weeks that are over
alter table public.weekly enable row level security;
create table if not exists public.books (user_id uuid primary key references public.profiles(id) on delete cascade, book jsonb not null, at timestamptz not null default now());   -- the record book
alter table public.books enable row level security;
create table if not exists public.crews (
  id uuid primary key default gen_random_uuid(), name text not null, code text not null unique, owner uuid references public.profiles(id) on delete set null, at timestamptz not null default now());
create table if not exists public.crew_members (
  crew uuid not null references public.crews(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade, ok boolean not null default false, asked_by uuid,
  at timestamptz not null default now(), primary key (crew,user_id));   -- ok = he's in. Until then he's been asked. at = when he joined: only games after that count
create index if not exists crew_members_user on public.crew_members (user_id);
create table if not exists rtt.crew_champs (crew uuid not null references public.crews(id) on delete cascade, month date not null, user_id uuid references public.profiles(id) on delete set null, name text, pts int not null, played int not null, primary key (crew,month));   -- months that are over
alter table public.crews enable row level security; alter table public.crew_members enable row level security;
revoke all on public.crews, public.crew_members, public.weekly from anon, authenticated;
-- The website can only read rooms it is in and invites sent to it. Everything else goes through the functions below.
drop policy if exists "read own rooms" on public.rooms;
create policy "read own rooms" on public.rooms for select to authenticated using ((select auth.uid()) = any(members));
drop policy if exists "read own invites" on public.invites;
create policy "read own invites" on public.invites for select to authenticated using (to_id = (select auth.uid()));
revoke insert, update, delete on public.profiles, public.friendships, public.blocks, public.rooms, public.invites, public.results, public.badges, public.daily from anon, authenticated;

revoke all on public.profiles, public.friendships, public.blocks, public.results, public.badges, public.daily from anon, authenticated;
revoke all on public.rooms, public.invites from anon;
grant usage on schema public to anon, authenticated;
grant select on public.rooms, public.invites to authenticated;

-- older versions of the playoffs. Rooms that were in the middle of them go back to the lobby
drop function if exists public.room_move(uuid,int,int); drop function if exists rtt.over(text); drop function if exists rtt.series(double precision,text); drop function if exists rtt.second_half(jsonb); drop function if exists rtt.po_next(jsonb); drop function if exists rtt.end_league(jsonb); drop function if exists rtt.play_round(jsonb,int,jsonb); drop function if exists rtt.best_move(jsonb,int,int); drop function if exists rtt.alive(jsonb,int); drop function if exists rtt.no_move(jsonb,int); drop function if exists rtt.po_deadline(jsonb,int); drop function if exists rtt.offers(jsonb,int); drop function if exists rtt.offers(jsonb,int,boolean); drop function if exists rtt.open_round(jsonb,int,boolean); drop function if exists rtt.play_game(jsonb,int,jsonb); drop function if exists rtt.record(jsonb);
update public.rooms set v=v+1, state=(state-'po')||jsonb_build_object('phase','lobby','deadline',null,'v',v+1) where state->>'phase'='po' and not state->'po' ? 'g';
drop table if exists rtt.pool; drop table if exists rtt.combos; drop table if exists rtt.coaches; drop function if exists public.daily_submit(date,int[],jsonb); drop function if exists rtt.winp(numeric,text); drop function if exists rtt.style(int[],text); drop function if exists rtt.strength(int[],text);
create table rtt.pool (id int primary key, person int not null, mode text not null, team text not null, era text not null, mask int not null,
  pts numeric, reb numeric, ast numeric, stl numeric, blk numeric, star boolean, season int, ovr numeric not null, ht int, shoot boolean, fit text, rim int, deep int, def int, dur int);   -- def = how good a defender he is, 0 to 9 (data/def.js). dur = how well his body holds up, 0 (always hurt) to 4 (iron man) (data/dur.js). rim and deep: how much of his shooting is at the rim and from three, 0 to 23. Must match data/tend.js
create table rtt.coaches (id int primary key, mode text, name text, eras text[], prime text, rate int[]);
drop table if exists rtt.shop;
create table rtt.shop (id text primary key, kind text not null, price int not null, badge text);   -- must match data/shop.js
create table rtt.combos (mode text, team text, era text, daily boolean, coach int, sys int, real numeric not null default 0, primary key (mode,team,era));

-- ---------- helpers ----------
create or replace function rtt.ms() returns bigint language sql volatile as $$ select (extract(epoch from clock_timestamp())*1000)::bigint $$;
create or replace function rtt.fail(m text) returns void language plpgsql as $$ begin raise exception '%', m using errcode='P0001'; end $$;
create or replace function rtt.slots() returns text[] language sql immutable as $$ select array['PG','SG','SF','PF','C'] $$;
create or replace function rtt.idx(st jsonb, uid text) returns int language sql immutable as $$
  select (o-1)::int from jsonb_array_elements(st->'players') with ordinality x(p,o) where p->>'id'=uid $$;
create or replace function rtt.setp(st jsonb, i int, k text, v jsonb) returns jsonb language sql immutable as $$
  select jsonb_set(st, array['players',i::text,k], coalesce(v,'null'::jsonb), true) $$;
create or replace function rtt.cnt(r jsonb) returns int language sql immutable as $$ select count(*)::int from jsonb_object_keys(coalesce(r,'{}'::jsonb)) $$;
create or replace function rtt.ids(r jsonb) returns int[] language sql immutable as $$
  select coalesce(array_agg(value::int order by value::int),'{}') from jsonb_each_text(coalesce(r,'{}'::jsonb)) $$;
create or replace function rtt.me() returns uuid language plpgsql stable as $$
  begin if auth.uid() is null then raise exception 'Sign in first' using errcode='P0001'; end if; return auth.uid(); end $$;
create or replace function rtt.log(st jsonb, k text, uid text, a int, b text) returns jsonb language sql immutable as $$
  select jsonb_set(st,'{log}',(select coalesce(jsonb_agg(e order by o),'[]') from (select e,o from jsonb_array_elements(st->'log') with ordinality q(e,o) order by o desc limit 19) z)
    || jsonb_build_object('n',coalesce((st->'log'->-1->>'n')::int,0)+1,'k',k,'u',uid,'a',a,'b',b)) $$;

create or replace function rtt.hash(s text) returns bigint language plpgsql immutable as $$
declare h bigint:=7; i int; begin for i in 1..length(s) loop h:=(h*31+ascii(substr(s,i,1)))%1000003; end loop; return h; end $$;
create or replace function rtt.trade_on(x jsonb) returns boolean language sql immutable as $$ select coalesce((x->>'trade')::boolean,false) and coalesce((x->>'league')::boolean,false) and not coalesce((x->>'tank')::boolean,false) and not coalesce((x->>'cup')::boolean,false) $$;
create or replace function rtt.staff_on(x jsonb) returns boolean language sql immutable as $$ select coalesce((x->>'staff')::boolean,false) and coalesce((x->>'coach')::boolean,false) and coalesce((x->>'league')::boolean,false) and not coalesce((x->>'tank')::boolean,false) and (coalesce((x->>'moves')::boolean,true) or coalesce((x->>'trade')::boolean,false) and not coalesce((x->>'cup')::boolean,false)) $$;
create or replace function rtt.cup_on(x jsonb) returns boolean language sql immutable as $$ select coalesce((x->>'cup')::boolean,false) and coalesce((x->>'league')::boolean,false) and not coalesce((x->>'tank')::boolean,false) $$;   -- a tournament: no season, just a knockout between the people in the room
create or replace function rtt.po_on(x jsonb, k text) returns boolean language sql immutable as $$ select coalesce((x->>k)::boolean,false) and coalesce((x->>'moves')::boolean,true) and coalesce((x->>'league')::boolean,false) and not coalesce((x->>'tank')::boolean,false) and (k<>'clutch' or coalesce(x->>'luck','real')<>'none') $$;   -- k = clutch (last shots, live endings) or guess (predictions)
create or replace function rtt.contest_on(x jsonb) returns boolean language sql immutable as $$ select coalesce((x->>'contest')::boolean,false) and coalesce((x->>'league')::boolean,false) and not coalesce((x->>'tank')::boolean,false) and not coalesce((x->>'cup')::boolean,false) $$;
create or replace function rtt.moments_on(x jsonb) returns boolean language sql immutable as $$ select coalesce((x->>'moments')::boolean,false) and coalesce((x->>'league')::boolean,false) and not coalesce((x->>'tank')::boolean,false) and not coalesce((x->>'cup')::boolean,false) $$;
-- The sixth man: a bench round. 'six' is kept next to the roster, and he can be anybody. have = players picked, bench or not
create or replace function rtt.bench_on(x jsonb) returns boolean language sql immutable as $$ select coalesce((x->>'bench')::boolean,false) and not coalesce((x->>'tank')::boolean,false) $$;
create or replace function rtt.inj_on(x jsonb) returns boolean language sql immutable as $$ select rtt.bench_on(x) and coalesce((x->>'inj')::boolean,false) and coalesce((x->>'league')::boolean,false) and coalesce((x->>'moves')::boolean,true) $$;   -- a starter can miss a playoff game
create or replace function rtt.auc_on(x jsonb) returns boolean language sql immutable as $$ select coalesce((x->>'auction')::boolean,false) and not coalesce((x->>'tank')::boolean,false) $$;   -- bids instead of spins
create or replace function rtt.duo_on(x jsonb) returns boolean language sql immutable as $$ select coalesce((x->>'duo')::boolean,false) and coalesce((x->>'league')::boolean,false) and not coalesce((x->>'tank')::boolean,false) and not coalesce((x->>'cup')::boolean,false) $$;   -- 2 v 2
create or replace function rtt.rounds(x jsonb) returns int language sql immutable as $$ select case when rtt.bench_on(x) then 6 else 5 end $$;
create or replace function rtt.have(p jsonb) returns int language sql immutable as $$ select rtt.cnt(p->'roster')+case when p->>'six' is null then 0 else 1 end $$;
create or replace function rtt.wins_needed(x jsonb) returns int language sql immutable as $$ select case (x->>'bo')::int when 1 then 1 when 3 then 2 else 4 end $$;   -- one game, best of 3 or best of 7

create or replace function rtt.legal(l jsonb) returns boolean language sql stable as $$
  select coalesce(bool_and(array_position(rtt.slots(),x.key) is not null and p.id is not null and (p.mask >> (array_position(rtt.slots(),x.key)-1)) & 1 = 1),true)
    and count(distinct x.value)=count(*) from jsonb_each_text(l) x left join rtt.pool p on p.id=x.value::int $$;

-- Which kinds of players (position masks) can still be seated on this roster, counting team-mates sliding over
create or replace function rtt.okmasks(r jsonb) returns int[] language plpgsql stable as $$
declare sets int[]:=array[0]; nxt int[]; pm int; s int; b int; out int[]:='{}'; m int;
begin
  for pm in select mask from rtt.pool where id=any(rtt.ids(r)) loop
    nxt:='{}';
    foreach s in array sets loop for b in 0..4 loop
      if (pm>>b)&1=1 and (s>>b)&1=0 and not ((s|(1<<b))=any(nxt)) then nxt:=nxt||(s|(1<<b)); end if; end loop; end loop;
    sets:=nxt;
  end loop;
  for m in 1..31 loop foreach s in array sets loop if m & ~s & 31 <> 0 then out:=out||m; exit; end if; end loop; end loop;
  return out;
end $$;
create or replace function rtt.solve(ids int[], done jsonb, prefer jsonb) returns jsonb language plpgsql stable as $$
declare pid int; home text; sl text; r jsonb; m int;
begin
  if coalesce(cardinality(ids),0)=0 then return done; end if;
  pid:=ids[1]; select mask into m from rtt.pool where id=pid;
  select key into home from jsonb_each_text(prefer) where value::int=pid;
  for sl in select x from unnest(rtt.slots()) with ordinality q(x,o) order by (x is distinct from home), o loop
    if not done ? sl and (m >> (array_position(rtt.slots(),sl)-1)) & 1 = 1 then
      r:=rtt.solve(ids[2:], done||jsonb_build_object(sl,pid), prefer); if r is not null then return r; end if;
    end if; end loop;
  return null;
end $$;
create or replace function rtt.seat(r jsonb, pid int) returns jsonb language plpgsql stable as $$
declare sl text; m int;
begin
  select mask into m from rtt.pool where id=pid;
  foreach sl in array rtt.slots() loop if not r ? sl and (m >> (array_position(rtt.slots(),sl)-1)) & 1 = 1 then return r||jsonb_build_object(sl,pid); end if; end loop;
  return rtt.solve(rtt.ids(r)||pid,'{}',r);
end $$;

-- Where a new man goes: a starting spot if he fits one, or the bench. If the bench man can fill the hole in the five, he moves up. Same as place() in js/engine.js
create or replace function rtt.place(p jsonb, pid int, bench boolean) returns jsonb language plpgsql stable as $$
declare ro jsonb:=coalesce(p->'roster','{}'); n int:=rtt.cnt(p->'roster'); l jsonb;
begin
  if n<5 then l:=rtt.seat(ro,pid); if l is not null then return jsonb_build_object('l',l,'six',p->'six'); end if; end if;
  if not bench then return null; end if; if p->>'six' is null then return jsonb_build_object('l',ro,'six',pid); end if;
  if n=4 then l:=rtt.seat(ro,(p->>'six')::int); if l is not null then return jsonb_build_object('l',l,'six',pid); end if; end if; return null;
end $$;
-- ---------- dynasty with friends ----------
-- The same rules and numbers as DynastyRoom in js/engine.js, with a friend behind every team. st.fd = { z: its own number, y: the season, n: how many there are, men: {id: {a: age, c: years left, m: pay in millions,
-- t: seasons with his team, d: rating change since he came, p: his ceiling, u: whose he is}}, hist: one line a season, pts: {who: points}, dead: {who: money for men he released}, gone and four: for Run it back, over }
create or replace function rtt.r1(v float) returns float language sql immutable as $$ select floor(v*10+0.5)/10 $$;
create or replace function rtt.market(o float) returns int language sql immutable as $$ select floor(greatest(3,least(55,3+49*power(greatest(0,(o-74)/22),1.7)))+0.5)::int $$;   -- what a man with this rating costs a season
create or replace function rtt.fd_terms(fd jsonb, pid int) returns jsonb language plpgsql stable as $$   -- his age and what he'd sign for, the same all year. Same as termsOf()
declare y int:=(fd->>'y')::int; k text:=(fd->>'z')||'.'||(fd->>'y')||'.'||pid; o float; a int; q float;
begin
  select ovr::float8 into o from rtt.pool where id=pid; a:=20+floor(15*power(rtt.mix(k||'a'),1.15::float8))::int; q:=rtt.mix(k||'c');
  return jsonb_build_object('a',a,'c',case when a>32 then 1+(q>0.5)::int when q<0.15 then 1 when q<0.45 then 2 when q<0.75 then 3 else 4 end,'p',rtt.r1(least(99,o+greatest(0,29-a)*0.62::float8*-ln(1-0.93::float8*rtt.mix(k||'p'))*1.05::float8)),
    'm',greatest(3,floor(rtt.market(o)*(case when y=1 then 0.6::float8 else 0.85::float8+0.3::float8*rtt.mix(k||'m') end)+0.5)::int),'t',0,'d',0);
end $$;
-- Scouts: 0 = nobody, 1 = local, 2 = pro, 3 = elite. fd.sc = {who: which one}, and somebody who isn't in it has a pro. Dynasties from before scouts have no fd.sc and pay nothing. Same as SCOUTS and eyesFee() in js/engine.js
create or replace function rtt.fd_sc(fd jsonb, u text) returns int language sql immutable as $$ select case when fd ? 'sc' then coalesce((fd->'sc'->>u)::int,2) end $$;
create or replace function rtt.fd_fee(k int) returns int language sql immutable as $$ select coalesce((array[0,2,5,10])[k+1],0) $$;
create or replace function rtt.fd_deal(fd jsonb, pid int, u text) returns jsonb language sql stable as $$   -- what he signs with this team for. The sleeper your elite scout found costs 40% less and stays for three years at least, because nobody else has heard of him
  select case when fd->'slpd'->>u=pid::text then t||jsonb_build_object('c',greatest(3,(t->>'c')::int),'m',greatest(3,floor((t->>'m')::int*0.6::float8+0.5)::int)) else t end from (select rtt.fd_terms(fd,pid) t) q $$;
create or replace function rtt.fd_budget(st jsonb, i int) returns int language sql stable as $$   -- the most he can offer one man and still fill the other spots
  select 165-coalesce((st->'fd'->'dead'->>(p->>'id'))::int,0)-rtt.fd_fee(rtt.fd_sc(st->'fd',p->>'id'))-(select coalesce(sum((st->'fd'->'men'->(value)->>'m')::int),0)::int from jsonb_each_text(p->'roster'))-3*greatest(0,4-rtt.cnt(p->'roster')) from (select st->'players'->i p) q $$;
create or replace function rtt.fd_asks(m jsonb, o float, n int) returns int language sql immutable as $$   -- what he wants a season to sign again for n years
  select greatest(3,floor(rtt.market(rtt.r1(o+(m->>'d')::float8))*(1-0.05::float8*least(3,(m->>'t')::int))*(1+(n-1)*(case when (m->>'a')::int<26 then 0.04::float8 when (m->>'a')::int>30 then -0.06::float8 else 0 end))+0.5)::int) $$;
create or replace function rtt.fd_books(st jsonb, i int, ch jsonb) returns jsonb language plpgsql stable as $$   -- next season's money with these choices. {pay, open, ok, ch: every choice, filled in and checked}
declare u text:=st->'players'->i->>'id'; x record; c text; pay int:=0; stay int:=0; o float; res jsonb:='{}'; ok boolean; s0 int:=rtt.fd_sc(st->'fd',u); s1 int;
begin
  if s0 is not null then s1:=case when ch->>'sc' in ('0','1','2','3') then (ch->>'sc')::int else s0 end; pay:=rtt.fd_fee(s1); if (st->'fd'->>'y')::int=1 and s1<>s0 then pay:=pay+floor(rtt.fd_fee(s0)/2.0+0.5)::int; end if; res:=jsonb_build_object('sc',s1); end if;   -- scouts from the first draft cost half if you let them go before they're paid
  for x in select key k,value m from jsonb_each(st->'fd'->'men') where value->>'u'=u and not st->'sum'->'out' @> to_jsonb(key::int) loop
    c:=ch->>x.k; if (x.m->>'c')::int>0 then c:=case when c='r' then 'r' else 'k' end; else c:=case when c in ('1','2','3','4') then c else '0' end; end if; select ovr into o from rtt.pool where id=x.k::int;
    if c='k' then stay:=stay+1; pay:=pay+(x.m->>'m')::int; elsif c='r' then pay:=pay+floor((x.m->>'m')::int/2.0+0.5)::int; elsif c<>'0' then stay:=stay+1; pay:=pay+rtt.fd_asks(x.m,o,c::int); end if; res:=res||jsonb_build_object(x.k,c); end loop;
  ok:=pay+3*(5-stay)<=165; return jsonb_build_object('pay',pay,'open',5-stay,'ok',ok,'ch',res);
end $$;
create or replace function rtt.fd_auto(st jsonb, i int) returns jsonb language plpgsql stable as $$   -- somebody isn't here: his good players stay, as long as the money lasts
declare u text:=st->'players'->i->>'id'; ch jsonb:='{}'; b jsonb; t jsonb; x record;
begin
  if st->'sum'->'ok' ? u then return st; end if; b:=rtt.fd_books(st,i,ch); if not (b->>'ok')::boolean and st->'fd' ? 'sc' then ch:='{"sc":"0"}'; b:=rtt.fd_books(st,i,ch); end if;
  for x in select key k from jsonb_each(st->'fd'->'men') where value->>'u'=u and (value->>'c')::int>0 order by (value->>'m')::int desc loop exit when (b->>'ok')::boolean; ch:=ch||jsonb_build_object(x.k,'r'); b:=rtt.fd_books(st,i,ch); end loop;
  for x in select e.key k from jsonb_each(st->'fd'->'men') e join rtt.pool o on o.id=e.key::int where e.value->>'u'=u and (e.value->>'c')::int<=0 and o.ovr+(e.value->>'d')::numeric>=82 order by o.ovr+(e.value->>'d')::numeric desc loop
    t:=rtt.fd_books(st,i,ch||jsonb_build_object(x.k,'2')); if (t->>'ok')::boolean then ch:=ch||jsonb_build_object(x.k,'2'); b:=t; end if; end loop;
  return jsonb_set(st,array['sum','ok',u],b);
end $$;
create or replace function rtt.fd_over(st jsonb) returns jsonb language plpgsql volatile as $$   -- a season is over: points for everybody. 100 for the title, 45 for the final, 25 for the semifinals, 10 for the first round, and 1 for every 10 wins
declare fd jsonb:=st->'fd'; r jsonb; pts jsonb:=coalesce(st->'fd'->'pts','{}'); w text;
begin
  for r in select * from jsonb_array_elements(st->'results'->'rows') loop pts:=pts||jsonb_build_object(r->>'id',coalesce((pts->>(r->>'id'))::int,0)+(array[0,10,25,45,100])[(r->>'r')::int+1]+(r->>'w')::int/10); end loop;
  fd:=fd||jsonb_build_object('pts',pts,'hist',coalesce(fd->'hist','[]')||jsonb_build_array((select jsonb_object_agg(x->>'id',jsonb_build_array(x->'w',x->'r')) from jsonb_array_elements(st->'results'->'rows') x)));
  if (fd->>'y')::int>=(fd->>'n')::int then
    select p->>'id' into w from jsonb_array_elements(st->'players') p order by coalesce((pts->>(p->>'id'))::int,0) desc,(select count(*) from jsonb_array_elements(fd->'hist') h where (h->(p->>'id')->>1)::int=4) desc,(select coalesce(sum((h->(p->>'id')->>0)::int),0) from jsonb_array_elements(fd->'hist') h) desc limit 1;
    fd:=fd||jsonb_build_object('over',coalesce(w,'')); end if;
  return jsonb_set(st,'{fd}',fd);
end $$;
create or replace function rtt.fd_summer(st jsonb) returns jsonb language plpgsql volatile as $$   -- everybody gets a year older
declare fd jsonb:=st->'fd'; men jsonb:='{}'; was jsonb:='{}'; outs jsonb:='[]'; p jsonb; pid int; m jsonb; o float; old float; v float; a int; c float; b float;
begin
  for p in select * from jsonb_array_elements(st->'players') loop foreach pid in array rtt.ids(p->'roster') loop
    m:=coalesce(fd->'men'->(pid::text),rtt.fd_terms(fd,pid)); select ovr into o from rtt.pool where id=pid; old:=rtt.r1(o+(m->>'d')::float8); a:=(m->>'a')::int; c:=(m->>'p')::float8; b:=(random()+random()+random()-1.5)*2;
    v:=rtt.r1(greatest(62,least(c,case when a<29 then old+(c-old)*(case when a<23 then 0.3 when a<26 then 0.34 else 0.42 end)+0.9*b when a<=31 then old-0.6+1.5*b when a<=34 then old-2+1.8*b else old-3.5+2*b end)));
    was:=was||jsonb_build_object(pid::text,rtt.r1(v-old)); men:=men||jsonb_build_object(pid::text,m||jsonb_build_object('a',a+1,'t',(m->>'t')::int+1,'c',(m->>'c')::int-1,'d',rtt.r1(v-o),'u',p->>'id')); if a+1>38 or a+1>34 and random()<0.22 then outs:=outs||to_jsonb(pid); end if; end loop; end loop;
  return st||jsonb_build_object('phase','summer','deadline',null,'fd',fd||jsonb_build_object('men',men,'dead','{}'::jsonb),'sum',jsonb_build_object('was',was,'out',outs,'co','{}'::jsonb,'as','{}'::jsonb,'mv','{}'::jsonb,'ok','{}'::jsonb));
end $$;
create or replace function rtt.fd_next(st jsonb) returns jsonb language plpgsql volatile as $$   -- everybody's ready: sign the deals and go looking for new players
declare fd jsonb:=st->'fd'; u jsonb:=st->'sum'; men jsonb:='{}'; dead jsonb:='{}'; gone jsonb:='{}'; four jsonb:='{}'; dy jsonb; p jsonb; q jsonb; k text; ch jsonb; c text; m jsonb; o float; i int; ro jsonb; g jsonb; d int; lo int:=5; r jsonb:=st->'settings'->'respins'; gw jsonb:=coalesce(st->'results'->'gw','[]'); sc jsonb:='{}'; slp jsonb:='{}'; s0 int;
begin
  for i in 0..jsonb_array_length(st->'players')-1 loop p:=st->'players'->i; ch:=u->'ok'->(p->>'id')->'ch'; ro:='{}'; g:='[]'; d:=0; s0:=rtt.fd_sc(fd,p->>'id');
    if s0 is not null then sc:=sc||jsonb_build_object(p->>'id',coalesce((ch->>'sc')::int,s0)); if (fd->>'y')::int=1 and coalesce((ch->>'sc')::int,s0)<>s0 then d:=floor(rtt.fd_fee(s0)/2.0+0.5)::int; end if; end if;
    for k in select key from jsonb_each(fd->'men') where value->>'u'=p->>'id' loop
      if u->'out' @> to_jsonb(k::int) then continue; end if; m:=fd->'men'->k; c:=coalesce(ch->>k,'0'); select ovr into o from rtt.pool where id=k::int;
      if c in ('0','r') then if c='r' then d:=d+floor((m->>'m')::int/2.0+0.5)::int; end if; g:=g||jsonb_build_array(jsonb_build_object('id',k::int,'a',m->'a','d',m->'d','m',case when c='r' then (m->>'m')::int else rtt.fd_asks(m,o,1) end)||case when c='r' then '{"r":1}'::jsonb else '{}'::jsonb end); continue; end if;
      if c<>'k' then m:=m||jsonb_build_object('m',rtt.fd_asks(m,o,c::int),'c',c::int); end if; men:=men||jsonb_build_object(k,m); ro:=ro||(select jsonb_object_agg(e.key,e.value) from jsonb_each(p->'roster') e where e.value=to_jsonb(k::int)); end loop;
    if d>0 then dead:=dead||jsonb_build_object(p->>'id',d); end if; gone:=gone||jsonb_build_object(p->>'id',g); four:=four||jsonb_build_object(p->>'id',coalesce(u->'co'->(p->>'id')->'c','[]')); lo:=least(lo,rtt.cnt(ro));
    st:=jsonb_set(st,array['players',i::text],(p-'r0'-'fm'-'hot'-'mo'-'six0'-'oop')||jsonb_build_object('roster',ro,'six',null,'picks','[]'::jsonb,'spin',null,'rt',r,'re',r,'steal',false,'xr',case when gw ? (p->>'id') and (r#>>'{}')::int>=0 then 1 else 0 end)); end loop;
  dy:=coalesce((select jsonb_object_agg(key,value->'d') from jsonb_each(men) where (value->>'d')::numeric<>0),'{}');   -- one list for everybody, so a man keeps his rating if he's traded to a friend
  for i in 0..jsonb_array_length(st->'players')-1 loop st:=rtt.setp(st,i,'dy',dy); end loop;
  st:=(st-'results'-'po'-'tr'-'th'-'ms'-'au'-'sum')||jsonb_build_object('game',(st->>'game')::int+1,'bans','[]'::jsonb,'log','[]'::jsonb,'fd',fd||jsonb_build_object('y',(fd->>'y')::int+1,'men',men,'dead',dead,'gone',gone,'four',four)||case when fd ? 'sc' then jsonb_build_object('sc',sc,'slpd','{}'::jsonb) else '{}'::jsonb end); st:=st||jsonb_build_object('riv',rtt.rivals(st));
  if fd ? 'sc' then for i in 0..jsonb_array_length(st->'players')-1 loop k:=st->'players'->i->>'id'; if (sc->>k)::int=3 and rtt.cnt(st->'players'->i->'roster')<5 then slp:=slp||jsonb_build_object(k,rtt.fd_sleeper(st,i)); end if; end loop; st:=jsonb_set(st,'{fd,slp}',slp); end if;
  return case when lo=5 then rtt.finish(st) else rtt.new_round(st,lo+1) end;
end $$;
create or replace function rtt.anybody(st jsonb, i int) returns boolean language sql stable as $$   -- can this player take anybody at all, because the bench is free?
  select rtt.bench_on(st->'settings') and (p->>'six' is null or rtt.cnt(p->'roster')=4 and rtt.seat(p->'roster',(p->>'six')::int) is not null) from (select st->'players'->i p) q $$;
create or replace function rtt.taken(st jsonb, uid text) returns int[] language sql stable as $$
  select array(select value::int from jsonb_array_elements_text(st->'bans')) ||
    array(select o.person from jsonb_array_elements(st->'players') pl, jsonb_each_text(coalesce(pl->'roster','{}')||case when pl->>'six' is null then '{}'::jsonb else jsonb_build_object('six',pl->'six') end) r join rtt.pool o on o.id=r.value::int
      where not (st->'settings'->>'dupes')::boolean or pl->>'id'=uid) $$;
create or replace function rtt.fd_sleeper(st jsonb, i int) returns int language plpgsql volatile as $$   -- the man an elite scout found this summer: young, good already, going to be a star, and he fits the system. Same as findSleeper()
declare who int; p jsonb:=st->'players'->i; ok int[]:=rtt.okmasks(st->'players'->i->'roster'); tk int[]:=rtt.taken(st,st->'players'->i->>'id'); most float8:=rtt.fd_budget(st,i)/0.6; sy int:=coalesce((st->'players'->i->>'sys')::int,0); k text:=(st->'fd'->>'z')||'.'||(st->'fd'->>'y')||'.';
begin
  with o as (select x.id from rtt.pool x where x.mode='nba' and x.ovr>=86 and x.ovr<93 and substr(x.fit,sy+1,1)::int>6 and x.mask=any(ok) and x.person<>all(tk) order by random() limit 400), y as materialized (select id from o where 20+floor(15*power(rtt.mix(k||id||'a'),1.15::float8))<26),   -- his age first, because the rest of his terms takes longer
  t as materialized (select y.id,rtt.fd_terms(st->'fd',y.id) t from y), g as (select id from t where (t->>'a')::int<25 and (t->>'p')::float8>=94 and (t->>'m')::int<=most) select id into who from g order by random() limit 1; return who;
end $$;
create or replace function rtt.open(st jsonb, i int) returns int[] language sql stable as $$
  select array(select o.id from rtt.pool o, (select st->'players'->i pl) q where o.mode=st->'settings'->>'mode' and o.team=q.pl->'spin'->>'t' and o.era=q.pl->'spin'->>'e'
    and (rtt.anybody(st,i) or o.mask=any(rtt.okmasks(q.pl->'roster'))) and o.person<>all(rtt.taken(st,q.pl->>'id')) and (not coalesce((st->'fd'->>'y')::int,0)>1 or (rtt.fd_deal(st->'fd',o.id,q.pl->>'id')->>'m')::int<=rtt.fd_budget(st,i))) $$;
-- Random team+era that still has someone this player can use. kind: both | team (keep the era) | era (keep the team)
create or replace function rtt.roll(st jsonb, i int, kind text) returns jsonb language plpgsql volatile as $$
declare p jsonb:=st->'players'->i; ok int[]:=rtt.okmasks(p->'roster'); bn boolean:=rtt.anybody(st,i); tk int[]:=rtt.taken(st,p->>'id'); er text[]; t text:=p->'spin'->>'t'; e text:=p->'spin'->>'e'; o record; full_n int;
begin
  er:=array(select jsonb_array_elements_text(st->'settings'->'eras'));
  select team,era into o from (select distinct team,era from rtt.pool where mode=st->'settings'->>'mode' and (cardinality(er)=0 or era=any(er)) and (bn or mask=any(ok)) and person<>all(tk)
    and case kind when 'team' then era=e and team<>t when 'era' then team=t and era<>e else (t is null or team<>t or era<>e) end) z order by random() limit 1;
  if not found then return null; end if;
  return rtt.setp(st,i,'spin',jsonb_build_object('t',o.team,'e',o.era,'n',coalesce((p->'spin'->>'n')::int,0)+1,'k',kind));
end $$;

-- Playstyle bonuses and penalties. Same list as STYLES in js/engine.js
create or replace function rtt.style(ids int[], m text, sys int default null) returns numeric language sql stable as $$
  with t as (select o.* from unnest(ids) i join rtt.pool o on o.id=i), c as (select m='col' as col),
  a as (select bool_or(ast>=case when col then 5 else 7 end) fg, bool_or(reb>=case when col then 8 else 10 end) gc, bool_or(blk>=case when col then 1.8 else 2 end) rp, bool_or(stl>=1.8) bh,
    count(*) filter (where shoot) sh, count(*) filter (where ht>=83) tall, bool_or(mask & 16 <> 0 and ast>=case when col then 4 else 6 end) pb,
    m<>'star' and count(distinct team||era)<count(*) ot, sum(ht)<=5*min(case when col then 77 else 78 end) small, bool_or(ast>=case when col then 3.5 else 5 end) passes,
    count(*) filter (where pts>=case when col then 20 else 25 end) hogs from t, c)
  select (case when fg then 1.5 else 0 end)+(case when gc then 1.5 else 0 end)+(case when rp then 1.5 else 0 end)+(case when bh then 1 else 0 end)+(case when sh>=4 then 1.5 when sh=1 and not coalesce(sys in (3,4,5,6),false) then -1.5 when sh=0 then -3 else 0 end)
    +(case when tall>=2 then 1 else 0 end)+(case when pb then 1 else 0 end)+(case when ot then 1 else 0 end)+(case when small then case when sh>=4 then 1 when coalesce(sys in (0,1,2,4,6),false) then 0 else -2 end else 0 end)
    +(case when passes or sys=5 then 0 else -2 end)+(case hogs when 4 then case when sys=7 then 0 else -2 end when 5 then -4 else 0 end) from a $$;
create or replace function rtt.strength(ids int[], m text, sys int default null) returns numeric language sql stable as $$
  select (select sum(ovr) from unnest(ids) i join rtt.pool on id=i)/5+rtt.style(ids,m,sys) $$;
-- What each system asks for, how many of the three this lineup hits. Same list as SYSTEMS in js/engine.js
create or replace function rtt.asks(ro jsonb, sys int, m text) returns int language sql stable as $$
  with t as (select x.key k,o.* from jsonb_each_text(ro) x join rtt.pool o on o.id=x.value::int),
  a as (select m='col' c, count(*) filter (where shoot) sh, count(*) filter (where shoot and k in ('PF','C')) bsh, max(ast) ta, max(ast) filter (where k in ('PG','SG')) ga, max(ast) filter (where k in ('PF','C')) ba, sum(ast) ast, sum(pts) pts, max(pts) tp,
    max(pts) filter (where k in ('SG','SF')) wp, sum(pts) filter (where k in ('PF','C')) bp, sum(reb) filter (where k in ('PF','C')) br, sum(reb) reb, sum(stl) stl, sum(blk) blk, round(avg(ht),1) ht,
    count(*) filter (where ast>=case when m='col' then 2.5 else 4 end) p4, count(*) filter (where stl>=1.5 or blk>=1.5) df, count(*) filter (where stl>=1.5) th from t)
  select case sys
    when 0 then (sh>=3)::int+(ta>=case when c then 5.5 else 8 end)::int+(pts>=case when c then 90 else 115 end)::int
    when 1 then (sh>=4)::int+(bsh>=1)::int+(ast>=case when c then 16 else 25 end)::int
    when 2 then (ast>=case when c then 17 else 28 end)::int+(p4>=4)::int+(sh>=3)::int
    when 3 then (wp>=case when c then 19 else 25 end)::int+(ba>=case when c then 2.4 else 4 end)::int+(ht>=case when c then 78 else 79 end)::int
    when 4 then (bp>=case when c then 36 else 46 end)::int+(br>=case when c then 18 else 22 end)::int+(ga>=case when c then 4.5 else 7 end)::int
    when 5 then (reb>=case when c then 33 else 40 end)::int+(stl+blk>=case when c then 12 else 12.5 end)::int+(df>=3)::int
    when 6 then (stl>=7.5)::int+(th>=3)::int+(pts>=case when c then 90 else 115 end)::int
    when 7 then (tp>=case when c then 22 else 29 end)::int+(sh>=3)::int+(ta>=case when c then 5.5 else 8 end)::int end from a $$;
-- Coach and system fit. Same numbers as planNotes() in js/engine.js. A coach rated 62 is neutral, and so is an average fit of 7.2
create or replace function rtt.plan(ids int[], p jsonb) returns numeric language sql stable as $$
  select case when p->>'sys' is null then 0 else coalesce((select round(greatest(-5,least(4,(rate[(p->>'sys')::int+1]-62)/8.5)),1) from rtt.coaches where id=(p->>'coach')::int),0)
    + (select k*1-(3-k)*1.5 from (select rtt.asks(p->'roster',(p->>'sys')::int,(select mode from rtt.pool where id=ids[1])) k) q)
    + (select round(greatest(-5,least(4,(avg(substr(fit,(p->>'sys')::int+1,1)::int)-7.2)*1.6)),1) from rtt.pool where id=any(ids)) end $$;
create or replace function rtt.shift(x jsonb) returns numeric language sql immutable as $$
  select case when not coalesce((x->>'coach')::boolean,false) then 0 when (x->>'tank')::boolean then -10 else case x->>'mode' when 'star' then 4.5 when 'col' then 3 else 4 end+case when rtt.bench_on(x) then 1 else 0 end end $$;
create or replace function rtt.winp(s0 numeric, m text, sh numeric default 0) returns float language sql immutable as $$
  select 1/(1+exp(-(0.1*(s-83.5)+case when sh>0 then 0.03 else 0.072 end*greatest(0,s-92)^2-0.009*greatest(0,78-s)^2))) from (select (s0-sh-case m when 'star' then 4 when 'col' then 1.5 else 0.5 end)::float s) q $$;

create or replace function rtt.deadline(st jsonb, extra int) returns jsonb language sql volatile as $$
  select case when (st->'settings'->>'timer')::int>0 then to_jsonb(rtt.ms()+(st->'settings'->>'timer')::int*1000+extra) else 'null'::jsonb end $$;
create or replace function rtt.new_round(st jsonb, n int) returns jsonb language plpgsql volatile as $$
declare i int;
begin
  st:=st||jsonb_build_object('phase','draft','round',n,'deadline',rtt.deadline(st,case when n=1 then 1500 else 800 end));
  for i in 0..jsonb_array_length(st->'players')-1 loop st:=rtt.setp(st,i,'spin',null); end loop;
  return st;
end $$;

create or replace function rtt.award(u uuid, b text) returns void language sql as $$ insert into public.badges(user_id,badge) values(u,b) on conflict do nothing $$;
create or replace function rtt.beaten(st jsonb) returns jsonb language plpgsql stable as $$   -- who lost the final, and the score
declare lg jsonb:=st->'results'->'lg'; f jsonb:=lg->'po'->6; n int:=jsonb_array_length(lg->'pl'); l int; t jsonb;
begin
  l:=case when right(f->>'g',1)='1' then (f->>'b')::int else (f->>'a')::int end; t:=case when l<n then lg->'pl'->l else lg->'ai'->(l-n) end;
  return jsonb_build_object('n',coalesce(nullif(t->>'tn',''),t->>'name'),'t',t->'t','e',t->'e','g',length(f->>'g'));
end $$;
-- Pays out Buckets, up to a limit a day for each kind of game. Returns what was really paid. The amounts match PAY in js/engine.js
create or replace function rtt.pay(u uuid, src text, n int, cap int) returns int language plpgsql volatile as $$
declare old int; d date:=(now() at time zone 'utc')::date; k int;
begin
  if n<=0 then return 0; end if; insert into rtt.earned(user_id,day,src,n) values(u,d,src,0) on conflict do nothing; select e.n into old from rtt.earned e where e.user_id=u and e.day=d and e.src=pay.src for update;
  k:=least(n,greatest(0,cap-old)); if k>0 then update rtt.earned e set n=e.n+k where e.user_id=u and e.day=d and e.src=pay.src; update public.profiles set coins=coins+k where id=u; end if; return k;
end $$;
-- How two people have done against each other: aw and bw = how often each finished ahead, h = who holds the belt (whoever was ahead last time), n = how many in a row
create or replace function rtt.rival(a uuid, b uuid) returns jsonb language sql stable as $$
  with g as (select x.place<y.place aw,row_number() over (order by x.at desc,x.gid) n from public.results x join public.results y on y.gid=x.gid and y.user_id=b where x.user_id=a and x.place<>y.place), l as (select aw from g where n=1)
  select case when count(*)>0 then jsonb_build_object('a',a,'b',b,'aw',count(*) filter (where aw),'bw',count(*) filter (where not aw),'h',case when (select aw from l) then a else b end,'n',coalesce(min(n) filter (where aw<>(select aw from l)),count(*)+1)-1) end from g $$;
create or replace function rtt.rivals(st jsonb) returns jsonb language sql stable as $$   -- every pair in the room that has history. Guests don't have any
  with u as (select (p->>'id')::uuid id,o from jsonb_array_elements(coalesce(st->'results'->'lg'->'pl',st->'players')) with ordinality z(p,o) join public.profiles f on f.id=(p->>'id')::uuid and not f.guest)
  select coalesce(jsonb_agg(r),'[]') from (select rtt.rival(x.id,y.id) r from u x join u y on x.o<y.o) q where r is not null $$;
create or replace function rtt.record(st jsonb) returns jsonb language plpgsql as $$
declare g uuid:=gen_random_uuid(); r jsonb; p jsonb; u uuid; pl int; n int:=jsonb_array_length(coalesce(st->'results'->'lg'->'pl',st->'players')); tank boolean:=(st->'settings'->>'tank')::boolean; m text:=st->'settings'->>'mode'; w int; ids int[]; champ boolean; tied boolean; bk jsonb:='{}'; pay int; cp boolean:=coalesce(st->'results'->'lg' ? 'cup',false);
begin
  if n<2 then return bk; end if;
  for r in select * from jsonb_array_elements(st->'results'->'rows') loop
    u:=(r->>'id')::uuid; p:=null; if st->'results' ? 'lg' then select x into p from jsonb_array_elements(st->'results'->'lg'->'pl') x where x->>'id'=r->>'id'; end if;   -- they still count if they left during the playoffs
    p:=coalesce(p,'{}'::jsonb)||coalesce(st->'players'->rtt.idx(st,r->>'id'),'{}'::jsonb); if not p ? 'roster' then continue; end if;
    if not exists(select 1 from public.profiles where id=u and not guest) then continue; end if;
    select o into pl from jsonb_array_elements_text(st->'results'->'order') with ordinality x(v,o) where v=r->>'id';
    if st->'results' ? 'duo' then select o into pl from jsonb_array_elements(st->'results'->'duo') with ordinality x(d,o) where d->'ids' ? (r->>'id'); end if;   -- teammates finish in the same place
    w:=(r->>'w')::int; ids:=rtt.ids(p->'roster'); champ:=pl=1;
    pay:=case when st->'results' ? 'lg' then case when cp then case (r->>'r')::int when 4 then 60 when 3 then 20 else 0 end else case when (r->>'r')::int=4 then 100 else 0 end+case when (r->>'r')::int>0 then 30 else 0 end end+10*coalesce((st->'results'->'gp'->(r->>'id')->>'n')::int,0)+case when coalesce(st->'results'->'gw' ? (r->>'id'),false) then 25 else 0 end+case when coalesce(st->'results'->'lg'->'th'->>'w'=r->>'id',false) then 25 else 0 end+case when champ and st->'results' ? 'duo' then 50 else 0 end when champ then 50 else 0 end;
    if pay>0 then bk:=bk||jsonb_build_object(r->>'id',rtt.pay(u,'online',pay,600)); end if;
    insert into public.results(gid,user_id,mode,tank,w,place,n,ids,cup,info) values(g,u,m,tank,w,pl,n,ids,cp,case when (r->>'r')::int=4 then jsonb_build_object('roster',p->'roster','sys',p->'sys','coach',p->'coach','team',coalesce(p->>'tn',''),'tc',p->'tc','beat',rtt.beaten(st))||case when cp then jsonb_build_object('cup',1,'l',r->'l') else '{}'::jsonb end end);
    if (r->>'r')::int=4 and not cp then perform rtt.award(u,'ring'); elsif (r->>'r')::int=4 and n>3 then perform rtt.award(u,'knockout'); end if;
    if w=82 and not tank then perform rtt.award(u,'perfect'); end if;
    if w>=70 and not tank then perform rtt.award(u,'seventy'); end if;
    if w=0 and tank then perform rtt.award(u,'winless'); end if;
    if champ then
      perform rtt.award(u,'first_win');
      if tank then perform rtt.award(u,'tank'); end if;
      if n=8 then perform rtt.award(u,'full_house'); end if;
      if m='nba' and not tank and not exists(select 1 from rtt.pool where id=any(ids) and star) then perform rtt.award(u,'no_stars'); end if;
      if m<>'col' and not exists(select 1 from rtt.pool where id=any(ids) and era>='1990') then perform rtt.award(u,'old_school'); end if;
      if exists(select 1 from jsonb_array_elements(p->'picks') k where (k->>'stolen')::boolean) then perform rtt.award(u,'thief'); end if;
      if jsonb_array_length(st->'results'->'ties')>0 then perform rtt.award(u,'photo'); end if;
      if not tank and exists(select 1 from rtt.coaches where id=(p->>'coach')::int and rate[(p->>'sys')::int+1]<50) then perform rtt.award(u,'misfit'); end if;
      if (select count(*) from public.results where user_id=u and place=1)>=10 then perform rtt.award(u,'ten_wins'); end if;
    end if;
  end loop; return bk;
end $$;

-- What a sixth man is worth: he plays behind the weakest starter at a position he can play. Same as benchOf() in js/engine.js
create or replace function rtt.bench(p jsonb, m text) returns numeric language plpgsql stable as $$
declare s rtt.pool; lo numeric; f numeric[]:=case when m='col' then array[5,8,1.8,1.8] else array[7,10,2,1.8] end; t record;
begin
  if p->>'six' is null then return 0; end if; select * into s from rtt.pool where id=(p->>'six')::int;
  select min(o.ovr) filter (where (s.mask>>(array_position(rtt.slots(),r.key)-1))&1=1) lo,max(o.ast) ast,max(o.reb) reb,max(o.blk) blk,max(o.stl) stl,count(*) filter (where o.shoot) sh into t from jsonb_each_text(p->'roster') r join rtt.pool o on o.id=r.value::int;
  if t.lo is null then return 0; end if;
  return round(greatest(0,least(2,1+(s.ovr-t.lo)*0.1)),1)+case when s.ast>=f[1] and t.ast<f[1] or s.reb>=f[2] and t.reb<f[2] or s.blk>=f[3] and t.blk<f[3] or s.stl>=f[4] and t.stl<f[4] or s.shoot and t.sh<2 then 0.5 else 0 end;
end $$;
create or replace function rtt.rate(p jsonb, m text) returns numeric language sql stable as $$
  select rtt.strength(rtt.ids(p->'roster'),m,(p->>'sys')::int)+rtt.plan(rtt.ids(p->'roster'),p)+coalesce((p->>'real')::numeric,0)
    +coalesce((select sum(value::numeric) from jsonb_each_text(case when jsonb_typeof(p->'fm')='object' then p->'fm' end) where key::int=any(rtt.ids(p->'roster'))),0)+case when (p->>'hot')::int=any(rtt.ids(p->'roster')) then 1.5 else 0 end-case when p->>'oop' is null then 0 else 1.5 end+coalesce((p->'mo'->>'v')::numeric,0)+rtt.bench(p,m)
    +coalesce((select floor(sum(value::numeric)/5*10+0.5)/10 from jsonb_each_text(case when jsonb_typeof(p->'dy')='object' then p->'dy' end) where key::int=any(rtt.ids(p->'roster'))),0) $$;   -- dy = how much every man has changed since he came into a dynasty, fm = how the players you traded for turned out, hot = he won the three-point contest, mo = the season moment, oop = the sixth man had to play out of position
-- Matchups: every system beats two others and loses to two. The edge grows with how many of its own three demands a team hits. Same list as BEATS in js/engine.js
create or replace function rtt.beats(a int, b int) returns boolean language sql immutable as $$ select (a*10+b) in (3,6,14,15,26,27,32,35,40,42,50,57,61,64,71,73) $$;
create or replace function rtt.edge(sa int, ha int, sb int, hb int) returns float language sql immutable as $$
  select case when sa is null or sb is null then 0 when rtt.beats(sa,sb) then 0.3228*ha/3 when rtt.beats(sb,sa) then -0.3228*hb/3 else 0 end $$;
create or replace function rtt.hits(p jsonb, m text) returns int language sql stable as $$ select case when p->>'sys' is null then 0 else rtt.asks(p->'roster',(p->>'sys')::int,m) end $$;
-- Styles: a team that lives at the rim struggles against shot blockers, and a team that lives on threes struggles against ball hawks. look = [rim, threes, blocks, steals].
-- A team is measured against the average of its own league (lg.av). Same numbers as look(), leans() and clash() in js/engine.js
create or replace function rtt.look(ro jsonb) returns float[] language plpgsql stable as $$
declare l float[]; ids int[]:=array[(ro->>'PG')::int,(ro->>'SG')::int,(ro->>'SF')::int,(ro->>'PF')::int,(ro->>'C')::int];
begin select array[sum(o.pts*o.rim)/coalesce(nullif(sum(o.pts),0),1),sum(o.pts*o.deep)/coalesce(nullif(sum(o.pts),0),1),sum(o.blk),sum(o.stl)]::float[] into l from rtt.pool o where o.id=any(ids); return l; end $$;
create or replace function rtt.leans(ro jsonb, m text, av jsonb) returns float[] language plpgsql stable as $$   -- how far from the average, -2 to 2
declare l float[]:=rtt.look(ro); md float[]:=case m when 'star' then '{9.6,5.1,6.2,8.3}' when 'col' then '{9,7.7,4.8,7.2}' else '{8.8,5.5,4.95,7.3}' end; sp float[]:=case m when 'star' then '{2,3.3,1.7,1.2}' when 'col' then '{1.5,2.4,1.6,1.2}' else '{1.8,3,1.3,1.1}' end;
begin for k in 1..4 loop l[k]:=greatest(-2,least(2,(l[k]-coalesce((av->>(k-1))::float,md[k]))/sp[k])); end loop; return l; end $$;
create or replace function rtt.clash(x float[], y float[]) returns float language sql immutable as $$ select greatest(-0.25,least(0.25,0.06*(y[1]*x[3]+y[2]*x[4]-x[1]*y[3]-x[2]*y[4]))) $$;
create or replace function rtt.look_avg(teams jsonb) returns jsonb language sql stable as $$
  select jsonb_agg(v order by k) from (select k,round(avg(l[k])::numeric,2) v from (select rtt.look(t->'roster') l from jsonb_array_elements(teams) t) q, generate_series(1,4) k group by k) z $$;
-- AI teams run whatever suits their five and their coach best, and stick with what they're known for (k) when it's close
create or replace function rtt.best_sys(ro jsonb, co int, m text, k int) returns int language sql stable as $$
  select s from generate_series(0,7) s order by rtt.rate(jsonb_build_object('roster',ro,'sys',s,'coach',co),m)+case when s=k then 1.5 else 0 end desc, s limit 1 $$;
-- ...and they're as good as that team really was. A great team loses a third of that for each star who got drafted away
create or replace function rtt.real_for(r numeric, m text, t text, e text, ro jsonb, taken int[]) returns numeric language sql stable as $$
  select case when r<=0 then r else round(r*greatest(0,3-(select count(*) from rtt.pool where mode=m and team=t and era=e and person=any(taken) and ovr>=(select min(ovr) from rtt.pool where id=any(rtt.ids(ro)))))/3,1) end $$;

-- ---------- league: 16 teams, 82 games, top 8 in best-of-7 playoffs. Same rules as playLeague() in js/engine.js ----------
create or replace function rtt.squad(m text, t text, e text, taken int[]) returns jsonb language plpgsql stable as $$
declare ro jsonb:='{}'; n jsonb; i int;
begin
  for i in select id from rtt.pool where mode=m and team=t and era=e and person<>all(taken) order by ovr desc,id loop
    n:=rtt.seat(ro,i); if n is not null then ro:=n; if rtt.cnt(ro)=5 then return ro; end if; end if; end loop;
  return null;
end $$;
create or replace function rtt.bench_man(m text, t text, e text, taken int[], ro jsonb) returns int language sql stable as $$   -- the best man left in a squad
  select id from rtt.pool where mode=m and team=t and era=e and person<>all(taken) and person<>all(array(select person from rtt.pool where id=any(rtt.ids(ro)))) order by ovr desc,id limit 1 $$;
create or replace function rtt.series(p float, luck text, need int default 4) returns text language plpgsql volatile as $$
declare g text:=''; a int:=0; b int:=0; x float:=abs(p-0.5); k int;
begin
  if luck='none' then k:=case when need<2 then 0 when need<4 then (x<=0.2)::int when x>0.4 then 0 when x>0.25 then 1 when x>0.1 then 2 else 3 end; return repeat(case when p>=0.5 then '0' else '1' end,k)||repeat(case when p>=0.5 then '1' else '0' end,need); end if;
  if luck='low' then p:=1/(1+power((1-p)/p,1.5)); end if;
  while a<need and b<need loop if random()<p then a:=a+1; g:=g||'1'; else b:=b+1; g:=g||'0'; end if; end loop; return g;
end $$;
create or replace function rtt.day_pair(d int, k int) returns int[] language sql immutable as $$ select case when k=0 then array[d%15,15] else array[(d%15+k)%15,(d%15-k+15)%15] end $$;
-- Games from day d0 up to d1 for all 16 teams, two hex digits a day. Same as playDays() in js/engine.js
create or replace function rtt.play_days(st jsonb, d0 int, d1 int) returns text language plpgsql volatile as $$
declare x jsonb:=st->'settings'; m text:=x->>'mode'; luck text:=coalesce(x->>'luck','real'); sh numeric:=rtt.shift(x); lg jsonb:=st->'results'->'lg'; t jsonb; e float[]:='{}'; pr float; sy int[]:='{}'; ht int[]:='{}'; ln float[]:='{}'; sty boolean:=coalesce((lg->>'mx')::int,0)>1; i int:=0;
  lft int[]:=array_fill(0,array[256]); tot int[]:=array_fill(0,array[256]); d int; k int; a int; b int; lo int; hi int; q int; z int; g int; byte int; days text:=''; won boolean;
begin
  for t in select * from jsonb_array_elements((lg->'pl')||(lg->'ai')) loop pr:=rtt.winp((lg->'s'->>i)::numeric,m,sh); e:=e||ln(pr/(1-pr)); sy:=sy||(t->>'sys')::int; ht:=ht||rtt.hits(t,m); if sty then ln:=ln||rtt.leans(t->'roster',m,lg->'av'); end if; i:=i+1; end loop;
  for d in d0..d1-1 loop for k in 0..7 loop a:=case when k=0 then d%15 else (d%15+k)%15 end; b:=case when k=0 then 15 else (d%15-k+15)%15 end; q:=least(a,b)*16+greatest(a,b)+1; tot[q]:=tot[q]+1; end loop; end loop;
  for lo in 0..14 loop for hi in lo+1..15 loop
    q:=lo*16+hi+1; g:=tot[q]; continue when g=0; pr:=1/(1+exp(e[hi+1]-e[lo+1]-rtt.edge(sy[lo+1],ht[lo+1],sy[hi+1],ht[hi+1])-case when sty then rtt.clash(ln[lo*4+1:lo*4+4],ln[hi*4+1:hi*4+4]) else 0 end)); z:=0; for i in 1..g loop if random()<pr then z:=z+1; end if; end loop;
    if luck='none' then z:=round((g*pr)::numeric); elsif luck='low' then z:=round((g*pr+(z-g*pr)/2)::numeric); end if; lft[q]:=z; end loop; end loop;
  for d in d0..d1-1 loop byte:=0; for k in 0..7 loop
    a:=case when k=0 then d%15 else (d%15+k)%15 end; b:=case when k=0 then 15 else (d%15-k+15)%15 end; q:=least(a,b)*16+greatest(a,b)+1;
    won:=random()<lft[q]::float/tot[q]; tot[q]:=tot[q]-1; if won then lft[q]:=lft[q]-1; end if; if won=(a<b) then byte:=byte|(1<<k); end if; end loop; days:=days||lpad(to_hex(byte),2,'0'); end loop;
  return days;
end $$;
-- Wins, then head-to-head among the tied teams, then rating
create or replace function rtt.seeds(lg jsonb) returns int[] language plpgsql stable as $$
declare days text:=lg->>'days'; w int[]:=array_fill(0,array[16]); vs int[]:=array_fill(0,array[256]); d int; k int; a int; b int; z int; byte int; o int[];
begin
  for d in 0..length(days)/2-1 loop byte:=('x'||substr(days,d*2+1,2))::bit(8)::int; for k in 0..7 loop
    a:=case when k=0 then d%15 else (d%15+k)%15 end; b:=case when k=0 then 15 else (d%15-k+15)%15 end; if (byte>>k)&1=0 then z:=a; a:=b; b:=z; end if; w[a+1]:=w[a+1]+1; vs[a*16+b+1]:=vs[a*16+b+1]+1; end loop; end loop;
  select array_agg(t1 order by w[t1+1] desc, h desc, (lg->'s'->>t1)::numeric desc, t1) into o from (select t1,(select coalesce(sum(vs[t1*16+j+1]-vs[j*16+t1+1]),0) from generate_series(0,15) j where j<>t1 and w[j+1]=w[t1+1]) h from generate_series(0,15) t1) y;
  return o;
end $$;
-- The season is played in stretches: up to the season moments, then the trade deadline or the contest, then the rest. lg.seg = [when it starts on screen, from day, to day, how long it takes]
create or replace function rtt.stop(x jsonb) returns int language sql immutable as $$ select case when rtt.trade_on(x) or rtt.contest_on(x) then 41 else 82 end $$;   -- how far it goes before the next stop
create or replace function rtt.stretch(st jsonb, d0 int, d1 int, at bigint) returns jsonb language sql volatile as $$
  select jsonb_set(st,'{results,lg}',(st->'results'->'lg')||jsonb_build_object('days',(st->'results'->'lg'->>'days')||rtt.play_days(st,d0,d1),
    'seg',coalesce(st->'results'->'lg'->'seg','[]')||jsonb_build_array(jsonb_build_array(at,d0,d1,case d1-d0 when 82 then 15000 when 62 then 11000 when 41 then 8000 else 4600 end)))) $$;
create or replace function rtt.seg_end(st jsonb) returns bigint language sql immutable as $$ select (g->>0)::bigint+(g->>3)::int from (select st->'results'->'lg'->'seg'->-1 g) q $$;   -- when the last stretch is over on screen
create or replace function rtt.halfway(st jsonb) returns jsonb language plpgsql volatile as $$   -- the trade deadline, the three-point contest, or straight to the playoffs
declare x jsonb:=st->'settings'; opens bigint:=rtt.seg_end(st)+700; o jsonb:='{}'; i int; q jsonb; kept int[]:='{}';
begin
  if length(st->'results'->'lg'->>'days')=164 then return rtt.playoffs(st,opens+700); end if; if not rtt.trade_on(x) then return rtt.contest(st,opens); end if;
  for i in 0..jsonb_array_length(st->'players')-1 loop q:=rtt.offers(st,(select k::int-1 from jsonb_array_elements(st->'results'->'lg'->'pl') with ordinality z(p,k) where p->>'id'=st->'players'->i->>'id'),false,kept);
    o:=o||jsonb_build_object(st->'players'->i->>'id',q); kept:=kept||array(select (e->>'y')::int from jsonb_array_elements(q) e); end loop;
  return st||jsonb_build_object('phase','trade','tr',jsonb_build_object('at',opens,'of',o,'ask','[]'::jsonb,'done','{}'::jsonb,'n','{}'::jsonb,'sh','{}'::jsonb,'k',0,'open',1)||case when rtt.bench_on(x) then '{"sb":1}'::jsonb else '{}'::jsonb end,'deadline',case when (x->>'timer')::int>0 then to_jsonb(opens+90000) else 'null'::jsonb end);
end $$;
-- ---------- season moments: one choice after 20 games. The numbers and the tests are explained in js/engine.js. Which one: 0 star, 1 shooters, 2 press, 3 size, 4 playmaker, 5 rebounds, 6 points, 7 defense
create or replace function rtt.moment_id(lg jsonb, i int) returns int language plpgsql immutable as $$ begin return floor(rtt.mix((lg->>'z')||'.m'||i)*8)::int; end $$;
create or replace function rtt.moment_odds(k int, ro jsonb, m text) returns float language sql stable as $$
  select case when case k when 0 then t1-t2>=case when m='col' then 2.5 else 3.5 end when 1 then sh>=3 when 2 then stl>=7.5 when 3 then ht>=79 when 4 then ast>=case when m='col' then 6 else 9 end when 5 then reb>=case when m='col' then 34 else 40 end
    when 6 then pts>=case when m='col' then 93 else 118 end else stl+blk>=case when m='col' then 12 else 12.5 end end then 0.62 else 0.42 end
  from (select max(o.pts) t1,(array_agg(o.pts order by o.pts desc))[2] t2,count(*) filter (where o.shoot) sh,sum(o.stl) stl,avg(o.ht) ht,max(o.ast) ast,sum(o.reb) reb,sum(o.pts) pts,sum(o.blk) blk from jsonb_each_text(ro) q join rtt.pool o on o.id=q.value::int) a $$;
create or replace function rtt.moment_done(st jsonb) returns jsonb language plpgsql volatile as $$   -- everybody has chosen: find out how the gambles went, then play on
declare lg jsonb:=st->'results'->'lg'; m text:=st->'settings'->>'mode'; i int; t jsonb; mo jsonb; o int; p int; s jsonb:=st->'results'->'lg'->'s';
begin
  if exists(select 1 from jsonb_array_elements(st->'players') q where not st->'ms'->'ok' ? (q->>'id')) then return st; end if; lg:=lg||jsonb_build_object('s00',s);
  for i in 0..jsonb_array_length(lg->'pl')-1 loop t:=lg->'pl'->i; o:=coalesce((st->'ms'->'ok'->>(t->>'id'))::int,0);
    mo:=jsonb_build_object('k',rtt.moment_id(lg,i),'o',o,'v',case when o=0 then 0.5 when random()<rtt.moment_odds(rtt.moment_id(lg,i),t->'roster',m) then 1.7 else -1.1 end);
    t:=t||jsonb_build_object('mo',mo); lg:=jsonb_set(lg,array['pl',i::text],t); s:=jsonb_set(s,array[i::text],to_jsonb(round(rtt.rate(t,m),2))); p:=rtt.idx(st,t->>'id'); if p is not null then st:=rtt.setp(st,p,'mo',mo); end if; end loop;
  st:=jsonb_set(st-'ms','{results,lg}',lg||jsonb_build_object('s',s)); return rtt.halfway(rtt.stretch(st,20,rtt.stop(st->'settings'),rtt.ms()+900));
end $$;
-- The regular season
create or replace function rtt.league(st jsonb) returns jsonb language plpgsql volatile as $$
declare x jsonb:=st->'settings'; m text:=x->>'mode'; dupes boolean:=(x->>'dupes')::boolean; hascoach boolean:=(x->>'coach')::boolean; n int:=jsonb_array_length(st->'players');
  taken int[]:='{}'; hired int[]:=rtt.hired(st); er text[]:=array(select jsonb_array_elements_text(x->'eras')); ai jsonb:='[]'; c record; ro jsonb; co int; t jsonb; kn int; snap jsonb; s jsonb; opens bigint; six int; bn boolean:=rtt.bench_on(x);
begin
  if rtt.cup_on(x) then
    select jsonb_agg(round(rtt.rate(q,m),2) order by nr),jsonb_agg(jsonb_build_object('id',q->'id','name',q->'name','tn',q->'tn','tc',q->'tc','roster',q->'roster','six',q->'six','sys',q->'sys','coach',q->'coach','staff',q->'staff') order by nr) into s,snap from jsonb_array_elements(st->'players') with ordinality y(q,nr);
    return rtt.playoffs(st||jsonb_build_object('results',jsonb_build_object('at',rtt.ms()+1200,'lg',jsonb_build_object('z',floor(random()*1000000)::int,'days','','po','[]'::jsonb,'s',s,'ai','[]'::jsonb,'pl',snap,'mx',2,'gd',1,'cup',1)||case when rtt.bench_on(x) then '{"nt":1}'::jsonb else '{}'::jsonb end||case when rtt.inj_on(x) then '{"ij":2}'::jsonb else '{}'::jsonb end)),rtt.ms()+1200); end if;
  if not dupes then taken:=array(select o.person from jsonb_array_elements(st->'players') pl, jsonb_each_text((pl->'roster')||case when pl->>'six' is null then '{}'::jsonb else jsonb_build_object('six',pl->'six') end) r join rtt.pool o on o.id=r.value::int); end if;
  for c in select r.* from rtt.combos r, generate_series(1,2) pass where mode=m and era<>'LEG' order by pass, (cardinality(er)=0 or era=any(er)) desc, random() loop
    exit when n+jsonb_array_length(ai)=16; ro:=rtt.squad(m,c.team,c.era,taken); continue when ro is null;
    co:=case when hascoach and c.coach>0 and c.coach<>all(hired) then c.coach else 0 end; t:=jsonb_build_object('t',c.team,'e',c.era,'roster',ro,'real',rtt.real_for(c.real,m,c.team,c.era,ro,taken)); six:=case when bn then rtt.bench_man(m,c.team,c.era,taken,ro) end; if six is not null then t:=t||jsonb_build_object('six',six); end if;
    if hascoach then kn:=coalesce((select array_position(array['S7','PS','MO','TR','PO','GG','RP','ST'],prime)-1 from rtt.coaches where id=co),c.sys); t:=t||jsonb_build_object('coach',co,'sys',case when m='star' then c.sys else rtt.best_sys(ro,co,m,kn) end); end if;
    if not dupes then taken:=taken||array(select person from rtt.pool where id=any(rtt.ids(ro)||six)); if co>0 then hired:=hired||co; end if; end if; ai:=ai||jsonb_build_array(t); end loop;
  select jsonb_agg(round(rtt.rate(q,m),2) order by nr) into s from jsonb_array_elements((st->'players')||ai) with ordinality y(q,nr);
  select jsonb_agg(jsonb_build_object('id',who->'id','name',who->'name','tn',who->'tn','tc',who->'tc','roster',who->'roster','six',who->'six','sys',who->'sys','coach',who->'coach','staff',who->'staff')||case when who ? 'dy' then jsonb_build_object('dy',who->'dy') else '{}'::jsonb end||case when rtt.duo_on(x) then jsonb_build_object('pr',who->'pr') else '{}'::jsonb end order by nr) into snap from jsonb_array_elements(st->'players') with ordinality y(who,nr);
  st:=st||jsonb_build_object('deadline',null,'results',jsonb_build_object('at',rtt.ms()+1500,'lg',jsonb_build_object('z',floor(random()*1000000)::int,'days','','po','[]'::jsonb,'s',s,'ai',ai,'pl',snap,'mx',2,'gd',1,'av',rtt.look_avg((st->'players')||ai))||case when rtt.duo_on(x) then '{"duo":1}'::jsonb else '{}'::jsonb end||case when rtt.bench_on(x) then '{"nt":1}'::jsonb else '{}'::jsonb end||case when rtt.inj_on(x) then '{"ij":2}'::jsonb else '{}'::jsonb end));
  if not rtt.moments_on(x) then return rtt.halfway(rtt.stretch(st,0,rtt.stop(x),rtt.ms()+1500)); end if;
  st:=rtt.stretch(st,0,20,rtt.ms()+1500); opens:=rtt.seg_end(st)+400;
  return st||jsonb_build_object('phase','moment','ms',jsonb_build_object('at',opens,'ok','{}'::jsonb),'deadline',case when (x->>'timer')::int>0 then to_jsonb(opens+20000) else 'null'::jsonb end);
end $$;

-- ---------- trade deadline, after 41 games. Same rules as in js/engine.js ----------
drop function if exists rtt.swap_in(jsonb,int,int); drop function if exists rtt.swap(jsonb,int,int,int,int);
create or replace function rtt.swap_in(ro jsonb, x int, y int, six int) returns jsonb language plpgsql stable as $$   -- the lineup after trading x for y, or null if it doesn't work
declare sl text; rest jsonb;
begin
  select key into sl from jsonb_each_text(ro) where value::int=x; if sl is null then return null; end if; rest:=ro-sl;
  if exists(select 1 from rtt.pool where id=any(rtt.ids(rest)||six) and person=(select person from rtt.pool where id=y)) then return null; end if;
  if (select (mask>>(array_position(rtt.slots(),sl)-1))&1 from rtt.pool where id=y)=1 then return rest||jsonb_build_object(sl,y); end if;
  return rtt.solve(array(select (rest->>q)::int from unnest(rtt.slots()) with ordinality u(q,o) where rest ? q order by o)||y,'{}',rest);
end $$;
-- A man you have an offer for stays yours to take until you're done trading: who else has one for man y, or null
create or replace function rtt.kept_for(st jsonb, u text, y int) returns text language sql stable as $$
  select e.key from jsonb_each(st->'tr'->'of') e where e.key<>u and not st->'tr'->'done' ? e.key and coalesce((st->'tr'->'n'->>e.key)::int,0)<2 and exists(select 1 from jsonb_array_elements(e.value) o where (o->>'y')::int=y) limit 1;
$$;
-- Would team j send y to team i for x? 1 = yes, 0 = no, -1 = they want more, because y would lift team i a lot. Same as takes() in js/engine.js
create or replace function rtt.takes(st jsonb, i int, j int, x int, y int) returns int language plpgsql stable as $$
declare lg jsonb:=st->'results'->'lg'; m text:=st->'settings'->>'mode'; ta jsonb:=rtt.team(lg,i); tb jsonb:=rtt.team(lg,j); a jsonb:=rtt.swap_in(ta->'roster',x,y,(ta->>'six')::int); b jsonb:=rtt.swap_in(tb->'roster',y,x,(tb->>'six')::int); v numeric; o numeric;
begin
  if a is null or b is null then return 0; end if; v:=round(rtt.rate(tb||jsonb_build_object('roster',b),m),2)-round(rtt.rate(tb,m),2);
  o:=(select ovr from rtt.pool where id=x)-(select ovr from rtt.pool where id=y); if not (o>=-1 and v>=-2 or o<-1 and o>=-4 and v>=0.3) then return 0; end if;
  return case when round(rtt.rate(ta||jsonb_build_object('roster',a),m),2)-round(rtt.rate(ta,m),2)<=3 then 1 else -1 end;
end $$;
-- Three AI teams call (two if there are six or more people), each wanting a different player. kept = men somebody else has an offer for. fix = the search for somebody who gets the team one more of what its system asks for
create or replace function rtt.offers(st jsonb, i int, fix boolean default false, kept int[] default '{}') returns jsonb language plpgsql volatile as $$
declare lg jsonb:=st->'results'->'lg'; m text:=st->'settings'->>'mode'; n int:=jsonb_array_length(lg->'pl'); me jsonb:=lg->'pl'->i; have numeric:=round(rtt.rate(lg->'pl'->i,st->'settings'->>'mode'),2); base int:=0; c record; t jsonb; a jsonb; b jsonb; d numeric; o jsonb:='[]'; js int[]:='{}'; xs int[]:='{}'; tries int:=0;
begin
  if fix then base:=rtt.hits(me,m); if me->>'sys' is null or base>2 then return o; end if; end if;
  for c in select (k-1+n)::int j,x.id x,y.id y from jsonb_array_elements(lg->'ai') with ordinality u(w,k), jsonb_each_text(w->'roster') e join rtt.pool y on y.id=e.value::int, jsonb_each_text(me->'roster') f join rtt.pool x on x.id=f.value::int where abs(x.ovr-y.ovr)<=case when fix then 10 else 7 end and y.id<>all(kept) order by random() loop
    exit when jsonb_array_length(o)=case when n>5 and not fix then 2 else 3 end or tries>45; continue when c.j=any(js) or (c.x=any(xs) and not fix); t:=lg->'ai'->(c.j-n); a:=rtt.swap_in(me->'roster',c.x,c.y,(me->>'six')::int); continue when a is null; continue when fix and rtt.asks(a,(me->>'sys')::int,m)<=base; b:=rtt.swap_in(t->'roster',c.y,c.x,(t->>'six')::int); continue when b is null; tries:=tries+1;
    d:=round(rtt.rate(me||jsonb_build_object('roster',a),m),2)-have; continue when d<-1.5 or d>case when fix then 3 else 2 end; continue when round(rtt.rate(t||jsonb_build_object('roster',b),m),2)-round(rtt.rate(t,m),2)<-2;
    o:=o||(jsonb_build_object('j',c.j,'x',c.x,'y',c.y)||case when fix then '{"s":1}'::jsonb else '{}'::jsonb end); js:=js||c.j; xs:=xs||c.x; end loop;
  return o;
end $$;
create or replace function rtt.mates_free(st jsonb, i int, j int) returns boolean language sql stable as $$   -- teammates get two extra trades with each other
  select coalesce(lg ? 'duo' and i<>j and lg->'pl'->i->'pr'=lg->'pl'->j->'pr' and coalesce((st->'tr'->'mt'->>(lg->'pl'->i->>'pr'))::int,0)<2,false) from (select st->'results'->'lg' lg) q $$;
create or replace function rtt.swap(st jsonb, i int, j int, x int, y int, free boolean default false) returns jsonb language plpgsql stable as $$   -- team i sends x to team j and gets y. null if that no longer works
declare lg jsonb:=st->'results'->'lg'; n int:=jsonb_array_length(lg->'pl'); k int; tm jsonb; ro jsonb[]; q int; p int; u text;
begin
  ro:=array[rtt.swap_in(rtt.team(lg,i)->'roster',x,y,(rtt.team(lg,i)->>'six')::int),rtt.swap_in(rtt.team(lg,j)->'roster',y,x,(rtt.team(lg,j)->>'six')::int)]; if ro[1] is null or ro[2] is null then return null; end if;
  for q in 1..2 loop k:=case when q=1 then i else j end; tm:=rtt.team(lg,k); tm:=tm||jsonb_build_object('r0',coalesce(tm->'r0',tm->'roster'),'roster',ro[q]);
    if k<n then lg:=jsonb_set(lg,array['pl',k::text],tm); u:=tm->>'id'; p:=rtt.idx(st,u); if p is not null then st:=jsonb_set(st,array['players',p::text],(st->'players'->p)||jsonb_build_object('r0',tm->'r0','roster',ro[q])); end if;
      if not free then st:=jsonb_set(st,array['tr','n',u],to_jsonb(coalesce((st->'tr'->'n'->>u)::int,0)+1)); end if; else lg:=jsonb_set(lg,array['ai',(k-n)::text],tm); end if; end loop;
  if free then st:=jsonb_set(st,'{tr,mt}',coalesce(st->'tr'->'mt','{}')||jsonb_build_object(lg->'pl'->i->>'pr',coalesce((st->'tr'->'mt'->>(lg->'pl'->i->>'pr'))::int,0)+1)); end if;
  lg:=lg||jsonb_build_object('tr',coalesce(lg->'tr','[]')||jsonb_build_array(jsonb_build_object('i',i,'j',j,'x',x,'y',y))); st:=jsonb_set(st,'{results,lg}',lg);
  st:=jsonb_set(st,'{tr,ask}',(select coalesce(jsonb_agg(a order by o),'[]') from jsonb_array_elements(st->'tr'->'ask') with ordinality z(a,o) where not (a->>'x')::int in (x,y) and not (a->>'y')::int in (x,y)));
  return rtt.log(st,'deal',lg->'pl'->i->>'id',y,case when j<n then lg->'pl'->j->>'id' else j::text end);
end $$;
create or replace function rtt.second_half(st jsonb, wait int default 0) returns jsonb language plpgsql volatile as $$   -- find out who was hurt and who gets hot, then play the other 41 games
declare lg jsonb:=st->'results'->'lg'; m text:=st->'settings'->>'mode'; n int:=jsonb_array_length(lg->'pl'); i int; t jsonb; fm jsonb; pid int; fr int; f numeric; s jsonb; p int; path text[]; t0 bigint:=rtt.ms()+900+wait; hot boolean;
begin
  if lg ? 'tr' or lg->'th'->>'w' is not null or exists(select 1 from jsonb_array_elements(lg->'pl') q where q->>'six0' is not null) then
    s:=lg->'s'; lg:=lg||jsonb_build_object('s0',s);
    for i in 0..15 loop t:=rtt.team(lg,i); hot:=i<n and coalesce(t->>'id'=lg->'th'->>'w',false); continue when not t ? 'r0' and not hot; fm:='{}';
      if t ? 'r0' and rtt.staff_on(st->'settings') then for pid in select unnest(rtt.ids(t->'roster')) except select unnest(rtt.ids(t->'r0')||(t->>'six0')::int) loop
        select case when (d->>'i')::int=i then (d->>'j')::int else (d->>'i')::int end into fr from jsonb_array_elements(lg->'tr') with ordinality z(d,o) where ((d->>'i')::int=i and (d->>'y')::int=pid) or ((d->>'j')::int=i and (d->>'x')::int=pid) order by o desc limit 1;
        f:=(array[-3,0,1.5])[1+rtt.draw(rtt.lean((lg->>'z')||'.p'||pid||'.'||i,t,(rtt.team(lg,fr)->>'sys')::int,3))]; if f<>0 then fm:=fm||jsonb_build_object(pid::text,f); end if; end loop; end if;
      if t ? 'r0' then t:=t||jsonb_build_object('fm',fm); end if; if hot then t:=t||jsonb_build_object('hot',lg->'th'->'man'->(t->>'id')); end if; path:=case when i<n then array['pl',i::text] else array['ai',(i-n)::text] end; lg:=jsonb_set(lg,path,t); s:=jsonb_set(s,array[i::text],to_jsonb(round(rtt.rate(t,m),2)));
      if i<n then p:=rtt.idx(st,t->>'id'); if p is not null then if t ? 'r0' then st:=rtt.setp(st,p,'fm',fm); end if; if hot then st:=rtt.setp(st,p,'hot',t->'hot'); end if; end if; end if; end loop;
    lg:=lg||jsonb_build_object('s',s); end if;
  st:=rtt.stretch(jsonb_set(st-'tr','{results,lg}',lg||jsonb_build_object('at2',t0)),41,82,t0); return rtt.playoffs(st,rtt.seg_end(st)+1400);
end $$;
create or replace function rtt.trade_done(st jsonb) returns jsonb language plpgsql volatile as $$
begin
  if jsonb_array_length(st->'tr'->'ask')>0 or exists(select 1 from jsonb_array_elements(st->'players') p where not st->'tr'->'done' ? (p->>'id')) then return st; end if;
  return case when rtt.contest_on(st->'settings') then rtt.contest(st-'tr',rtt.ms()) else rtt.second_half(st) end;
end $$;

-- ---------- three-point contest. th = the round that's on: in = who shoots, go = when it starts, ok = the scores. The rules are explained in js/engine.js ----------
create or replace function rtt.three_ready(st jsonb) returns jsonb language sql volatile as $$   -- everybody has 25 seconds to get ready, or a minute if the room has no timer
  select st||jsonb_build_object('deadline',greatest((st->'th'->>'at')::bigint,rtt.ms())+case when (st->'settings'->>'timer')::int>0 then 25000 else 60000 end) $$;
create or replace function rtt.three_open(st jsonb, who jsonb, x jsonb) returns jsonb language sql volatile as $$
  select rtt.three_ready(st||jsonb_build_object('phase','three','th',jsonb_build_object('r',0,'secs',case when x ? 'off' then 12 else 30 end,'racks',case when x ? 'off' then 2 else 5 end,
    'sway',case when x ? 'half' or not coalesce((st->'settings'->>'sway')::boolean,true) then 0 when x ? 'off' then 2 else least(2,coalesce((x->>'r')::int,0)) end,'at',rtt.ms(),'go',null,'rdy','{}'::jsonb,'ok','{}'::jsonb,'in',who)||x)) $$;
create or replace function rtt.contest(st jsonb, at bigint) returns jsonb language plpgsql volatile as $$   -- halfway through a season. Every team sends its best shooter, same as marksman() in js/engine.js
declare man jsonb; col boolean:=st->'settings'->>'mode'='col';
begin
  if jsonb_array_length(st->'players')<2 then return rtt.second_half(st); end if;
  select jsonb_object_agg(p->>'id',(select o.id from jsonb_each_text(p->'roster') q join rtt.pool o on o.id=q.value::int
    order by greatest(0,least(1,(o.pts-case when col then 12 else 16 end)/case when col then 12 else 16 end))*0.6+case when o.shoot then 0.4 else 0 end desc,o.pts desc,o.id limit 1)) into man from jsonb_array_elements(st->'players') p;
  return rtt.three_open(st,(select jsonb_agg(p->'id' order by o) from jsonb_array_elements(st->'players') with ordinality z(p,o)),jsonb_build_object('at',at,'half',1,'man',man));
end $$;
create or replace function rtt.three_go(st jsonb) returns jsonb language sql volatile as $$   -- 3, 2, 1
  select jsonb_set(st,'{th,go}',to_jsonb(rtt.ms()+3500))||jsonb_build_object('deadline',rtt.ms()+3500+(st->'th'->>'secs')::int*1000+6000) $$;
create or replace function rtt.three_sum(hist jsonb, u text, k text) returns int language sql immutable as $$ select coalesce(sum((h->'ok'->u->>k)::int),0)::int from jsonb_array_elements(hist) h where not h ? 'off' $$;
-- A round is over: who shoots next, or the final order. Same as threeStep() in js/engine.js
create or replace function rtt.three_step(st jsonb) returns jsonb language plpgsql volatile as $$
declare th jsonb:=st->'th'; x jsonb:=st->'settings'; ok jsonb:=th->'ok'; r int:=(th->>'r')::int; hist jsonb:=(th->'hist')||jsonb_build_array(jsonb_build_object('ok',ok)||case when th ? 'off' then '{"off":1}'::jsonb else '{}'::jsonb end); l text[]; nn int; k int; stay text[]; shot boolean; top int; u text; rws jsonb; champ text; bk jsonb:='{}'; pay int;
begin
  l:=array(select i.u from jsonb_array_elements_text(th->'in') with ordinality i(u,o) order by (ok->i.u->>'p')::int desc,(ok->i.u->>'s')::int desc,(ok->i.u->>'m')::int desc,o); nn:=cardinality(l); select coalesce(bool_or((ok->i->>'n')::int>0),false) into shot from unnest(l) i;
  if shot and nn>1 then
    if (x->>'cut')::boolean then k:=nn-case when nn>4 then 2 else 1 end;
      stay:=array(select i.u from unnest(l) with ordinality i(u,o) where o<=k or r<12 and (ok->i.u->>'p',ok->i.u->>'s',ok->i.u->>'m')=(ok->l[k]->>'p',ok->l[k]->>'s',ok->l[k]->>'m') order by o); x:='{}'; if cardinality(stay)<2 then stay:=null; end if;
    elsif not th ? 'off' and r+1<(x->>'rounds')::int then stay:=l; x:='{}';
    else
      if th ? 'off' then select max((ok->i->>'p')::int) into top from unnest(l) i; stay:=array(select i from unnest(l) i where (ok->i->>'p')::int=top); else select max(rtt.three_sum(hist,i,'p')) into top from unnest(l) i; stay:=array(select i from unnest(l) i where rtt.three_sum(hist,i,'p')=top); end if;
      x:='{"off":1}'; if cardinality(stay)<2 or (select count(*) from jsonb_array_elements(hist) h where h ? 'off')>=3 then stay:=null; end if;
    end if;
    if stay is not null then return rtt.three_open(st,(select jsonb_agg(i.u order by o) from jsonb_array_elements_text(th->'in') with ordinality i(u,o) where i.u=any(stay)),jsonb_build_object('r',r+1,'hist',hist)||x); end if;
  end if;
  x:=st->'settings';
  with a as (select p->>'id' id,(select max(o) from jsonb_array_elements(hist) with ordinality h(h,o) where h->'ok' ? (p->>'id'))::int lst from jsonb_array_elements(st->'players') p where exists(select 1 from jsonb_array_elements(hist) h where h->'ok' ? (p->>'id'))),
    b as (select a.*,rtt.three_sum(hist,id,'p') p,rtt.three_sum(hist,id,'m') m,rtt.three_sum(hist,id,'n') n,(select max((h->'ok'->id->>'s')::int) from jsonb_array_elements(hist) h) s,(select coalesce(max((h->'ok'->id->>'p')::int),0) from jsonb_array_elements(hist) h where not h ? 'off') b,hist->(lst-1)->'ok'->id lk,
      array(select coalesce((h->'ok'->id->>'p')::int,-1) from jsonb_array_elements(hist) with ordinality h(h,o) where h ? 'off' order by o) offs from a)
  select jsonb_agg(jsonb_build_object('id',id,'p',p,'m',m,'n',b.n,'s',s,'b',b,'r',lst-1) order by case when (x->>'cut')::boolean then lst end desc,case when (x->>'cut')::boolean then (lk->>'p')::int end desc,case when (x->>'cut')::boolean then (lk->>'s')::int end desc,case when (x->>'cut')::boolean then (lk->>'m')::int end desc,
    case when not (x->>'cut')::boolean then p end desc,case when not (x->>'cut')::boolean then offs end desc,s desc,m desc,id collate "C") into rws from b;
  champ:=rws->0->>'id'; if jsonb_array_length(rws)>1 and (rws->0->>'p')::int>0 and exists(select 1 from public.profiles where id=champ::uuid and not guest) then bk:=jsonb_build_object(champ,rtt.pay(champ::uuid,'three',15,90)); end if;
  return (st-'th')||jsonb_build_object('phase','done','deadline',null,'tally',(st->'tally')||case when (rws->0->>'p')::int>0 then jsonb_build_object(champ,coalesce((st->'tally'->>champ)::int,0)+1) else '{}'::jsonb end,
    'results',jsonb_build_object('at',rtt.ms(),'th',hist,'rows',rws,'ties','[]'::jsonb,'champ',champ,'order',(select jsonb_agg(y->'id' order by o) from jsonb_array_elements(rws) with ordinality z(y,o)),'bk',bk));
end $$;
create or replace function rtt.three_over(st jsonb) returns jsonb language plpgsql volatile as $$   -- everybody has a score. Whoever never sent one gets nothing
declare u text; w text;
begin
  for u in select i.u from jsonb_array_elements_text(st->'th'->'in') i(u) where not st->'th'->'ok' ? i.u loop st:=jsonb_set(st,array['th','ok',u],'{"p":0,"m":0,"s":0,"n":0}'); end loop;
  if st->'settings'->>'game'='three' then return rtt.three_step(st); end if;
  select key into w from jsonb_each(st->'th'->'ok') where (value->>'p')::int>0 order by (value->>'p')::int desc,(value->>'s')::int desc,(value->>'m')::int desc,random() limit 1;
  st:=jsonb_set(st,'{results,lg,th}',jsonb_build_object('ok',st->'th'->'ok','man',st->'th'->'man','w',w)); return rtt.second_half(st-'th',5600);
end $$;
create or replace function rtt.three_check(st jsonb) returns jsonb language plpgsql volatile as $$   -- start once everybody's ready, finish once everybody has a score. Nobody waits for people who left or closed the game
declare l text[]; wait text[];
begin
  l:=array(select u from jsonb_array_elements_text(st->'th'->'in') u where rtt.idx(st,u) is not null); if cardinality(l)<>jsonb_array_length(st->'th'->'in') then st:=jsonb_set(st,'{th,in}',to_jsonb(l)); end if;
  if cardinality(l)=0 or cardinality(l)=1 and st->'settings'->>'game'='three' and (not st->'th' ? 'go' or jsonb_typeof(st->'th'->'go')='null') then return rtt.three_over(st); end if;
  wait:=array(select u from unnest(l) u where not coalesce((st->'players'->rtt.idx(st,u)->>'away')::boolean,false));
  if jsonb_typeof(st->'th'->'go')='number' then if not exists(select 1 from unnest(wait) u where not st->'th'->'ok' ? u) and st->'th'->'ok'<>'{}'::jsonb then return rtt.three_over(st); end if;
  elsif st->'th'->'rdy'<>'{}'::jsonb and not exists(select 1 from unnest(wait) u where not st->'th'->'rdy' ? u) then return rtt.three_go(st); end if; return st;
end $$;

-- ---------- dunk contest. Everybody dunks once a round and the others give 6 to 10. The rules are explained in js/engine.js, and the dunks are in the same order there ----------
create or replace function rtt.dunk_hard(k int) returns float language sql immutable as $$ select (array[.1,.3,.42,.56,.64,.74,.82,.92,1])[k+1]::float $$;
create or replace function rtt.dunk_clean(d jsonb) returns float language sql immutable as $$ select 0.3*(1-abs((d->>'a')::float))+0.4*(d->>'b')::float+0.3*(1-abs((d->>'c')::float)) $$;   -- how well he did it, 0 to 1
create or replace function rtt.dunk_worth(dk jsonb, u text, d jsonb, t int) returns float language sql immutable as $$   -- what it's worth to a judge. Doing one you did before costs a point, and one that somebody else did costs a bit
  select 6+4*(0.4*q+0.6*power(hard,0.6::float)*(0.5+0.5*q))-case when own then 1 when had then 0.3 else 0 end-case when t>1 then 0.5 else 0 end from (select rtt.dunk_clean(d) q,rtt.dunk_hard((d->>'k')::int) hard,
    (select coalesce(bool_or(h->>'u'=u),false) from jsonb_array_elements(dk->'hist') h where h->>'m'='1' and h->>'k'=d->>'k') own,exists(select 1 from jsonb_array_elements(dk->'hist') h where h->>'m'='1' and h->>'k'=d->>'k') had) z $$;
create or replace function rtt.dunk_sum(hist jsonb, u text) returns int language sql immutable as $$ select coalesce(sum((h->>'s')::int),0)::int from jsonb_array_elements(hist) h where h->>'u'=u and not h ? 'off' $$;
create or replace function rtt.dunk_turn(st jsonb) returns jsonb language sql volatile as $$   -- the next man up. He has 50 seconds
  select jsonb_set(st,'{dk}',(st->'dk')||jsonb_build_object('st','go','t',1,'d',null,'d0',null,'v','{}'::jsonb,'s',null,'at',rtt.ms(),'u',st->'dk'->'in'->(st->'dk'->>'k')::int))||jsonb_build_object('phase','dunk','deadline',rtt.ms()+50000) $$;
create or replace function rtt.dunk_open(st jsonb) returns jsonb language sql volatile as $$
  select rtt.dunk_turn(st||jsonb_build_object('dk',jsonb_build_object('z',floor(random()*1000000)::int,'r',0,'k',0,'hist','[]'::jsonb,'in',(select jsonb_agg(p->'id' order by random()) from jsonb_array_elements(st->'players') p)))) $$;
create or replace function rtt.dunk_done(st jsonb) returns jsonb language plpgsql volatile as $$   -- the scores go up
declare dk jsonb:=st->'dk'; d jsonb:=dk->'d'; ok boolean:=coalesce(jsonb_typeof(dk->'d')='object' and dk->'d'->>'m'='1',false); u text:=dk->>'u'; t int:=(dk->>'t')::int; c jsonb:='[]'; n int; w float; s int:=30;
begin
  if ok then
    select coalesce(jsonb_agg(jsonb_build_array(key,value) order by key),'[]'),count(*) into c,n from jsonb_each(dk->'v'); w:=rtt.dunk_worth(dk,u,d,t);
    for j in 0..greatest(2,5-n)-1 loop c:=c||jsonb_build_array(jsonb_build_array('',greatest(6,least(10,floor(w+(rtt.mix((dk->>'z')||'.'||(dk->>'r')||'.'||u||'.'||j)-0.5)*1.5+0.5)::int)))); end loop;
    select round(5*sum((x->>1)::numeric)/count(*))::int into s from jsonb_array_elements(c) x;
  end if;
  dk:=dk||jsonb_build_object('st','show','s',jsonb_build_object('s',s,'c',c),'at',rtt.ms(),'hist',(dk->'hist')||jsonb_build_array(jsonb_build_object('u',u,'r',dk->'r','k',case when jsonb_typeof(d)='object' then (d->>'k')::int else -1 end,'m',case when ok then 1 else 0 end,'s',s,'t',t)||case when ok then jsonb_build_object('q',round(rtt.dunk_clean(d)::numeric,2)) else '{}'::jsonb end||case when dk ? 'off' then '{"off":1}'::jsonb else '{}'::jsonb end));
  return jsonb_set(st,'{dk}',dk)||jsonb_build_object('deadline',rtt.ms()+4600+case when ok or jsonb_typeof(d) is distinct from 'object' then 0 else 5600 end);   -- a second miss goes straight here, so the others still have to see it
end $$;
create or replace function rtt.dunk_end(st jsonb) returns jsonb language plpgsql volatile as $$
declare h jsonb:=st->'dk'->'hist'; rws jsonb; champ text; bk jsonb:='{}';
begin
  with a as (select distinct x->>'u' id from jsonb_array_elements(h) x), b as (select id,rtt.dunk_sum(h,id) p,(select max((x->>'s')::int) from jsonb_array_elements(h) x where x->>'u'=id) b,
      (select (x->>'k')::int from jsonb_array_elements(h) with ordinality y(x,o) where x->>'u'=id order by (x->>'s')::int desc,o limit 1) k,array(select (x->>'s')::int from jsonb_array_elements(h) with ordinality y(x,o) where x->>'u'=id and x ? 'off' order by o) offs,rtt.idx(st,id) is not null here from a)
  select jsonb_agg(jsonb_build_object('id',id,'p',p,'b',b,'k',k) order by here desc,p desc,offs desc,b desc,id collate "C") into rws from b;
  champ:=rws->0->>'id'; if jsonb_array_length(rws)>1 and exists(select 1 from public.profiles where id=champ::uuid and not guest) then bk:=jsonb_build_object(champ,rtt.pay(champ::uuid,'dunk',15,90)); end if;
  return (st-'dk')||jsonb_build_object('phase','done','deadline',null,'tally',(st->'tally')||case when champ is null then '{}'::jsonb else jsonb_build_object(champ,coalesce((st->'tally'->>champ)::int,0)+1) end,
    'results',jsonb_build_object('at',rtt.ms(),'dk',h,'rows',coalesce(rws,'[]'),'ties','[]'::jsonb,'champ',champ,'order',(select coalesce(jsonb_agg(y->'id' order by o),'[]') from jsonb_array_elements(rws) with ordinality z(y,o)),'bk',bk));
end $$;
create or replace function rtt.dunk_next(st jsonb) returns jsonb language plpgsql volatile as $$   -- the next turn, the next round, a dunk-off or the end. People who left are skipped
declare dk jsonb:=st->'dk'; h jsonb:=st->'dk'->'hist'; k int:=(dk->>'k')::int+1; n int:=jsonb_array_length(dk->'in'); off int:=coalesce((dk->>'off')::int,0); l text[]; tied text[]; top int;
begin
  while k<n and rtt.idx(st,dk->'in'->>k) is null loop k:=k+1; end loop; l:=array(select u from jsonb_array_elements_text(dk->'in') with ordinality z(u,o) where rtt.idx(st,u) is not null order by o);
  if k<n and jsonb_array_length(st->'players')>1 then return rtt.dunk_turn(jsonb_set(st,'{dk,k}',to_jsonb(k))); end if; if jsonb_array_length(st->'players')<2 or cardinality(l)=0 then return rtt.dunk_end(st); end if;
  if off=0 and (dk->>'r')::int+1<(st->'settings'->>'rounds')::int then return rtt.dunk_turn(jsonb_set(st,'{dk}',dk||jsonb_build_object('r',(dk->>'r')::int+1,'k',0,'in',(select jsonb_agg(u order by rtt.dunk_sum(h,u),o) from unnest(l) with ordinality z(u,o))))); end if;   -- whoever is last goes first
  if off>0 then select max((x->>'s')::int) into top from (select x,o from jsonb_array_elements(h) with ordinality z(x,o) order by o desc limit n) q where x->>'u'=any(l); tied:=array(select u from unnest(l) with ordinality z(u,o) where (select (x->>'s')::int from jsonb_array_elements(h) with ordinality y(x,p) where x->>'u'=u order by p desc limit 1)=top order by o);
  else select max(rtt.dunk_sum(h,p->>'id')) into top from jsonb_array_elements(st->'players') p; tied:=array(select u from unnest(l) with ordinality z(u,o) where rtt.dunk_sum(h,u)=top order by o); end if;
  if cardinality(tied)>1 and off<2 then return rtt.dunk_turn(jsonb_set(st,'{dk}',dk||jsonb_build_object('r',(dk->>'r')::int+1,'k',0,'in',to_jsonb(tied),'off',off+1))); end if; return rtt.dunk_end(st);
end $$;
create or replace function rtt.dunk_late(st jsonb) returns jsonb language sql volatile as $$   -- time's up
  select case st->'dk'->>'st' when 'show' then rtt.dunk_next(st) when 'judge' then rtt.dunk_done(st) else rtt.dunk_done(jsonb_set(st,'{dk,d}','null')) end $$;
create or replace function rtt.dunk_check(st jsonb) returns jsonb language plpgsql volatile as $$   -- somebody voted, left or came back
declare dk jsonb:=st->'dk'; here int:=rtt.idx(st,dk->>'u');
begin
  if jsonb_array_length(st->'players')<2 then return rtt.dunk_end(st); end if; if here is null and dk->>'st'='go' then return rtt.dunk_next(st); end if;
  if dk->>'st'='judge' and not exists(select 1 from jsonb_array_elements(st->'players') p where p->>'id'<>dk->>'u' and not coalesce((p->>'away')::boolean,false) and not dk->'v' ? (p->>'id')) then return rtt.dunk_done(st); end if; return st;
end $$;

-- ---------- assistant coaches. Same as hear(), lean() and staffMove() in js/engine.js, which also explains how it works ----------
create or replace function rtt.mix(t text) returns float language plpgsql immutable as $$
declare x bigint:=rtt.hash(t); begin x:=(x*x+12345)%1000003; x:=(x*x+678901)%1000003; return x::float/1000003; end $$;
create or replace function rtt.hear(k text, c int, p float, n int) returns int language plpgsql immutable as $$   -- p = how often he's right
declare t int:=floor(n*rtt.mix(k))::int; begin if rtt.mix(k||'.'||c)<p then return t; end if; return (t+1+floor((n-1)*rtt.mix(k||'.'||c||'x'))::int)%n; end $$;
create or replace function rtt.advisers(t jsonb) returns int[] language sql immutable as $$
  select case when jsonb_typeof(t->'staff')='array' then array(select value::int from jsonb_array_elements_text(t->'staff') with ordinality q(value,o) order by o) when (t->>'coach')::int>0 then array[(t->>'coach')::int] else '{}' end $$;
create or replace function rtt.lean(k text, t jsonb, sys int, n int) returns float[] language plpgsql stable as $$
declare w float[]:=array_fill(1::float,array[n]); c int; p float; h int; o int; z float;
begin
  if sys is not null then foreach c in array rtt.advisers(t) loop select greatest(0.35,least(0.97,rate[sys+1]/100.0)) into p from rtt.coaches where id=c; h:=rtt.hear(k,c,p,n); for o in 0..n-1 loop w[o+1]:=w[o+1]*case when o=h then p else (1-p)/(n-1) end; end loop; end loop; end if;
  z:=(select sum(q) from unnest(w) q); for o in 1..n loop w[o]:=w[o]/z; end loop; return w;
end $$;
create or replace function rtt.draw(w float[]) returns int language plpgsql volatile as $$
declare r float:=random(); i int; begin for i in 1..cardinality(w) loop r:=r-w[i]; if r<0 then return i-1; end if; end loop; return cardinality(w)-1; end $$;
create or replace function rtt.gain(m int, o int) returns float language sql immutable as $$ select case when m=0 or m>9 then 0 when m=o then 0.7 else -0.45 end $$;

-- ---------- playoffs ----------
create or replace function rtt.team(lg jsonb, i int) returns jsonb language sql immutable as $$ select case when i<jsonb_array_length(lg->'pl') then lg->'pl'->i else lg->'ai'->(i-jsonb_array_length(lg->'pl')) end $$;
-- Tonight's five. A lineup is one number: 0 = the usual five, 1 to 5 = the sixth man in for the PG, SG and so on, 11 to 15 = the same because that man is hurt. Same as hurt() and stepIn() in js/engine.js
create or replace function rtt.worn(t jsonb) returns int[] language sql stable as $$   -- how often each of a team's five breaks down, going by his body (pool.dur). 10 is a normal one. Same as WORN in js/engine.js
  select array_agg(coalesce((array[40,19,10,6,3])[o.dur+1],10) order by z.k) from unnest(rtt.slots()) with ordinality z(x,k) left join rtt.pool o on o.id=(t->'roster'->>z.x)::int $$;
create or replace function rtt.hurt(lg jsonb, i int, r int, g int) returns int language plpgsql stable as $$   -- the lineup number for team i in game g of round r if somebody's hurt, or 0. ij = 2: it depends on their bodies. Leagues from before that have ij = 1
declare k text:=(lg->>'z')||'.h'||r||'.'; n int; t jsonb; w int[]:=array[10,10,10,10,10]; c float; u float;
begin
  if not lg ? 'ij' then return 0; end if; t:=rtt.team(lg,i); if t->>'six' is null then return 0; end if; if (lg->>'ij')::int>1 then w:=rtt.worn(t); end if;
  c:=0.07::float*least(105,w[1]+w[2]+w[3]+w[4]+w[5])/50;
  if g>0 and rtt.mix(k||(g-1)||'.'||i)<c and rtt.mix(k||(g-1)||'.'||i||'l')<0.35 then n:=g-1; elsif rtt.mix(k||g||'.'||i)<c then n:=g; else return 0; end if;
  u:=rtt.mix(k||n||'.'||i||'s')*(w[1]+w[2]+w[3]+w[4]+w[5]); for q in 1..5 loop u:=u-w[q]; if u<0 then return 10+q; end if; end loop; return 15;
end $$;
create or replace function rtt.step_in(t jsonb, q int) returns jsonb language plpgsql stable as $$   -- team t with lineup number q
declare sl text; ro jsonb; o int;
begin
  if coalesce(q,0)=0 or t->>'six' is null then return t; end if; sl:=(rtt.slots())[q%10]; o:=(t->'roster'->>sl)::int; ro:=rtt.swap_in(t->'roster',o,(t->>'six')::int,null);
  return t||jsonb_build_object('roster',coalesce(ro,(t->'roster')||jsonb_build_object(sl,t->'six')),'six',case when q>9 then null else o end)||case when ro is null then jsonb_build_object('oop',t->'six') else '{}'::jsonb end;
end $$;
-- Who plays who in round 0, 1 or 2, better seed first: a flat list, two numbers per series. Same as pairs() in js/engine.js
-- A tournament with fewer than 8 teams has gaps (-1), and whoever is drawn against one goes straight through
create or replace function rtt.po_pairs(lg jsonb, r int) returns int[] language plpgsql immutable as $$
declare sd int[]:=array(select value::int from jsonb_array_elements_text(lg->'seeds') with ordinality q(value,o) order by o); w int[]:=array(select case when right(m->>'g',1)='1' then (m->>'a')::int else (m->>'b')::int end from jsonb_array_elements(lg->'po') with ordinality q(m,o) order by o); o int[]:='{}'; i int; a int; b int;
begin
  if r=0 then return array(select coalesce(sd[k],-1) from unnest(array[1,8,4,5,2,7,3,6]) with ordinality q(k,nr) order by nr); end if;
  for i in 0..case when r=1 then 1 else 0 end loop
    if r=1 then a:=w[i*2+1]; b:=w[i*2+2]; else a:=w[5]; b:=w[6]; end if;
    o:=o||case when coalesce(array_position(sd,a),99)<=coalesce(array_position(sd,b),99) then array[a,b] else array[b,a] end; end loop;
  return o;
end $$;
create or replace function rtt.over(m jsonb) returns boolean language sql immutable as $$ select greatest(length(replace(m->>'g','0','')),length(replace(m->>'g','1','')))>=coalesce((m->>'n')::int,4) $$;   -- n = wins it takes, 4 unless it says so
create or replace function rtt.rounds_done(lg jsonb) returns int language sql immutable as $$
  select case when n>=7 and d=7 then 3 when n>=6 and d>=6 then 2 when n>=4 and d>=4 then 1 else 0 end from (select count(*) n, count(*) filter (where rtt.over(m)) d from jsonb_array_elements(lg->'po') m) q $$;
create or replace function rtt.human(st jsonb, i int) returns boolean language sql immutable as $$ select i>=0 and i<jsonb_array_length(st->'results'->'lg'->'pl') and rtt.idx(st,st->'results'->'lg'->'pl'->i->>'id') is not null $$;
-- The people in the room with a playoff game to play
create or replace function rtt.alive(st jsonb) returns text[] language sql stable as $$
  select array(select st->'results'->'lg'->'pl'->i->>'id' from jsonb_array_elements(st->'results'->'lg'->'po') with ordinality z(m,o), unnest(array[(m->>'a')::int,(m->>'b')::int]) i where o>(array[0,4,6])[1+(st->'po'->>'r')::int] and not rtt.over(m) and rtt.human(st,i) order by i) $$;
-- The people who aren't in this round and still want to predict it. inn = the teams that are in it
create or replace function rtt.guessers(st jsonb, inn int[] default null) returns text[] language sql stable as $$
  select case when not rtt.po_on(st->'settings','guess') then '{}'::text[] else array(select p->>'id' from jsonb_array_elements(st->'results'->'lg'->'pl') with ordinality z(p,o) where rtt.human(st,o::int-1) and not coalesce(st->'results'->'lg'->'ng' ? (p->>'id'),false)
    and o::int-1<>all(coalesce(inn,array(select unnest(array[(m->>'a')::int,(m->>'b')::int]) from jsonb_array_elements(st->'results'->'lg'->'po') with ordinality y(m,k) where k>(array[0,4,6])[(st->'po'->>'r')::int+1] and not m ? 'bye'))) order by o) end $$;
create or replace function rtt.guessing(st jsonb) returns text[] language sql stable as $$   -- predictions close when the first game of the round is played
  select case when st->'po' ? 'st' or (st->'po'->>'g')::int>0 then '{}'::text[] else array(select u from unnest(rtt.guessers(st)) u where not coalesce(st->'results'->'lg'->'gs'->(st->'po'->>'r')::int ? u,false)) end $$;
create or replace function rtt.owes(st jsonb) returns text[] language sql stable as $$ select case when st->'po' ? 'st' then '{}'::text[] else array(select u from unnest(rtt.alive(st)) u where not st->'po'->'mv' ? u and not st->'po'->'ride' ? u)||rtt.guessing(st) end $$;
-- When nobody has a decision to make, the games play themselves
create or replace function rtt.po_deadline(st jsonb, t0 bigint) returns jsonb language sql stable as $$
  select case when cardinality(rtt.owes(st))=0 then to_jsonb(t0+1600) when (st->'settings'->>'timer')::int>0 then to_jsonb(t0+greatest(case when rtt.wins_needed(st->'settings')=2 then 20 else 30 end,(st->'settings'->>'timer')::int)*1000) else 'null'::jsonb end $$;
-- Doubling a team's top scorer. Same as star() in js/engine.js
create or replace function rtt.star(ro jsonb, m text) returns numeric language sql stable as $$
  with t as (select o.pts,o.shoot,row_number() over (order by o.pts desc,o.id) k from jsonb_each_text(ro) x join rtt.pool o on o.id=x.value::int)
  select round(least(4.5,(max(pts) filter (where k=1)-max(pts) filter (where k=2))*case when m='col' then 0.45 else 0.35 end)-(array[0,0.5,1.2,2.4,3.8])[1+(count(*) filter (where k>1 and shoot))::int],1) from t $$;
-- Who guards who: k = the slot (1 to 5) of the man you put on their star, 0 = nobody moved. What it takes off their rating. Same as hold() and guardOf() in js/engine.js
create or replace function rtt.hold(def int, dh int, ah int, mask int, rim int, deep int) returns float language sql immutable as $$
  select greatest(-4,least(3,(def-4)*0.55::float-case when x<-4 then (-4-x)*0.25::float*(0.5+1.5::float*rim/23) when x>4 then (x-4)*0.25::float*(0.5+1.5::float*deep/23+case when mask&1=1 then 0.4 else 0 end) else 0 end)) from (select abs(dh)-abs(ah) x) q $$;
create or replace function rtt.guards(us jsonb, them jsonb, m text) returns numeric[] language plpgsql stable as $$   -- all five at once
declare p rtt.pool[]; q rtt.pool[]; s int; k int; v float; w float[]:='{}'; o numeric[]:='{}'; r rtt.pool;
begin
  for k in 1..5 loop select * into r from rtt.pool where id=(us->>(rtt.slots())[k])::int; p:=p||r; select * into r from rtt.pool where id=(them->>(rtt.slots())[k])::int; q:=q||r; w:=w||least(1.25,r.pts::float/case when m='col' then 20 else 26 end); end loop;
  s:=1; for k in 2..5 loop if q[k].pts>q[s].pts or q[k].pts=q[s].pts and q[k].id<q[s].id then s:=k; end if; end loop;
  for k in 1..5 loop v:=case when k=s then 0 else w[s]*(rtt.hold(p[k].def,p[k].ht,q[s].ht,q[s].mask,q[s].rim,q[s].deep)-rtt.hold(p[s].def,p[s].ht,q[s].ht,q[s].mask,q[s].rim,q[s].deep))
      +0.4::float*w[k]*(rtt.hold(p[s].def,p[s].ht,q[k].ht,q[k].mask,q[k].rim,q[k].deep)-rtt.hold(p[k].def,p[k].ht,q[k].ht,q[k].mask,q[k].rim,q[k].deep)) end; v:=greatest(-3,least(3,v)); o:=o||(sign(v)::int*round((abs(v)*10+1e-7)::numeric)/10); end loop; return o;
end $$;
create or replace function rtt.guard(us jsonb, them jsonb, k int, m text) returns numeric language sql stable as $$ select case when coalesce(k,0)=0 then 0 else (rtt.guards(us,them,m))[k] end $$;
create or replace function rtt.best_guard(us jsonb, them jsonb, m text) returns int language sql stable as $$ select coalesce((select k::int from unnest(rtt.guards(us,them,m)) with ordinality u(v,k) where v>0.05 order by v desc,k limit 1),0) $$;
drop function if exists rtt.series_odds(jsonb,int,int,int,int); drop function if exists rtt.series_odds(jsonb,int,int,int,int,int,int); drop function if exists rtt.staff_move(jsonb,int,int,int,int,boolean);
-- Log-odds of team a winning one playoff game, before anyone's read on the night. Moves: 0 straight, 1 double their star, 2 slow it down, 3 push the pace, 10+n switch to system n. Same as seriesOdds() in js/engine.js
create or replace function rtt.series_odds(st jsonb, a int, b int, ma int, mb int, ga int default 0, gb int default 0, na int default 0, nb int default 0) returns float language plpgsql stable as $$
declare lg jsonb:=st->'results'->'lg'; m text:=st->'settings'->>'mode'; sh numeric:=rtt.shift(st->'settings'); ta jsonb:=rtt.team(lg,a); tb jsonb:=rtt.team(lg,b); ra numeric:=(lg->'s'->>a)::numeric; rb numeric:=(lg->'s'->>b)::numeric; pa float; pb float;
begin
  if na>0 then ta:=rtt.step_in(ta,na); ra:=round(rtt.rate(ta,m),2); end if; if nb>0 then tb:=rtt.step_in(tb,nb); rb:=round(rtt.rate(tb,m),2); end if;   -- na and nb = their lineups tonight
  if ma>=10 then ta:=ta||jsonb_build_object('sys',ma-10); ra:=round(rtt.rate(ta,m),2)-1.5; end if; if mb>=10 then tb:=tb||jsonb_build_object('sys',mb-10); rb:=round(rtt.rate(tb,m),2)-1.5; end if;
  if ma=1 then rb:=rb-rtt.star(tb->'roster',m); end if; if mb=1 then ra:=ra-rtt.star(ta->'roster',m); end if;
  rb:=rb-rtt.guard(ta->'roster',tb->'roster',ga,m); ra:=ra-rtt.guard(tb->'roster',ta->'roster',gb,m);   -- ga and gb = who they put on the other team's star
  pa:=rtt.winp(ra,m,sh); pb:=rtt.winp(rb,m,sh);
  return (ln(pa/(1-pa))-ln(pb/(1-pb))+rtt.edge((ta->>'sys')::int,rtt.hits(ta,m),(tb->>'sys')::int,rtt.hits(tb,m))
    +case when (lg->>'mx')::int>1 then rtt.clash(rtt.leans(ta->'roster',m,lg->'av'),rtt.leans(tb->'roster',m,lg->'av')) else 0 end)*1.2*case ma when 2 then 0.7 when 3 then 1.2 else 1 end*case mb when 2 then 0.7 when 3 then 1.2 else 1 end;
end $$;
create or replace function rtt.game_lean(st jsonb, i int, j int, r int, g int) returns float[] language sql stable as $$
  select rtt.lean((lg->>'z')||'.g'||r||'.'||g||'.'||i,rtt.team(lg,i),(rtt.team(lg,j)->>'sys')::int,4) from (select st->'results'->'lg' lg) q $$;
create or replace function rtt.staff_move(st jsonb, i int, j int, r int, g int, ride boolean default false, ni int default 0, nj int default 0) returns int language plpgsql stable as $$   -- the best move going by what a team's coaches say. ride = for people: exactly what the staff told them
declare w float[]; m int; o int; v float; top float:=-1e9; best int:=0;
begin
  if rtt.staff_on(st->'settings') then w:=rtt.game_lean(st,i,j,r,g); end if;
  for m in 0..3 loop if ride and w is not null then v:=w[m+1]; else v:=rtt.series_odds(st,i,j,m,0,0,0,ni,nj)-case when m=0 then 0 else 0.05 end; if w is not null then for o in 0..3 loop v:=v+w[o+1]*rtt.gain(m,o); end loop; end if; end if; if v>top+1e-9 then top:=v; best:=m; end if; end loop;
  return best;
end $$;
create or replace function rtt.whole_series(st jsonb, a int, b int) returns text language sql volatile as $$ select rtt.series(1/(1+exp(-rtt.series_odds(st,a,b,0,0))),coalesce(st->'settings'->>'luck','real'),rtt.wins_needed(st->'settings')) $$;
create or replace function rtt.open_round(st jsonb, r int, live boolean, hold boolean default false) returns jsonb language plpgsql volatile as $$   -- series with nobody from the room in them are played straight away, unless somebody still has to predict them (hold). They have no x
declare lg jsonb:=st->'results'->'lg'; q int[]:=rtt.po_pairs(lg,r); i int; a int; b int; po jsonb:=lg->'po'; w int:=rtt.wins_needed(st->'settings'); n jsonb:=case when w<4 then jsonb_build_object('n',w) else '{}'::jsonb end;
begin
  for i in 0..cardinality(q)/2-1 loop a:=q[i*2+1]; b:=q[i*2+2];
    po:=po||jsonb_build_array(case when b<0 then jsonb_build_object('a',a,'b',b,'g','1','n',1,'bye',1) when live and (rtt.human(st,a) or rtt.human(st,b)) then jsonb_build_object('a',a,'b',b,'g','','x','[]'::jsonb)||n else jsonb_build_object('a',a,'b',b,'g',case when hold then '' else rtt.whole_series(st,a,b) end)||n end); end loop;
  return jsonb_set(st,'{results,lg,po}',po);
end $$;
-- What the people did in a live game, for team a: f = how it ended (bits: 2 and 4 = a timeout by a or b that stopped a run, 32 and 64 = a timeout for a play, 128 and 256 = the right big call, 512 and 1024 = the wrong one). Same as did() in js/engine.js
create or replace function rtt.did(f int) returns numeric language sql immutable as $$ select 0.3*((f>>1&1)-(f>>2&1))+0.12*((f>>5&1)-(f>>6&1))+0.25*((f>>7&1)-(f>>8&1))-0.15*((f>>9&1)-(f>>10&1)) $$;
-- The next game in every series that's still going. x keeps both moves, what was going on with the other team, how it ended (1 = live, 8 and 16 = a last shot by a or b, the rest is in did()), who both teams put on the star (slot, 0 = nobody moved), both lineups, and for a live game X and L:
-- the log-odds of team a and the luck of the night. a wins when X + what people did - L is 0 or more. Those two are drawn before people watch it (prep), so the plays on their phones can tell its story.
-- People who left are run by their staff, AI teams make a move half the time. c = people are here for the ending: what they do counts, and a game that ends up within 0.32 of 0 waits for a last shot in po.sh. Same as playGame() in js/engine.js
drop function if exists rtt.play_game(jsonb,int,jsonb,boolean);
create or replace function rtt.play_game(st jsonb, r int, mv jsonb, c boolean default false, prep boolean default false) returns jsonb language plpgsql volatile as $$
declare lg jsonb:=st->'results'->'lg'; po jsonb:=lg->'po'; n int:=jsonb_array_length(lg->'pl'); lk text:=coalesce(st->'settings'->>'luck','real'); rd boolean:=rtt.staff_on(st->'settings'); cl boolean:=rtt.po_on(st->'settings','clutch'); lv jsonb:=case when c then st->'po'->'lv' end; k int; g int; q int; t int[]; mo int[]; op int[]; gd int[]; g5 boolean:=lg ? 'gd'; nt int[]; fv jsonb[]; x numeric; l numeric; z float; w boolean; m jsonb; u text[]; hm boolean[]; lf boolean; f int; had jsonb; it jsonb; row jsonb; who int; pn jsonb:='{}'; dr jsonb:='{}';
begin
  c:=c and cl;
  for k in (array[0,4,6])[r+1]..jsonb_array_length(po)-1 loop
    m:=po->k; continue when rtt.over(m); g:=length(m->>'g'); t:=array[(m->>'a')::int,(m->>'b')::int]; mo:=array[0,0]; gd:=array[0,0]; op:=array[-1,-1]; u:=array[null,null]; hm:=array[false,false]; lf:=false; nt:=array[0,0]; fv:='{}';
    for q in 1..2 loop if t[q]<n then u[q]:=lg->'pl'->t[q]->>'id'; end if; if c and u[q] is not null then hm[q]:=rtt.human(st,t[q]); lf:=lf or coalesce(lv->'u' ? u[q],false); end if; end loop; continue when prep and not lf;
    if not m ? 'x' then po:=jsonb_set(po,array[k::text],m||jsonb_build_object('g',rtt.whole_series(st,t[1],t[2]))); continue; end if;
    had:=case when lf and not prep then lv->'d'->(k::text) end;
    if had is not null then x:=(had->>0)::numeric; l:=(had->>1)::numeric; it:=had->2; else
      for q in 1..2 loop if lg ? 'nt' then nt[q]:=rtt.hurt(lg,t[q],r,g); if nt[q]=0 and u[q] is not null and mv ? u[q] then nt[q]:=(mv->>u[q])::int/1000; end if; end if; fv:=fv||(rtt.step_in(rtt.team(lg,t[q]),nt[q])->'roster'); end loop;
      for q in 1..2 loop
        if g5 then if t[q]<n and mv ? u[q] then gd[q]:=(mv->>u[q])::int/100%10; elsif t[q]<n or lk='none' or random()<0.5 then gd[q]:=rtt.best_guard(fv[q],fv[3-q],st->'settings'->>'mode'); end if; end if;
        if t[q]<n and mv ? u[q] then mo[q]:=(mv->>u[q])::int%100; elsif t[q]<n then mo[q]:=rtt.staff_move(st,t[q],t[3-q],r,g,true); elsif lk='none' or random()<0.5 then mo[q]:=rtt.staff_move(st,t[q],t[3-q],r,g,false,nt[q],nt[3-q]); end if;
        if rd then op[q]:=rtt.draw(rtt.game_lean(st,t[q],t[3-q],r,g)); end if; end loop;
      x:=round(((rtt.series_odds(st,t[1],t[2],mo[1],mo[2],gd[1],gd[2],nt[1],nt[2])+case when rd then rtt.gain(mo[1],op[1])-rtt.gain(mo[2],op[2]) else 0 end)*case when lk='low' then 1.5 else 1 end)::numeric,3); z:=greatest(random(),1e-12); l:=case when lk='none' then 0 else round(ln(z/(1-z))::numeric,3) end;
      it:=jsonb_build_array(mo[1],mo[2],op[1],op[2],gd[1],gd[2],nt[1],nt[2]); end if;
    if prep then dr:=dr||jsonb_build_object(k,jsonb_build_array(x,l,it)); continue; end if;
    f:=lf::int; if lf then for q in 1..2 loop f:=f+q*(case when lv->'to'->>u[q]='1' then 2 when had is not null and lv->'to'->>u[q]='0' then 32 else 0 end+case when had is null then 0 when lv->'ca'->>u[q]='1' then 128 when lv->'ca'->>u[q]='0' then 512 else 0 end); end loop; end if;
    w:=x+rtt.did(f)-l>=0; row:=jsonb_build_array(it->0,it->1,it->2,it->3)||case when had is not null then jsonb_build_array(f,it->4,it->5,it->6,it->7,x,l) else case when cl then jsonb_build_array(f) when g5 then '[0]' else '[]' end||case when g5 then jsonb_build_array(it->4,it->5) else '[]' end||case when lg ? 'nt' then jsonb_build_array(it->6,it->7) else '[]' end end;
    if c and abs(x+rtt.did(f)-l)<0.32 then who:=case when hm[1] and hm[2] then case when w then 2 else 1 end when hm[1] then 1 when hm[2] then 2 end;   -- two people playing each other: whoever is behind gets the shot
      if who is not null and not st->'po'->'ride' ? u[who] then pn:=pn||jsonb_build_object(u[who],k); po:=jsonb_set(po,array[k::text],m||jsonb_build_object('x',(m->'x')||jsonb_build_array(row))); continue; end if; end if;
    po:=jsonb_set(po,array[k::text],m||jsonb_build_object('g',(m->>'g')||case when w then '1' else '0' end,'x',(m->'x')||jsonb_build_array(row))); end loop;
  if prep then return jsonb_set(st,'{po,lv,d}',dr); end if;
  st:=jsonb_set(st,'{results,lg,po}',po); if pn<>'{}'::jsonb then st:=jsonb_set(st,'{po,sh}',jsonb_build_object('u',pn)); end if; return st;
end $$;
create or replace function rtt.open_po(st jsonb, r int, t0 bigint) returns jsonb language plpgsql volatile as $$   -- null when nobody from the room is in this round and nobody wants to predict it
declare q int[]:=rtt.po_pairs(st->'results'->'lg',r); gs boolean;
begin
  q:=array(select unnest(array[q[k*2-1],q[k*2]]) from generate_series(1,cardinality(q)/2) k where q[k*2]>=0);   -- the teams with an opponent
  if cardinality(q)=0 then st:=rtt.open_round(st,r,false); return rtt.open_po(jsonb_set(st,'{results,lg,rt}',(st->'results'->'lg'->'rt')||to_jsonb(0)),r+1,t0); end if; gs:=cardinality(rtt.guessers(st,q))>0;
  if not gs and not exists(select 1 from unnest(q) i where rtt.human(st,i)) then return null; end if;
  st:=rtt.open_round(st,r,true,gs)||jsonb_build_object('phase','po','po',jsonb_build_object('r',r,'g',0,'mv','{}'::jsonb,'ride','{}'::jsonb,'at',t0));
  if gs and not st->'results'->'lg' ? 'gs' then st:=jsonb_set(st,'{results,lg,gs}','[{},{},{}]'); end if; return st||jsonb_build_object('deadline',rtt.po_deadline(st,t0));
end $$;
create or replace function rtt.playoffs(st jsonb, t0 bigint) returns jsonb language plpgsql volatile as $$   -- t0 = when the season has played out on screen
declare o jsonb;
begin
  st:=jsonb_set(st,'{results,lg}',(st->'results'->'lg')||jsonb_build_object('seeds',case when st->'results'->'lg' ? 'cup' then (select jsonb_agg(nr-1 order by v::numeric desc,nr) from jsonb_array_elements_text(st->'results'->'lg'->'s') with ordinality z(v,nr)) else to_jsonb(rtt.seeds(st->'results'->'lg')) end,'rt','[]'::jsonb))||'{"deadline":null}';
  if coalesce((st->'settings'->>'moves')::boolean,true) then o:=rtt.open_po(st,0,t0); if o is not null then return o; end if; end if;
  return rtt.end_league(st,t0);
end $$;
-- Everyone with a game has made a call. If somebody could go home tonight, show the end of the game first
create or replace function rtt.po_next(st jsonb) returns jsonb language plpgsql volatile as $$
declare lg jsonb:=st->'results'->'lg'; w jsonb;
begin
  if rtt.po_on(st->'settings','clutch') and not st->'po' ? 'st' then
    select jsonb_agg(u) into w from unnest(rtt.alive(st)) u where not st->'po'->'ride' ? u and exists(select 1 from jsonb_array_elements(lg->'po') with ordinality y(m,k) where k>(array[0,4,6])[(st->'po'->>'r')::int+1]
      and u in (lg->'pl'->(m->>'a')::int->>'id',lg->'pl'->(m->>'b')::int->>'id') and case when m ? 'n' then length(m->>'g')=2*((m->>'n')::int-1) and length(replace(m->>'g','0',''))=(m->>'n')::int-1 else 3 in (length(replace(m->>'g','0','')),length(replace(m->>'g','1',''))) end);   -- a short series only stops for the deciding game
    if w is not null then return rtt.play_game(st||jsonb_build_object('deadline',rtt.ms()+36500,'po',(st->'po')||jsonb_build_object('st','live','lv',jsonb_build_object('at',rtt.ms()+700,'u',w,'to','{}'::jsonb,'ok','{}'::jsonb,'ca','{}'::jsonb))),(st->'po'->>'r')::int,st->'po'->'mv',true,true); end if; end if;
  return rtt.po_play(st);
end $$;
create or replace function rtt.po_play(st jsonb) returns jsonb language plpgsql volatile as $$
begin
  st:=rtt.play_game(jsonb_set(st,'{po}',(st->'po')-'sh'),(st->'po'->>'r')::int,st->'po'->'mv',true);
  if st->'po' ? 'sh' then return st||jsonb_build_object('deadline',rtt.ms()+15500,'po',(st->'po')-'lv'||jsonb_build_object('st','shot','sh',(st->'po'->'sh')||jsonb_build_object('at',rtt.ms()+500))); end if;
  return rtt.po_done(st);
end $$;
-- One last shot. hit = null when nobody took it: the player makes 45% of those
create or replace function rtt.po_shoot(st jsonb, u text, hit boolean) returns jsonb language plpgsql volatile as $$
declare lg jsonb:=st->'results'->'lg'; k int:=(st->'po'->'sh'->'u'->>u)::int; m jsonb:=lg->'po'->k; a boolean:=coalesce(lg->'pl'->(m->>'a')::int->>'id'=u,false); x jsonb:=m->'x'->-1; man int; h boolean:=coalesce(hit,random()<0.45);
begin
  select id into man from (select o.id,row_number() over (order by o.pts desc,o.id) n from jsonb_each_text(rtt.step_in(rtt.team(lg,case when a then (m->>'a')::int else (m->>'b')::int end),(x->>case when a then 7 else 8 end)::int)->'roster') q join rtt.pool o on o.id=q.value::int) z where n=case when (x->>case when a then 1 else 0 end)::int=1 then 2 else 1 end;   -- if they doubled the star, he passes it to the next man
  st:=jsonb_set(st,array['results','lg','po',k::text],m||jsonb_build_object('g',(m->>'g')||case when h=a then '1' else '0' end,'x',jsonb_set(m->'x','{-1,4}',to_jsonb((x->>4)::int+case when a then 8 else 16 end))));
  st:=jsonb_set(rtt.log(st,'shot',u,man,case when h then '1' else '0' end),'{po,sh,u}',(st->'po'->'sh'->'u')-u);
  return case when st->'po'->'sh'->'u'='{}'::jsonb then rtt.po_done(st) else st end;
end $$;
-- Tonight's games are over: the next game, the next round, or the end
create or replace function rtt.po_done(st jsonb) returns jsonb language plpgsql volatile as $$
declare r int:=(st->'po'->>'r')::int; t0 bigint:=rtt.ms()+300; o jsonb; seen boolean;
begin
  while cardinality(rtt.alive(st))=0 and rtt.rounds_done(st->'results'->'lg')<=r loop st:=rtt.play_game(st,r,'{}'); end loop;
  if rtt.rounds_done(st->'results'->'lg')>r then
    select bool_or(m ? 'x') into seen from jsonb_array_elements(st->'results'->'lg'->'po') with ordinality y(m,k) where k>(array[0,4,6])[r+1];   -- a round nobody played in still has to play out on screen
    st:=jsonb_set(st,'{results,lg,rt}',(st->'results'->'lg'->'rt')||to_jsonb(case when seen then 0 else t0 end)); if not seen then t0:=t0+6500; end if;
    if r<2 then o:=rtt.open_po(st,r+1,t0+600); if o is not null then return o; end if; end if; return rtt.end_league(st,case when seen then t0+3200 when r=2 then t0+900 else t0 end); end if;
  st:=st||jsonb_build_object('po',((st->'po')-'st'-'lv'-'sh')||jsonb_build_object('g',(st->'po'->>'g')::int+1,'mv','{}'::jsonb,'at',t0)); return st||jsonb_build_object('deadline',rtt.po_deadline(st,t0));
end $$;
-- Moves on from a live ending or a last shot once nobody is holding it up. late = time's up
create or replace function rtt.po_step(st jsonb, late boolean) returns jsonb language plpgsql volatile as $$
declare u text; g int:=(st->'po'->>'g')::int;
begin
  if st->'po'->>'st'='live' then
    if late or not exists(select 1 from jsonb_array_elements_text(st->'po'->'lv'->'u') x where not st->'po'->'lv'->'ok' ? x and rtt.idx(st,x) is not null) then return rtt.po_play(st); end if; return st; end if;
  for u in select jsonb_object_keys(st->'po'->'sh'->'u') loop if st->'po'->'sh'->'u' ? u and (late or rtt.idx(st,u) is null) then st:=rtt.po_shoot(st,u,null); end if; end loop; return st;
end $$;
-- Points for predictions: 1 for a first round series, 2 for a semifinal, 4 for the final. The best guesser needs at least 5
create or replace function rtt.tipped(lg jsonb) returns jsonb language sql stable as $$
  select coalesce(jsonb_object_agg(id,jsonb_build_object('n',n,'p',p)),'{}') from (select id,count(*) filter (where hit) n,coalesce(sum(w) filter (where hit),0) p from (
    select e.key id,(array[1,2,4])[g.r::int] w,(case when right(m->>'g',1)='1' then m->>'a' else m->>'b' end)=v.t hit from jsonb_array_elements(lg->'gs') with ordinality g(o,r), jsonb_each(g.o) e, jsonb_array_elements_text(e.value) with ordinality v(t,k), lateral (select lg->'po'->((array[0,4,6])[g.r::int]+v.k::int-1) m) z where not coalesce(z.m ? 'bye',false)) y group by id) x $$;
-- rt[r] = when round r starts playing out on screen, or 0 if people played it live or nobody had to play. fin = when the last game is over
create or replace function rtt.end_league(st jsonb, t0 bigint) returns jsonb language plpgsql volatile as $$
declare lg jsonb; r int; days text:=st->'results'->'lg'->>'days'; w int[]:=array_fill(0,array[16]); d int; k int; a int; b int; byte int; rws jsonb; champ text; gp jsonb; nob boolean; duo jsonb;
begin
  for r in rtt.rounds_done(st->'results'->'lg')..2 loop st:=rtt.open_round(st,r,false); nob:=not exists(select 1 from jsonb_array_elements(st->'results'->'lg'->'po') with ordinality y(m,o) where o>(array[0,4,6])[r+1] and not m ? 'bye');
    st:=jsonb_set(st,'{results,lg,rt}',(st->'results'->'lg'->'rt')||to_jsonb(case when nob then 0 else t0 end)); if not nob then t0:=t0+6500+case when r=2 then 900 else 0 end; end if; end loop;
  st:=jsonb_set(st,'{results,lg,fin}',to_jsonb(t0));
  lg:=st->'results'->'lg';
  for d in 0..length(days)/2-1 loop byte:=('x'||substr(days,d*2+1,2))::bit(8)::int; for k in 0..7 loop
    a:=case when k=0 then d%15 else (d%15+k)%15 end; b:=case when k=0 then 15 else (d%15-k+15)%15 end; if (byte>>k)&1=1 then w[a+1]:=w[a+1]+1; else w[b+1]:=w[b+1]+1; end if; end loop; end loop;
  -- how far each person went: 0 missed the playoffs, 1 first round, 2 semifinals, 3 final, 4 champion
  select jsonb_agg(jsonb_build_object('id',pl->>'id','w',w[i1],'l',82-w[i1],'s',(lg->'s'->>(i1-1))::numeric,'seed',sd,'r',rr) order by rr desc, sd) into rws from (
    select pl, o::int i1, (select e::int from jsonb_array_elements_text(lg->'seeds') with ordinality z(v,e) where v::int=o-1) sd,
      coalesce((select max(case when gm<=4 then 1 when gm<=6 then 2 when (right(m->>'g',1)='1')=((m->>'a')::int=o-1) then 4 else 3 end) from jsonb_array_elements(lg->'po') with ordinality z(m,gm) where o-1 in ((m->>'a')::int,(m->>'b')::int)),0) rr
    from jsonb_array_elements(lg->'pl') with ordinality y(pl,o)) u;
  if lg ? 'cup' then   -- games won and lost in the tournament
    select jsonb_agg(x||jsonb_build_object('w',g.w,'l',g.l) order by o) into rws from jsonb_array_elements(rws) with ordinality y(x,o), lateral (select coalesce(sum(case when lg->'pl'->(m->>'a')::int->>'id'=x->>'id' then length(replace(m->>'g','0','')) else length(replace(m->>'g','1','')) end),0) w, coalesce(sum(case when lg->'pl'->(m->>'a')::int->>'id'=x->>'id' then length(replace(m->>'g','1','')) else length(replace(m->>'g','0','')) end),0) l
      from jsonb_array_elements(lg->'po') m where not m ? 'bye' and x->>'id' in (lg->'pl'->(m->>'a')::int->>'id',lg->'pl'->(m->>'b')::int->>'id')) g; end if;
  if lg ? 'duo' then   -- the pairs, best first: every game both teams won, playoffs included. Then the people in that order, teammates next to each other
    select jsonb_agg(jsonb_build_object('k',k_,'ids',ids,'w',w_,'po',po_,'t',w_+po_) order by w_+po_ desc,r_ desc,s_ desc,k_) into duo from (select (p->>'pr')::int k_,jsonb_agg(x->'id' order by o) ids,sum((x->>'w')::int)::int w_,max((x->>'r')::int) r_,sum((x->>'s')::numeric) s_,
      sum((select coalesce(sum(length(replace(m->>'g',case when (m->>'a')::int=z.i-1 then '0' else '1' end,''))),0) from jsonb_array_elements(lg->'po') m where not m ? 'bye' and z.i-1 in ((m->>'a')::int,(m->>'b')::int)))::int po_
      from jsonb_array_elements(rws) with ordinality y(x,o) join jsonb_array_elements(lg->'pl') with ordinality z(p,i) on p->>'id'=x->>'id' group by 1) q;
    select jsonb_agg(x order by nr,o) into rws from jsonb_array_elements(rws) with ordinality y(x,o) join jsonb_array_elements(duo) with ordinality e(q,nr) on q->'ids' ? (x->>'id'); end if;
  champ:=rws->0->>'id'; gp:=case when lg ? 'gs' then rtt.tipped(lg) else '{}'::jsonb end;
  st:=(st-'po')||jsonb_build_object('phase','done','deadline',null,'tally',(st->'tally')||(select jsonb_object_agg(u,coalesce((st->'tally'->>u)::int,0)+1) from jsonb_array_elements_text(coalesce(duo->0->'ids',jsonb_build_array(champ))) u),
    'results',(st->'results')||jsonb_build_object('rows',rws,'ties','[]'::jsonb,'champ',champ,'order',(select jsonb_agg(y->'id' order by o) from jsonb_array_elements(rws) with ordinality u(y,o)))||case when duo is null then '{}'::jsonb else jsonb_build_object('duo',duo) end
      ||case when gp='{}'::jsonb then '{}'::jsonb else jsonb_build_object('gp',gp,'gw',(select coalesce(jsonb_agg(key),'[]') from jsonb_each(gp) where (value->>'p')::int>=5 and (value->>'p')::int=(select max((value->>'p')::int) from jsonb_each(gp)))) end);
  if st ? 'fd' then st:=rtt.fd_over(st); end if; st:=jsonb_set(st,'{results,bk}',rtt.record(st)); perform rtt.tell_over(st); return jsonb_set(st,'{results,riv}',rtt.rivals(st));
end $$;
create or replace function rtt.finish(st jsonb) returns jsonb language plpgsql volatile as $$
declare tank boolean:=(st->'settings'->>'tank')::boolean; sg int:=case when tank then -1 else 1 end; m text:=st->'settings'->>'mode';
  p jsonb; q jsonb; ex float; g text; w int; s numeric; luck text:=coalesce(st->'settings'->>'luck','real'); rws jsonb:='[]'; top jsonb; nxt jsonb; ties jsonb:='[]'; i int; a jsonb; b jsonb; aw boolean; hi int; lo int; champ text; pr float;
begin
  if coalesce((st->'settings'->>'league')::boolean,false) and not tank then return rtt.league(st); end if;
  for p in select * from jsonb_array_elements(st->'players') loop
    s:=rtt.rate(p,m); pr:=rtt.winp(s,m,rtt.shift(st->'settings'));
    select count(*) into w from generate_series(1,82) where random()<pr;
    if luck='low' then w:=round((82*pr+(w-82*pr)/2)::numeric); elsif luck='none' then w:=round((82*pr)::numeric); end if;
    select string_agg(case when n<=82-w then 'L' else 'W' end,'' order by random()) into g from generate_series(1,82) n;
    rws:=rws||jsonb_build_object('id',p->>'id','g',g,'w',w,'l',82-w,'s',round(s,2));
  end loop;
  select jsonb_agg(x order by (x->>'w')::int*sg desc,(x->>'s')::numeric*sg desc) into rws from jsonb_array_elements(rws) x;
  select jsonb_agg(x order by o) into top from jsonb_array_elements(rws) with ordinality q(x,o) where x->>'w'=rws->0->>'w';
  while jsonb_array_length(top)>1 loop
    nxt:='[]'; i:=0;
    while i<jsonb_array_length(top) loop
      a:=top->i; b:=top->(i+1);
      if b is null then nxt:=nxt||a; else
        p:=st->'players'->rtt.idx(st,a->>'id'); q:=st->'players'->rtt.idx(st,b->>'id'); ex:=((a->>'s')::float-(b->>'s')::float)/6+rtt.edge((p->>'sys')::int,rtt.hits(p,m),(q->>'sys')::int,rtt.hits(q,m))+rtt.clash(rtt.leans(p->'roster',m,null),rtt.leans(q->'roster',m,null)); aw:=case when luck='none' and ex<>0 then ex>0 else random()<1/(1+exp(-ex*case luck when 'low' then 2 else 1 end)) end; hi:=100+floor(random()*28)::int; lo:=hi-1-floor(random()*12)::int;
        ties:=ties||jsonb_build_object('a',a->>'id','b',b->>'id','sa',case when aw then hi else lo end,'sb',case when aw then lo else hi end);
        nxt:=nxt||case when aw<>tank then a else b end;
      end if; i:=i+2;
    end loop; top:=nxt;
  end loop;
  champ:=top->0->>'id';
  st:=st||jsonb_build_object('phase','done','deadline',null,
    'tally',(st->'tally')||jsonb_build_object(champ,coalesce((st->'tally'->>champ)::int,0)+1),
    'results',jsonb_build_object('at',rtt.ms()+1500,'rows',rws,'ties',ties,'champ',champ,
      'order',jsonb_build_array(champ)||(select coalesce(jsonb_agg(x->>'id' order by o),'[]') from jsonb_array_elements(rws) with ordinality q(x,o) where x->>'id'<>champ)));
  st:=jsonb_set(st,'{results,bk}',rtt.record(st)); perform rtt.tell_over(st); return jsonb_set(st,'{results,riv}',rtt.rivals(st));
end $$;
create or replace function rtt.next(st jsonb, done text) returns jsonb language plpgsql volatile as $$
declare o text[]:=array['start','ban','system','coach','staff']; k text; i int;
begin
  foreach k in array o[array_position(o,done)+1:] loop
    if (case k when 'staff' then rtt.staff_on(st->'settings') else coalesce((st->'settings'->>case k when 'ban' then 'ban' else 'coach' end)::boolean,false) end) then
      if k='staff' then for i in 0..jsonb_array_length(st->'players')-1 loop st:=rtt.staff_deal(st,i); end loop; end if;
      return st||jsonb_build_object('phase',k,'round',0,'deadline',rtt.deadline(st,case when k='staff' then 16500 else 1500 end)); end if; end loop;   -- comparing assistants gets 15 seconds more
  if rtt.auc_on(st->'settings') then return rtt.au_open(st); end if; return rtt.new_round(st,1);
end $$;
create or replace function rtt.hired(st jsonb) returns int[] language sql immutable as $$
  select case when (st->'settings'->>'dupes')::boolean then '{}' else array(select (p->>'coach')::int from jsonb_array_elements(st->'players') p where p->>'coach' is not null)
    ||array(select c::int from jsonb_array_elements(st->'players') p, jsonb_array_elements_text(case when jsonb_typeof(p->'staff')='array' then p->'staff' else '[]' end) c) end $$;
-- Six assistants nobody has hired, and nobody else is looking at if there are enough of them
create or replace function rtt.staff_deal(st jsonb, i int) returns jsonb language plpgsql volatile as $$
declare p jsonb:=st->'players'->i; x jsonb:=st->'settings'; h int[]:=rtt.hired(st); er text[]:=array(select jsonb_array_elements_text(x->'eras')); seen int[]:=array(select c::int from jsonb_array_elements_text(case when jsonb_typeof(p->'as')='object' then p->'as'->'c' else '[]' end) c); held int[]:='{}'; six jsonb;
begin
  if not (x->>'dupes')::boolean then held:=array(select c::int from jsonb_array_elements(st->'players') with ordinality z(q,o), jsonb_array_elements_text(case when jsonb_typeof(q->'as')='object' and jsonb_typeof(q->'staff') is distinct from 'array' then q->'as'->'c' else '[]' end) c where o<>i+1); end if;
  select jsonb_agg(id) into six from (select id from rtt.coaches where mode=case x->>'mode' when 'col' then 'col' else 'nba' end and id<>coalesce((p->>'coach')::int,0) and id<>all(h)
    order by (id=any(seen))::int*4+(id=any(held))::int*2+(cardinality(er)>0 and not eras && er)::int+random()*0.99 limit 6) q;
  return rtt.setp(st,i,'as',jsonb_build_object('c',six,'n',coalesce((p->'as'->>'n')::int,0)+1));
end $$;
create or replace function rtt.staff_free(st jsonb, i int) returns int[] language sql stable as $$ select array(select c::int from jsonb_array_elements_text(st->'players'->i->'as'->'c') c where c::int<>all(rtt.hired(st))) $$;
-- One random era and four random coaches from it
create or replace function rtt.coach_roll(st jsonb, i int) returns jsonb language plpgsql volatile as $$
declare m text:=case st->'settings'->>'mode' when 'col' then 'col' else 'nba' end; h int[]:=rtt.hired(st); er text[]; e text; old text:=st->'players'->i->'cs'->>'e'; c jsonb; kinds int;
begin
  er:=array(select jsonb_array_elements_text(st->'settings'->'eras'));
  select x into e from (select unnest(eras) x, count(*) n from rtt.coaches where mode=m and id<>all(h) group by 1) q where n>=4
    order by (cardinality(er)=0 or x=any(er)) desc, (x is distinct from old) desc, random() limit 1;
  for k in 1..20 loop -- four random coaches, just never four who all run the same thing
    select jsonb_agg(id), count(distinct prime) into c,kinds from (select id,prime from rtt.coaches where mode=m and e=any(eras) and id<>all(h) order by random() limit 4) q; exit when kinds>1; end loop;
  return rtt.setp(st,i,'cs',jsonb_build_object('e',e,'c',c,'n',coalesce((st->'players'->i->'cs'->>'n')::int,0)+1));
end $$;
create or replace function rtt.coach_stuck(st jsonb, i int) returns boolean language sql immutable as $$
  select not exists(select 1 from jsonb_array_elements_text(st->'players'->i->'cs'->'c') c where c::int<>all(rtt.hired(st))) $$;
-- Out of time: a random system, then the best coach on the table (the worst one in tank mode)
create or replace function rtt.auto_plan(st jsonb, i int) returns jsonb language plpgsql volatile as $$
declare p jsonb:=st->'players'->i; cid int;
begin
  if st->>'phase'='staff' then -- the two who know the most systems between them
    if jsonb_typeof(p->'staff')='array' then return st; end if; if cardinality(rtt.staff_free(st,i))<2 then st:=rtt.staff_deal(st,i); end if;
    return rtt.setp(st,i,'staff',(select jsonb_build_array(a.id,b.id) from rtt.coaches a join rtt.coaches b on a.id<b.id where a.id=any(rtt.staff_free(st,i)) and b.id=any(rtt.staff_free(st,i)) order by (select sum(greatest(a.rate[k],b.rate[k])) from generate_series(1,8) k) desc limit 1)); end if;
  if st->>'phase'='system' then return case when p->>'sys' is null then rtt.setp(st,i,'sys',to_jsonb(floor(random()*8)::int)) else st end; end if;
  if p->>'coach' is not null then return st; end if;
  if jsonb_typeof(p->'cs') is distinct from 'object' or rtt.coach_stuck(st,i) then st:=rtt.coach_roll(st,i); end if;
  select id into cid from rtt.coaches where id in (select x::int from jsonb_array_elements_text(st->'players'->i->'cs'->'c') x) and id<>all(rtt.hired(st))
    order by rate[(p->>'sys')::int+1]*case when (st->'settings'->>'tank')::boolean then -1 else 1 end desc limit 1;
  return rtt.log(rtt.setp(st,i,'coach',to_jsonb(cid)),'hire',p->>'id',cid,null);
end $$;
create or replace function rtt.advance(st jsonb) returns jsonb language plpgsql volatile as $$
begin
  if st->>'phase'='bid' then return rtt.au_check(st);
  elsif st->>'phase'='draft' and not exists(select 1 from jsonb_array_elements(st->'players') p where rtt.have(p)<(st->>'round')::int) then
    if (st->>'round')::int<rtt.rounds(st->'settings') then return rtt.new_round(st,(st->>'round')::int+1); else return rtt.finish(st); end if;
  elsif st->>'phase'='ban' and not exists(select 1 from jsonb_array_elements(st->'players') p where not p ? 'ban') then return rtt.next(st,'ban');
  elsif st->>'phase'='system' and not exists(select 1 from jsonb_array_elements(st->'players') p where p->>'sys' is null) then return rtt.next(st,'system');
  elsif st->>'phase'='coach' and not exists(select 1 from jsonb_array_elements(st->'players') p where p->>'coach' is null) then return rtt.next(st,'coach');
  elsif st->>'phase'='staff' and not exists(select 1 from jsonb_array_elements(st->'players') p where jsonb_typeof(p->'staff') is distinct from 'array') then return rtt.next(st,'staff');
  elsif st->>'phase'='trade' then -- offers from people who left are gone
    return rtt.trade_done(jsonb_set(st,'{tr,ask}',(select coalesce(jsonb_agg(a order by o),'[]') from jsonb_array_elements(st->'tr'->'ask') with ordinality z(a,o) where rtt.idx(st,a->>'f') is not null and rtt.idx(st,a->>'t') is not null)));
  elsif st->>'phase'='moment' then return rtt.moment_done(st);
  elsif st->>'phase'='dunk' then return rtt.dunk_check(st);
  elsif st->>'phase'='three' then return rtt.three_check(st);
  elsif st->>'phase'='po' and st->'po' ? 'st' then return rtt.po_step(st,false);
  elsif st->>'phase'='po' and cardinality(rtt.owes(st))=0 then
    if cardinality(rtt.alive(st))=0 or st->'po'->'mv'<>'{}'::jsonb then return rtt.po_next(st); end if;
    if jsonb_typeof(st->'deadline') is distinct from 'number' or (st->>'deadline')::bigint>rtt.ms()+2000 then st:=st||jsonb_build_object('deadline',rtt.ms()+400); end if;
  end if; return st;
end $$;
create or replace function rtt.add_pick(st jsonb, i int, pid int, l jsonb, how text) returns jsonb language plpgsql volatile as $$
declare uid text:=st->'players'->i->>'id';
begin
  st:=rtt.setp(st,i,'roster',l); st:=rtt.setp(st,i,'spin',null);
  st:=rtt.setp(st,i,'picks',(st->'players'->i->'picks')||(jsonb_build_object('id',pid,'r',(st->>'round')::int)||case how when 'auto' then '{"auto":true}'::jsonb when 'steal' then '{"stolen":true}'::jsonb else '{}'::jsonb end));
  if st ? 'fd' then st:=jsonb_set(st,array['fd','men',pid::text],rtt.fd_deal(st->'fd',pid,uid)||jsonb_build_object('u',uid)); end if; return st;
end $$;
create or replace function rtt.auto(st jsonb, i int) returns jsonb language plpgsql volatile as $$
declare o int[]; pid int; r jsonb; n jsonb;
begin
  if rtt.have(st->'players'->i)>=(st->>'round')::int then return st; end if;
  if jsonb_typeof(st->'players'->i->'spin')='object' then o:=rtt.open(st,i); end if;
  if coalesce(cardinality(o),0)=0 then for z in 1..case when st ? 'fd' then 25 else 1 end loop n:=rtt.roll(st,i,'both'); if n is null then return st; end if; st:=n; o:=rtt.open(st,i); exit when cardinality(o)>0; end loop; end if;
  if cardinality(o)=0 and st ? 'fd' then o:=array(select id from rtt.pool where mode='nba' and ovr<=74 and mask=any(rtt.okmasks(st->'players'->i->'roster')) and person<>all(rtt.taken(st,st->'players'->i->>'id')) order by random() limit 4); end if;   -- no money for anybody he landed on, so somebody cheap
  select id into pid from rtt.pool where id=any(o) order by ovr*case when (st->'settings'->>'tank')::boolean then -1 else 1 end desc limit 1;
  r:=rtt.place(st->'players'->i,pid,rtt.bench_on(st->'settings'));
  st:=rtt.setp(rtt.add_pick(st,i,pid,r->'l','auto'),i,'six',r->'six');
  return rtt.log(st,'pick',st->'players'->i->>'id',pid,null);
end $$;

-- ---------- the auction. Same rules and numbers as in js/engine.js ----------
create or replace function rtt.au_gone(st jsonb) returns int[] language sql stable as $$   -- everybody who's on a team, banned, or came up already
  select array(select value::int from jsonb_array_elements_text(st->'bans'))||array(select value::int from jsonb_array_elements_text(coalesce(st->'au'->'seen','[]')))
    ||array(select o.person from jsonb_array_elements(st->'players') pl, jsonb_each_text(coalesce(pl->'roster','{}')||case when pl->>'six' is null then '{}'::jsonb else jsonb_build_object('six',pl->'six') end) r join rtt.pool o on o.id=r.value::int) $$;
create or replace function rtt.au_most(st jsonb, i int) returns int language plpgsql stable as $$   -- the most he can bid on this man, 0 if he can't use him
declare p jsonb:=st->'players'->i; n int:=rtt.rounds(st->'settings')-rtt.have(p);
begin if n<1 or st->'au'->>'id' is null or rtt.place(p,(st->'au'->>'id')::int,rtt.bench_on(st->'settings')) is null then return 0; end if; return (st->'au'->'cash'->>(p->>'id'))::int-(n-1); end $$;
create or replace function rtt.au_open(st jsonb) returns jsonb language plpgsql volatile as $$
declare n int:=jsonb_array_length(st->'players'); i int;
begin
  for i in 0..n-1 loop st:=rtt.setp(st,i,'spin',null); end loop;
  return rtt.au_check(rtt.au_lot(st||jsonb_build_object('phase','bid','round',0,'au',jsonb_build_object('k',0,'of',ceil(n*rtt.rounds(st->'settings')*1.35)::int+1,'cash',(select jsonb_object_agg(p->>'id',100) from jsonb_array_elements(st->'players') p),'seen','[]'::jsonb,'out','{}'::jsonb,'id',null,'v',0,'u',null)),1500));
end $$;
-- The next man comes up, or it's over. Somebody has to be able to use him, two people if two people still have spots
create or replace function rtt.au_lot(st jsonb, wait int) returns jsonb language plpgsql volatile as $$
declare x jsonb:=st->'settings'; bn boolean:=rtt.bench_on(st->'settings'); need int[]; gone int[]; er text[]:=array(select jsonb_array_elements_text(st->'settings'->'eras')); o record; pid int; n int; top int; topn int:=0; t int; at bigint; tm int:=case (x->>'timer')::int when 15 then 7000 when 60 then 14000 else 9000 end; c int; q int;
begin
  need:=array(select (k-1)::int from jsonb_array_elements(st->'players') with ordinality z(p,k) where rtt.have(p)<rtt.rounds(x)); if cardinality(need)=0 or (st->'au'->>'k')::int>=(st->'au'->>'of')::int then return rtt.au_end(st); end if;
  gone:=rtt.au_gone(st);
  for t in 1..14 loop exit when topn>=least(2,cardinality(need));
    select team,era into o from (select distinct team,era from rtt.pool where mode=x->>'mode' and (cardinality(er)=0 or era=any(er))) z order by random() limit 1;
    select count(*) into c from rtt.pool where mode=x->>'mode' and team=o.team and era=o.era and person<>all(gone); continue when c=0;
    select id into pid from rtt.pool where mode=x->>'mode' and team=o.team and era=o.era and person<>all(gone) order by ovr desc, id offset least(c-1,case when random()<0.87 then 0 else 1 end) limit 1;
    n:=0; foreach q in array need loop if rtt.place(st->'players'->q,pid,bn) is not null then n:=n+1; end if; end loop; if n>topn then topn:=n; top:=pid; end if; end loop;
  if top is null then return rtt.au_end(st); end if; at:=rtt.ms()+wait;
  return st||jsonb_build_object('deadline',at+tm,'au',(st->'au')||jsonb_build_object('k',(st->'au'->>'k')::int+1,'id',top,'v',0,'u',null,'out','{}'::jsonb,'at',at));
end $$;
create or replace function rtt.au_award(st jsonb, i int, pid int, v int, bin boolean) returns jsonb language plpgsql volatile as $$
declare l jsonb:=rtt.place(st->'players'->i,pid,rtt.bench_on(st->'settings')); p jsonb;
begin
  p:=(st->'players'->i)||jsonb_build_object('roster',l->'l','six',l->'six'); p:=p||jsonb_build_object('picks',(p->'picks')||jsonb_build_array(jsonb_build_object('id',pid,'r',rtt.have(p),'v',v)||case when bin then '{"bin":1}'::jsonb else '{}'::jsonb end));
  return rtt.log(jsonb_set(st,array['players',i::text],p),case when bin then 'bin' else 'sold' end,p->>'id',pid,v::text);
end $$;
create or replace function rtt.au_hammer(st jsonb) returns jsonb language plpgsql volatile as $$   -- sold, or nobody wanted him. Then the next man
declare au jsonb:=st->'au'; u text:=au->>'u'; i int:=rtt.idx(st,au->>'u'); v int:=(au->>'v')::int; pid int:=(au->>'id')::int;
begin
  if i is not null then st:=rtt.au_award(st,i,pid,v,false); st:=jsonb_set(st,'{au}',au||jsonb_build_object('cash',(au->'cash')||jsonb_build_object(u,(au->'cash'->>u)::int-v),'last',jsonb_build_object('id',pid,'u',u,'v',v)));
  else st:=jsonb_set(st,'{au}',au||jsonb_build_object('seen',(au->'seen')||to_jsonb((select person from rtt.pool where id=pid)),'last',jsonb_build_object('id',pid))); end if;
  return rtt.au_lot(st,case when i is null then 1300 else 1900 end);
end $$;
create or replace function rtt.au_check(st jsonb) returns jsonb language plpgsql volatile as $$   -- sold as soon as nobody else can or wants to go higher. Nobody waits for people who closed the game
declare au jsonb; i int; p jsonb; busy boolean;
begin
  loop au:=st->'au'; busy:=false; if au->>'u' is not null and rtt.idx(st,au->>'u') is null then au:=au||'{"u":null,"v":0}'::jsonb; st:=st||jsonb_build_object('au',au,'deadline',greatest((st->>'deadline')::bigint,rtt.ms()+5000)); end if;   -- whoever was in front left the room
  for i in 0..jsonb_array_length(st->'players')-1 loop p:=st->'players'->i;
    if p->>'id' is distinct from au->>'u' and not au->'out' ? (p->>'id') and not coalesce((p->>'away')::boolean,false) and rtt.au_most(st,i)>(au->>'v')::int then busy:=true; exit; end if; end loop;
  if busy then return st; end if; st:=rtt.au_hammer(st); if st->>'phase'<>'bid' then return st; end if; end loop;
end $$;
create or replace function rtt.au_sell(st jsonb) returns jsonb language plpgsql volatile as $$ begin st:=rtt.au_hammer(st); return case when st->>'phase'='bid' then rtt.au_check(st) else st end; end $$;   -- time's up
create or replace function rtt.au_end(st jsonb) returns jsonb language plpgsql volatile as $$   -- the bargain bin fills the empty spots
declare x jsonb:=st->'settings'; er text[]:=array(select jsonb_array_elements_text(st->'settings'->'eras')); r int[]:=case x->>'mode' when 'star' then array[80,84] when 'col' then array[75,80] else array[71,77] end; i int; pid int; ok int[]; any_ boolean; gone int[];
begin
  for i in 0..jsonb_array_length(st->'players')-1 loop while rtt.have(st->'players'->i)<rtt.rounds(x) loop
    ok:=rtt.okmasks(st->'players'->i->'roster'); any_:=rtt.anybody(st,i); gone:=rtt.au_gone(jsonb_set(st,'{au,seen}','[]'));
    select id into pid from rtt.pool where mode=x->>'mode' and person<>all(gone) and (any_ or mask=any(ok)) order by (ovr between r[1] and r[2] and (cardinality(er)=0 or era=any(er))) desc, random() limit 1;
    st:=rtt.au_award(st,i,pid,0,true); end loop; end loop;
  return rtt.finish((st-'au')||'{"deadline":null}'::jsonb);
end $$;

-- ---------- rooms ----------
create or replace function rtt.members(st jsonb) returns uuid[] language sql immutable as $$
  select array(select (x->>'id')::uuid from jsonb_array_elements((st->'players')||(st->'watchers')) x) $$;
create or replace function rtt.lock(rid uuid) returns jsonb language plpgsql volatile as $$
declare st jsonb;
begin
  select state into st from public.rooms where id=rid and rtt.me()=any(members) for update;
  if st is null then raise exception 'GONE' using errcode='P0001'; end if; return st;
end $$;
create or replace function rtt.save(rid uuid, st jsonb) returns jsonb language plpgsql volatile as $$
begin
  st:=jsonb_set(st,'{v}',to_jsonb((st->>'v')::int+1));
  update public.rooms set state=st, v=(st->>'v')::int, members=rtt.members(st), updated_at=now() where id=rid;
  return jsonb_build_object('state',st,'now',rtt.ms());
end $$;
create or replace function rtt.host(st jsonb) returns void language plpgsql stable as $$
  begin if st->>'host'<>auth.uid()::text then raise exception 'Only the host can do that' using errcode='P0001'; end if; end $$;
create or replace function rtt.turn(st jsonb) returns int language plpgsql stable as $$
declare i int:=rtt.idx(st,auth.uid()::text);
begin
  if i is null then raise exception 'You are watching this one' using errcode='P0001'; end if;
  if st->>'phase'<>'draft' then raise exception 'The draft is over' using errcode='P0001'; end if;
  if rtt.have(st->'players'->i)>=(st->>'round')::int then raise exception 'You already picked this round' using errcode='P0001'; end if;
  return i;
end $$;
create or replace function rtt.clean(x jsonb) returns jsonb language plpgsql immutable as $$
declare m text:=coalesce(x->>'mode','nba'); t int:=coalesce((x->>'timer')::int,30); r int:=coalesce((x->>'respins')::int,1); er jsonb; lk text:=coalesce(x->>'luck','real'); dy int;
begin
  if x->>'game'='three' then r:=coalesce((x->>'rounds')::int,3); return jsonb_build_object('game','three','mode','nba','timer',30,'eras','[]'::jsonb,'rounds',case when r in (1,3,5) then r else 3 end,'cut',coalesce((x->>'cut')::boolean,false),'sway',coalesce((x->>'sway')::boolean,true)); end if;   -- a three-point contest is a room of its own
  if x->>'game'='dunk' then r:=coalesce((x->>'rounds')::int,2); return jsonb_build_object('game','dunk','mode','nba','timer',30,'eras','[]'::jsonb,'rounds',case when r in (1,2,3) then r else 2 end); end if;
  if lk not in ('real','low','none') then lk:='real'; end if;
  if m not in ('nba','star','col') then m:='nba'; end if; if t not in (0,15,20,30,60) then t:=30; end if; if r not in (-1,0,1) then r:=1; end if;
  select coalesce(jsonb_agg(distinct e),'[]') into er from jsonb_array_elements_text(case when jsonb_typeof(x->'eras')='array' then x->'eras' else '[]' end) e
    where e=any(case when m='col' then array['LEG','2000','2010','2020'] else array['1960','1970','1980','1990','2000','2010','2020'] end);
  dy:=case when coalesce(x->>'dyn','0') in ('3','5','10') then (x->>'dyn')::int else 0 end; if dy>0 then m:='nba'; er:='[]'; end if;
  return jsonb_build_object('mode',m,'timer',t,'respins',r,'eras',er,'stats',coalesce((x->>'stats')::boolean,true),'dupes',coalesce((x->>'dupes')::boolean,false),
    'ban',coalesce((x->>'ban')::boolean,false),'steal',coalesce((x->>'steal')::boolean,false),'tank',coalesce((x->>'tank')::boolean,false),'luck',lk,'coach',coalesce((x->>'coach')::boolean,true),'league',coalesce((x->>'league')::boolean,true),'moves',x ? 'staff' and coalesce((x->>'moves')::boolean,true),'staff',coalesce((x->>'staff')::boolean,false),'trade',coalesce((x->>'trade')::boolean,false),'clutch',coalesce((x->>'clutch')::boolean,false),'guess',coalesce((x->>'guess')::boolean,false),'bo',case when x->>'bo' in ('1','3') then (x->>'bo')::int else 7 end,'cup',coalesce((x->>'cup')::boolean,false),'contest',coalesce((x->>'contest')::boolean,false),'moments',coalesce((x->>'moments')::boolean,false),'bench',coalesce((x->>'bench')::boolean,false),'inj',coalesce((x->>'inj')::boolean,false),'auction',coalesce((x->>'auction')::boolean,false),'duo',coalesce((x->>'duo')::boolean,false),'dyn',dy)   -- a page that hasn't been refreshed yet doesn't know the new playoffs
    ||case when dy>0 then '{"stats":true,"dupes":false,"ban":false,"steal":false,"tank":false,"coach":true,"league":true,"cup":false,"bench":false,"inj":false,"auction":false,"duo":false}'::jsonb else '{}'::jsonb end;   -- a dynasty has rules of its own
end $$;
create or replace function rtt.seen(rid uuid) returns void language sql volatile as $$
  insert into rtt.room_seen(room,uid,at) values(rid,auth.uid(),now()) on conflict(room,uid) do update set at=now() $$;
create or replace function rtt.person(u uuid) returns jsonb language plpgsql stable as $$
declare p public.profiles; begin select * into p from public.profiles where id=u; if p.id is null then raise exception 'Pick a name first' using errcode='P0001'; end if;
  return jsonb_strip_nulls(jsonb_build_object('id',p.id,'name',p.username,'guest',p.guest,'tn',p.team,'tc',p.color,'w',nullif(p.wear,'{}'::jsonb))); end $$;
create or replace function rtt.promote(st jsonb) returns jsonb language plpgsql immutable as $$
declare w jsonb; k jsonb:='[]';
begin
  for w in select * from jsonb_array_elements(st->'watchers') loop
    if jsonb_array_length(st->'players')<8 then st:=jsonb_set(st,'{players}',(st->'players')||jsonb_build_array(w)); else k:=k||jsonb_build_array(w); end if; end loop;
  return jsonb_set(st,'{watchers}',k);
end $$;

create or replace function public.room_create(settings jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); me jsonb:=rtt.person(u); c text; rid uuid; st jsonb; tries int:=0;
begin
  if (me->>'guest')::boolean then perform rtt.fail('Guests can join rooms but not create them'); end if;
  delete from public.rooms where updated_at<now()-case when state ? 'fd' and not state->'fd' ? 'over' then interval '30 days' else interval '1 day' end;   -- a dynasty waits for a month
  loop
    select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ',1+floor(random()*23)::int,1),'') into c from generate_series(1,5);
    exit when not exists(select 1 from public.rooms where code=c); tries:=tries+1; if tries>50 then perform rtt.fail('Try again'); end if;
  end loop;
  st:=jsonb_build_object('v',1,'code',c,'phase','lobby','game',0,'host',u,'settings',rtt.clean(settings),'players',jsonb_build_array(me),'watchers','[]'::jsonb,'tally','{}'::jsonb,'bans','[]'::jsonb,'log','[]'::jsonb);
  insert into public.rooms(code,members,state) values(c,array[u],st) returning id into rid;
  perform rtt.seen(rid); return jsonb_build_object('id',rid,'state',st,'now',rtt.ms());
end $$;
create or replace function public.room_join(c text) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); me jsonb:=rtt.person(u); rid uuid; st jsonb;
begin
  select id,state into rid,st from public.rooms where code=upper(trim(c)) for update;
  if rid is null then perform rtt.fail('No room with that code. Check it and try again.'); end if;
  delete from public.invites where room=rid and to_id=u; perform rtt.seen(rid);
  if u=any(rtt.members(st)) then return jsonb_build_object('id',rid,'state',st,'now',rtt.ms()); end if;
  if exists(select 1 from public.blocks where by_id=(st->>'host')::uuid and who=u) then perform rtt.fail('You can''t join this room'); end if;
  if st->>'phase'='lobby' and jsonb_array_length(st->'players')<8 then st:=jsonb_set(st,'{players}',(st->'players')||jsonb_build_array(me));
  elsif jsonb_array_length(st->'watchers')<12 then st:=jsonb_set(st,'{watchers}',(st->'watchers')||jsonb_build_array(me));
  else perform rtt.fail('That room is full'); end if;
  if st->>'phase'='lobby' then st:=st||jsonb_build_object('riv',rtt.rivals(st-'results')); end if; return rtt.save(rid,st)||jsonb_build_object('id',rid);
end $$;
create or replace function rtt.drop_player(rid uuid, st jsonb, u text) returns jsonb language plpgsql volatile as $$
begin
  st:=jsonb_set(st,'{players}',(select coalesce(jsonb_agg(x order by o),'[]') from jsonb_array_elements(st->'players') with ordinality q(x,o) where x->>'id'<>u));
  st:=jsonb_set(st,'{watchers}',(select coalesce(jsonb_agg(x order by o),'[]') from jsonb_array_elements(st->'watchers') with ordinality q(x,o) where x->>'id'<>u));
  if jsonb_array_length(st->'players')=0 then
    if st->>'phase' in ('lobby','done') and jsonb_array_length(st->'watchers')>0 then st:=rtt.promote(st); else delete from public.rooms where id=rid; return null; end if;
  end if;
  if st->>'host'=u then st:=jsonb_set(st,'{host}',coalesce((select x->'id' from jsonb_array_elements(st->'players') x where not coalesce((x->>'away')::boolean,false) limit 1),st->'players'->0->'id')); end if;
  return rtt.advance(st);
end $$;
create or replace function public.room_leave(rid uuid) returns void language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid);
begin delete from rtt.room_seen where room=rid and uid=auth.uid(); st:=rtt.drop_player(rid,st,auth.uid()::text); if st is not null then perform rtt.save(rid,st); end if; end $$;
create or replace function public.room_kick(rid uuid, who uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid);
begin perform rtt.host(st); if who=auth.uid() then perform rtt.fail('Use Leave instead'); end if; return rtt.save(rid,rtt.drop_player(rid,st,who::text)); end $$;
create or replace function public.room_settings(rid uuid, settings jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid);
begin perform rtt.host(st); if st->>'phase'<>'lobby' then perform rtt.fail('Finish this game first'); end if; return rtt.save(rid,jsonb_set(st,'{settings}',rtt.clean((st->'settings')||settings))); end $$;
create or replace function public.room_lobby(rid uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid);
begin perform rtt.host(st); if st->>'phase'<>'done' and not (st->>'phase'='summer' and st ? 'fd') then perform rtt.fail('Finish this game first'); end if; st:=(rtt.promote(st)-'fd'-'sum')||'{"phase":"lobby"}'; return rtt.save(rid,st||jsonb_build_object('riv',rtt.rivals(st-'results'))); end $$;
create or replace function rtt.pair_up(st jsonb) returns jsonb language plpgsql stable as $$   -- 2 v 2: which pair everybody is in. Whoever chose one keeps it, the others fill the gaps in order. Same as pairUp() in js/engine.js
declare n int:=jsonb_array_length(st->'players'); i int; k int; c int[]; o int[]:='{}';
begin
  if not rtt.duo_on(st->'settings') then for i in 0..n-1 loop st:=jsonb_set(st,array['players',i::text],(st->'players'->i)-'pr'); end loop; return st; end if;
  if n<4 or n%2=1 then perform rtt.fail('2 v 2 needs 4, 6 or 8 people'); end if; c:=array_fill(0,array[n/2]);
  for i in 0..n-1 loop k:=case when jsonb_typeof(st->'players'->i->'pr')='number' then (st->'players'->i->>'pr')::int end; if k between 0 and n/2-1 and c[k+1]<2 then c[k+1]:=c[k+1]+1; else k:=null; end if; o:=o||k; end loop;
  for i in 0..n-1 loop if o[i+1] is null then k:=(select min(nr) from unnest(c) with ordinality z(y,nr) where y<2); c[k]:=c[k]+1; o[i+1]:=k-1; end if; st:=rtt.setp(st,i,'pr',to_jsonb(o[i+1])); end loop; return st;
end $$;
create or replace function public.room_pair(rid uuid, k int) returns jsonb language plpgsql security definer set search_path='' as $$   -- in the lobby: join pair k
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,auth.uid()::text);
begin
  if st->>'phase'<>'lobby' or i is null or k is null or k not between 0 and 3 then perform rtt.fail('Too late to change that'); end if;
  if (select count(*) from jsonb_array_elements(st->'players') p where p->>'pr'=k::text and p->>'id'<>auth.uid()::text)>1 then perform rtt.fail('That pair is full'); end if; return rtt.save(rid,rtt.setp(st,i,'pr',to_jsonb(k)));
end $$;
create or replace function public.room_start(rid uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int; r jsonb; gw jsonb:=coalesce(st->'results'->'gw','[]');
begin
  perform rtt.host(st); if st->>'phase' not in ('lobby','done') then perform rtt.fail('Already started'); end if; if st->>'phase'='done' and st ? 'fd' and not st->'fd' ? 'over' then perform rtt.fail('Your dynasty isn''t over. Refresh the page and go on to the summer'); end if;
  st:=rtt.promote(st); if jsonb_array_length(st->'players')<2 then perform rtt.fail('You need at least 2 players'); end if;
  perform rtt.tell(a,'start',auth.uid(),(rtt.person(auth.uid())->>'name')||' started the game','They''re waiting for you in room '||(st->>'code')||'.','?room='||(st->>'code')) from rtt.away(st) a where a<>auth.uid();
  if coalesce(st->'settings'->>'game','') not in ('three','dunk') then st:=rtt.pair_up(st); end if;
  if st->'settings'->>'game'='dunk' then return rtt.save(rid,rtt.dunk_open((st-'results')||jsonb_build_object('game',(st->>'game')::int+1))); end if;
  if st->'settings'->>'game'='three' then
    st:=(st-'results')||jsonb_build_object('game',(st->>'game')::int+1); return rtt.save(rid,rtt.three_open(st,(select jsonb_agg(p->'id' order by o) from jsonb_array_elements(st->'players') with ordinality z(p,o)),'{"hist":[]}')); end if;
  r:=st->'settings'->'respins';
  st:=(st-'results'-'po'-'tr'-'th'-'ms'-'au'-'fd'-'sum')||jsonb_build_object('game',(st->>'game')::int+1,'bans','[]'::jsonb,'log','[]'::jsonb);
  if coalesce((st->'settings'->>'dyn')::int,0)>0 then st:=st||jsonb_build_object('fd',jsonb_build_object('z',floor(random()*1000000)::int,'y',1,'n',(st->'settings'->>'dyn')::int,'men','{}'::jsonb,'hist','[]'::jsonb,'pts','{}'::jsonb,'dead','{}'::jsonb,'sc','{}'::jsonb)); end if;
  for i in 0..jsonb_array_length(st->'players')-1 loop
    st:=jsonb_set(st,array['players',i::text],((st->'players'->i)-'ban'-'sys'-'coach'-'staff'-'r0'-'fm'-'hot'-'mo'-'six0'-'dy')||jsonb_build_object('cs',null,'rc',r,'as',null,'ra',r,'roster','{}'::jsonb,'six',null,'picks','[]'::jsonb,'spin',null,'rt',r,'re',r,'steal',st->'settings'->'steal','xr',case when gw ? (st->'players'->i->>'id') and (r#>>'{}')::int>=0 then 1 else 0 end));
  end loop;
  st:=rtt.next(st||jsonb_build_object('riv',rtt.rivals(st)),'start');
  return rtt.save(rid,st);
end $$;
create or replace function public.room_summer(rid uuid) returns jsonb language plpgsql security definer set search_path='' as $$   -- a dynasty: the season is over, on to the next summer
declare st jsonb:=rtt.lock(rid);
begin
  perform rtt.host(st); if st->>'phase'<>'done' or not st ? 'fd' or st->'fd' ? 'over' then perform rtt.fail('It isn''t summer yet'); end if; st:=rtt.fd_summer(st);
  perform rtt.tell(a,'start',auth.uid(),'It''s summer in your dynasty','Season '||(st->'fd'->>'y')||' is over. Sort out your contracts for the next one.','?room='||(st->>'code')) from rtt.away(st) a where a<>auth.uid(); return rtt.save(rid,st);
end $$;
-- Before the first draft: eyes (v = which scouts, 0 to 3). In the draft: slp (go to the man your elite scout found)
-- The summer. act: sys (v = system) | look, hire (v = coach) | scout, staff (v = two assistants) | ok (v = what happens with every man: k keep, r release, 1 to 4 a new deal, 0 let go, and sc = your scouts for next season) | wait (not ready after all) | go (the host starts the season)
create or replace function public.room_dyn(rid uuid, act text, v jsonb default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text; i int:=rtt.idx(st,u); p jsonb:=st->'players'->i; h int[]; b jsonb; ids int[]; own jsonb; x jsonb;
begin
  if i is null then perform rtt.fail('You are watching this one'); end if;
  if act='eyes' then if not st ? 'fd' or not st->'fd' ? 'sc' or (st->'fd'->>'y')::int<>1 or st->>'phase' not in ('system','coach','staff') then perform rtt.fail('Too late to change your scouts'); end if;
    if jsonb_typeof(v) is distinct from 'number' or (v#>>'{}')::numeric not in (0,1,2,3) then perform rtt.fail('Pick your scouts'); end if; return rtt.save(rid,jsonb_set(st,array['fd','sc',u],v)); end if;
  if act='slp' then i:=rtt.turn(st); x:=st->'fd'->'slp'->u; if coalesce(jsonb_typeof(x),'null')<>'number' then perform rtt.fail('Your scouts have nobody for you'); end if; st:=jsonb_set(jsonb_set(st,array['fd','slp',u],'null'),array['fd','slpd',u],x);
    st:=rtt.setp(st,i,'spin',(select jsonb_build_object('t',team,'e',era,'n',coalesce((st->'players'->i->'spin'->>'n')::int,0)+1,'k','both') from rtt.pool where id=(x#>>'{}')::int)); if not (x#>>'{}')::int=any(rtt.open(st,i)) then perform rtt.fail('You can''t sign him any more'); end if;
    return rtt.save(rid,st); end if;
  if st->>'phase'<>'summer' then perform rtt.fail('The summer is over'); end if; h:=rtt.hired(st);
  if act='go' then perform rtt.host(st); if exists(select 1 from jsonb_array_elements(st->'players') q where not st->'sum'->'ok' ? (q->>'id')) then perform rtt.fail('Not everybody is ready yet'); end if;
    perform rtt.tell(a,'start',auth.uid(),(rtt.person(auth.uid())->>'name')||' started season '||((st->'fd'->>'y')::int+1),'They''re waiting for you in room '||(st->>'code')||'.','?room='||(st->>'code')) from rtt.away(st) a where a<>auth.uid(); return rtt.save(rid,rtt.fd_next(st));
  elsif act='wait' then st:=st #- array['sum','ok',u];
  elsif act='ok' then b:=rtt.fd_books(st,i,coalesce(v,'{}')); if not (b->>'ok')::boolean then perform rtt.fail('You''re over the salary cap'); end if; st:=jsonb_set(st,array['sum','ok',u],b);
    if not exists(select 1 from jsonb_array_elements(st->'players') q where not st->'sum'->'ok' ? (q->>'id')) then perform rtt.tell(a,'start',auth.uid(),'Everybody''s ready','Season '||((st->'fd'->>'y')::int+1)||' of your dynasty can start.','?room='||(st->>'code')) from rtt.away(st) a where a<>auth.uid(); end if;
  elsif act='sys' then if jsonb_typeof(v) is distinct from 'number' or (v#>>'{}')::numeric not in (0,1,2,3,4,5,6,7) then perform rtt.fail('Pick a system'); end if; st:=rtt.setp(st,i,'sys',v);
  elsif act='look' then if not st->'sum'->'co' ? u then st:=jsonb_set(st,array['sum','co',u],rtt.coach_roll(st,i)->'players'->i->'cs'); end if;
  elsif act='hire' then x:=st->'sum'->'co'->u; if x is null or st->'sum'->'mv' ? u or jsonb_typeof(v) is distinct from 'number' or not x->'c' @> v then perform rtt.fail('He is not one of your options'); end if; if (v#>>'{}')::int=any(h) then perform rtt.fail('HIRED'); end if;
    st:=jsonb_set(rtt.setp(rtt.setp(st,i,'coach',v),i,'cs',x),array['sum','mv',u],'1');
  elsif act='scout' then if not st->'sum'->'as' ? u and rtt.staff_on(st->'settings') then st:=jsonb_set(st,array['sum','as',u],jsonb_build_object('own',p->'staff','c',(select coalesce(jsonb_agg(id),'[]') from (select id from rtt.coaches where mode='nba' and id<>all(h||array(select c::int from jsonb_array_elements_text(coalesce(st->'sum'->'co'->u->'c','[]')) c)) order by random() limit 6) q))); end if;
  elsif act='staff' then x:=st->'sum'->'as'->u; if x is null or jsonb_typeof(v) is distinct from 'array' then perform rtt.fail('Pick two of these'); end if; ids:=array(select c::int from jsonb_array_elements_text(v) c); own:=(x->'own')||(x->'c');
    if cardinality(ids)<>2 or ids[1]=ids[2] or not own @> v or (p->>'coach')::int=any(ids) then perform rtt.fail('Pick two of these'); end if; if exists(select 1 from unnest(ids) c where c=any(h) and not p->'staff' @> to_jsonb(c)) then perform rtt.fail('HIRED'); end if; st:=rtt.setp(st,i,'staff',v);
  else perform rtt.fail('Unknown'); end if;
  return rtt.save(rid,st);
end $$;
create or replace function public.my_dynasties() returns jsonb language plpgsql security definer set search_path='' as $$   -- the ones you're still in the middle of
declare u uuid:=rtt.me();
begin return (select coalesce(jsonb_agg(jsonb_build_object('code',r.code,'y',r.state->'fd'->'y','n',r.state->'fd'->'n','phase',r.state->'phase','host',r.state->>'host'=u::text,'ready',coalesce(r.state->'sum'->'ok' ? u::text,false),'all',(select bool_and(coalesce(r.state->'sum'->'ok' ? (p->>'id'),false)) from jsonb_array_elements(r.state->'players') p),
  'who',(select coalesce(jsonb_agg(p->'name' order by o),'[]') from jsonb_array_elements(r.state->'players') with ordinality z(p,o) where p->>'id'<>u::text)) order by r.updated_at desc),'[]') from public.rooms r where u=any(r.members) and r.state ? 'fd' and not r.state->'fd' ? 'over' and rtt.idx(r.state,u::text) is not null); end $$;
create or replace function public.room_ban(rid uuid, pid int) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,auth.uid()::text); pr int;
begin
  if i is null or st->>'phase'<>'ban' or st->'players'->i ? 'ban' then perform rtt.fail('Too late to ban'); end if;
  if pid is not null then
    select person into pr from rtt.pool where id=pid and mode=st->'settings'->>'mode'; if pr is null then perform rtt.fail('He is not in this mode'); end if;
    if not (st->'bans') @> to_jsonb(pr) then st:=jsonb_set(st,'{bans}',(st->'bans')||to_jsonb(pr)); end if; st:=rtt.log(st,'ban',auth.uid()::text,pid,null);
  end if;
  return rtt.save(rid,rtt.advance(rtt.setp(st,i,'ban',to_jsonb(coalesce(pid,0)))));
end $$;
create or replace function public.room_system(rid uuid, sys int) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,auth.uid()::text);
begin
  if i is null or st->>'phase'<>'system' or st->'players'->i->>'sys' is not null then perform rtt.fail('Too late to change your system'); end if;
  if sys is null or sys not between 0 and 7 then perform rtt.fail('Pick a system'); end if;
  return rtt.save(rid,rtt.advance(rtt.setp(st,i,'sys',to_jsonb(sys))));
end $$;
create or replace function public.room_coach_spin(rid uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,auth.uid()::text); c int;
begin
  if i is null or st->>'phase'<>'coach' or st->'players'->i->>'coach' is not null then perform rtt.fail('You already have a coach'); end if;
  if jsonb_typeof(st->'players'->i->'cs')='object' and not rtt.coach_stuck(st,i) then
    c:=(st->'players'->i->>'rc')::int; if c=0 then perform rtt.fail('No coach respin left'); end if; if c>0 then st:=rtt.setp(st,i,'rc',to_jsonb(c-1)); end if; end if;
  return rtt.save(rid,rtt.coach_roll(st,i));
end $$;
create or replace function public.room_hire(rid uuid, cid int) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,auth.uid()::text);
begin
  if i is null or st->>'phase'<>'coach' or st->'players'->i->>'coach' is not null then perform rtt.fail('You already have a coach'); end if;
  if cid is null or not coalesce(st->'players'->i->'cs'->'c' @> to_jsonb(cid),false) then perform rtt.fail('He is not one of your options'); end if;
  if cid=any(rtt.hired(st)) then perform rtt.fail('HIRED'); end if;
  return rtt.save(rid,rtt.advance(rtt.log(rtt.setp(st,i,'coach',to_jsonb(cid)),'hire',auth.uid()::text,cid,null)));
end $$;
create or replace function public.room_staff_spin(rid uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,auth.uid()::text); c int;
begin
  if i is null or st->>'phase'<>'staff' or jsonb_typeof(st->'players'->i->'staff')='array' then perform rtt.fail('You already have your assistants'); end if;
  if cardinality(rtt.staff_free(st,i))>1 then c:=(st->'players'->i->>'ra')::int; if c=0 then perform rtt.fail('No respin left for assistants'); end if; if c>0 then st:=rtt.setp(st,i,'ra',to_jsonb(c-1)); end if; end if;
  return rtt.save(rid,rtt.staff_deal(st,i));
end $$;
create or replace function public.room_staff(rid uuid, ids int[]) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,auth.uid()::text);
begin
  if i is null or st->>'phase'<>'staff' or jsonb_typeof(st->'players'->i->'staff')='array' then perform rtt.fail('You already have your assistants'); end if;
  if ids is null or cardinality(ids)<>2 or ids[1] is null or ids[2] is null or ids[1]=ids[2] or not coalesce(st->'players'->i->'as'->'c' @> to_jsonb(ids),false) then perform rtt.fail('Hire two of these six'); end if;
  if ids && rtt.hired(st) then perform rtt.fail('HIRED'); end if;
  return rtt.save(rid,rtt.advance(rtt.setp(st,i,'staff',to_jsonb(ids))));
end $$;
-- Trade deadline. act: done | shop (one search for players who fix what the system is missing) | deal (k = which phone call) | ask (who, x = your man, y = theirs) | yes, no (k = which question) | six (the sixth man starts for x from now on. It isn't a trade, so it doesn't use one up)
create or replace function public.room_trade(rid uuid, act text, k int default null, who uuid default null, x int default null, y int default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text; lg jsonb:=st->'results'->'lg'; i int; j int; o jsonb; q jsonb; n jsonb;
begin
  if st->>'phase'<>'trade' or rtt.idx(st,u) is null then perform rtt.fail('The trade deadline has passed'); end if;
  select (z-1)::int into i from jsonb_array_elements(lg->'pl') with ordinality w(p,z) where p->>'id'=u;
  if act='done' then st:=jsonb_set(st,array['tr','done',u],'1');
  elsif act='shop' then if st->'tr'->'sh' ? u then perform rtt.fail('You only get one search'); end if;
    o:=rtt.offers(st,i,true,array(select (z->>'y')::int from jsonb_each(st->'tr'->'of') e, jsonb_array_elements(e.value) z where e.key=u or rtt.kept_for(st,u,(z->>'y')::int) is not null)); st:=jsonb_set(jsonb_set(st,array['tr','sh',u],to_jsonb(jsonb_array_length(o))),array['tr','of',u],(st->'tr'->'of'->u)||o);
  elsif act='deal' then o:=st->'tr'->'of'->u->k; if o is null then perform rtt.fail('That deal is gone'); end if; if coalesce((st->'tr'->'n'->>u)::int,0)>1 then perform rtt.fail('You''ve made both your trades'); end if;
    n:=rtt.swap(st,i,(o->>'j')::int,(o->>'x')::int,(o->>'y')::int); if n is null then perform rtt.fail('That deal is gone'); end if; st:=n;
  elsif act='six' then o:=lg->'pl'->i; if o->>'six' is null then perform rtt.fail('You don''t have a sixth man'); end if; q:=rtt.swap_in(o->'roster',x,(o->>'six')::int,null); if q is null then perform rtt.fail('He can''t play there'); end if;
    n:=jsonb_build_object('r0',coalesce(o->'r0',o->'roster'),'six0',coalesce(o->'six0',o->'six'),'roster',q,'six',x); st:=jsonb_set(st,array['results','lg','pl',i::text],o||n); st:=jsonb_set(st,array['players',rtt.idx(st,u)::text],(st->'players'->rtt.idx(st,u))||n);
    st:=jsonb_set(st,'{tr,ask}',(select coalesce(jsonb_agg(a order by z),'[]') from jsonb_array_elements(st->'tr'->'ask') with ordinality w(a,z) where (a->>'x')::int<>room_trade.x and (a->>'y')::int<>room_trade.x));
  elsif act='ai' then -- a trade with one of the other teams in the league: k = the team
    if k is null or k<jsonb_array_length(lg->'pl') or k>15 then perform rtt.fail('Unknown team'); end if; if coalesce((st->'tr'->'n'->>u)::int,0)>1 then perform rtt.fail('You''ve made both your trades'); end if;
    if rtt.kept_for(st,u,y) is not null then perform rtt.fail('Somebody else has an offer for him'); end if; if rtt.takes(st,i,k,x,y)<1 then perform rtt.fail('They said no'); end if;
    n:=rtt.swap(st,i,k,x,y); if n is null then perform rtt.fail('That deal is gone'); end if; st:=n;
  elsif act='ask' then
    select (z-1)::int into j from jsonb_array_elements(lg->'pl') with ordinality w(p,z) where p->>'id'=who::text; if j is null or j=i or rtt.idx(st,who::text) is null then perform rtt.fail('They already left'); end if;
    if not rtt.mates_free(st,i,j) then if coalesce((st->'tr'->'n'->>u)::int,0)>1 then perform rtt.fail('You''ve made both your trades'); end if; if coalesce((st->'tr'->'n'->>(who::text))::int,0)>1 then perform rtt.fail('They''ve made both their trades'); end if; end if;
    if rtt.swap_in(lg->'pl'->i->'roster',x,y,(lg->'pl'->i->>'six')::int) is null or rtt.swap_in(lg->'pl'->j->'roster',y,x,(lg->'pl'->j->>'six')::int) is null then perform rtt.fail('That trade leaves somebody without a full lineup'); end if;
    st:=jsonb_set(st,'{tr}',(st->'tr')||jsonb_build_object('k',(st->'tr'->>'k')::int+1,'ask',(select coalesce(jsonb_agg(a order by z),'[]') from jsonb_array_elements(st->'tr'->'ask') with ordinality w(a,z) where a->>'f'<>u)||jsonb_build_array(jsonb_build_object('id',(st->'tr'->>'k')::int+1,'f',u,'t',who,'x',x,'y',y))));
  elsif act in ('yes','no') then
    select a into q from jsonb_array_elements(st->'tr'->'ask') a where (a->>'id')::int=k and (a->>'t'=u or act='no' and a->>'f'=u); if q is null then perform rtt.fail('That offer is gone'); end if;
    st:=jsonb_set(st,'{tr,ask}',(select coalesce(jsonb_agg(a order by z),'[]') from jsonb_array_elements(st->'tr'->'ask') with ordinality w(a,z) where a<>q));
    if act='no' then if q->>'t'=u then st:=rtt.log(st,'nodeal',u,(q->>'y')::int,q->>'f'); end if;
    else select (z-1)::int into j from jsonb_array_elements(lg->'pl') with ordinality w(p,z) where p->>'id'=q->>'f';
      n:=case when rtt.mates_free(st,i,j) then rtt.swap(st,j,i,(q->>'x')::int,(q->>'y')::int,true) when coalesce((st->'tr'->'n'->>u)::int,0)<2 and coalesce((st->'tr'->'n'->>(q->>'f'))::int,0)<2 then rtt.swap(st,j,i,(q->>'x')::int,(q->>'y')::int) end; if n is null then perform rtt.fail('That deal is gone'); end if; st:=n; end if;
  else perform rtt.fail('Unknown trade'); end if;
  return rtt.save(rid,rtt.advance(st));
end $$;
-- The auction: n = which man you mean, v = how much you bid. No amount = you're out on this one
create or replace function public.room_bid(rid uuid, n int, v int default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text; au jsonb:=st->'au'; i int:=rtt.idx(st,u); m int;
begin
  if st->>'phase'<>'bid' or i is null or n is distinct from (au->>'k')::int then perform rtt.fail('Too late, he''s gone'); end if;
  if v is null then if au->>'u' is not distinct from u or au->'out' ? u then return jsonb_build_object('state',st,'now',rtt.ms()); end if; return rtt.save(rid,rtt.au_check(jsonb_set(st,array['au','out',u],'1'))); end if;
  if au->'out' ? u then perform rtt.fail('You already passed on him'); end if; m:=rtt.au_most(st,i); if m<1 then perform rtt.fail('He doesn''t fit your team'); end if; if au->>'u' is not distinct from u then perform rtt.fail('You''re already in front'); end if;
  if v<=(au->>'v')::int then perform rtt.fail('Somebody already bid that much'); end if; if v>m then perform rtt.fail('You can go up to $'||m); end if;
  return rtt.save(rid,rtt.au_check(st||jsonb_build_object('deadline',greatest((st->>'deadline')::bigint,rtt.ms()+5000),'au',au||jsonb_build_object('v',v,'u',u))));
end $$;
create or replace function public.room_spin(rid uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.turn(st); n jsonb;
begin
  if jsonb_typeof(st->'players'->i->'spin')='object' then return jsonb_build_object('state',st,'now',rtt.ms()); end if;
  n:=rtt.roll(st,i,'both'); if n is null then perform rtt.fail('Nobody left to draft'); end if; return rtt.save(rid,n);
end $$;
create or replace function public.room_respin(rid uuid, what text) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.turn(st); k text:=case what when 'team' then 'rt' when 'era' then 're' end; n jsonb; c int;
begin
  if jsonb_typeof(st->'players'->i->'spin') is distinct from 'object' then perform rtt.fail('Spin first'); end if;
  if what='free' then if cardinality(rtt.open(st,i))>0 then perform rtt.fail('You still have someone to pick'); end if; n:=rtt.roll(st,i,'both');
  elsif k is null then perform rtt.fail('Unknown respin');
  else c:=(st->'players'->i->>k)::int; if c=0 and coalesce((st->'players'->i->>'xr')::int,0)=0 then perform rtt.fail('No '||what||' respin left'); end if;
    n:=rtt.roll(st,i,what); if n is not null and c>0 then n:=rtt.setp(n,i,k,to_jsonb(c-1)); elsif n is not null and c=0 then n:=rtt.setp(n,i,'xr','0'); end if; end if;   -- xr = the respin you get for the best predictions
  if n is null then perform rtt.fail(case when what='era' then 'That team has no other era to land on' else 'No other team to land on' end); end if;
  return rtt.save(rid,n);
end $$;
drop function if exists rtt.check_lineup(jsonb,jsonb,int);
create or replace function rtt.check_lineup(p jsonb, l jsonb, pid int, bench boolean) returns jsonb language plpgsql stable as $$   -- can he play this lineup? Whoever is left out of it goes to the bench, and that's what comes back
declare al int[]:=array(select x from unnest(rtt.ids(p->'roster')||(p->>'six')::int||pid) x where x is not null); g int[]:=rtt.ids(l); o int[];
begin
  o:=array(select unnest(al) except select unnest(g));
  if cardinality(g)+cardinality(o)<>cardinality(al) or cardinality(o)>bench::int or not rtt.legal(l) then raise exception 'Your lineup just changed. Try that again.' using errcode='P0001'; end if;
  return coalesce(to_jsonb(o[1]),'null'::jsonb);
end $$;
create or replace function public.room_pick(rid uuid, pid int, lineup jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.turn(st); p jsonb:=st->'players'->i; o rtt.pool;
begin
  select * into o from rtt.pool where id=pid;
  if o.id is null or o.mode<>st->'settings'->>'mode' or o.team is distinct from p->'spin'->>'t' or o.era is distinct from p->'spin'->>'e' then perform rtt.fail('He is not on this team'); end if;
  if o.person=any(rtt.taken(st,p->>'id')) then perform rtt.fail('TAKEN'); end if;
  return rtt.save(rid,rtt.advance(rtt.log(rtt.setp(rtt.add_pick(st,i,pid,lineup,'pick'),i,'six',rtt.check_lineup(p,lineup,pid,rtt.bench_on(st->'settings'))),'pick',p->>'id',pid,null)));
end $$;
create or replace function public.room_arrange(rid uuid, lineup jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,auth.uid()::text);
begin
  if i is null or st->>'phase' not in ('draft','bid') then perform rtt.fail('The draft is over'); end if;
  return rtt.save(rid,rtt.setp(rtt.setp(st,i,'six',rtt.check_lineup(st->'players'->i,lineup,null,rtt.bench_on(st->'settings'))),i,'roster',lineup));
end $$;
create or replace function public.room_steal(rid uuid, victim uuid, pid int, lineup jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.turn(st); j int:=rtt.idx(st,victim::text); p jsonb:=st->'players'->i; v jsonb; sl text; pr int; six jsonb;
begin
  if not coalesce((p->>'steal')::boolean,false) then perform rtt.fail('Your steal card is used up'); end if;
  if j is null or j=i then perform rtt.fail('He is not there any more'); end if; v:=st->'players'->j;
  select key into sl from jsonb_each_text(v->'roster') where value::int=pid; if sl is null and (v->>'six')::int is distinct from pid then perform rtt.fail('He is not there any more'); end if;
  if exists(select 1 from jsonb_array_elements(v->'picks') k where (k->>'id')::int=pid and (k->>'stolen')::boolean) then perform rtt.fail('Stolen players are safe'); end if;
  select person into pr from rtt.pool where id=pid;
  if exists(select 1 from rtt.pool where id=any(rtt.ids(p->'roster')||(p->>'six')::int) and person=pr) then perform rtt.fail('You already have him'); end if;
  six:=rtt.check_lineup(p,lineup,pid,rtt.bench_on(st->'settings'));
  st:=case when sl is null then rtt.setp(st,j,'six',null) else rtt.setp(st,j,'roster',(v->'roster')-sl) end; st:=rtt.setp(st,j,'spin',null);
  st:=rtt.setp(st,j,'picks',(select coalesce(jsonb_agg(k order by o),'[]') from jsonb_array_elements(v->'picks') with ordinality q(k,o) where (k->>'id')::int<>pid));
  st:=rtt.setp(rtt.add_pick(st,i,pid,lineup,'steal'),i,'steal','false'); st:=rtt.setp(st,i,'six',six);
  if jsonb_typeof(st->'deadline')='number' then st:=jsonb_set(st,'{deadline}',to_jsonb(greatest((st->>'deadline')::bigint,rtt.ms()+20000))); end if;
  return rtt.save(rid,rtt.advance(rtt.log(st,'steal',p->>'id',pid,victim::text)));
end $$;
create or replace function rtt.no_trade(st jsonb, i int) returns jsonb language sql stable as $$   -- done trading, for someone who hasn't said so
  select jsonb_set(jsonb_set(st,array['tr','done',st->'players'->i->>'id'],'1'),'{tr,ask}',(select coalesce(jsonb_agg(a order by o),'[]') from jsonb_array_elements(st->'tr'->'ask') with ordinality z(a,o) where a->>'t'<>st->'players'->i->>'id')) $$;
create or replace function rtt.let_ride(st jsonb, i int) returns jsonb language sql stable as $$   -- lets the staff call the series for someone who hasn't chosen
  select case when not st->'players'->i->>'id'=any(rtt.owes(st)) then st when st->'players'->i->>'id'=any(rtt.alive(st)) then jsonb_set(st,array['po','ride',st->'players'->i->>'id'],'1') else jsonb_set(st,array['results','lg','gs',st->'po'->>'r',st->'players'->i->>'id'],'[]') end $$;
-- mv = the move for game g of round r, plus 100 for the PG on their star, 200 for the SG and so on, plus 1000 to start the sixth man for the PG, 2000 for the SG and so on. ride = let the staff call the rest of the series. No move and no ride takes the job back
create or replace function public.room_move(rid uuid, mv int, r int, g int, ride boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text; i int:=rtt.idx(st,u); lg jsonb:=st->'results'->'lg'; t jsonb;
begin
  if st->>'phase'<>'po' or r is distinct from (st->'po'->>'r')::int or g is distinct from (st->'po'->>'g')::int or st->'po' ? 'st' or not u=any(rtt.alive(st)) or st->'po'->'mv' ? u then perform rtt.fail('Too late to change that'); end if;
  if mv is not null and (not (mv%100 in (0,1,2,3) or (mv%100 between 10 and 17 and st->'players'->i->>'sys' is not null)) or mv<0 or mv/100%10>5 or mv>=6000 or (mv/100%10>0 and not lg ? 'gd') or (mv>=1000 and not lg ? 'nt')) then perform rtt.fail('Pick one of the moves'); end if;
  if mv>=1000 then select p into t from jsonb_array_elements(lg->'pl') p where p->>'id'=u; if t->>'six' is null or rtt.swap_in(t->'roster',(t->'roster'->>(rtt.slots())[mv/1000])::int,(t->>'six')::int,null) is null then perform rtt.fail('He can''t play there'); end if; end if;
  st:=case when coalesce(ride,false) then jsonb_set(st,array['po','ride',u],'1') else jsonb_set(st,'{po,ride}',(st->'po'->'ride')-u) end; if mv is not null then st:=jsonb_set(st,array['po','mv',u],to_jsonb(mv)); end if;
  if mv is null and not coalesce(ride,false) then st:=st||jsonb_build_object('deadline',rtt.po_deadline(st,rtt.ms())); end if;
  return rtt.save(rid,rtt.advance(st));
end $$;
-- Predictions: one winner for every series of this round, in order. No list = no more predictions this game
create or replace function public.room_guess(rid uuid, r int, picks int[]) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text; q jsonb;
begin
  if st->>'phase'<>'po' or r is distinct from (st->'po'->>'r')::int or not u=any(rtt.guessing(st)) then perform rtt.fail('Too late to change that'); end if;
  if picks is null then st:=jsonb_set(st,'{results,lg,ng}',coalesce(st->'results'->'lg'->'ng','{}')||jsonb_build_object(u,1)); return rtt.save(rid,rtt.advance(st)); end if;
  select jsonb_agg(m order by k) into q from jsonb_array_elements(st->'results'->'lg'->'po') with ordinality y(m,k) where k>(array[0,4,6])[r+1];
  if cardinality(picks)<>jsonb_array_length(q) or exists(select 1 from unnest(picks) with ordinality z(t,k) where t is null or t not in ((q->(k::int-1)->>'a')::int,(q->(k::int-1)->>'b')::int)) then perform rtt.fail('Pick a winner in every series'); end if;
  return rtt.save(rid,rtt.advance(jsonb_set(st,array['results','lg','gs',r::text,u],to_jsonb(picks))));
end $$;
-- The end of a game: to = use the timeout (v = did it stop a run), call = the big call (v = was it right. Once everybody has made theirs, the game goes on at lv.go), ok = done watching, shot = the last shot (v = did it go in, null = nobody took it).
-- The swipe happens on the phone, so this takes the phone's word for it. It can only ever decide a game that was close anyway
create or replace function public.room_play(rid uuid, r int, g int, act text, v boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text; k text:=st->'po'->>'st';
begin
  if st->>'phase'<>'po' or r is distinct from (st->'po'->>'r')::int or g is distinct from (st->'po'->>'g')::int or k is null then return jsonb_build_object('state',st,'now',rtt.ms()); end if;
  if k='live' and act in ('to','ok','call') and st->'po'->'lv'->'u' ? u then
    if act='call' then if not st->'po'->'lv' ? 'd' or st->'po'->'lv'->'ca' ? u then return jsonb_build_object('state',st,'now',rtt.ms()); end if; st:=jsonb_set(st,array['po','lv','ca',u],case when v then '1' else '0' end::jsonb);
      if not exists(select 1 from jsonb_array_elements_text(st->'po'->'lv'->'u') x where not st->'po'->'lv'->'ca' ? x and not st->'po'->'lv'->'ok' ? x and rtt.idx(st,x) is not null) then st:=jsonb_set(jsonb_set(st,'{po,lv,go}',to_jsonb(greatest(rtt.ms(),(st->'po'->'lv'->>'at')::bigint+9350)+2300)),'{deadline}',to_jsonb(greatest(rtt.ms(),(st->'po'->'lv'->>'at')::bigint+9350)+17000)); end if;
    elsif act='to' then if st->'po'->'lv'->'to' ? u then return jsonb_build_object('state',st,'now',rtt.ms()); end if; st:=jsonb_set(st,array['po','lv','to',u],case when v then '1' else '0' end::jsonb); else st:=jsonb_set(st,array['po','lv','ok',u],'1'); end if;
    return rtt.save(rid,rtt.po_step(st,false));
  elsif k='shot' and act='shot' and st->'po'->'sh'->'u' ? u then return rtt.save(rid,rtt.po_shoot(st,u,v)); end if;
  return jsonb_build_object('state',st,'now',rtt.ms());
end $$;
create or replace function rtt.play_safe(st jsonb, u text) returns jsonb language sql immutable as $$ select case when st->'ms'->'ok' ? u then st else jsonb_set(st,array['ms','ok',u],'0') end $$;   -- for whoever hasn't chosen in time
create or replace function public.room_moment(rid uuid, o int) returns jsonb language plpgsql security definer set search_path='' as $$   -- the season moment: 0 = play it safe, 1 = gamble
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text;
begin
  if st->>'phase'<>'moment' or rtt.idx(st,u) is null or st->'ms'->'ok' ? u then return jsonb_build_object('state',st,'now',rtt.ms()); end if;
  return rtt.save(rid,rtt.advance(jsonb_set(st,array['ms','ok',u],case when o=1 then '1' else '0' end::jsonb)));
end $$;
-- The three-point contest: ready, or score (p = points, m = made, s = longest streak, n = balls shot) for round r. The shots happen on the phone, so this takes
-- its word for them, as long as the numbers are possible
create or replace function public.room_three(rid uuid, r int, act text, p int default 0, m int default 0, s int default 0, n int default 0) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text; th jsonb:=st->'th'; go bigint:=case when jsonb_typeof(th->'go')='number' then (th->>'go')::bigint end; k int:=(th->>'racks')::int;
begin
  if st->>'phase'<>'three' or r is distinct from (th->>'r')::int or not th->'in' ? u or th->'ok' ? u then return jsonb_build_object('state',st,'now',rtt.ms()); end if;
  if act='ready' and go is null then st:=jsonb_set(st,array['th','rdy',u],'1');
  elsif act='score' and go is not null then
    if p is null or m is null or s is null or n is null or n not between 0 and k*5 or m not between 0 and n or s not between least(m,1) and m or p not between m and m+k or n>0 and n*250>rtt.ms()-go then perform rtt.fail('That score doesn''t add up'); end if;
    st:=jsonb_set(st,array['th','ok',u],jsonb_build_object('p',p,'m',m,'s',s,'n',n));
  else return jsonb_build_object('state',st,'now',rtt.ms()); end if;
  return rtt.save(rid,rtt.advance(st));
end $$;
create or replace function public.room_dunk(rid uuid, r int, k int, act text, d jsonb default null, v int default null) returns jsonb language plpgsql security definer set search_path='' as $$   -- try = my dunk, vote = my score for somebody else's
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text; dk jsonb:=st->'dk'; ok boolean;
begin
  if st->>'phase'<>'dunk' or r is distinct from (dk->>'r')::int or k is distinct from (dk->>'k')::int or rtt.idx(st,u) is null then return jsonb_build_object('state',st,'now',rtt.ms()); end if;
  if act='try' and dk->>'st'='go' and dk->>'u'=u then
    ok:=d->>'m'='1'; if jsonb_typeof(d) is distinct from 'object' or (d->>'k') !~ '^[0-8]$' or exists(select 1 from unnest(array['a','b','c']) q where jsonb_typeof(d->q) is distinct from 'number') or abs((d->>'a')::float)>1 or abs((d->>'c')::float)>1 or (d->>'b')::float not between 0 and 1 or rtt.ms()-(dk->>'at')::bigint<1500 then perform rtt.fail('That dunk doesn''t add up'); end if;
    d:=jsonb_build_object('k',(d->>'k')::int,'a',(d->>'a')::float,'b',(d->>'b')::float,'c',(d->>'c')::float,'m',case when ok then 1 else 0 end)||case when ok then '{}'::jsonb else jsonb_build_object('end',case when d->>'end'='air' then 'air' else 'rim' end)||case when jsonb_typeof(d->'f')='number' then jsonb_build_object('f',greatest(0.1,least(0.9,(d->>'f')::float))) else '{}'::jsonb end end;
    if not ok and dk->>'t'='1' then st:=jsonb_set(st,'{dk}',dk||jsonb_build_object('t',2,'d0',d,'at',rtt.ms()))||jsonb_build_object('deadline',rtt.ms()+50000);
    else st:=jsonb_set(st,'{dk}',dk||jsonb_build_object('d',d,'at',rtt.ms(),'st','judge'))||jsonb_build_object('deadline',rtt.ms()+15600); if not ok then st:=rtt.dunk_done(st); end if; end if;
  elsif act='vote' and dk->>'st'='judge' and dk->>'u'<>u and v between 6 and 10 then st:=jsonb_set(st,array['dk','v',u],to_jsonb(v));
  else return jsonb_build_object('state',st,'now',rtt.ms()); end if;
  return rtt.save(rid,rtt.advance(st));
end $$;
create or replace function public.room_skip(rid uuid, who uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,who::text);
begin
  perform rtt.host(st); if i is null then perform rtt.fail('He already left'); end if; if st->>'phase'='summer' then return rtt.save(rid,rtt.fd_auto(st,i)); end if;
  if (st->'settings'->>'timer')::int>0 then perform rtt.fail('The timer will pick for them'); end if;
  if st->>'phase'='ban' then st:=case when st->'players'->i ? 'ban' then st else rtt.setp(st,i,'ban','0') end; elsif st->>'phase' in ('system','coach','staff') then st:=rtt.auto_plan(st,i); elsif st->>'phase'='draft' then st:=rtt.auto(st,i); elsif st->>'phase'='trade' then st:=rtt.no_trade(st,i); elsif st->>'phase'='po' then st:=rtt.let_ride(st,i); elsif st->>'phase'='three' then st:=jsonb_set(st,array['th','rdy',who::text],'1'); elsif st->>'phase'='moment' then st:=rtt.play_safe(st,who::text); end if;
  return rtt.save(rid,rtt.advance(st));
end $$;
-- Every open page calls this every few seconds: keeps you "here", runs the clock, hands over the host, and returns news if you missed any
create or replace function public.room_tick(rid uuid, have int) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb; i int; r int; ch boolean:=false; aw boolean; late boolean; x jsonb; nh jsonb;
begin
  select state into st from public.rooms where id=rid and rtt.me()=any(members);
  if st is null then perform rtt.fail('GONE'); end if;
  perform rtt.seen(rid);
  late:=jsonb_typeof(st->'deadline')='number' and rtt.ms()>(st->>'deadline')::bigint+700;
  for x in select * from jsonb_array_elements(st->'players') loop
    aw:=not exists(select 1 from rtt.room_seen where room=rid and uid=(x->>'id')::uuid and at>now()-interval '25 seconds');
    if aw<>coalesce((x->>'away')::boolean,false) then ch:=true; end if; end loop;
  if late or ch then
    st:=rtt.lock(rid);
    for i in 0..jsonb_array_length(st->'players')-1 loop
      aw:=not exists(select 1 from rtt.room_seen where room=rid and uid=(st->'players'->i->>'id')::uuid and at>now()-interval '25 seconds');
      st:=rtt.setp(st,i,'away',to_jsonb(aw)); end loop;
    if exists(select 1 from jsonb_array_elements(st->'players') p where p->>'id'=st->>'host' and (p->>'away')::boolean) then
      select p->'id' into nh from jsonb_array_elements(st->'players') p where not (p->>'away')::boolean limit 1; if nh is not null then st:=jsonb_set(st,'{host}',nh); end if; end if;
    if jsonb_typeof(st->'deadline')='number' and rtt.ms()>(st->>'deadline')::bigint+700 then
      r:=(st->>'round')::int;
      for i in 0..jsonb_array_length(st->'players')-1 loop
        if st->>'phase'='ban' then if not st->'players'->i ? 'ban' then st:=rtt.setp(st,i,'ban','0'); end if; elsif st->>'phase' in ('system','coach','staff') then st:=rtt.auto_plan(st,i); elsif st->>'phase'='trade' then st:=rtt.no_trade(st,i); elsif st->>'phase'='po' then st:=rtt.let_ride(st,i); elsif st->>'phase'='moment' then st:=rtt.play_safe(st,st->'players'->i->>'id'); elsif st->>'phase' not in ('three','bid','dunk') then st:=rtt.auto(st,i); end if; end loop;
      st:=case when st->>'phase'='bid' then rtt.au_sell(st) when st->>'phase'='dunk' then rtt.dunk_late(st) when st->>'phase'='three' then case when jsonb_typeof(st->'th'->'go')='number' then rtt.three_over(st) else rtt.three_go(st) end when st->>'phase'='po' and st->'po' ? 'st' then rtt.po_step(st,true) when st->>'phase'='po' then rtt.po_next(st) else rtt.advance(st) end;
    end if;
    return rtt.save(rid,st);
  end if;
  return jsonb_build_object('now',rtt.ms(),'state',case when (st->>'v')::int<>have then st end);
end $$;

-- ---------- accounts and friends ----------
create or replace function rtt.bad_name(n text) returns boolean language plpgsql immutable as $$
declare x text:=regexp_replace(translate(lower(n),'013457@$!','oieastasi'),'[^a-z]','','g');
begin return x ~ '(fuck|shit|cunt|nigg|nigga|faggot|fagg|bitch|whore|slut|rapist|raping|hitler|nazi|kkk|retard|tranny|chink|kike|wetback|penis|vagina|dick(head|s$|$)|pussy|porn|cocksuck|jizz|dildo|admin|moderator)'; end $$;
create or replace function public.username_check(name text) returns text language plpgsql security definer set search_path='' as $$
begin
  name:=trim(name);
  if name !~ '^[A-Za-z0-9_]{3,16}$' then return 'Use 3 to 16 letters, numbers or underscores'; end if;
  if rtt.bad_name(name) then return 'Pick a different username'; end if;
  if exists(select 1 from public.profiles where lower(username)=lower(name) and not guest and id is distinct from auth.uid()) then return 'That username is taken'; end if;
  return null;
end $$;
create or replace function public.set_username(name text) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); m text:=public.username_check(name);
begin
  if coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then perform rtt.fail('Guests can''t have usernames'); end if;
  if m is not null then perform rtt.fail(m); end if;
  insert into public.profiles(id,username,guest) values(u,trim(name),false) on conflict(id) do update set username=excluded.username, guest=false;
  return public.me();
exception when unique_violation then raise exception 'That username is taken' using errcode='P0001';
end $$;
create or replace function public.set_guest(name text) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); n text:=left(regexp_replace(trim(name),'[^A-Za-z0-9_ ]','','g'),14);
begin
  if exists(select 1 from public.profiles where id=u and not guest) then return public.me(); end if;
  if length(n)<2 or rtt.bad_name(n) then perform rtt.fail('Pick a different name'); end if;
  insert into public.profiles(id,username,guest) values(u,n,true) on conflict(id) do update set username=excluded.username; return public.me();
end $$;
create or replace function rtt.owned(u uuid) returns text[] language sql stable as $$ select p.owned||array(select s.id from rtt.shop s join public.badges b on b.badge=s.badge and b.user_id=u) from public.profiles p where p.id=u $$;   -- bought, plus what your badges unlock
create or replace function public.me() returns jsonb language plpgsql security definer set search_path='' as $$ begin
  perform rtt.week_settle(); return (select jsonb_build_object('id',id,'name',username,'guest',guest,'tn',team,'tc',color)||case when guest then '{}'::jsonb else jsonb_build_object('coins',coins,'owned',to_jsonb(rtt.owned(id)),'wear',wear,'three',1,'dyn',2,'won',(select jsonb_build_object('week',k.week,'t',k.score,'n',k.players) from rtt.weeks k where k.winner=profiles.id and k.at>now()-interval '14 days' order by k.week desc limit 1)) end from public.profiles where id=auth.uid()); end $$;
-- ---------- Buckets ----------
create or replace function rtt.shopper() returns uuid language plpgsql stable as $$
declare u uuid:=rtt.me(); begin if not exists(select 1 from public.profiles where id=u and not guest) then raise exception 'Make an account to keep your Buckets' using errcode='P0001'; end if; return u; end $$;
create or replace function public.wallet_solo(n int) returns jsonb language plpgsql security definer set search_path='' as $$   -- solo and pass-and-play games happen on the phone and can't be checked, so they're worth less and stop at 100 a day
declare u uuid:=rtt.shopper(); k int; begin k:=rtt.pay(u,'solo',least(greatest(coalesce(n,0),0),100),100); return public.me()||jsonb_build_object('paid',k); end $$;
create or replace function public.mission_done(d date, k int) returns jsonb language plpgsql security definer set search_path='' as $$   -- a daily mission. The phone keeps count, so this takes its word for it, but every mission pays once a day
declare u uuid:=rtt.shopper(); n int; t date:=(now() at time zone 'utc')::date;
begin
  if d is null or d not between t-1 and t or k is null or k not between 0 and 2 then perform rtt.fail('That mission is over'); end if;
  insert into rtt.earned(user_id,day,src,n) values(u,d,'mission'||k,25) on conflict do nothing; get diagnostics n=row_count; if n>0 then update public.profiles set coins=coins+25 where id=u; end if; return public.me()||jsonb_build_object('paid',n*25);
end $$;
create or replace function public.shop_buy(item text) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.shopper(); s rtt.shop;
begin
  select * into s from rtt.shop where id=item; if s.id is null then perform rtt.fail('That isn''t in the shop'); end if; if item=any(rtt.owned(u)) then return public.me(); end if;
  if s.badge is not null then perform rtt.fail('You can''t buy that one, only win it'); end if;
  update public.profiles set coins=coins-s.price, owned=owned||item where id=u and coins>=s.price and not item=any(owned); if not found then perform rtt.fail('Not enough Buckets yet'); end if; return public.me();
end $$;
create or replace function public.shop_wear(wear jsonb, rid uuid default null) returns jsonb language plpgsql security definer set search_path='' as $$   -- {"b":"b.ice","f":...}. Anything left out goes back to normal. If you're in a room, everyone sees it straight away
declare u uuid:=rtt.shopper(); w jsonb; st jsonb; k text; i int; o text[]:=rtt.owned(u); r jsonb;
begin
  select coalesce(jsonb_object_agg(e.key,e.value),'{}') into w from jsonb_each_text(shop_wear.wear) e join rtt.shop s on s.id=e.value and s.kind=e.key where s.id=any(o);
  update public.profiles p set wear=w where p.id=u;
  if rid is not null then st:=rtt.lock(rid); foreach k in array array['players','watchers'] loop for i in 0..jsonb_array_length(st->k)-1 loop if st->k->i->>'id'=u::text then st:=jsonb_set(st,array[k,i::text],(st->k->i)||jsonb_build_object('w',w)); end if; end loop; end loop; r:=rtt.save(rid,st); end if;
  return coalesce(r,'{}'::jsonb)||jsonb_build_object('me',public.me());
end $$;
-- Team name and colour. If you're in a room, everyone sees it straight away
create or replace function public.set_team(name text, color int, rid uuid default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); n text:=nullif(regexp_replace(trim(coalesce(name,'')),'\s+',' ','g'),''); st jsonb; i int; k text; r jsonb;
begin
  if n is not null and n !~ '^[[:alnum:] ''&.-]{3,20}$' then perform rtt.fail('Use 3 to 20 letters, numbers or spaces'); end if;
  if n is not null and rtt.bad_name(n) then perform rtt.fail('Pick a different team name'); end if;
  if color is not null and color not between 0 and 11 then color:=null; end if;
  update public.profiles p set team=n, color=set_team.color where p.id=u; if not found then perform rtt.fail('Pick a name first'); end if;
  if rid is null then return null; end if;
  st:=rtt.lock(rid); foreach k in array array['players','watchers'] loop for i in 0..jsonb_array_length(st->k)-1 loop
    if st->k->i->>'id'=u::text then st:=jsonb_set(st,array[k,i::text],(st->k->i)||jsonb_build_object('tn',n,'tc',set_team.color)); end if; end loop; end loop;
  return rtt.save(rid,st);
end $$;
create or replace function rtt.friends(x uuid, y uuid) returns boolean language sql stable as $$
  select exists(select 1 from public.friendships where a=least(x,y) and b=greatest(x,y) and ok) $$;
create or replace function rtt.real_me() returns uuid language plpgsql stable as $$
declare u uuid:=rtt.me(); begin if not exists(select 1 from public.profiles where id=u and not guest) then raise exception 'Make an account to use friends' using errcode='P0001'; end if; return u; end $$;
create or replace function public.friends_list() returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me();
begin return (select jsonb_build_object(
  'friends',coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.username,'online',p.last_seen>now()-interval '70 seconds','riv',case when f.ok then rtt.rival(u,p.id) end) order by p.last_seen desc) filter (where f.ok),'[]'),
  'incoming',coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.username) order by f.at) filter (where not f.ok and f.asked_by<>u),'[]'),
  'sent',coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.username) order by f.at) filter (where not f.ok and f.asked_by=u),'[]'),
  'blocked',(select coalesce(jsonb_agg(jsonb_build_object('id',q.id,'name',q.username)),'[]') from public.blocks b join public.profiles q on q.id=b.who where b.by_id=u))
  from public.friendships f join public.profiles p on p.id=case when f.a=u then f.b else f.a end where u in (f.a,f.b)); end $$;
create or replace function public.friend_request(name text) returns text language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me(); o public.profiles; f public.friendships;
begin
  select * into o from public.profiles where lower(username)=lower(trim(name)) and not guest;
  if o.id is null then perform rtt.fail('Nobody has that username'); end if; if o.id=u then perform rtt.fail('That''s you'); end if;
  if exists(select 1 from public.blocks where by_id=u and who=o.id) then perform rtt.fail('You blocked '||o.username||'. Unblock them first.'); end if;
  select * into f from public.friendships where a=least(u,o.id) and b=greatest(u,o.id);
  if f.ok then return 'You and '||o.username||' are already friends'; end if;
  if f.a is not null and f.asked_by<>u then update public.friendships set ok=true where a=f.a and b=f.b; perform rtt.tell(o.id,'friend',u,(rtt.person(u)->>'name')||' is your friend now','Start a room and invite them.'); return 'You and '||o.username||' are now friends'; end if;
  if (select count(*) from public.friendships where asked_by=u and not ok)>=50 then perform rtt.fail('You have too many requests waiting'); end if;
  if not exists(select 1 from public.blocks where by_id=o.id and who=u) then
    insert into public.friendships(a,b,asked_by) values(least(u,o.id),greatest(u,o.id),u) on conflict do nothing; if found then perform rtt.tell(o.id,'request',u,(rtt.person(u)->>'name')||' wants to be your friend','Tap to answer.','?go=friends'); end if; end if;
  return 'Request sent to '||o.username;
end $$;
create or replace function public.friend_respond(who uuid, yes boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me();
begin
  if yes then update public.friendships set ok=true where a=least(u,who) and b=greatest(u,who) and asked_by=who and not ok; if found then perform rtt.tell(who,'friend',u,(rtt.person(u)->>'name')||' said yes','You''re friends now. Start a room and invite them.'); end if;
  else delete from public.friendships where a=least(u,who) and b=greatest(u,who); end if; return public.friends_list();
end $$;
create or replace function public.friend_block(who uuid, block boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me();
begin
  if block and who<>u then insert into public.blocks values(u,who) on conflict do nothing; delete from public.friendships where a=least(u,who) and b=greatest(u,who); delete from public.invites where from_id=who and to_id=u; delete from public.crew_members where user_id=u and not ok and asked_by=who;
  else delete from public.blocks where by_id=u and blocks.who=friend_block.who; end if; return public.friends_list();
end $$;
create or replace function public.room_invite(rid uuid, who uuid) returns void language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u uuid:=rtt.real_me(); me jsonb:=rtt.person(u);
begin
  if not rtt.friends(u,who) then perform rtt.fail('You can only invite friends'); end if;
  delete from public.invites where (room=rid and to_id=who) or at<now()-interval '1 day';
  insert into public.invites(room,code,mode,from_id,from_name,to_id) values(rid,st->>'code',coalesce(st->'settings'->>'game',st->'settings'->>'mode'),u,me->>'name',who);
  perform rtt.tell(who,'invite',u,(me->>'name')||' wants to play',rtt.game_name(st)||', room '||(st->>'code')||'. Tap to join.','?room='||(st->>'code'));
end $$;
-- ---------- crews: a group of friends with a table that starts again every month ----------
-- In every online game with two or more of the crew in it, you get a point for each of them you finish ahead of, and two more if you win a title
create or replace function rtt.crew_table(c uuid, m date) returns table(user_id uuid, pts int, g int, t int, rank int) language sql stable as $$
  with r as (select x.gid,x.user_id,x.place,x.info is not null t from public.results x join public.crew_members k on k.crew=c and k.ok and k.user_id=x.user_id and x.at>=k.at where x.at>=m::timestamp at time zone 'utc' and x.at<(m+interval '1 month') at time zone 'utc'),
    p as (select a.gid,a.user_id,a.t,count(*) filter (where b.place>a.place) up from r a join r b on b.gid=a.gid and b.user_id<>a.user_id group by 1,2,3),
    s as (select k.user_id,coalesce(sum(p.up)+2*count(*) filter (where p.t),0)::int pts,count(p.gid)::int g,(count(*) filter (where p.t))::int t from public.crew_members k left join p on p.user_id=k.user_id where k.crew=c and k.ok group by k.user_id)
  select s.*,(rank() over (order by s.pts desc,s.t desc,s.g))::int from s $$;
create or replace function rtt.crew_in(c uuid, u uuid) returns boolean language sql stable as $$ select exists(select 1 from public.crew_members where crew=c and user_id=u and ok) $$;
create or replace function rtt.crew_settle(c uuid) returns void language plpgsql volatile as $$   -- crowns the champion of every month that's over. With three or more people playing he gets Buckets and a badge too
declare d date:=date_trunc('month',(select at from public.crews where id=c) at time zone 'utc')::date; now_ date:=date_trunc('month',now() at time zone 'utc')::date; x record; n int;
begin
  d:=greatest(d,(now_-interval '12 months')::date);
  while d<now_ loop
    if not exists(select 1 from rtt.crew_champs q where q.crew=c and q.month=d) then
      select count(*) into n from rtt.crew_table(c,d) z where z.g>0; select z.*,p.username into x from rtt.crew_table(c,d) z join public.profiles p on p.id=z.user_id join public.crew_members k on k.crew=c and k.user_id=z.user_id where z.pts>0 order by z.rank,k.at limit 1;
      insert into rtt.crew_champs(crew,month,user_id,name,pts,played) values(c,d,x.user_id,x.username,coalesce(x.pts,0),n) on conflict do nothing;
      if found and x.user_id is not null and n>2 then perform rtt.award(x.user_id,'crew'); perform rtt.pay(x.user_id,'crew_win',100,100); end if;
    end if; d:=(d+interval '1 month')::date; end loop;
end $$;
create or replace function public.crew_list() returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me(); c uuid; m date:=date_trunc('month',now() at time zone 'utc')::date;
begin
  for c in select crew from public.crew_members where user_id=u and ok loop perform rtt.crew_settle(c); end loop;
  return jsonb_build_object('now',rtt.ms(),
    'crews',(select coalesce(jsonb_agg(jsonb_build_object('id',w.id,'name',w.name,'code',w.code,'own',w.owner is not distinct from u,
        'table',(select jsonb_agg(jsonb_build_object('id',t.user_id,'name',p.username,'pts',t.pts,'g',t.g,'t',t.t,'rank',t.rank,'me',t.user_id=u,'online',p.last_seen>now()-interval '70 seconds') order by t.rank,p.username) from rtt.crew_table(w.id,m) t join public.profiles p on p.id=t.user_id),
        'asked',(select coalesce(jsonb_agg(p.username order by q.at),'[]') from public.crew_members q join public.profiles p on p.id=q.user_id where q.crew=w.id and not q.ok),
        'champs',(select coalesce(jsonb_agg(jsonb_build_object('m',to_char(h.month,'YYYY-MM'),'name',coalesce(p.username,h.name),'pts',h.pts,'me',h.user_id is not distinct from u) order by h.month desc),'[]') from rtt.crew_champs h left join public.profiles p on p.id=h.user_id where h.crew=w.id and h.pts>0)) order by k.at),'[]')
      from public.crew_members k join public.crews w on w.id=k.crew where k.user_id=u and k.ok),
    'asks',(select coalesce(jsonb_agg(jsonb_build_object('id',w.id,'name',w.name,'by',p.username,'n',(select count(*) from public.crew_members q where q.crew=w.id and q.ok)) order by k.at desc),'[]') from public.crew_members k join public.crews w on w.id=k.crew left join public.profiles p on p.id=k.asked_by where k.user_id=u and not k.ok));
end $$;
create or replace function rtt.crew_room(c uuid, u uuid) returns void language plpgsql stable as $$   -- is there space, in the crew and on his list?
begin
  if (select count(*) from public.crew_members where crew=c and ok)>=20 then perform rtt.fail('That crew is full. The limit is 20 people'); end if;
  if (select count(*) from public.crew_members where user_id=u and ok)>=5 then perform rtt.fail('You can be in 5 crews. Leave one first'); end if;
end $$;
create or replace function public.crew_make(name text) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me(); n text:=regexp_replace(trim(regexp_replace(name,'[^A-Za-z0-9 ''!&.-]','','g')),'\s+',' ','g'); c uuid; k text;
begin
  if length(n) not between 2 and 22 then perform rtt.fail('Use 2 to 22 letters or numbers'); end if; if rtt.bad_name(n) then perform rtt.fail('Pick a different name'); end if; perform rtt.crew_room(null,u);
  loop select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ',1+floor(random()*23)::int,1),'') into k from generate_series(1,7); exit when not exists(select 1 from public.crews where code=k); end loop;
  insert into public.crews(name,code,owner) values(n,k,u) returning id into c; insert into public.crew_members(crew,user_id,ok) values(c,u,true); return public.crew_list();
end $$;
create or replace function public.crew_join(c text) returns jsonb language plpgsql security definer set search_path='' as $$   -- by link
declare u uuid:=rtt.real_me(); k uuid;
begin
  select id into k from public.crews where code=upper(trim(c)) for update; if k is null then perform rtt.fail('That crew doesn''t exist any more'); end if; if rtt.crew_in(k,u) then return public.crew_list(); end if; perform rtt.crew_room(k,u);
  insert into public.crew_members(crew,user_id,ok) values(k,u,true) on conflict(crew,user_id) do update set ok=true,at=now(); return public.crew_list();
end $$;
create or replace function public.crew_ask(cid uuid, who uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me();
begin
  if not rtt.crew_in(cid,u) then perform rtt.fail('You''re not in that crew'); end if; if not rtt.friends(u,who) then perform rtt.fail('You can only ask friends. Send everybody else the link'); end if;
  if (select count(*) from public.crew_members where crew=cid)>=30 then perform rtt.fail('Too many people have been asked already'); end if;
  insert into public.crew_members(crew,user_id,asked_by) values(cid,who,u) on conflict do nothing; if found then perform rtt.tell(who,'crew',u,(rtt.person(u)->>'name')||' wants you in a crew',(select name from public.crews where id=cid)||'. Tap to answer.','?go=crews'); end if; return public.crew_list();
end $$;
create or replace function public.crew_answer(cid uuid, yes boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me();
begin
  if yes then perform 1 from public.crews where id=cid for update; if not exists(select 1 from public.crew_members where crew=cid and user_id=u) then perform rtt.fail('That crew doesn''t exist any more'); end if;
    if not rtt.crew_in(cid,u) then perform rtt.crew_room(cid,u); update public.crew_members set ok=true,at=now() where crew=cid and user_id=u; end if;
  else delete from public.crew_members where crew=cid and user_id=u and not ok; end if; return public.crew_list();
end $$;
create or replace function public.crew_leave(cid uuid, who uuid default null) returns jsonb language plpgsql security definer set search_path='' as $$   -- who = whoever started the crew removes somebody
declare u uuid:=rtt.real_me(); c public.crews; g uuid:=coalesce(who,u); n uuid;
begin
  select * into c from public.crews where id=cid for update; if c.id is null then return public.crew_list(); end if; if g<>u and c.owner is distinct from u then perform rtt.fail('Only whoever started the crew can do that'); end if;
  delete from public.crew_members where crew=cid and user_id=g; select user_id into n from public.crew_members where crew=cid and ok order by at limit 1;
  if n is null then delete from public.crews where id=cid; elsif c.owner is null or c.owner=g then update public.crews set owner=n where id=cid; end if; return public.crew_list();
end $$;
create or replace function public.crew_call(rid uuid, cid uuid) returns int language plpgsql security definer set search_path='' as $$   -- invites the whole crew to your room
declare st jsonb:=rtt.lock(rid); u uuid:=rtt.real_me(); me jsonb:=rtt.person(u); n int;
begin
  if not rtt.crew_in(cid,u) then perform rtt.fail('You''re not in that crew'); end if;
  delete from public.invites where at<now()-interval '1 day' or room=rid and to_id in (select user_id from public.crew_members where crew=cid);
  insert into public.invites(room,code,mode,from_id,from_name,to_id) select rid,st->>'code',coalesce(st->'settings'->>'game',st->'settings'->>'mode'),u,me->>'name',q.user_id from public.crew_members q
    where q.crew=cid and q.ok and q.user_id<>u and not q.user_id=any(rtt.members(st)) and not exists(select 1 from public.blocks b where b.by_id=q.user_id and b.who=u); get diagnostics n=row_count;
  perform rtt.tell(q.to_id,'invite',u,(me->>'name')||' is calling the crew',rtt.game_name(st)||', room '||(st->>'code')||'. Tap to join.','?room='||(st->>'code')) from public.invites q where q.room=rid and q.from_id=u and q.at=now(); return n;
end $$;
create or replace function public.invite_dismiss(iid bigint) returns void language sql security definer set search_path='' as $$ delete from public.invites where id=iid and to_id=auth.uid() $$;
create or replace function public.inbox() returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me();
begin
  update public.profiles set last_seen=now() where id=u;
  return jsonb_build_object('requests',(select count(*) from public.friendships where u in (a,b) and not ok and asked_by<>u),'crews',(select count(*) from public.crew_members where user_id=u and not ok),
    'invites',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'code',code,'mode',mode,'from',from_name) order by at desc),'[]') from public.invites where to_id=u and at>now()-interval '10 minutes'));
end $$;

-- ---------- phone notifications ----------
-- The database sends them itself, so there's no server to run. A push is only an empty knock, signed with a key this database makes for itself the first time.
-- The phone then asks push_read what the news is. Keep rtt.vapid: a new key would switch notifications off on every phone.
do $$ begin create extension if not exists pg_net; exception when others then raise notice 'Without pg_net there are no phone notifications'; end $$;
create table if not exists rtt.vapid (one boolean primary key default true check (one), d numeric not null, pub text not null);
create table if not exists rtt.vapid_tok (aud text primary key, tok text not null, exp timestamptz not null);
create table if not exists rtt.subs (ep text primary key, user_id uuid not null references public.profiles(id) on delete cascade, at timestamptz not null default now(), got bigint not null default 0, req bigint);   -- one row per phone or browser. got = the last piece of news it has seen
create index if not exists subs_user on rtt.subs (user_id);
create table if not exists rtt.notes (id bigint generated always as identity primary key, user_id uuid not null references public.profiles(id) on delete cascade, kind text not null, who uuid, title text not null, body text not null, url text not null default '', at timestamptz not null default now());
create index if not exists notes_user on rtt.notes (user_id,id);
create or replace function rtt.b2n(b bytea) returns numeric language plpgsql immutable as $$ declare n numeric:=0; begin for i in 0..length(b)-1 loop n:=n*256+get_byte(b,i); end loop; return n; end $$;
create or replace function rtt.n2b(n numeric) returns bytea language plpgsql immutable as $$ declare o bytea:=decode(repeat('00',32),'hex'); r numeric:=n; begin for i in reverse 31..0 loop o:=set_byte(o,i,mod(r,256)::int); r:=div(r,256); end loop; return o; end $$;
create or replace function rtt.b64u(b bytea) returns text language sql immutable as $$ select rtrim(translate(replace(encode(b,'base64'),chr(10),''),'+/','-_'),'=') $$;
create or replace function rtt.inv(a numeric, m numeric) returns numeric language plpgsql immutable as $$
declare r0 numeric:=m; r1 numeric:=mod(mod(a,m)+m,m); t0 numeric:=0; t1 numeric:=1; q numeric; x numeric;
begin while r1>0 loop q:=div(r0,r1); x:=r0-q*r1; r0:=r1; r1:=x; x:=t0-q*t1; t0:=t1; t1:=x; end loop; return mod(mod(t0,m)+m,m); end $$;
create or replace function rtt.p256(k numeric) returns numeric[] language plpgsql immutable as $$   -- k times the base point of the P-256 curve, the one every push service asks for
declare p constant numeric:=115792089210356248762697446949407573530086143415290314195533631308867097853951;
  gx constant numeric:=48439561293906451759052585252797914202762949526041747995844080717082404635286; gy constant numeric:=36134250956749795798585127919587881956611106672985015071877198253568414405109;
  x numeric; y numeric; z numeric; b bytea:=rtt.n2b(k); d numeric; g numeric; e numeric; a numeric; h numeric; r numeric; hh numeric; v numeric; x3 numeric; bit int; go boolean:=false;
begin
  for i in 0..255 loop bit:=(get_byte(b,i/8)>>(7-i%8))&1;
    if go then
      d:=mod(z*z,p); g:=mod(y*y,p); e:=mod(x*g,p); a:=mod(3*(x-d)*(x+d),p); x3:=mod(a*a-8*e,p); z:=mod(2*y*z,p); y:=mod(a*(4*e-x3)-8*g*g,p); x:=x3;
      if bit=1 then d:=mod(z*z,p); h:=mod(gx*d-x,p); r:=mod(gy*mod(z*d,p)-y,p); hh:=mod(h*h,p); v:=mod(x*hh,p); e:=mod(h*hh,p); x3:=mod(r*r-e-2*v,p); y:=mod(r*(v-x3)-y*e,p); z:=mod(z*h,p); x:=x3; end if;
    elsif bit=1 then x:=gx; y:=gy; z:=1; go:=true; end if;
  end loop;
  d:=rtt.inv(z,p); e:=mod(d*d,p); return array[mod(mod(x*e,p)+p,p),mod(mod(y*mod(e*d,p),p)+p,p)];
end $$;
create or replace function rtt.secret() returns numeric language sql volatile as $$ select 1+mod(rtt.b2n(sha256(convert_to(string_agg(gen_random_uuid()::text,''),'UTF8'))),115792089210356248762697446949407573529996955224135760342422259061068512044368) from generate_series(1,4) $$;
insert into rtt.vapid(d,pub) select k,rtt.b64u('\x04'::bytea||rtt.n2b(q[1])||rtt.n2b(q[2])) from (select k,rtt.p256(k) q from (select rtt.secret() k offset 0) a offset 0) b where not exists(select 1 from rtt.vapid);
create or replace function rtt.vapid_for(ep text) returns text language plpgsql volatile as $$   -- the signed pass for one push service. It lasts 12 hours, so this hardly ever has to sign
declare a text:=substring(ep from '^https://[^/]+'); n constant numeric:=115792089210356248762697446949407573529996955224135760342422259061068512044369; v rtt.vapid; t text; z numeric; k numeric; r numeric; s numeric;
begin
  select * into v from rtt.vapid; select tok into t from rtt.vapid_tok where aud=a and exp>now()+interval '1 hour';
  if t is null then
    t:=rtt.b64u(convert_to('{"typ":"JWT","alg":"ES256"}','UTF8'))||'.'||rtt.b64u(convert_to(json_build_object('aud',a,'exp',extract(epoch from now())::bigint+43200,'sub','https://its-asta.github.io/run-the-table/')::text,'UTF8'));
    z:=rtt.b2n(sha256(convert_to(t,'UTF8'))); loop k:=rtt.secret(); r:=mod((rtt.p256(k))[1],n); s:=mod(rtt.inv(k,n)*(z+r*v.d),n); exit when r>0 and s>0; end loop;
    t:=t||'.'||rtt.b64u(rtt.n2b(r)||rtt.n2b(s)); insert into rtt.vapid_tok(aud,tok,exp) values(a,t,now()+interval '12 hours') on conflict(aud) do update set tok=excluded.tok,exp=excluded.exp;
  end if; return 'vapid t='||t||', k='||v.pub;
end $$;
create or replace function rtt.can_push() returns boolean language sql stable as $$ select exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='net' and p.proname='http_post') $$;
create or replace function rtt.tell(u uuid, k text, frm uuid, ti text, bo text, ur text default '') returns void language plpgsql volatile as $$   -- sends one person a notification on every phone he turned it on for
declare s rtt.subs; c int;
begin
  if u is null or not exists(select 1 from rtt.subs where user_id=u) then return; end if; delete from rtt.notes where at<now()-interval '2 days';
  if k<>'test' and (exists(select 1 from rtt.notes where user_id=u and kind=k and who is not distinct from frm and at>now()-interval '1 minute') or (select count(*) from rtt.notes where user_id=u and at>now()-interval '1 day')>=40) then return; end if;
  insert into rtt.notes(user_id,kind,who,title,body,url) values(u,k,frm,ti,bo,ur);
  for s in select * from rtt.subs where user_id=u loop
    c:=null; if s.req is not null then select status_code into c from net._http_response where id=s.req; end if; if c in (404,410) then delete from rtt.subs where ep=s.ep; continue; end if;   -- that phone turned it off or is gone
    update rtt.subs set req=net.http_post(url:=s.ep,body:=null::jsonb,headers:=jsonb_build_object('Authorization',rtt.vapid_for(s.ep),'TTL',case when k in ('invite','start') then '600' else '86400' end,'Urgency','high')) where ep=s.ep;
  end loop;
exception when others then raise warning 'notification: %',sqlerrm;   -- never a reason to stop a game
end $$;
create or replace function rtt.game_name(st jsonb) returns text language sql immutable as $$ select case coalesce(st->'settings'->>'game',st->'settings'->>'mode') when 'three' then 'Three-point contest' when 'dunk' then 'Dunk contest' when 'col' then 'College' when 'star' then 'All-Stars' else 'NBA' end $$;
create or replace function rtt.away(st jsonb) returns setof uuid language sql stable as $$   -- people in the room who aren't looking at it right now
  select p.id from public.rooms r cross join unnest(r.members) m join public.profiles p on p.id=m and not p.guest where r.code=st->>'code' and not exists(select 1 from rtt.room_seen z where z.room=r.id and z.uid=m and z.at>now()-interval '25 seconds') $$;
create or replace function rtt.tell_over(st jsonb) returns void language plpgsql volatile as $$   -- the game ended while somebody had put his phone away
declare u uuid; o record; pl int; n int; t text; h text; w text;
begin
  select count(*) into n from jsonb_array_elements_text(st->'results'->'order');
  for u in select rtt.away(st) loop
    select k into pl from jsonb_array_elements_text(st->'results'->'order') with ordinality x(v,k) where v=u::text; if pl is null then continue; end if;
    t:=case when pl=1 then 'You finished first out of '||n||'.' else 'You finished '||pl||case when pl%100 in (11,12,13) then 'th' when pl%10=2 then 'nd' when pl%10=3 then 'rd' when pl%10=1 then 'st' else 'th' end||' out of '||n||'.' end;
    for o in select v.id,p.username,v.k from (select x.v::uuid id,x.k from jsonb_array_elements_text(st->'results'->'order') with ordinality x(v,k)) v join public.profiles p on p.id=v.id and not p.guest where v.id<>u order by v.k loop
      select q->>'h' into h from jsonb_array_elements(coalesce(st->'riv','[]')) q where (q->>'a')::uuid in (u,o.id) and (q->>'b')::uuid in (u,o.id); if h is null then continue; end if;
      w:=rtt.rival(u,o.id)->>'h'; if w is distinct from h then t:=t||case when w=u::text then ' You took the belt from ' else ' '||o.username||' took the belt from you' end||case when w=u::text then o.username else '' end||'.'; end if;
    end loop; perform rtt.tell(u,'over',null,'Your game is over',t,'?room='||(st->>'code'));
  end loop;
exception when others then raise warning 'notification: %',sqlerrm;
end $$;
create or replace function public.push_key() returns text language sql stable security definer set search_path='' as $$ select pub from rtt.vapid where rtt.can_push() $$;
create or replace function public.push_on(e text) returns void language plpgsql security definer set search_path='' as $$   -- only the real push services, because the database is going to send something to this address
declare u uuid:=rtt.real_me(); g bigint:=coalesce((select max(id) from rtt.notes),0);
begin
  if e is null or length(e)>1000 or e !~ '^https://(fcm\.googleapis\.com|jmt17\.google\.com|web\.push\.apple\.com|([a-z0-9-]+\.)*push\.services\.mozilla\.com|([a-z0-9-]+\.)*push\.apple\.com|([a-z0-9-]+\.)+notify\.windows\.com)/[^\s]+$' then perform rtt.fail('This browser can''t get notifications'); end if;
  insert into rtt.subs(ep,user_id,got) values(e,u,g) on conflict(ep) do update set got=case when rtt.subs.user_id=u then rtt.subs.got else g end,user_id=u,at=now();
  delete from rtt.subs where user_id=u and ep not in (select ep from rtt.subs where user_id=u order by at desc limit 6);
end $$;
create or replace function public.push_off(e text) returns void language sql security definer set search_path='' as $$ delete from rtt.subs where ep=e $$;
create or replace function public.push_test() returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me();
begin
  if (select count(*) from rtt.notes where user_id=u and kind='test' and at>now()-interval '1 hour')>=8 then perform rtt.fail('That''s enough tests for now'); end if;
  perform rtt.tell(u,'test',null,'It works','You''ll get a ping like this when a friend wants to play.');
end $$;
create or replace function public.push_check(e text) returns jsonb language plpgsql security definer set search_path='' as $$   -- what the phone's push service said about the last one
declare u uuid:=rtt.real_me(); j jsonb;
begin select jsonb_build_object('code',r.status_code,'err',left(coalesce(r.error_msg,r.content,''),160)) into j from rtt.subs s join net._http_response r on r.id=s.req where s.ep=e and s.user_id=u; return j; end $$;
create or replace function public.push_read(e text) returns jsonb language plpgsql security definer set search_path='' as $$   -- called by the phone itself when it hears the knock. Its address is long and secret, so that's the only thing it has to know
declare s rtt.subs; j jsonb;
begin
  select * into s from rtt.subs where ep=e for update; if s.ep is null then return '[]'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',id,'kind',kind,'title',title,'body',body,'url',url) order by id),'[]') into j from (select * from rtt.notes where user_id=s.user_id and id>s.got order by id desc limit 3) q;
  update rtt.subs set got=greatest(s.got,(select max(id) from rtt.notes where user_id=s.user_id)) where ep=e; return j;
end $$;

-- ---------- stats ----------
create or replace function public.stats_get(who uuid default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); t uuid:=coalesce(who,u);
begin
  if t<>u and not rtt.friends(u,t) then perform rtt.fail('You can only see friends'' stats'); end if;
  return (select jsonb_build_object('name',(select username from public.profiles where id=t),'games',count(*),'wins',count(*) filter (where place=1),
      'best',max(w) filter (where not tank and not cup),'worst',min(w) filter (where tank),'avg',round(avg(w) filter (where not tank and not cup),1)) from public.results where user_id=t)
    ||jsonb_build_object(
      'fav',(select jsonb_build_object('id',min(i),'n',count(*)) from public.results r, unnest(r.ids) i join rtt.pool p on p.id=i where r.user_id=t group by p.person order by count(*) desc limit 1),
      'badges',(select coalesce(jsonb_agg(badge order by at),'[]') from public.badges where user_id=t),
      'versus',(select coalesce(jsonb_agg(z order by (z->>'w')::int+(z->>'l')::int desc),'[]') from (
        select jsonb_build_object('name',pr.username,'w',(r->>'aw')::int,'l',(r->>'bw')::int,'belt',r->>'h'=t::text,'n',(r->>'n')::int) z
        from public.friendships f join public.profiles pr on pr.id=case when f.a=t then f.b else f.a end, lateral (select rtt.rival(t,pr.id) r) q where f.ok and t in (f.a,f.b) and r is not null) q));
end $$;

-- Every team that won you a title in a league with other people, newest first
create or replace function public.trophies_get(who uuid default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); t uuid:=coalesce(who,u);
begin
  if t<>u and not rtt.friends(u,t) then perform rtt.fail('You can only see friends'' trophies'); end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('at',(extract(epoch from at)*1000)::bigint,'mode',mode,'w',w,'n',n)||info order by at desc),'[]') from (select * from public.results where user_id=t and info is not null order by at desc limit 60) q);
end $$;

-- ---------- the record book. Same as add() in js/more.js ----------
create or replace function rtt.book_add(b jsonb, g jsonb) returns jsonb language plpgsql stable as $$
declare o jsonb:='{"n":0,"w":0,"l":0,"t":0,"best":null,"top":null,"men":{},"q":[]}'::jsonb||coalesce(b,'{}'); ln jsonb; t boolean:=(g->>'r')::int=4; i text; m jsonb;
begin
  if o->'q' @> jsonb_build_array(g->'at') then return b; end if;
  ln:=jsonb_build_object('at',g->'at','m',g->'m','w',g->'w','l',g->'l','s',g->'s','five',g->'five','sys',g->'sys','coach',g->'coach')||case when t then '{"t":1}'::jsonb else '{}'::jsonb end;
  o:=o||jsonb_build_object('n',(o->>'n')::int+1,'t',(o->>'t')::int+t::int);
  if (g->>'c')::int=0 then o:=o||jsonb_build_object('w',(o->>'w')::int+(g->>'w')::int,'l',(o->>'l')::int+(g->>'l')::int);
    if jsonb_typeof(o->'best')<>'object' or (g->>'w')::int>(o->'best'->>'w')::int or (g->>'w')::int=(o->'best'->>'w')::int and (g->>'s')::numeric>(o->'best'->>'s')::numeric then o:=o||jsonb_build_object('best',ln); end if; end if;
  if (g->>'s')::numeric>0 and (jsonb_typeof(o->'top')<>'object' or (g->>'s')::numeric>(o->'top'->>'s')::numeric) then o:=o||jsonb_build_object('top',ln); end if;
  m:=o->'men'; for i in select jsonb_array_elements_text(g->'ids') loop m:=m||jsonb_build_object(i,coalesce((m->>i)::int,0)+1); end loop; return o||jsonb_build_object('men',m,'q',(select jsonb_agg(x order by n) from (select x,n from jsonb_array_elements((o->'q')||jsonb_build_array(g->'at')) with ordinality z(x,n) order by n desc limit 30) y));
end $$;
create or replace function rtt.book_ok(g jsonb) returns boolean language plpgsql stable as $$   -- the phone sends its games, so check that they make sense
begin
  return jsonb_typeof(g)='object' and g->>'m' in ('nba','star','col') and (g->>'w')::int between 0 and 82 and (g->>'l')::int between 0 and 82 and (g->>'r')::int between 0 and 4 and (g->>'c')::int in (0,1) and (g->>'s')::numeric between 0 and 160 and (g->>'at')::numeric>0
    and jsonb_array_length(g->'five')=5 and jsonb_array_length(g->'ids') between 1 and 8 and (g->>'sys' is null or (g->>'sys')::int between 0 and 7) and not exists(select 1 from jsonb_array_elements_text((g->'five')||(g->'ids')) i left join rtt.pool p on p.id=i::int where p.id is null) and (g->>'coach' is null or (g->>'coach')::int>=0);
exception when others then return false; end $$;
create or replace function public.book_add(gs jsonb) returns jsonb language plpgsql security definer set search_path='' as $$   -- adds finished games and returns the book. An empty list just reads it. The first time, it starts with the online games you already played
declare u uuid:=rtt.shopper(); b jsonb; g jsonb; r record;
begin
  select book into b from public.books where user_id=u for update;
  if b is null then for r in select * from public.results where user_id=u and not tank and at<now()-interval '1 minute' order by at desc limit 300 loop
      b:=rtt.book_add(b,jsonb_build_object('at',(extract(epoch from r.at)*1000)::bigint,'m',r.mode,'w',r.w,'l',case when r.cup then 0 else 82-r.w end,'r',case when r.info is null then 0 else 4 end,'c',r.cup::int,'s',0,'five',coalesce((select jsonb_agg((r.info->'roster'->>z)::int order by o) from unnest(rtt.slots()) with ordinality y(z,o)),to_jsonb(r.ids)),'sys',r.info->'sys','coach',r.info->'coach','ids',to_jsonb(r.ids))); end loop;
    b:=coalesce(b,'{"n":0,"w":0,"l":0,"t":0,"best":null,"top":null,"men":{},"q":[]}'); end if;
  if jsonb_typeof(gs)='array' then for g in select * from jsonb_array_elements(gs) limit 40 loop if rtt.book_ok(g) then b:=rtt.book_add(b,g); end if; end loop; end if;
  insert into public.books(user_id,book) values(u,b) on conflict(user_id) do update set book=excluded.book,at=now(); return b;
end $$;

-- ---------- daily challenge ----------
create or replace function rtt.dealt(key text, m text) returns jsonb language plpgsql stable as $$   -- five spins and four coaches that are the same for everyone. Same as dealt() in js/engine.js
declare hd bigint:=rtt.hash(key)+17; o record; seen text[]:='{}'; out jsonb:='[]'; cm text; ce text; four jsonb:='[]'; ps text[]:='{}';
begin
  for o in select team,era from rtt.combos where mode=m and daily order by hd*(rtt.hash(team||era)+31)%1000003, (team||era) collate "C" loop
    if m<>'star' and o.team=any(seen) then continue; end if; seen:=seen||o.team; out:=out||jsonb_build_object('team',o.team,'era',o.era); exit when jsonb_array_length(out)=5;
  end loop;
  cm:=case m when 'col' then 'col' else 'nba' end;
  select e into ce from (select e, count(distinct prime) n from rtt.coaches, unnest(eras) e where mode=cm group by e) q where n>=4 order by hd*(rtt.hash(e)+31)%1000003 limit 1;
  for o in select id,prime from rtt.coaches where mode=cm and ce=any(eras) order by hd*(rtt.hash(name)+31)%1000003, id loop
    if o.prime=any(ps) then continue; end if; ps:=ps||o.prime; four:=four||to_jsonb(o.id); exit when jsonb_array_length(four)=4; end loop;
  return jsonb_build_object('mode',m,'spins',out,'coaches',jsonb_build_object('e',ce,'c',four));
end $$;
create or replace function rtt.daily(d date) returns jsonb language sql stable as $$ select rtt.dealt(to_char(d,'YYYY-MM-DD'),(array['nba','col','star','nba','col','nba','star'])[1+((d-date '1970-01-01')%7)])||jsonb_build_object('day',to_char(d,'YYYY-MM-DD')) $$;
-- Checks a five from a challenge everybody gets (dd = the spins and coaches) and returns its rating
create or replace function rtt.scored(dd jsonb, ids int[], lineup jsonb, sys int, coach int) returns numeric language plpgsql stable as $$
declare k int; m text:=dd->>'mode';
begin
  if cardinality(ids)<>5 or (select count(distinct person) from rtt.pool where id=any(ids))<>5 then perform rtt.fail('Pick 5 different players'); end if;
  for k in 1..5 loop
    if not exists(select 1 from rtt.pool p where p.id=ids[k] and p.mode=m and p.team=dd->'spins'->(k-1)->>'team' and p.era=dd->'spins'->(k-1)->>'era') then perform rtt.fail('That pick was not in these spins'); end if; end loop;
  if rtt.ids(lineup)<>array(select unnest(ids) order by 1) or rtt.cnt(lineup)<>5 or not rtt.legal(lineup) then perform rtt.fail('That lineup does not work'); end if;
  if sys is null or sys not between 0 and 7 or not coalesce(dd->'coaches'->'c' @> to_jsonb(coach),false) then perform rtt.fail('Pick a system and one of the four coaches'); end if;
  return rtt.rate(jsonb_build_object('sys',sys,'coach',coach,'roster',lineup),m);
end $$;
-- Days in a row with a daily played, ending today or yesterday
create or replace function rtt.streak(u uuid, d date) returns int language sql stable as $$
  with q as (select day, day+(row_number() over (order by day desc))::int k from public.daily where user_id=u and day<=d)
  select case when max(day)>=d-1 then count(*) filter (where k=(select max(day)+1 from q))::int else 0 end from q $$;
create or replace function public.daily_board(d date) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me();
begin return jsonb_build_object('mine',(select jsonb_build_object('w',w,'s',s,'g',g,'ids',ids) from public.daily where day=d and user_id=u),
  'n',(select count(*) from public.daily where day=d),'streak',rtt.streak(u,d),
  'top',(select coalesce(jsonb_agg(x order by (x->>'rank')::int),'[]') from (select jsonb_build_object('rank',rank() over (order by q.w desc,q.s desc),'name',p.username,'w',q.w,'me',q.user_id=u,'friend',rtt.friends(u,q.user_id)) x
    from public.daily q join public.profiles p on p.id=q.user_id where q.day=d order by q.w desc,q.s desc,q.at limit 50) z)); end $$;
create or replace function public.daily_submit(d date, ids int[], lineup jsonb, sys int, coach int) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me(); today date:=(now() at time zone 'utc')::date; dd jsonb:=rtt.daily(d); s numeric; w int; g text; m text:=dd->>'mode';
begin
  if d<>today and not (d=today-1 and extract(hour from now() at time zone 'utc')<2) then perform rtt.fail('That challenge is over'); end if;
  if exists(select 1 from public.daily q where q.day=d and q.user_id=u) then return public.daily_board(d); end if;
  s:=rtt.scored(dd,ids,lineup,sys,coach); w:=round(82*rtt.winp(s,m,rtt.shift(jsonb_build_object('mode',m,'coach',true,'tank',false))));
  select string_agg(case when n<=82-w then 'L' else 'W' end,'' order by random()) into g from generate_series(1,82) n;
  insert into public.daily(day,user_id,w,s,g,ids) values(d,u,w,round(s,1),g,ids);
  perform rtt.pay(u,'daily',20,40); if w=82 then perform rtt.award(u,'perfect'); end if; if w>=70 then perform rtt.award(u,'seventy'); end if;
  if rtt.streak(u,d)>=7 then perform rtt.award(u,'streak7'); end if; if rtt.streak(u,d)>=30 then perform rtt.award(u,'streak30'); end if;
  return public.daily_board(d);
end $$;
-- ---------- weekly challenge: five drafts, one try each. Wins plus a bonus for the week's theme. Explained in js/engine.js ----------
create or replace function rtt.week_of(t timestamptz) returns text language sql immutable as $$ select to_char(t at time zone 'utc','IYYY-"W"IW') $$;
create or replace function rtt.week_day(wk text) returns date language sql immutable as $$ select to_date(wk,'IYYY-"W"IW') $$;   -- its Monday
create or replace function rtt.themed(wk text, ids int[]) returns int language sql stable as $$   -- the bonus. Same list as WEEKLY
  select (array[4,5,3,4,5,3,4,3])[t+1]*(select count(*) from rtt.pool where id=any(ids) and case t when 0 then abs(ht)<=76 when 1 then not star when 2 then stl>=1.5 when 3 then abs(ht)>=82 when 4 then pts<15 when 5 then shoot when 6 then blk>=1.5 else ast>=5 end)::int from (select (rtt.week_day(wk)-date '1970-01-05')/7%8 t) q $$;
create or replace function rtt.week_table(wk text) returns table(user_id uuid, t int, n int, rank int) language sql stable as $$   -- level on points? The better teams on paper win
  select q.user_id,sum(q.w+q.b)::int,count(*)::int,(rank() over (order by sum(q.w+q.b) desc,sum(q.s) desc,max(q.at)))::int from public.weekly q where q.week=wk group by q.user_id $$;
create or replace function rtt.week_settle() returns void language plpgsql volatile as $$   -- crowns the winner of any week that's over. Somebody has to beat at least one other person
declare k text; x record; c int;
begin
  for k in select distinct q.week from public.weekly q where not exists(select 1 from rtt.weeks z where z.week=q.week) and now() at time zone 'utc'>rtt.week_day(q.week)+interval '7 days 2 hours' loop
    insert into rtt.weeks(week) values(k) on conflict do nothing; if not found then continue; end if; select count(*) into c from rtt.week_table(k);
    if c>1 then select * into x from rtt.week_table(k) where rank=1 limit 1; update rtt.weeks set winner=x.user_id,score=x.t,players=c where week=k; perform rtt.award(x.user_id,'weekly'); perform rtt.pay(x.user_id,'weekly_win',100,100); end if; end loop;
end $$;
create or replace function public.weekly_board(wk text) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); l text:=rtt.week_of((rtt.week_day(wk)-3)::timestamp at time zone 'utc');
begin perform rtt.week_settle(); return jsonb_build_object('week',wk,'mine',(select coalesce(jsonb_agg(jsonb_build_object('n',n,'w',w,'b',b) order by n),'[]') from public.weekly where week=wk and user_id=u),'n',(select count(distinct user_id) from public.weekly where week=wk),
  'top',(select coalesce(jsonb_agg(jsonb_build_object('rank',z.rank,'name',p.username,'t',z.t,'n',z.n,'me',z.user_id=u,'friend',rtt.friends(u,z.user_id)) order by z.rank),'[]') from rtt.week_table(wk) z join public.profiles p on p.id=z.user_id where z.rank<=50 or z.user_id=u),
  'last',(select jsonb_build_object('name',p.username,'t',k.score,'n',k.players,'me',k.winner=u) from rtt.weeks k join public.profiles p on p.id=k.winner where k.week=l)); end $$;
create or replace function public.weekly_submit(wk text, nr int, ids int[], lineup jsonb, sys int, coach int) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me(); s numeric; w int; g text; p int:=0; b0 int;
begin
  if wk is distinct from rtt.week_of(now()) and not (wk is not distinct from rtt.week_of(now()-interval '2 hours')) then perform rtt.fail('That week is over'); end if; if nr is null or nr not between 1 and 5 then perform rtt.fail('There are five drafts a week'); end if;
  if not exists(select 1 from public.weekly q where q.week=wk and q.n=nr and q.user_id=u) then
    s:=rtt.scored(rtt.dealt(wk||'#'||nr,'nba'),ids,lineup,sys,coach); w:=round(82*rtt.winp(s,'nba',rtt.shift('{"mode":"nba","coach":true,"tank":false}'))); b0:=rtt.themed(wk,ids);
    select string_agg(case when k<=82-w then 'L' else 'W' end,'' order by random()) into g from generate_series(1,82) k;
    insert into public.weekly(week,n,user_id,w,b,s,g,ids) values(wk,nr,u,w,b0,round(s,2),g,ids) on conflict do nothing;
    if (select count(*) from public.weekly q where q.week=wk and q.user_id=u)=5 then p:=rtt.pay(u,'weekly',50,50); end if; if w=82 then perform rtt.award(u,'perfect'); end if; if w>=70 then perform rtt.award(u,'seventy'); end if;
  end if; return public.weekly_board(wk)||jsonb_build_object('g',(select q.g from public.weekly q where q.week=wk and q.n=nr and q.user_id=u),'paid',p);
end $$;
create or replace function public.ping() returns text language sql security definer set search_path='' as $$ select 'ok '||count(*) from rtt.combos $$;

-- ---------- permissions ----------
do $$ declare f record; begin
  for f in select p.oid::regprocedure sig, p.proname from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public'
    and p.proname in ('room_summer','room_dyn','my_dynasties','crew_list','crew_make','crew_join','crew_ask','crew_answer','crew_leave','crew_call','push_key','push_on','push_off','push_test','push_check','push_read','room_create','room_join','room_leave','room_kick','room_settings','room_lobby','room_start','room_ban','room_system','room_coach_spin','room_hire','room_staff_spin','room_staff','room_trade','room_bid','room_pair','room_spin','room_respin','room_pick','room_arrange','room_steal','room_skip','room_move','room_guess','room_play','room_dunk','room_three','room_moment','wallet_solo','mission_done','shop_buy','shop_wear','room_tick','set_team','trophies_get','book_add','username_check','set_username','set_guest','me','friends_list','friend_request','friend_respond','friend_block','room_invite','invite_dismiss','inbox','stats_get','daily_board','daily_submit','weekly_board','weekly_submit','ping') loop
    execute format('revoke all on function %s from public, anon',f.sig); execute format('grant execute on function %s to authenticated',f.sig);
    if f.proname in ('username_check','ping','push_read') then execute format('grant execute on function %s to anon',f.sig); end if;
  end loop; end $$;
revoke all on schema rtt from public;
do $$ begin alter publication supabase_realtime add table public.rooms; exception when others then null; end $$;
do $$ begin alter publication supabase_realtime add table public.invites; exception when others then null; end $$;

select 'Part 1 done. Now run 2-players.sql' as result;
