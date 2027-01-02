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

-- ---------- players (must match data/players.js, so always update both files together) ----------
insert into rtt.combos select a[1],a[2],a[3],a[4]='1',a[5]::int,a[6]::int,a[7]::numeric from (select string_to_array(l,'|') a from regexp_split_to_table($d$nba|ATL|1960|1|7|5|-3.9
nba|ATL|1970|1|24|6|-7
nba|ATL|1980|1|38|5|2.1
nba|ATL|1990|1|19|4|-1.1
nba|ATL|2000|1|67|3|-3.3
nba|ATL|2010|1|69|4|-1
nba|ATL|2020|1|73|4|-8
nba|BKN|1970|1|0|6|-6.3
nba|BKN|1980|1|31|3|-0.9
nba|BKN|1990|1|23|3|-3.6
nba|BKN|2000|1|60|3|-1.1
nba|BKN|2010|1|76|4|-1.8
nba|BKN|2020|1|0|1|-6.7
nba|BOS|1960|0|1|6|5.8
nba|BOS|1970|1|21|6|-1.3
nba|BOS|1980|1|22|4|4.8
nba|BOS|1990|1|51|6|-5.2
nba|BOS|2000|1|54|6|4.3
nba|BOS|2010|1|74|2|1.7
nba|BOS|2020|1|84|1|4.4
nba|CHA|1980|1|0|0|-3.9
nba|CHA|1990|1|0|3|-1.1
nba|CHA|2000|1|42|6|-4.9
nba|CHA|2010|1|31|4|-1.3
nba|CHA|2020|1|0|4|-5.1
nba|CHI|1960|1|10|3|-6.5
nba|CHI|1970|1|10|4|3
nba|CHI|1980|1|41|5|-4
nba|CHI|1990|1|40|4|5
nba|CHI|2000|1|52|3|3.5
nba|CHI|2010|1|70|3|-1
nba|CHI|2020|1|0|7|-8
nba|CLE|1970|1|23|3|-1.2
nba|CLE|1980|1|19|4|0.9
nba|CLE|1990|1|38|4|5.9
nba|CLE|2000|1|63|5|1.2
nba|CLE|2010|1|77|1|-3.7
nba|CLE|2020|1|83|2|2.3
nba|DAL|1980|1|10|3|0
nba|DAL|1990|1|28|3|-8
nba|DAL|2000|1|28|2|0.9
nba|DAL|2010|1|57|5|0
nba|DAL|2020|1|82|4|-5.7
nba|DEN|1970|1|31|6|6.1
nba|DEN|1980|1|25|3|-1.9
nba|DEN|1990|1|42|4|-8
nba|DEN|2000|1|43|7|-2.7
nba|DEN|2010|1|78|6|0.8
nba|DEN|2020|1|78|1|1
nba|DET|1960|1|17|5|-3.7
nba|DET|1970|1|13|6|-7.5
nba|DET|1980|1|36|4|4.7
nba|DET|1990|1|55|5|5.2
nba|DET|2000|1|50|7|-0.9
nba|DET|2010|1|58|4|-7
nba|DET|2020|1|66|4|2
nba|GSW|1960|1|2|7|-8
nba|GSW|1970|1|20|4|-4.7
nba|GSW|1980|1|20|0|-8
nba|GSW|1990|1|28|6|-6.5
nba|GSW|2000|1|28|3|-8
nba|GSW|2010|1|68|6|0
nba|GSW|2020|1|68|3|0
nba|HOU|1960|1|16|5|-1.2
nba|HOU|1970|1|29|0|-8
nba|HOU|1980|1|23|5|-7.4
nba|HOU|1990|1|44|6|-4.4
nba|HOU|2000|1|45|7|0.8
nba|HOU|2010|1|53|4|2.6
nba|HOU|2020|1|87|3|-1.5
nba|IND|1970|1|0|6|-7.2
nba|IND|1980|1|8|4|-3.6
nba|IND|1990|1|31|2|1.6
nba|IND|2000|1|57|3|-1
nba|IND|2010|1|71|4|0
nba|IND|2020|1|57|3|-8
nba|LAC|1970|1|8|5|-7.2
nba|LAC|1980|1|5|5|-7.7
nba|LAC|1990|1|23|5|-7.3
nba|LAC|2000|1|55|4|-2.5
nba|LAC|2010|1|54|4|1.7
nba|LAC|2020|1|77|1|-4.7
nba|LAL|1960|1|4|7|-1.8
nba|LAL|1970|1|12|4|-1.3
nba|LAL|1980|1|35|3|0
nba|LAL|1990|1|33|3|0.6
nba|LAL|2000|1|40|5|-1
nba|LAL|2010|1|60|4|-0.9
nba|LAL|2020|1|88|7|-8
nba|MEM|1990|1|56|0|-8
nba|MEM|2000|1|27|4|0
nba|MEM|2010|1|75|4|2.7
nba|MEM|2020|1|81|4|3.8
nba|MIA|1980|1|0|5|0.6
nba|MIA|1990|1|35|4|-2.2
nba|MIA|2000|1|35|3|-1.2
nba|MIA|2010|1|64|5|-3.9
nba|MIA|2020|1|64|7|-4.9
nba|MIL|1960|1|11|0|-2.8
nba|MIL|1970|1|11|6|3.6
nba|MIL|1980|1|28|6|2.4
nba|MIL|1990|1|33|6|-1.8
nba|MIL|2000|1|43|3|-1.3
nba|MIL|2010|1|82|0|1.5
nba|MIL|2020|1|69|3|-5.4
nba|MIN|1980|1|0|5|3.5
nba|MIN|1990|1|50|6|-5.1
nba|MIN|2000|1|50|6|1.6
nba|MIN|2010|1|39|1|-8
nba|MIN|2020|1|86|4|-1.5
nba|NOP|2000|1|60|7|-0.8
nba|NOP|2010|1|55|6|-8
nba|NOP|2020|1|0|7|-1.3
nba|NYK|1960|1|3|7|-2.7
nba|NYK|1970|1|3|5|-6.2
nba|NYK|1980|1|27|6|-2.3
nba|NYK|1990|1|45|6|4.2
nba|NYK|2000|1|45|4|-7.5
nba|NYK|2010|1|53|4|-5.3
nba|NYK|2020|1|70|2|0
nba|OKC|2000|1|65|5|0
nba|OKC|2010|1|65|0|-3.6
nba|OKC|2020|1|85|4|8
nba|ORL|1980|1|0|3|3.5
nba|ORL|1990|1|36|0|-2.1
nba|ORL|2000|1|54|7|-2
nba|ORL|2010|1|71|4|-6.6
nba|ORL|2020|1|90|4|-4.8
nba|PHI|1960|1|2|7|2.2
nba|PHI|1970|1|5|6|-1.2
nba|PHI|1980|1|30|4|-1.1
nba|PHI|1990|1|31|6|-4
nba|PHI|2000|1|31|6|-0.9
nba|PHI|2010|1|41|3|0
nba|PHI|2020|0|54|3|-7.1
nba|PHX|1960|1|14|5|-4.8
nba|PHX|1970|1|26|6|-3.4
nba|PHX|1980|1|26|4|2.2
nba|PHX|1990|1|24|6|-2.7
nba|PHX|2000|1|53|3|-0.8
nba|PHX|2010|1|55|0|-4.8
nba|PHX|2020|1|80|4|-1.3
nba|POR|1970|1|8|4|2.7
nba|POR|1980|1|8|3|-3
nba|POR|1990|1|39|6|3.1
nba|POR|2000|1|61|4|8
nba|POR|2010|1|67|4|-3.9
nba|POR|2020|1|0|4|-4.2
nba|SAC|1960|0|16|5|-3
nba|SAC|1970|1|24|6|-6
nba|SAC|1980|1|24|3|-2.6
nba|SAC|1990|1|10|4|-5.7
nba|SAC|2000|1|39|6|2.4
nba|SAC|2010|1|75|6|-7.2
nba|SAC|2020|1|63|7|-2.7
nba|SAS|1970|1|25|1|-1.9
nba|SAS|1980|1|24|4|-7
nba|SAS|1990|1|46|6|-1.5
nba|SAS|2000|1|46|7|6.8
nba|SAS|2010|1|46|7|5.1
nba|SAS|2020|1|46|3|-6.6
nba|SEA|1960|1|19|7|-8
nba|SEA|1970|1|19|6|1.7
nba|SEA|1980|1|42|6|2.6
nba|SEA|1990|1|43|4|3.2
nba|SEA|2000|1|61|3|-1.2
nba|TOR|1990|1|0|6|-5.2
nba|TOR|2000|1|19|4|-0.7
nba|TOR|2010|1|66|3|3.8
nba|TOR|2020|1|72|2|-8
nba|UTA|1970|1|13|4|-5.8
nba|UTA|1980|1|37|6|-3.1
nba|UTA|1990|1|32|0|5
nba|UTA|2000|1|32|4|0.5
nba|UTA|2010|1|73|4|0
nba|UTA|2020|1|89|4|-1.3
nba|WAS|1960|1|5|7|0.9
nba|WAS|1970|1|10|5|-3.8
nba|WAS|1980|1|5|5|-6.2
nba|WAS|1990|1|42|7|-3
nba|WAS|2000|1|62|3|-4.7
nba|WAS|2010|1|65|4|-5.6
nba|WAS|2020|1|0|7|-8
star|EAST|1960|1|0|5|0
star|EAST|1970|1|0|4|0
star|EAST|1980|1|0|4|0
star|EAST|1990|1|0|5|0
star|EAST|2000|1|0|3|0
star|EAST|2010|1|0|4|0
star|EAST|2020|1|0|3|0
star|WEST|1960|1|0|4|0
star|WEST|1970|1|0|4|0
star|WEST|1980|1|0|4|0
star|WEST|1990|1|0|4|0
star|WEST|2000|1|0|4|0
star|WEST|2010|1|0|4|0
star|WEST|2020|1|0|1|0
col|ALA|2000|1|0|3|-3.5
col|ALA|2010|1|0|6|-6.3
col|ALA|2020|1|138|6|0
col|ALA|LEG|0|0|6|0
col|ARIZ|2000|1|99|3|-7.2
col|ARIZ|2010|1|0|5|1.6
col|ARIZ|2020|1|0|4|5.3
col|ARIZ|LEG|0|99|6|0
col|ARK|2000|1|0|6|-2.2
col|ARK|2020|1|142|6|-2.8
col|ARK|LEG|0|97|3|0
col|AUB|2000|1|0|6|-5.5
col|AUB|2010|1|131|7|-2
col|AUB|2020|1|131|4|7.5
col|AUB|LEG|0|0|3|0
col|BAY|2000|1|136|6|-5.5
col|BAY|2010|1|136|4|-5.7
col|BAY|2020|1|136|6|6.6
col|BYU|2000|1|0|4|-2.3
col|BYU|2010|0|0|7|-7.7
col|BYU|2020|1|0|3|1.9
col|BYU|LEG|0|0|3|0
col|CIN|2000|1|0|4|-3.7
col|CIN|2010|1|140|6|-2.3
col|CIN|2020|1|0|3|-2.3
col|CIN|LEG|0|0|0|0
col|CONN|2000|1|102|4|-3.8
col|CONN|2010|1|0|6|-0.8
col|CONN|2020|1|139|5|1.8
col|CONN|LEG|0|102|6|0
col|CUSE|2000|1|98|3|-7.2
col|CUSE|2010|1|98|6|-6.1
col|CUSE|2020|1|98|3|-8
col|CUSE|LEG|0|98|6|0
col|DAV|2000|1|129|6|-6.9
col|DAV|2020|1|129|3|-8
col|DUKE|2000|1|94|6|-0.7
col|DUKE|2010|1|94|7|0
col|DUKE|2020|1|146|4|1.1
col|DUKE|LEG|0|94|6|0
col|FLA|2000|1|119|4|3.2
col|FLA|2010|1|119|2|3.9
col|FLA|2020|1|147|4|4.6
col|FLA|LEG|0|119|0|0
col|GONZ|2000|1|121|4|-7.9
col|GONZ|2010|1|121|4|0
col|GONZ|2020|1|121|4|0
col|GONZ|LEG|0|121|4|0
col|GT|2000|1|0|6|-4.2
col|GT|2010|1|0|5|-8
col|GT|2020|0|0|0|-8
col|GT|LEG|0|116|6|0
col|GTWN|2000|1|133|4|-5.5
col|GTWN|2010|1|133|4|-1
col|GTWN|2020|0|0|6|-8
col|GTWN|LEG|0|95|5|0
col|ILL|2000|1|0|0|0.7
col|ILL|2010|1|0|3|-3.5
col|ILL|2020|1|141|3|-0.8
col|ILL|LEG|0|0|3|0
col|ISU|2000|1|0|4|-8
col|ISU|2010|1|0|6|-6.7
col|ISU|2020|1|148|6|2.8
col|ISU|LEG|0|0|7|0
col|IU|2000|1|0|4|-1.8
col|IU|2010|1|132|5|3.8
col|IU|2020|1|0|4|-8
col|IU|LEG|0|93|3|0
col|KU|2000|1|118|4|-1.5
col|KU|2010|1|118|4|-3.1
col|KU|2020|1|118|4|-2.6
col|KU|LEG|0|107|3|0
col|LOU|2000|1|96|3|-0.6
col|LOU|2010|1|96|6|2.3
col|LOU|2020|0|0|7|5.1
col|LOU|LEG|0|101|0|0
col|LSU|2000|1|0|4|-3.9
col|LSU|2020|1|0|3|-5.2
col|LSU|LEG|0|105|6|0
col|MARQ|2000|1|132|6|0
col|MARQ|2010|1|0|3|-2.9
col|MARQ|2020|1|144|6|0
col|MEMP|2000|1|117|3|7.3
col|MEMP|2010|0|0|5|-5.7
col|MEMP|LEG|0|0|4|0
col|MICH|2000|1|0|6|-3.4
col|MICH|2010|1|124|2|-2.5
col|MICH|2020|1|0|4|2.9
col|MICH|LEG|0|112|6|0
col|MSU|2000|1|106|0|3.6
col|MSU|2010|1|106|4|-2
col|MSU|2020|1|106|3|4.7
col|MSU|LEG|0|106|3|0
col|ND|2000|1|145|7|-7.3
col|ND|2010|1|145|6|-1.9
col|ND|2020|1|145|4|-5.3
col|ND|LEG|0|0|4|0
col|NOVA|2000|1|120|3|1.8
col|NOVA|2010|1|120|7|1.8
col|NOVA|2020|1|120|5|-0.8
col|NOVA|LEG|0|111|3|0
col|ORE|2000|1|0|2|-8
col|ORE|2010|1|137|6|-1.9
col|ORE|2020|1|137|6|-4.5
col|OSU|2000|1|125|6|-2.1
col|OSU|2010|1|125|4|2.2
col|OSU|2020|1|0|1|0
col|OSU|LEG|0|0|3|0
col|OU|2000|1|135|6|-4.4
col|OU|2010|1|0|2|-5.2
col|OU|2020|1|0|3|1.9
col|OU|LEG|0|135|3|0
col|PUR|2000|1|134|6|5.1
col|PUR|2010|1|134|4|-1.4
col|PUR|2020|1|134|4|-2.8
col|PUR|LEG|0|113|3|0
col|SJU|2000|1|0|6|-8
col|SJU|2010|1|0|6|-7.3
col|SJU|2020|1|96|6|-7.7
col|SJU|LEG|0|103|0|0
col|STAN|2000|1|0|3|-6.9
col|STAN|2010|1|0|4|0
col|STAN|2020|1|0|7|-8
col|TENN|2000|1|131|3|0
col|TENN|2010|1|126|6|-2
col|TENN|2020|1|126|2|2
col|TEX|2000|1|126|6|-8
col|TEX|2010|1|126|4|-2.3
col|TEX|2020|1|0|1|0.7
col|TEX|LEG|0|0|7|0
col|UCLA|2000|1|127|2|3.6
col|UCLA|2010|1|0|6|-6.7
col|UCLA|2020|1|140|3|4.3
col|UCLA|LEG|0|91|3|0
col|UH|2000|0|0|6|-7.8
col|UH|2010|1|135|0|5
col|UH|2020|1|135|0|8
col|UH|LEG|0|104|6|0
col|UK|2000|1|130|4|-2.2
col|UK|2010|0|117|6|2.1
col|UK|2020|1|117|6|-0.9
col|UK|LEG|0|96|3|0
col|UMD|2000|1|128|6|-3.1
col|UMD|2010|1|0|4|-4.6
col|UMD|2020|1|0|6|1
col|UMD|LEG|0|128|6|0
col|UNC|2000|1|107|6|3.2
col|UNC|2010|1|107|4|2.6
col|UNC|2020|1|149|4|2.8
col|UNC|LEG|0|92|5|0
col|USC|2000|1|0|3|-6
col|USC|2010|0|0|4|-5.5
col|USC|2020|1|0|4|-3.6
col|UVA|2000|1|0|3|-8
col|UVA|2010|1|122|4|5.6
col|UVA|2020|1|122|4|0
col|UVA|LEG|0|0|4|0
col|WAKE|2000|1|0|6|-5.6
col|WAKE|2010|1|0|3|-8
col|WAKE|2020|1|0|6|-3.8
col|WAKE|LEG|0|0|7|0
col|WIS|2000|1|123|6|3.7
col|WIS|2010|1|123|7|1.9
col|WIS|2020|1|0|3|1.5
col|WIS|LEG|0|0|1|0$d$,E'\n') l) q;
insert into rtt.pool select a[1]::int,a[2]::int,a[3],a[4],a[5],a[6]::int,a[7]::numeric,a[8]::numeric,a[9]::numeric,a[10]::numeric,a[11]::numeric,a[12]='1',a[13]::int,a[14]::numeric,a[15]::int,a[16]='1',a[17],a[18]::int,a[19]::int,a[20]::int,a[21]::int from (select string_to_array(l,'|') a from regexp_split_to_table($d$1|1|nba|ATL|1960|24|31.1|18.7|3.7|1|1|1|1962|91|81|0|85579989|11|0|3|2
2|2|nba|ATL|1960|1|20|5.3|8.3|1.8|0.2|1|1968|86.2|73|0|75761599|13|0|5|3
3|3|nba|ATL|1960|16|21.5|11.1|1.8|0.8|1.7|1|1969|85.8|81|0|63249945|14|0|4|2
4|4|nba|ATL|1960|24|14.8|14.4|4.2|1.1|1|1|1970|85.3|78|0|44537974|12|0|8|3
5|5|nba|ATL|1960|6|22.1|9.3|4.9|1.1|0.6|1|1961|84.8|76|1|89987689|12|6|5|3
6|6|nba|ATL|1960|6|25.4|4.7|3.5|1|0.5|1|1970|84|77|1|88786268|10|6|2|2
7|7|nba|ATL|1960|24|22|10.1|2.6|0.9|1.3|1|1961|84|81|0|74359867|9|0|5|0
8|8|nba|ATL|1960|6|21.1|5|3.5|1.2|0.2|1|1970|81.5|77|0|33482277|11|0|8|4
9|9|nba|ATL|1960|24|13.6|9.7|2.9|0.9|1.6|0|1970|81.4|81|0|33327843|10|0|3|3
10|10|nba|ATL|1960|3|15.3|4|6.8|1.6|0.2|1|1970|81.2|74|1|98975377|9|6|3|4
11|11|nba|ATL|1960|2|14.9|3.9|4.9|1.4|0.2|1|1966|78.2|76|1|87864377|11|6|4|2
12|12|nba|ATL|1960|24|13.4|11.7|2|0.8|0.7|1|1968|78|79|0|21216832|15|0|6|3
13|13|nba|ATL|1960|3|11.7|4.7|4.2|1.3|0.2|0|1963|75.1|73|0|32430242|9|0|4|2
14|14|nba|ATL|1960|3|10.1|3.4|3.3|1.2|0.2|0|1963|70.9|74|0|21320130|10|0|4|2
15|15|nba|ATL|1960|4|7.4|4.6|1.8|0.8|0.4|0|1963|65.6|79|0|00110110|8|0|4|2
16|16|nba|ATL|1970|2|27.7|4.9|5.2|1.5|0.2|1|1974|88.3|77|1|99997499|9|6|2|2
17|17|nba|ATL|1970|24|22.4|12.8|2.7|1.1|0.6|1|1977|88.1|79|0|74459888|12|0|2|2
18|6|nba|ATL|1970|6|25.4|5.4|3.3|2.5|0.4|1|1974|87.9|77|1|89896798|9|6|5|1
19|18|nba|ATL|1970|16|18.6|12.8|3.2|1|2|1|1972|87.7|83|0|54469966|12|0|4|3
20|19|nba|ATL|1970|12|24.2|9.1|1.8|1.4|0.4|1|1977|86.6|78|0|23376786|13|0|2|3
21|20|nba|ATL|1970|24|16.5|10.3|2.3|1.2|1.7|1|1980|85.2|80|0|53338873|15|0|9|3
22|4|nba|ATL|1970|24|11.9|15|2.9|0.9|1.1|1|1971|83|78|0|22316952|13|0|6|3
23|21|nba|ATL|1970|3|14.1|4.3|5.7|2.2|0.3|0|1974|82.2|75|0|54661584|7|0|5|2
24|10|nba|ATL|1970|3|16.5|3.7|6.3|1.5|0.2|1|1971|81.5|74|0|54671375|10|0|2|3
25|22|nba|ATL|1970|2|18.5|2.5|4.7|1.5|0.3|1|1980|81|74|1|88874266|9|3|8|3
26|23|nba|ATL|1970|3|11.3|2.7|8.4|1.7|0.2|0|1977|80.7|75|0|43651362|10|0|4|3
27|24|nba|ATL|1970|16|8.9|9.4|0.9|0.7|3|0|1980|80.1|85|0|00007902|17|0|6|3
28|25|nba|ATL|1970|24|12.7|9.2|2.5|1|0.8|0|1978|80|81|0|22226742|9|0|3|2
29|26|nba|ATL|1970|24|10.4|10.7|2.3|0.9|0.8|0|1973|78.4|78|0|11204831|13|0|3|3
30|27|nba|ATL|1970|24|10.4|9.3|2|0.7|0.7|0|1975|77.3|82|0|11105810|11|0|2|2
31|28|nba|ATL|1970|1|9.7|2.8|5.2|1.8|0.2|0|1978|75.5|76|1|87826368|8|6|5|3
32|29|nba|ATL|1980|12|30.3|7.9|2.6|1.8|0.6|1|1986|89.8|80|1|79898898|11|3|3|4
33|20|nba|ATL|1980|24|18.6|11.8|2.7|1|1.5|1|1982|87.2|80|0|54349965|13|0|9|2
34|30|nba|ATL|1980|24|20.2|11.8|1.4|1|1.2|1|1989|86.5|82|0|63249954|16|0|2|3
35|31|nba|ATL|1980|1|14.2|4.6|9.3|1.8|0.5|1|1988|84.9|76|0|64742685|11|1|6|2
36|19|nba|ATL|1980|12|21.7|5.7|1.2|1.5|0.2|1|1981|82.5|78|0|22263573|13|0|2|2
37|22|nba|ATL|1980|2|19.1|2.4|5.4|1.7|0.1|1|1981|82.3|74|0|54681276|10|0|6|2
38|24|nba|ATL|1980|16|7.8|9.3|0.9|0.6|4.3|0|1983|81.8|85|0|00007902|10|0|8|2
39|32|nba|ATL|1980|24|16.1|10.5|0.8|0.8|0.8|1|1987|81.6|84|0|31028922|15|0|2|2
40|33|nba|ATL|1980|3|15.8|3|4.7|1.3|0.2|1|1989|78.9|78|1|87875266|8|3|3|4
41|34|nba|ATL|1980|1|12.5|2.1|6.2|1.8|0.2|0|1981|78.5|73|1|97825368|11|3|4|0
42|35|nba|ATL|1980|8|9.8|7.6|1.4|0.9|0.9|0|1985|75.2|80|0|10102620|14|0|3|3
43|36|nba|ATL|1980|1|9.2|2.5|5.8|1.3|0.1|0|1990|74.2|66|1|87815137|9|3|3|2
44|37|nba|ATL|1980|6|12.9|2.1|3.8|1|0.2|0|1986|73.5|78|0|22350032|9|0|3|2
45|38|nba|ATL|1980|24|8.3|5.7|0.7|0.5|0.8|0|1986|69|84|0|00003400|13|0|3|2
46|39|nba|ATL|1980|28|8.8|3.6|1.3|0.5|1|0|1988|68.6|81|0|00010301|14|0|4|2
47|40|nba|ATL|1980|2|10.9|1.7|2.6|0.5|0.1|0|1990|67.7|74|0|10110000|8|0|0|2
48|29|nba|ATL|1990|12|25.9|9|3.3|1.5|0.8|1|1991|89.3|80|1|79899799|11|5|3|2
49|32|nba|ATL|1990|24|18.3|15.5|2.1|0.9|0.7|1|1992|87.7|84|0|53249944|11|1|1|3
50|41|nba|ATL|1990|1|17.4|5.3|5.9|2.7|0.3|1|1997|87.6|72|1|99946699|6|17|8|3
51|42|nba|ATL|1990|16|13.3|11.6|1.4|0.6|3.3|1|1997|86.9|86|0|21119911|14|0|9|4
52|43|nba|ATL|1990|24|18.1|8.8|2.7|1.2|0.8|1|1997|86.1|83|0|54358765|10|2|4|3
53|44|nba|ATL|1990|6|20.1|4.2|4|1|0.4|1|1998|84.6|80|1|77786266|7|8|2|2
54|45|nba|ATL|1990|6|19.3|4.3|3.7|0.7|0.1|0|2000|82.3|77|0|33372036|4|5|0|1
55|46|nba|ATL|1990|28|13.1|9.6|2.2|1.3|0.4|0|1996|82.1|80|0|22344862|11|3|3|4
56|31|nba|ATL|1990|1|15.2|3.2|4.3|1.9|0.6|1|1991|80.9|76|1|98835578|8|8|5|2
57|47|nba|ATL|1990|6|14.8|4.8|2.3|1.8|0.5|0|1994|80.1|80|0|23361672|14|0|6|3
58|48|nba|ATL|1990|16|12.9|6.5|1.2|0.7|1.7|0|1996|79.6|83|0|21017711|8|0|3|3
59|49|nba|ATL|1990|28|13.2|7|0.9|1|0.7|0|2000|78.4|81|0|21033520|10|0|2|2
60|50|nba|ATL|1990|6|10.2|4.6|2.2|1.3|0.1|0|1998|74.5|78|0|11230340|5|6|4|3
61|51|nba|ATL|1990|6|12.7|3.2|1.4|0.7|0.3|0|1992|71.3|79|0|00020000|14|1|1|2
62|38|nba|ATL|1990|24|3.5|5.5|1.8|1|1.3|0|1993|68.8|84|0|01103611|7|0|6|3
63|52|nba|ATL|2000|28|21.2|9|3.1|1.3|1.1|1|2002|88.7|81|0|85498887|9|1|3|4
64|53|nba|ATL|2000|28|16.4|8.6|3.3|1.4|2.9|0|2007|88.6|81|0|65478984|12|5|6|3
65|54|nba|ATL|2000|28|20.4|9.4|3.7|1.2|0.6|1|2005|88.1|81|0|75598788|11|8|2|3
66|55|nba|ATL|2000|6|20.2|4.1|6.5|1.3|0.4|1|2006|87.3|79|1|88997388|5|8|1|3
67|56|nba|ATL|2000|12|20.8|6.6|3|1.3|0.4|1|2003|86.2|79|1|67787586|3|7|1|2
68|57|nba|ATL|2000|3|19.3|3.5|5.7|1.8|0.2|0|2002|86|74|1|99985488|5|12|4|4
69|42|nba|ATL|2000|16|9.1|14.1|1.1|0.4|2.8|1|2001|84.6|86|0|00008902|12|0|9|2
70|58|nba|ATL|2000|28|18.6|6.9|3.1|1.1|0.2|0|2006|84.6|81|0|54486565|9|5|1|2
71|59|nba|ATL|2000|14|18.1|4.6|3.1|1.8|0.3|0|2004|84.2|80|1|78885687|8|11|3|3
72|60|nba|ATL|2000|24|14.2|9.9|2.3|0.7|1.1|1|2010|83.4|80|0|22217832|10|0|3|2
73|61|nba|ATL|2000|1|14.1|3.2|6.5|1.1|0.1|0|2008|81.3|73|1|97825145|3|13|1|2
74|62|nba|ATL|2000|7|13|6.2|2.3|1.1|0.7|0|2007|79.7|80|0|22241441|17|4|3|2
75|63|nba|ATL|2000|16|11.7|7.9|1.7|1.1|0.5|0|2006|79.3|83|0|11116630|17|0|1|2
76|64|nba|ATL|2000|12|14.8|5.7|1.7|1|0.4|0|2008|78.7|80|0|01142332|8|0|2|2
77|65|nba|ATL|2000|1|13.5|2.2|5.4|0.5|0|0|2005|77.4|72|0|42310013|6|7|0|1
78|66|nba|ATL|2000|24|9.7|7.9|0.4|0.8|0.7|0|2002|75.1|82|0|00004610|13|0|1|2
79|67|nba|ATL|2010|1|29.6|4.3|9.3|1.1|0.1|1|2020|90.1|74|1|99978189|5|15|1|3
80|53|nba|ATL|2010|28|18.8|9.6|3.9|1.4|1.7|0|2012|89.3|81|0|75598887|8|3|6|3
81|68|nba|ATL|2010|24|17.1|9|3.3|1.8|1.7|1|2016|87.4|79|0|65548895|10|7|8|2
82|60|nba|ATL|2010|24|17.4|10.2|3.2|1.1|1.1|1|2013|87|80|0|54448875|10|0|4|1
83|69|nba|ATL|2010|28|21.6|10.1|1.5|0.8|1.6|0|2020|86.3|81|1|47469845|13|8|3|2
84|70|nba|ATL|2010|3|15.9|2.5|7|1.7|0.4|1|2015|84.1|75|1|87875375|10|7|4|3
85|71|nba|ATL|2010|24|13.5|12.7|1.4|0.9|1.2|1|2017|83.7|82|0|21117931|21|0|6|2
86|72|nba|ATL|2010|3|19.4|3.1|6.2|1.1|0.1|0|2018|83.3|73|0|65671157|8|7|1|2
87|55|nba|ATL|2010|6|18.8|3.7|3.9|0.8|0.2|1|2012|82.5|79|1|78775045|3|11|2|2
88|73|nba|ATL|2010|6|12.9|3.8|3.5|1.5|0.7|0|2018|78.4|76|1|67743467|6|13|5|2
89|74|nba|ATL|2010|14|14.1|4.7|2.6|1|0.5|0|2018|77.5|78|1|57643245|6|15|3|2
90|75|nba|ATL|2010|14|12.6|5.3|1.7|1.3|0.2|0|2015|76.4|78|1|46532346|8|15|4|2
91|76|nba|ATL|2010|14|12|4|2.9|1|0.3|1|2014|75.6|79|1|68743137|0|21|3|2
92|77|nba|ATL|2010|14|7.2|4.4|1.7|1.5|0.5|0|2017|70.6|78|0|01210541|10|10|6|2
93|67|nba|ATL|2020|1|28.4|3.7|9.7|0.9|0.1|1|2022|89.5|74|1|99978069|4|13|1|2
94|78|nba|ATL|2020|8|22.5|10.3|7.9|1.2|0.4|1|2026|89.2|80|1|69989899|7|9|4|1
95|79|nba|ATL|2020|3|22.5|5.3|6.4|1.4|0.3|1|2024|85.9|76|1|99997499|4|12|3|2
96|80|nba|ATL|2020|16|15.2|14.3|0.8|0.7|2|0|2021|85.5|82|0|31019922|20|0|3|2
97|81|nba|ATL|2020|7|14.1|5.9|4.4|3|0.7|0|2025|83.7|79|1|77875897|8|8|9|3
98|82|nba|ATL|2020|16|15.2|7.6|3.1|1.1|1.1|0|2026|81.5|82|1|48748757|6|14|4|2
99|83|nba|ATL|2020|7|20.8|3.4|3.7|1.3|0.5|0|2026|81.5|77|1|99886378|6|17|3|3
100|69|nba|ATL|2020|28|16.2|7.8|1.8|0.6|1|0|2022|80.4|81|1|36457625|9|9|3|2
101|84|nba|ATL|2020|3|18.7|3.1|4.1|1|0.6|0|2026|79.8|75|1|99865146|3|14|1|3
102|85|nba|ATL|2020|6|16.4|3.6|3.3|1.1|0.3|0|2021|77.9|77|1|89865158|3|19|4|2
103|86|nba|ATL|2020|12|19|3.9|1.5|0.8|0.1|0|2025|76.6|79|1|67454024|4|16|2|1
104|87|nba|ATL|2020|6|11.9|3.3|3.5|1.2|0.3|0|2021|74.3|78|1|67743246|3|17|4|3
105|88|nba|ATL|2020|28|13.3|4.1|1.5|0.6|0.2|0|2021|71.7|82|1|36333103|2|17|2|0
106|89|nba|ATL|2020|12|12.6|3.6|1.2|0.7|0.5|0|2025|70.8|80|1|36222104|8|14|0|2
107|90|nba|BKN|1970|4|24.2|9.5|2.4|1.5|0.5|1|1978|87.3|79|0|24485897|10|0|3|2
108|91|nba|BKN|1970|2|29.5|3.2|2.5|1.4|0.3|0|1978|86.2|74|1|88773266|7|6|2|2
109|92|nba|BKN|1970|1|20.5|2.4|7.5|1.7|0.3|1|1977|85.6|73|0|75661388|11|0|3|0
110|93|nba|BKN|1970|1|16.2|2.7|10.8|1.6|0.2|0|1978|85.2|72|0|64741276|8|0|3|2
111|94|nba|BKN|1970|12|19.7|9.7|2.1|1.5|0.4|1|1980|84.8|78|0|23375885|12|0|3|2
112|95|nba|BKN|1970|12|18.6|8.6|1.5|0.8|0.8|0|1977|82.5|81|0|12156733|11|0|2|3
113|96|nba|BKN|1970|1|13.3|3.3|6.8|2.7|0.3|0|1980|82.5|73|0|64631473|8|1|6|3
114|97|nba|BKN|1970|6|20.9|3.4|4|1.5|0.1|0|1980|82.3|76|1|88884386|7|3|3|3
115|98|nba|BKN|1970|24|8.7|9.6|1.4|1|3.4|0|1978|81.8|83|0|11105922|10|0|6|3
116|99|nba|BKN|1970|3|16.7|2.7|5.3|1.6|0.2|0|1979|80.4|72|0|54560264|8|0|3|2
117|100|nba|BKN|1970|2|19.3|3|1.8|1.5|0.5|0|1977|80|76|0|23250353|11|0|3|0
118|101|nba|BKN|1970|2|12.6|4.6|3.7|1.3|0.7|0|1977|78.2|75|0|23440352|11|0|4|2
119|102|nba|BKN|1970|24|9|8.4|1.4|1.3|0.7|0|1977|75.7|80|0|11103740|9|0|4|2
120|103|nba|BKN|1970|6|10.2|6.4|1.6|1|0.9|0|1977|74.8|79|1|46422537|13|6|4|2
121|104|nba|BKN|1970|16|4|7|1.2|1.5|1.5|0|1977|71.9|83|0|01104831|9|0|6|2
122|105|nba|BKN|1970|6|8.5|2.1|1.5|0.9|0.3|0|1980|65.1|78|0|00010010|11|0|3|1
123|106|nba|BKN|1980|3|20.1|5.6|8.2|3|0.3|1|1985|88.7|77|0|75793799|8|2|6|2
124|107|nba|BKN|1980|3|20.4|4|6|2.4|0.5|0|1982|86.4|75|1|99996698|10|3|6|0
125|108|nba|BKN|1980|24|18.2|12.3|2|0.8|1.3|1|1985|85.9|80|0|53238944|15|0|6|3
126|109|nba|BKN|1980|4|20.7|4.9|3.5|0.7|1.1|0|1987|83.2|81|0|24385536|13|0|3|0
127|110|nba|BKN|1980|28|19.5|7.6|1.7|0.9|0.8|0|1981|82.9|81|0|63267644|8|0|2|1
128|111|nba|BKN|1980|24|14.7|10.1|1.3|0.6|1.8|0|1990|82.9|85|0|31128912|12|1|3|1
129|112|nba|BKN|1980|16|16.9|9.4|1.6|0.8|1|0|1988|82.7|83|0|42139823|11|0|2|2
130|113|nba|BKN|1980|12|17.6|7.3|1.5|0.9|1.5|0|1988|82.6|81|0|12155733|10|0|3|1
131|114|nba|BKN|1980|6|17|5.8|3.7|1.2|0.5|0|1983|81.5|78|0|24472475|9|0|4|2
132|115|nba|BKN|1980|16|16.8|6.7|1.5|0.7|1.7|0|1984|81.5|83|0|42128712|17|0|4|0
133|116|nba|BKN|1980|2|20.6|2.6|4.1|1.5|0.1|1|1985|81.4|75|0|44581276|9|0|3|0
134|117|nba|BKN|1980|3|13.2|2.9|5.5|2.4|0.6|0|1983|81|75|0|44561573|9|1|6|3
135|118|nba|BKN|1980|3|10.3|4.3|7.4|2.2|0.1|0|1989|80.5|76|0|43651582|10|1|6|3
136|119|nba|BKN|1980|6|15.8|3.5|1.9|1.3|0.6|0|1990|77.6|77|0|23240342|9|3|3|2
137|120|nba|BKN|1980|6|11|6.1|3.2|1.1|0.3|0|1981|76.2|79|0|11341351|10|0|3|1
138|121|nba|BKN|1980|1|9.5|1.6|6|1.1|0.1|0|1984|72.5|73|0|42410021|7|1|3|4
139|122|nba|BKN|1990|3|23.4|2.6|8.7|1|0.1|1|1999|89.5|74|1|97895069|9|7|1|3
140|123|nba|BKN|1990|24|20.7|11.2|3.6|1.2|1.7|1|1993|89.2|82|0|75579988|9|2|5|2
141|124|nba|BKN|1990|6|21.8|6.1|4|1.9|0.6|0|1997|88.2|77|0|45693798|10|5|5|2
142|125|nba|BKN|1990|12|21.8|8.5|1.5|1|1.3|0|1999|88.1|82|0|14277754|8|2|2|2
143|126|nba|BKN|1990|1|18.8|3.9|9.6|1.9|0.2|1|1994|87.8|73|1|99956488|8|3|4|2
144|127|nba|BKN|1990|3|19.6|3|8|1.6|0.3|1|1998|87.6|75|0|65792388|6|2|4|0
145|128|nba|BKN|1990|3|15.9|2.5|9.6|1.7|0.1|0|1997|86.3|74|0|64771275|10|5|3|0
146|129|nba|BKN|1990|28|18.3|9.1|1.8|0.9|0.7|0|1996|84.6|81|0|52267743|8|0|2|4
147|130|nba|BKN|1990|6|16.5|5.9|5.2|0.9|0.5|0|1997|84.4|78|1|67876366|10|8|2|2
148|131|nba|BKN|1990|24|13.4|13.5|1.2|0.6|0.9|1|1997|84.3|81|0|21007911|11|0|0|1
149|41|nba|BKN|1990|1|13.8|3.7|6.8|2.4|0.6|1|1992|83.8|72|0|64631574|8|1|6|2
150|132|nba|BKN|1990|2|22.3|2.7|3.5|1.3|0.2|0|1993|82.8|77|1|88784276|10|4|4|2
151|133|nba|BKN|1990|3|17.2|4.7|2.3|1.7|0.5|0|1998|82.7|77|1|77662576|6|7|4|2
152|111|nba|BKN|1990|24|15|8.1|2.6|0.6|1.7|0|1992|82.7|85|0|32248813|9|0|3|2
153|134|nba|BKN|1990|14|13.2|6.6|2.8|1.7|1.2|0|1991|81.6|80|0|24453772|8|6|6|2
154|135|nba|BKN|1990|24|11.3|6.9|2|1|1.2|0|1996|79.2|83|0|22215721|8|0|6|4
155|136|nba|BKN|2000|14|27.5|5.9|4.7|1.5|0.6|1|2005|90.6|78|1|89998699|7|6|5|3
156|137|nba|BKN|2000|3|18.7|6.3|8.9|2.2|0.3|1|2003|90.2|76|1|98997699|6|9|8|3
157|122|nba|BKN|2000|3|23.9|3.1|7.6|1.2|0.1|1|2001|88.8|74|0|75792179|9|8|1|2
158|138|nba|BKN|2000|12|22.2|7.3|4|1|0.5|0|2005|87.7|79|0|25597578|8|5|3|2
159|139|nba|BKN|2000|3|21.3|3.3|6.9|1.7|0.2|1|2009|87.6|75|0|75792388|11|7|3|2
160|140|nba|BKN|2000|24|16.7|9.5|2.5|1.5|1.3|1|2004|87|81|0|54348884|11|0|6|2
161|141|nba|BKN|2000|16|18.8|8.6|2.3|0.7|1.7|1|2010|86.3|85|0|53259824|13|0|3|4
162|125|nba|BKN|2000|12|17|7.1|1.7|0.8|0.4|0|2001|81.9|82|1|46456523|6|8|0|2
163|133|nba|BKN|2000|3|13.1|4|2.5|1.5|0.5|0|2004|78.9|77|1|66642455|8|9|5|1
164|142|nba|BKN|2000|24|13.5|6.4|1.1|0.4|0.8|0|2006|77.6|84|0|20016500|10|0|2|1
165|143|nba|BKN|2000|28|10.2|7.2|1.1|0.7|1.4|0|2001|77.5|81|0|10013611|14|0|3|3
166|144|nba|BKN|2000|24|8.2|7.3|0.8|0.5|0.9|0|2008|72.8|82|0|00003600|23|0|1|2
167|145|nba|BKN|2000|24|6.4|6.1|1.3|0.9|0.9|0|2005|71.6|84|0|00003601|10|0|4|3
168|146|nba|BKN|2000|7|9.4|3.9|1.8|1|0.2|0|2001|71.5|77|0|10110120|5|7|3|2
169|147|nba|BKN|2010|3|21|3.3|8.7|1.2|0.4|1|2012|88.7|75|1|99997279|5|11|1|2
170|141|nba|BKN|2010|16|20.6|7.8|2|0.8|1.7|1|2016|86.1|85|0|63259835|9|0|3|1
171|148|nba|BKN|2010|3|21.1|3.9|7|1.2|0.2|1|2019|84.9|75|1|99987279|3|13|3|2
172|149|nba|BKN|2010|24|13.8|11|1.5|0.8|1.2|0|2012|83.8|81|0|21117921|12|0|2|2
173|150|nba|BKN|2010|3|20.6|3.5|6.8|0.6|0.3|0|2020|83.4|77|0|65583048|8|13|2|2
174|139|nba|BKN|2010|3|15|2.4|7.6|1.1|0.1|1|2011|82.6|75|0|54661154|8|7|2|2
175|151|nba|BKN|2010|28|15.1|9|1.9|1.5|0.5|0|2016|82.6|80|0|42255772|11|1|3|3
176|152|nba|BKN|2010|3|12.8|4.3|7.4|1.1|0.2|0|2016|81.8|75|0|44652153|3|9|2|1
177|153|nba|BKN|2010|6|18.7|4.2|4.4|1.2|0.2|0|2020|81.4|79|1|88886276|6|10|2|1
178|154|nba|BKN|2010|3|14.5|3.8|5.1|1.2|0.4|0|2017|80.4|75|1|87864255|6|13|4|0
179|155|nba|BKN|2010|14|13.9|6.8|2.5|1|0.7|0|2018|79.6|78|0|12242442|10|2|4|1
180|55|nba|BKN|2010|6|16.3|3|3.5|0.7|0.2|1|2013|78.8|79|1|67664023|2|12|1|3
181|156|nba|BKN|2010|16|11.1|9.6|1.6|0.6|1.3|1|2020|78.5|81|0|11107811|21|0|4|3
182|75|nba|BKN|2010|14|13.5|6.6|2|0.8|0.4|0|2018|77.3|78|1|56533335|6|16|3|2
183|157|nba|BKN|2010|14|14.5|4.3|2.1|0.6|0.2|0|2020|73.9|78|1|57533014|8|17|2|2
184|158|nba|BKN|2010|12|14.2|3.6|1.6|0.4|0.1|0|2017|72.4|79|1|36332003|8|15|0|4
185|159|nba|BKN|2020|3|24.6|8.5|10.9|1.3|0.8|1|2021|91.7|77|1|99998699|6|15|5|2
186|160|nba|BKN|2020|12|29.9|7.4|6.4|0.9|0.9|1|2022|90.7|83|1|79999679|3|8|4|1
187|161|nba|BKN|2020|3|26.9|4.8|6|1.4|0.7|1|2021|88.4|74|1|99997489|5|11|4|2
188|162|nba|BKN|2020|12|24.2|7.1|3|1.1|0.3|0|2026|84.9|82|1|89898578|5|16|2|1
189|163|nba|BKN|2020|24|22.1|6|4.5|1|0.2|1|2027|84.1|81|1|58878378|8|10|0|2
190|164|nba|BKN|2020|16|12.6|9.2|1.9|0.9|2.5|0|2023|82.7|83|0|22228821|19|0|6|2
191|165|nba|BKN|2020|14|19.6|4.5|3.6|1|0.4|0|2024|80.9|78|1|89876166|4|15|6|4
192|166|nba|BKN|2020|7|22.5|3.2|2.9|0.7|0.2|0|2024|80.1|75|1|88664026|3|11|1|1
193|167|nba|BKN|2020|28|18.8|4.3|3.4|0.9|0.4|0|2025|79.8|80|1|69777146|5|18|2|1
194|168|nba|BKN|2020|24|9.7|7.6|3.9|1.1|1.3|0|2027|79.2|82|0|13425742|18|5|4|1
195|169|nba|BKN|2020|14|8.8|5.1|3.7|0.9|0.6|0|2023|73.5|78|1|57733337|4|23|4|4
196|157|nba|BKN|2020|14|14.1|3.6|1.9|0.7|0.2|0|2021|72.8|78|1|68532016|4|20|1|1
197|170|nba|BKN|2020|28|12.3|4.1|1.6|0.8|0.7|0|2026|72.5|82|0|23132311|3|20|1|1
198|171|nba|BKN|2020|7|9|4.8|2.1|1.1|0.7|0|2022|72.3|76|0|12210320|11|6|5|3
199|172|nba|BKN|2020|12|8.5|4.7|1.6|0.8|0.6|0|2024|69.2|79|1|36311216|6|21|2|2
200|173|nba|BKN|2020|28|9.5|3.4|1.8|0.5|0.1|0|2025|66|78|1|25310003|4|19|1|2
201|174|nba|BOS|1960|16|15|24.7|4.7|1.1|2.8|1|1964|91|82|0|34559975|10|0|9|3
202|175|nba|BOS|1960|6|24.2|7.8|6.8|1.6|0.2|1|1970|87.9|77|1|99998699|10|6|8|4
203|176|nba|BOS|1960|6|25.9|5.1|2.8|1.2|0.2|1|1965|84.3|76|1|88785277|10|6|5|2
204|177|nba|BOS|1960|1|18.1|4.4|7.7|1.7|0.2|1|1961|83.4|73|0|74751488|10|0|7|3
205|178|nba|BOS|1960|12|22.1|9.5|2.1|0.8|0.6|1|1962|81.9|79|1|67678756|12|6|6|2
206|179|nba|BOS|1960|12|19.7|8.8|1.8|0.8|0.7|1|1969|81.8|79|0|12265744|12|0|5|4
207|180|nba|BOS|1960|3|14.2|3.6|4.7|1.4|0.2|0|1969|77.9|75|1|87854267|10|6|5|2
208|181|nba|BOS|1960|12|15.4|7.3|1.8|0.8|0.6|0|1970|77.3|78|0|01133532|14|0|3|4
209|182|nba|BOS|1960|1|8.3|4.1|5.6|1.5|0.2|0|1965|75.2|73|0|42510352|10|0|7|4
210|183|nba|BOS|1960|2|16|3.7|2.4|1.1|0.2|1|1961|74.2|73|1|77631135|9|6|5|1
211|184|nba|BOS|1960|6|15.1|5.5|1.8|1|0.2|0|1961|73.5|75|1|56532234|10|6|5|3
212|185|nba|BOS|1960|12|11.8|8.3|1.2|0.7|0.6|0|1965|73.3|78|0|00011610|13|0|5|3
213|186|nba|BOS|1960|12|10.5|4.7|1|0.7|0.4|1|1965|68|78|1|36311105|10|6|5|2
214|187|nba|BOS|1960|4|5.3|4.2|0.6|0.7|0.4|0|1962|58.9|77|0|00000100|9|0|5|2
215|175|nba|BOS|1970|6|28.9|9|7.5|1.4|0.7|1|1971|91.2|77|1|99998799|12|6|8|4
216|188|nba|BOS|1970|24|20.5|16.2|4.1|1.1|2.5|1|1973|91.1|81|0|75569988|8|0|6|2
217|189|nba|BOS|1970|12|21.3|10.4|4.5|1.7|0.6|1|1980|88.2|81|1|79999899|7|3|6|3
218|190|nba|BOS|1970|1|23.1|5.6|5.3|1.4|0.2|1|1972|85.8|75|1|98965489|8|6|5|2
219|191|nba|BOS|1970|4|19|9.9|2.9|1.2|0.9|0|1979|85.4|80|1|78788886|16|6|4|3
220|12|nba|BOS|1970|24|13.3|13|3.1|0.9|1|1|1973|83.3|79|0|22327953|11|0|8|4
221|192|nba|BOS|1970|3|18.2|4.4|4.6|1.4|0.3|1|1977|82.5|77|0|54581386|8|0|4|2
222|193|nba|BOS|1970|24|15.1|10|2.1|0.8|0.7|1|1977|81.6|80|0|32227833|14|0|3|4
223|92|nba|BOS|1970|1|14.1|2.5|8.4|1.3|0.1|1|1980|80.7|73|1|97936156|12|3|3|2
224|194|nba|BOS|1970|24|11.8|10.5|1.3|0.9|1.3|1|1978|80|80|0|21105821|14|0|6|0
225|195|nba|BOS|1970|6|15.6|3.3|4.7|1.5|0.3|0|1979|79.5|77|0|33571374|7|0|3|3
226|196|nba|BOS|1970|2|13.1|5.7|2.8|1.2|0.2|0|1973|76.4|77|0|21340352|10|0|8|2
227|181|nba|BOS|1970|12|13.9|6.9|1.9|0.8|0.6|0|1971|76.3|78|0|01132432|13|0|4|3
228|197|nba|BOS|1970|8|10.1|7.1|1.4|0.3|0.6|1|1977|72.3|79|0|00002500|12|0|2|1
229|198|nba|BOS|1970|28|9.3|6.6|1|0.7|0.6|0|1971|70.1|80|0|00011410|8|0|4|2
230|189|nba|BOS|1980|12|28.7|10.5|6.6|1.6|1.2|1|1985|92.3|81|1|89999899|8|3|6|2
231|199|nba|BOS|1980|24|26.1|9.9|2.6|0.5|2.2|1|1987|89.4|82|0|74269948|16|0|9|3
232|200|nba|BOS|1980|16|19.9|10.8|1.8|0.9|2.4|1|1982|87.7|85|0|63259934|14|0|5|3
233|201|nba|BOS|1980|6|18.5|4.7|2.7|1.5|0.9|1|1989|82.2|79|0|24372574|10|0|4|3
234|202|nba|BOS|1980|3|15.7|4|6.8|1.2|0.5|1|1985|81.9|76|1|98976275|9|3|8|3
235|203|nba|BOS|1980|3|15.7|3.1|6.2|1.4|0.2|1|1988|80.8|77|1|98976276|6|12|3|2
236|191|nba|BOS|1980|4|15.2|6.5|2.7|1|0.8|0|1981|80.3|80|0|13363553|17|0|4|2
237|92|nba|BOS|1980|1|13.8|2.2|7.7|0.9|0.2|1|1981|79.1|73|1|97826034|14|3|2|2
238|204|nba|BOS|1980|3|8.6|4.6|5.8|1|0.3|0|1989|75.2|78|1|77846145|9|3|3|3
239|205|nba|BOS|1980|1|11.6|1.9|3.8|1.5|0.2|0|1984|73.4|74|0|42410241|9|2|5|3
240|206|nba|BOS|1980|3|7.9|2.6|3.8|1.5|0.1|0|1983|70.3|75|0|21330241|8|0|6|2
241|195|nba|BOS|1980|6|8.9|2|3.6|1.2|0.3|0|1981|70.2|77|0|12330130|4|5|4|3
242|207|nba|BOS|1980|6|8.1|2.7|2.3|1.2|0.4|0|1982|68.5|78|0|11220230|9|1|5|0
243|208|nba|BOS|1980|6|8|2.4|1.1|0.5|0.3|1|1986|62.6|79|0|00000000|6|2|2|2
244|54|nba|BOS|1990|28|22.4|10.2|3.3|1.7|0.7|1|1998|90|81|0|85599898|9|5|3|3
245|189|nba|BOS|1990|12|19.4|8.5|7.2|1.8|1|1|1991|89.3|81|1|79999899|6|6|6|0
246|209|nba|BOS|1990|24|19.7|9.8|1.6|0.9|1.5|0|1996|87|83|0|63249944|12|0|3|1
247|210|nba|BOS|1990|3|16.8|3.6|7.3|2.2|0.2|0|1997|86.5|72|1|97975486|11|9|4|2
248|211|nba|BOS|1990|6|19.5|5.4|3|2.1|0.8|1|2000|86.1|79|1|77785796|6|8|6|3
249|201|nba|BOS|1990|6|20.8|4.3|3.7|1.5|1|1|1993|84.9|79|1|89897587|8|3|5|4
250|212|nba|BOS|1990|12|15.4|5.2|3.8|2.2|0.5|0|1997|84.1|79|1|57875786|13|9|5|2
251|199|nba|BOS|1990|24|18.4|7.1|1.9|0.4|2.1|1|1991|83.8|82|0|53138723|14|1|6|2
252|204|nba|BOS|1990|3|13.8|4.7|7.6|1.3|0.4|0|1991|82.8|78|1|88977376|9|3|4|2
253|213|nba|BOS|1990|3|15.5|3.9|4.5|2|0.6|0|1994|82.7|74|1|88864578|10|3|6|1
254|200|nba|BOS|1990|16|14.9|10.6|0.8|0.8|1.3|1|1991|82.4|85|0|31029911|19|0|3|3
255|214|nba|BOS|1990|1|13.3|2.5|8.8|1.1|0.1|0|1994|81.4|72|0|53521043|10|2|1|2
256|215|nba|BOS|1990|6|15.6|3.3|3.1|1.2|0.4|0|1991|78|77|1|77753255|14|3|4|4
257|216|nba|BOS|1990|14|15|4.6|1.8|1|0.2|0|1997|78|80|0|11141132|18|0|1|2
258|217|nba|BOS|1990|12|13.5|6|2|0.9|0.6|1|1993|77.5|79|0|01132331|10|0|3|3
259|218|nba|BOS|1990|3|13|2.4|3.8|0.7|0|1|1996|74.7|71|1|76633013|5|15|1|2
260|211|nba|BOS|2000|6|25.9|7.3|4.4|1.8|0.8|1|2003|91|79|0|55695799|8|8|5|3
261|54|nba|BOS|2000|28|23.4|8.9|5.5|1.7|0.6|1|2001|91|81|1|89999899|8|11|3|4
262|219|nba|BOS|2000|24|18.8|9.2|3.4|1.4|1.3|1|2008|87.9|83|0|64469886|6|0|9|2
263|220|nba|BOS|2000|3|13.7|4.4|9.8|2.3|0.1|1|2010|87.2|73|0|54761484|14|2|9|3
264|221|nba|BOS|2000|6|19.7|4.5|5.3|1.2|0.2|0|2006|85.8|78|0|45683287|7|6|2|3
265|222|nba|BOS|2000|24|16|11|1.3|0.7|1.5|0|2007|85.3|82|0|32128922|12|0|3|2
266|223|nba|BOS|2000|6|18.2|3.5|2.8|0.9|0.2|1|2009|80.4|77|1|78664035|5|15|3|3
267|224|nba|BOS|2000|14|17.5|3.8|3.2|0.6|0.1|1|2006|80.2|79|1|56564024|6|8|1|1
268|225|nba|BOS|2000|3|11.8|4.1|4.6|1.2|0.6|0|2006|80|75|1|76744244|8|10|4|2
269|226|nba|BOS|2000|3|11.3|3.1|6.1|1.1|0.2|1|2005|79.1|76|0|43551142|11|5|6|3
270|227|nba|BOS|2000|16|10.3|7.2|0.9|1|1.3|0|2004|78|84|0|11006711|14|0|3|3
271|228|nba|BOS|2000|24|8.5|8.1|1.3|0.3|2|0|2009|77.4|82|0|00004702|15|0|5|2
272|229|nba|BOS|2000|7|11.5|3.8|1.7|1.5|0.4|0|2007|75.3|76|0|11120441|15|4|6|0
273|216|nba|BOS|2000|14|9.1|4.7|1.7|1|0.2|0|2003|72|80|0|00120120|10|6|3|2
274|230|nba|BOS|2000|24|7.3|6.5|0.7|0.5|1.2|0|2003|71.9|83|0|00003601|11|0|3|1
275|231|nba|BOS|2000|28|7.9|3.1|1.6|0.9|0.3|0|2004|68.4|82|1|36320104|2|23|3|2
276|220|nba|BOS|2010|3|13.7|5.6|11.1|1.8|0.2|1|2013|88.1|73|0|54761585|10|3|6|1
277|232|nba|BOS|2010|1|28.9|2.7|5.9|0.9|0.2|1|2017|88|69|1|99957059|9|14|2|2
278|161|nba|BOS|2010|3|23.8|5|6.9|1.5|0.5|1|2019|87.7|74|1|99997499|6|11|5|2
279|233|nba|BOS|2010|14|23.4|7|3|1.4|0.9|1|2020|86.3|80|1|89898688|7|12|5|3
280|211|nba|BOS|2010|6|18.6|6.3|4.8|1.1|0.4|1|2013|85.5|79|1|88887487|6|11|4|3
281|219|nba|BOS|2010|24|15.8|8.2|2.9|0.9|1|1|2012|84.4|83|0|43348743|5|0|8|2
282|60|nba|BOS|2010|24|14|6.8|5|0.8|1.3|1|2017|83.3|80|1|37737646|6|10|6|2
283|234|nba|BOS|2010|1|20.4|3.9|4.8|0.9|0.5|1|2020|82.6|72|1|99846147|5|17|3|2
284|235|nba|BOS|2010|14|20.3|6.4|2.1|1.1|0.4|1|2020|82|78|1|78666465|7|12|3|2
285|236|nba|BOS|2010|14|17.5|6.7|4.1|0.7|0.4|1|2020|81.6|79|1|67777446|6|10|3|2
286|237|nba|BOS|2010|24|13.3|7.6|2.3|0.8|0.7|0|2015|80|81|0|22225622|7|8|2|2
287|238|nba|BOS|2010|7|16.3|6.1|2.2|1.2|0.2|0|2017|80|75|1|77642356|7|11|6|2
288|239|nba|BOS|2010|7|12.9|3.8|4.9|1.7|0.5|0|2020|79.2|75|1|88854468|3|19|9|2
289|240|nba|BOS|2010|12|14.2|5.1|1.8|1.7|0.5|0|2016|79.1|78|1|57543667|7|14|5|2
290|241|nba|BOS|2010|28|17.6|4.3|1.6|0.8|0.4|0|2015|79|80|1|36355123|7|10|2|2
291|242|nba|BOS|2010|28|12.5|6.2|0.9|0.6|0.9|0|2012|76.8|80|0|10023410|6|0|3|4
292|233|nba|BOS|2020|14|30.1|8.8|4.6|1.1|0.7|1|2023|90.1|80|1|99999799|6|14|4|2
293|235|nba|BOS|2020|14|28.7|6.9|5.1|1|0.4|1|2026|88.2|78|1|89898489|4|8|3|2
294|243|nba|BOS|2020|24|20.1|7.2|2|0.7|1.9|1|2024|84.2|86|1|48559727|7|12|5|1
295|244|nba|BOS|2020|14|19.2|5.2|3.9|2.1|0.4|1|2027|83.7|80|1|99997799|4|16|6|2
296|245|nba|BOS|2020|7|16.5|4.4|5.4|1.1|1.3|0|2026|82.3|76|0|55673565|2|19|6|3
297|234|nba|BOS|2020|1|19.3|4|4.9|1.1|0.3|1|2021|82|72|1|99946157|3|17|2|1
298|246|nba|BOS|2020|24|10|9.6|2|0.9|2.2|0|2022|80.9|81|0|11205821|22|0|8|1
299|239|nba|BOS|2020|7|13.1|3.5|5.7|1.5|0.5|0|2021|79.4|75|1|88854367|3|18|6|2
300|247|nba|BOS|2020|3|17|3.9|5.2|0.7|0.1|0|2026|78.6|73|1|98855025|2|17|2|3
301|60|nba|BOS|2020|24|10.2|7.7|3.4|0.7|1.3|1|2022|78.5|80|1|26615626|4|15|6|2
302|248|nba|BOS|2020|7|12.5|5.4|4.8|0.9|0.8|1|2024|78.5|76|1|77845447|4|15|8|2
303|249|nba|BOS|2020|16|10.2|8.4|1.7|0.8|1.3|0|2026|77|84|0|11117811|15|0|5|2
304|250|nba|BOS|2020|24|6|5.3|1.6|0.5|1|0|2025|67.5|85|0|00003501|20|0|4|2
305|251|nba|BOS|2020|28|8.1|4.6|1.7|0.5|0.4|0|2023|67.2|79|1|25311104|3|20|3|3
306|252|nba|BOS|2020|14|9.2|3.8|1.5|0.5|0.3|0|2026|66.3|79|1|46311006|1|23|2|3
307|129|nba|CHA|1980|28|18.8|8.8|1.5|1.1|0.8|0|1990|83.8|81|0|63267753|12|0|2|2
308|253|nba|CHA|1980|6|22.6|3.8|3.2|1.2|0.2|1|1989|82.7|78|1|88785276|9|3|2|2
309|254|nba|CHA|1980|1|9.4|2.6|10.7|2|0|0|1990|81.6|63|0|53621362|6|1|5|3
310|255|nba|CHA|1980|8|11.1|9.4|2.1|1.3|0.8|0|1989|79.6|80|0|22214751|14|0|4|2
311|256|nba|CHA|1980|3|16|2.5|2.4|1.5|0.4|0|1990|77.4|76|1|77652357|7|4|4|1
312|257|nba|CHA|1980|24|11.1|8.4|1.2|1.1|0.7|0|1990|77.4|81|0|11104730|10|0|2|3
313|258|nba|CHA|1980|7|17.5|3.3|2.4|0.9|0.1|0|1990|77.2|76|0|22250033|5|5|1|1
314|259|nba|CHA|1980|6|14.7|3.7|1.9|0.6|0.2|0|1989|73.5|80|0|11140011|6|1|0|3
315|260|nba|CHA|1980|3|8.3|1.6|6.3|1|0.2|0|1989|72|76|1|87845035|8|3|2|1
316|261|nba|CHA|1980|6|10.5|3.6|1.5|0.9|0.2|0|1990|69.7|79|0|00020010|8|2|2|2
317|262|nba|CHA|1980|24|6.5|6|1.6|0.6|0.7|0|1989|68.8|81|0|00002400|8|0|2|2
318|263|nba|CHA|1980|24|6.5|5|0.7|0.3|0.3|0|1989|63.2|83|0|00001200|15|0|1|0
319|264|nba|CHA|1980|24|6.1|3.8|1.3|0.5|0.2|0|1989|62.3|82|0|00000000|13|0|2|2
320|265|nba|CHA|1980|8|6.6|4|0.7|0.3|0.4|0|1989|62.1|81|0|00000100|11|0|1|0
321|266|nba|CHA|1990|24|21.5|10.2|1.4|0.5|3.1|1|1994|89|82|0|63139924|14|0|4|2
322|267|nba|CHA|1990|28|16.2|11.4|5.7|1|0.5|1|1997|88.2|80|0|44687877|18|0|8|3
323|268|nba|CHA|1990|6|20.1|4.8|4.2|2.7|0.7|1|2000|87.7|78|1|89896797|6|10|8|3
324|269|nba|CHA|1990|12|22.1|10.5|4.3|0.6|0.3|1|1993|87.4|79|0|23487769|12|1|1|2
325|270|nba|CHA|1990|12|26.8|4|2|0.9|0.3|1|1997|86.3|80|1|79687145|9|9|0|3
326|271|nba|CHA|1990|24|15.3|9.4|1.9|1.2|1.8|0|1999|86.3|83|0|43238852|8|0|4|3
327|272|nba|CHA|1990|16|12.6|9|3.7|1.3|2.2|1|1997|86.2|85|0|24448953|17|1|6|2
328|124|nba|CHA|1990|6|20.5|5.1|4.2|1.9|0.6|0|1992|85.6|77|0|45583697|10|0|4|2
329|123|nba|CHA|1990|24|16.7|8.5|2.4|0.5|1.8|1|2000|85|82|0|43238823|6|4|4|1
330|126|nba|CHA|1990|1|15.2|2.7|8.6|1.6|0.2|1|1996|84.6|73|1|97945275|7|10|4|2
331|210|nba|CHA|1990|3|14.1|3.2|6.4|2|0.2|0|1999|84.3|72|1|87864476|6|10|5|4
332|254|nba|CHA|1990|1|10.8|4.1|10.1|1.7|0|0|1994|83.1|63|1|97926368|8|3|3|2
333|273|nba|CHA|1990|6|14.4|4.6|2.6|1.6|0.3|1|1994|79|75|1|67742467|9|9|4|4
334|256|nba|CHA|1990|3|16.3|3.2|2.7|1.2|0.3|0|1994|78.5|76|1|87653245|6|10|3|2
335|274|nba|CHA|1990|24|11.3|6.7|1|0.9|1.1|0|1998|77.7|84|0|11015611|12|0|3|2
336|275|nba|CHA|1990|6|16.9|3.1|2.3|1.2|0.2|0|1991|77.5|79|1|67663255|9|3|2|2
337|276|nba|CHA|2000|3|18.1|4.3|8.5|2.1|0.6|1|2002|88.9|75|1|99987698|9|11|5|3
338|277|nba|CHA|2000|12|20.1|7.6|5.4|1.1|0.2|1|2001|87.7|80|1|67898588|5|6|3|1
339|278|nba|CHA|2000|14|18.2|10|2.1|1.5|1.1|1|2010|86.9|79|0|24364884|16|4|9|2
340|279|nba|CHA|2000|24|14.4|11.3|1.2|0.9|2.6|0|2007|86.5|82|0|32118931|15|0|5|2
341|280|nba|CHA|2000|6|21.8|5.4|3.1|1.4|0.7|0|2008|86.1|78|1|99887588|7|13|4|2
342|59|nba|CHA|2000|14|21.1|5.1|3.6|1.6|0.5|0|2010|86|80|0|45595687|9|9|4|3
343|281|nba|CHA|2000|1|12.6|3.2|8.8|2.3|0.1|0|2006|85.5|70|0|63631473|7|0|6|1
344|282|nba|CHA|2000|3|14.2|3.8|6.7|1.5|0.4|0|2009|83.7|73|0|54661364|8|6|4|4
345|283|nba|CHA|2000|30|15.1|5.9|4.9|0.8|0.7|0|2009|83.3|80|0|14475444|10|6|3|4
346|210|nba|CHA|2000|3|17.2|2.7|4.4|1.6|0.2|0|2001|82.7|72|1|87863265|4|6|4|2
347|271|nba|CHA|2000|24|13.1|7.8|1.3|0.8|1.8|0|2001|81.8|83|0|21117711|8|0|5|3
348|135|nba|CHA|2000|24|8.5|9.3|1.6|1|1.2|0|2001|78.8|83|0|11105821|10|0|8|4
349|284|nba|CHA|2000|16|13|7.4|1.2|0.5|0.8|0|2005|78.3|86|0|10017600|12|0|1|2
350|285|nba|CHA|2000|6|12.1|2.9|1.3|0.7|0.1|0|2007|71|78|1|35210003|4|13|2|2
351|222|nba|CHA|2010|24|21.8|10.8|2.1|0.9|1.1|0|2014|88.1|82|0|63259956|8|0|4|2
352|234|nba|CHA|2010|1|25.6|4.4|5.9|1.2|0.4|1|2019|87|72|1|99967279|7|14|2|3
353|71|nba|CHA|2010|24|16.6|12.5|1.3|0.6|1.6|1|2018|85.4|82|0|42128922|16|0|4|3
354|278|nba|CHA|2010|14|15.6|8.2|2.4|1.2|1|1|2011|84|79|0|24353663|11|7|6|2
355|286|nba|CHA|2010|14|14.9|6.1|5.8|0.9|0.6|0|2016|83.3|79|1|68877366|4|15|3|2
356|59|nba|CHA|2010|14|18.5|4.5|3.6|1.2|0.4|0|2011|83.3|80|1|78786375|7|11|3|2
357|287|nba|CHA|2010|3|18.2|3.4|7.5|1|0.2|0|2020|83|73|1|99977057|3|20|1|2
358|288|nba|CHA|2010|3|18|4.4|4.1|1|0.2|0|2020|80.3|73|1|99864146|6|14|2|3
359|289|nba|CHA|2010|1|14.4|2.7|6.1|0.7|0|0|2011|79.7|71|1|86725023|8|11|1|2
360|290|nba|CHA|2010|6|15.5|3.7|2.6|1|0.5|0|2013|79|77|0|23250132|7|3|2|2
361|283|nba|CHA|2010|30|11.3|5|4.1|0.9|0.6|0|2011|78.6|80|1|36754334|8|9|4|3
362|291|nba|CHA|2010|6|15.3|5.5|2.2|1.1|0.4|0|2019|77.8|77|1|56543254|6|11|3|2
363|292|nba|CHA|2010|3|14.4|2.8|3.8|0.8|0.1|0|2013|77.3|75|0|32340022|12|5|1|2
364|64|nba|CHA|2010|12|11.7|6.4|1.4|0.7|1|0|2016|76.4|80|1|36323517|6|16|3|3
365|293|nba|CHA|2010|12|10.9|7.6|1.4|0.5|0.7|0|2015|76|78|0|00011510|13|0|3|1
366|294|nba|CHA|2010|24|10.3|6.5|1.6|1|0.9|0|2017|75.8|83|0|11114620|18|0|4|1
367|295|nba|CHA|2020|3|23.3|6.4|8.4|1.3|0.3|1|2023|88.3|79|1|99998499|4|17|3|1
368|288|nba|CHA|2020|3|23.2|3.9|6.6|1.1|0.4|0|2024|85.3|73|1|99986169|4|13|3|2
369|296|nba|CHA|2020|12|20.2|7|3.8|0.9|0.8|0|2022|84.4|79|1|68888567|10|12|3|3
370|236|nba|CHA|2020|14|19.6|5.9|4.1|1.2|0.3|1|2021|83.1|79|1|78887387|6|10|3|1
371|297|nba|CHA|2020|16|15.3|10.2|2.5|0.7|1.2|0|2025|82.6|85|0|32249923|15|0|4|0
372|298|nba|CHA|2020|24|18.1|8.2|2.5|0.9|0.5|0|2027|82|81|1|58748656|4|13|1|3
373|299|nba|CHA|2020|14|20.2|4.9|3.3|1|0.7|0|2026|81.8|79|1|89887368|3|17|3|1
374|300|nba|CHA|2020|14|20.3|5.2|1.1|1.4|0.4|0|2023|80.5|80|0|25263563|7|13|3|2
375|301|nba|CHA|2020|24|12.2|9.7|3.7|0.6|0.6|0|2023|80.1|84|0|12337823|20|0|3|3
376|302|nba|CHA|2020|24|9.8|10.6|2.3|1.3|0.9|0|2027|79.9|82|0|12315850|22|0|4|2
377|303|nba|CHA|2020|24|12.9|6.5|2.5|1.1|1.2|0|2021|79.1|79|1|37615657|8|14|4|2
378|304|nba|CHA|2020|16|9.7|8|0.8|0.4|1.1|0|2024|73.7|83|0|00006701|19|0|2|2
379|305|nba|CHA|2020|12|10.6|4.8|2|1.2|0.5|0|2023|73.1|81|1|36432434|8|12|4|2
380|306|nba|CHA|2020|6|7.8|4.5|2.3|1.1|0.7|0|2025|70.5|78|0|12220331|6|15|5|0
381|307|nba|CHA|2020|7|7.4|2.5|1.6|1.1|0.2|0|2025|64.4|78|1|45310115|5|19|3|2
382|308|nba|CHI|1960|3|18|4.3|11.2|2.1|0.2|1|1967|87.6|72|1|99986598|9|6|6|3
383|309|nba|CHI|1960|3|20.3|4.6|7.6|1.7|0.2|0|1970|85.3|75|0|65792499|9|0|4|3
384|310|nba|CHI|1960|6|21.5|7.7|2.5|0.9|0.6|1|1970|82.7|79|1|78676566|13|6|3|3
385|311|nba|CHI|1960|12|21.7|7.8|2|0.8|0.6|1|1969|82.5|80|1|57578645|11|6|3|3
386|312|nba|CHI|1960|12|21|8.7|1.8|0.8|0.7|1|1970|82.3|80|1|57568745|11|6|6|2
387|313|nba|CHI|1960|16|10.4|12.5|2.8|0.9|1.9|0|1970|81.7|84|0|12328932|12|0|5|3
388|314|nba|CHI|1960|6|16.8|7.9|3.5|1.2|0.2|1|1969|80.9|77|0|23462575|11|0|9|2
389|26|nba|CHI|1960|24|14|10.6|1.3|0.7|0.8|0|1969|78.4|78|0|21106821|17|0|4|3
390|315|nba|CHI|1960|3|11.5|2.8|5.8|1.5|0.2|0|1970|76.1|75|1|87855257|8|6|4|3
391|316|nba|CHI|1960|3|16|3.7|2.9|1.2|0.2|1|1968|75.8|73|1|87742145|10|6|3|3
392|317|nba|CHI|1960|6|12.2|5.4|3.4|1|0.4|0|1968|74.5|77|0|12341242|10|0|4|2
393|318|nba|CHI|1960|24|12.7|6.2|1.6|0.8|1|0|1967|73.9|80|0|21104520|9|0|4|2
394|319|nba|CHI|1960|12|12.7|5.7|1.7|0.8|0.5|0|1968|72.3|79|0|01121320|10|0|3|3
395|320|nba|CHI|1960|4|9.3|4.8|1.3|0.7|0.4|0|1968|66.6|78|0|00010100|10|0|3|2
396|321|nba|CHI|1970|16|22.9|13.1|3.2|0.5|2.2|1|1978|89.7|86|0|64379938|12|0|8|2
397|312|nba|CHI|1970|12|25.2|8.5|2.3|0.9|0.7|1|1971|85.7|80|1|68688767|10|6|6|2
398|313|nba|CHI|1970|16|10.8|13.8|4.8|1.1|2.1|0|1971|85.4|84|0|13548953|11|0|6|1
399|322|nba|CHI|1970|8|18.3|9.1|3.3|1.1|0.8|0|1978|84.5|82|0|64458876|11|0|3|4
400|33|nba|CHI|1970|3|20.2|4|6.3|1.4|0.2|1|1980|84.2|78|1|98997398|10|3|2|4
401|323|nba|CHI|1970|24|16.3|9.4|2.2|0.7|1.6|0|1980|83.4|81|0|42238833|13|0|3|3
402|324|nba|CHI|1970|3|15|4.7|5.8|2|0.2|1|1975|83.1|73|0|54660584|9|0|8|3
403|310|nba|CHI|1970|6|22|7.3|2.2|0.8|0.6|1|1971|82.8|79|1|77676556|13|6|4|3
404|325|nba|CHI|1970|24|7.9|11.3|4.1|0.6|2.4|1|1975|82.7|83|0|12326922|9|0|6|3
405|326|nba|CHI|1970|16|9.3|12.2|3.1|0.7|2.2|0|1974|82.7|81|0|02317922|12|0|6|3
406|314|nba|CHI|1970|6|18.3|8.8|3.5|1.2|0.2|1|1971|82.6|77|0|33472686|10|0|8|2
407|327|nba|CHI|1970|2|16.6|3.6|3.8|2|0.2|0|1978|80.6|72|0|43560474|7|0|4|4
408|328|nba|CHI|1970|4|14.6|6.1|2|1.1|0.2|0|1977|77.4|79|1|56543355|7|6|3|0
409|315|nba|CHI|1970|3|11.3|2.1|4.6|1.4|0.2|0|1972|74.3|75|1|87844247|9|6|5|4
410|329|nba|CHI|1970|2|11|1.6|2.5|0.6|0.1|0|1979|67.2|74|1|56411003|6|6|1|2
411|330|nba|CHI|1980|6|35|5.5|5.9|3.2|1.6|1|1988|93.9|78|1|99998899|14|3|9|2
412|331|nba|CHI|1980|14|16.5|6.7|5.4|2.6|1.2|1|1990|87.2|80|0|35695896|8|3|6|3
413|321|nba|CHI|1980|16|18.5|10.2|1.7|0.6|2.7|1|1982|86.7|86|0|42149923|16|0|6|4
414|33|nba|CHI|1980|3|23.8|3.7|5.9|1.7|0.2|1|1983|86.3|78|1|99997499|9|3|3|3
415|332|nba|CHI|1980|24|14.5|13.1|3.6|1|0.4|1|1987|84.5|81|0|22437864|11|0|2|4
416|323|nba|CHI|1980|24|14.6|9.6|3.2|0.9|1.1|0|1982|83.2|81|0|33337843|9|0|4|2
417|109|nba|CHI|1980|4|22.9|5.6|1.8|0.8|0.5|0|1985|82.6|81|0|13174335|14|0|1|2
418|333|nba|CHI|1980|24|13.4|7.9|2.8|1.2|1.1|1|1990|81.5|82|0|33337752|10|0|6|3
419|334|nba|CHI|1980|16|14|8.7|1.9|0.6|1.3|0|1983|80.5|83|0|21128812|12|0|2|3
420|335|nba|CHI|1980|2|18.2|2.9|3.1|1.3|0.1|0|1984|78.6|75|1|87763155|8|3|3|2
421|336|nba|CHI|1980|1|11.3|1.7|5.7|0.8|0.1|0|1987|73.2|74|1|86715014|7|5|2|4
422|337|nba|CHI|1980|12|10.3|4.5|2.1|0.8|0.8|0|1983|72.6|79|0|01121310|10|1|2|2
423|338|nba|CHI|1980|12|8.5|4.7|1.3|0.6|0.9|0|1987|69.4|84|0|00021400|8|0|2|4
424|330|nba|CHI|1990|6|32.6|6.7|5.5|2.8|0.8|1|1993|93|78|1|99998899|10|3|9|4
425|331|nba|CHI|1990|14|22|8.7|5.6|2.9|0.8|1|1994|90.9|80|0|45797999|10|5|9|2
426|339|nba|CHI|1990|24|20.1|10|1.9|0.8|1.6|1|2000|87.5|81|0|63249845|9|0|2|2
427|340|nba|CHI|1990|12|18.8|7|5.3|1.1|0.3|0|1999|87.4|82|0|25697578|6|6|3|2
428|333|nba|CHI|1990|24|15.1|11|3.4|1.1|1.2|1|1994|85.8|82|0|43448964|11|0|8|3
429|341|nba|CHI|1990|28|5.7|16.1|3.1|0.6|0.3|1|1997|81.7|79|0|00222820|13|2|6|2
430|342|nba|CHI|1990|7|11.2|5.1|3.3|1.7|1|0|1999|81.1|78|0|24441672|8|7|6|2
431|343|nba|CHI|1990|16|11.4|5.9|2.8|0.6|1.1|0|1998|78.6|86|0|11226601|9|0|4|1
432|344|nba|CHI|1990|14|12|4.3|2.8|1.7|0.5|1|2000|78.4|79|0|23351661|10|8|6|2
433|345|nba|CHI|1990|7|11.1|3.9|3.1|1.1|0.3|0|1999|76.7|78|0|23340241|6|16|3|1
434|346|nba|CHI|1990|3|14.8|2.1|3.9|1|0.1|1|1994|76.6|74|1|87743034|6|4|3|2
435|347|nba|CHI|1990|3|8.8|3.4|3.8|1.7|0.2|0|1999|76.1|74|0|32430341|8|1|5|1
436|348|nba|CHI|1990|24|8|6.7|1.2|0.3|0.7|0|1995|71.1|84|0|00003500|17|0|2|2
437|349|nba|CHI|1990|16|9.6|6.2|1.6|0.4|0.2|1|1991|70.7|85|0|00003300|8|0|1|1
438|336|nba|CHI|1990|1|8.7|1.1|3.6|0.8|0|0|1991|66.7|74|1|76603014|5|5|2|2
439|350|nba|CHI|1990|3|8.6|1.6|2.6|0.9|0|0|1994|66.5|75|1|66512015|5|7|4|3
440|339|nba|CHI|2000|24|20.1|10.1|3.2|1|1.6|1|2001|89.1|81|0|64459877|8|0|2|2
441|351|nba|CHI|2000|7|23.8|4.1|5.3|1.1|0.5|0|2002|87.9|80|1|87897279|3|5|2|3
442|352|nba|CHI|2000|3|20.8|3.8|6|0.7|0.3|1|2010|85.4|75|0|54581048|8|1|2|2
443|353|nba|CHI|2000|12|18.8|7.1|2.5|1.2|0.6|1|2007|84.8|81|0|13376564|10|0|4|2
444|354|nba|CHI|2000|3|15.7|3.9|6.4|1.6|0.3|0|2005|84.6|76|1|98976487|4|12|6|2
445|355|nba|CHI|2000|7|17.3|3.5|5.1|1.4|0.4|0|2004|84.3|77|0|55682375|4|13|3|1
446|356|nba|CHI|2000|6|19.7|3.9|3.3|1.3|0.4|0|2001|84|79|0|34482375|6|1|1|1
447|357|nba|CHI|2000|7|21.4|3.1|3.6|0.8|0.2|0|2007|83.2|75|1|87774036|4|9|3|4
448|358|nba|CHI|2000|12|13.4|9|1.8|1.2|1.1|0|2003|83|81|0|12244851|13|3|4|3
449|359|nba|CHI|2000|24|10.7|11|2.1|0.5|1.6|1|2010|82.2|83|0|11117911|18|0|6|2
450|360|nba|CHI|2000|24|12.7|8.4|2.1|1.1|0.6|1|2002|81|83|0|22226731|13|0|3|2
451|361|nba|CHI|2000|28|10.8|6.4|1|1.2|1.9|0|2009|79.2|81|0|21123731|12|0|5|2
452|362|nba|CHI|2000|24|14.7|6.2|0.9|0.3|1.1|0|2004|79|84|0|21017500|14|0|1|2
453|363|nba|CHI|2000|24|8|9.7|0.8|0.9|1.8|1|2005|78.9|84|0|10005911|18|0|6|2
454|364|nba|CHI|2000|12|13|6.1|1.4|0.5|0.6|0|2006|77|79|1|25323314|9|9|3|2
455|365|nba|CHI|2000|3|8.7|3|5|0.9|0|0|2006|74.3|73|1|66723014|7|17|4|3
456|352|nba|CHI|2010|3|25|4.1|7.7|1|0.6|1|2011|89.8|75|1|98996279|8|8|4|0
457|366|nba|CHI|2010|14|23.9|6.2|5.5|1.9|0.4|1|2017|88.8|78|1|88997799|8|6|6|2
458|367|nba|CHI|2010|24|18.5|11.8|2.7|0.3|1.9|1|2015|87.7|84|0|53259925|9|0|4|2
459|359|nba|CHI|2010|24|12.6|11.3|5.4|1.2|1.5|1|2014|87.2|83|0|34558974|14|0|9|1
460|368|nba|CHI|2010|7|25.5|4.8|4.2|1.5|0.5|1|2020|86.5|77|1|99997598|10|13|3|1
461|369|nba|CHI|2010|24|17.5|9.6|2.5|0.8|0.3|1|2011|84.4|81|0|32238744|10|0|3|2
462|370|nba|CHI|2010|3|18.3|4.5|3.8|1.4|0.7|1|2017|83.2|76|0|55571475|7|5|5|1
463|353|nba|CHI|2010|12|17.4|5.8|2.8|1|0.6|1|2011|82.7|81|1|57677454|7|9|6|2
464|371|nba|CHI|2010|3|13.4|4.3|6|2|0.5|0|2018|82.6|75|0|55661683|7|6|6|1
465|372|nba|CHI|2010|28|18.7|9|1.4|0.7|0.6|1|2019|81.9|85|1|57479826|6|13|1|1
466|373|nba|CHI|2010|28|13|6.8|1.1|0.5|1.4|0|2014|78.4|81|0|21024601|10|0|3|2
467|374|nba|CHI|2010|24|11.8|5.5|1.5|0.9|0.7|0|2016|75.4|82|1|36414417|6|18|3|2
468|375|nba|CHI|2010|14|11.3|4.2|2.3|0.8|0.6|0|2014|74.5|81|1|46433215|5|13|4|1
469|376|nba|CHI|2010|16|10.4|6.4|1|0.2|1.4|0|2017|74|85|0|00006601|8|0|2|2
470|354|nba|CHI|2010|3|7.7|2.6|5.2|1.1|0.4|0|2013|74|76|1|66734134|3|14|5|2
471|377|nba|CHI|2020|16|21.5|11.5|3.9|0.9|0.8|1|2021|87.7|81|1|59869878|4|10|3|3
472|378|nba|CHI|2020|14|27.9|5.2|4.9|0.9|0.3|1|2022|87.3|78|0|35595279|4|3|2|3
473|368|nba|CHI|2020|7|27.4|5|4.9|0.8|0.5|1|2021|86.9|77|1|99998269|8|14|2|2
474|379|nba|CHI|2020|15|17|8.3|9.1|1|0.5|0|2026|86.5|79|1|88998688|7|13|4|2
475|380|nba|CHI|2020|3|13|5.4|5.1|1.8|0.9|0|2022|81.9|77|1|99967789|4|22|6|0
476|381|nba|CHI|2020|3|20.4|3.7|4.5|0.9|0.2|0|2025|81|76|1|99876057|6|17|1|2
477|382|nba|CHI|2020|28|16.3|5.8|2.1|0.7|1.5|0|2026|79.8|80|1|48557628|9|17|3|4
478|383|nba|CHI|2020|24|13.8|7.8|2.3|0.7|1|0|2027|79.2|80|1|37517627|10|17|2|2
479|151|nba|CHI|2020|28|12.1|6.2|4.3|1.1|0.6|0|2021|78.8|80|0|23463452|12|2|4|3
480|384|nba|CHI|2020|1|14.1|3.1|5.4|1.2|0.2|0|2026|77.3|73|0|53520143|13|7|3|2
481|385|nba|CHI|2020|7|10.1|3.8|3.5|1.7|1|0|2024|76.1|77|1|77743568|6|20|8|1
482|386|nba|CHI|2020|7|12.3|3.5|4.5|0.9|0.4|0|2025|75.1|76|0|33441132|10|14|3|2
483|387|nba|CHI|2020|28|10.2|4|1.2|0.9|0.9|0|2023|70.9|78|1|26311316|7|13|3|2
484|388|nba|CHI|2020|15|7.2|4.2|0.9|1|0.5|0|2022|66.6|77|0|00000210|15|10|4|0
485|389|nba|CHI|2020|14|4.5|1.7|1.3|0.6|0.2|0|2025|56.3|78|0|00000000|10|12|3|2
486|2|nba|CLE|1970|1|20.5|4.6|8.4|1.8|0.2|1|1973|86.9|73|1|99966499|10|6|5|2
487|390|nba|CLE|1970|4|21.9|6.8|4.7|1.3|0.3|1|1979|85.6|80|0|34596599|8|0|3|2
488|391|nba|CLE|1970|4|17|7.7|5.1|1.2|0.7|1|1972|84|79|0|24585686|8|0|4|3
489|392|nba|CLE|1970|4|22.2|7.2|1.1|0.9|0.9|1|1980|83.7|79|0|13163544|11|0|2|3
490|393|nba|CLE|1970|2|21.9|3.6|3.8|1.1|0.2|1|1974|82.8|76|1|88884167|7|6|2|2
491|394|nba|CLE|1970|24|14.5|9.4|1.8|0.7|1.7|0|1975|82.6|83|0|32128822|9|0|4|4
492|395|nba|CLE|1970|24|12.6|11.2|2.2|0.8|1.8|0|1973|82.2|81|0|22217932|14|0|5|1
493|396|nba|CLE|1970|1|15.4|4.1|6.7|1.6|0.2|1|1972|82|75|0|64641485|10|0|4|2
494|397|nba|CLE|1970|24|11.5|10.9|2.5|1.1|1.1|0|1976|81.8|81|0|22316852|9|0|8|4
495|398|nba|CLE|1970|16|17.7|8.7|1|0.7|1.5|0|1971|81.3|83|0|42029822|14|0|2|3
496|399|nba|CLE|1970|1|9.4|3.8|8|2|0.2|0|1980|79.7|72|1|97916468|11|3|6|2
497|400|nba|CLE|1970|8|12.5|8.5|2.4|0.8|1|0|1974|79.3|80|0|22214732|10|0|3|3
498|401|nba|CLE|1970|1|12.2|4.3|5.2|1.5|0.2|0|1976|79.1|75|0|42521362|8|0|8|2
499|402|nba|CLE|1970|6|15.9|5|2.8|1|0.3|0|1975|79|77|1|67654144|7|6|3|3
500|403|nba|CLE|1970|6|14.2|2.9|3.4|0.8|0.5|0|1975|76.4|77|1|67643125|8|6|3|4
501|404|nba|CLE|1970|16|7.8|8.1|2.2|0.6|0.8|0|1974|73.5|81|0|00104610|8|0|3|2
502|342|nba|CLE|1980|7|22.9|4.8|4.8|2.5|1|0|1987|87.9|78|0|55693798|9|1|6|1
503|405|nba|CLE|1980|1|19.6|3.4|9.1|1.6|0.1|1|1990|86.3|72|1|99956388|7|11|4|2
504|406|nba|CLE|1980|24|17.2|8|2.2|0.8|2.8|1|1989|85.4|82|0|53238833|13|0|9|2
505|407|nba|CLE|1980|16|18.9|9.2|3.7|0.8|0.5|1|1989|84.5|84|0|43469747|13|0|3|2
506|408|nba|CLE|1980|24|16.8|8.1|2|1|2|0|1990|84.4|83|0|53248843|12|0|5|3
507|392|nba|CLE|1980|4|24.5|6.1|1.7|0.8|0.6|1|1981|84.4|79|0|13174345|8|0|1|4
508|110|nba|CLE|1980|28|16.3|9.6|1.6|1.4|1.4|0|1982|84.3|81|0|53257862|10|0|4|2
509|409|nba|CLE|1980|2|24.2|2.9|3.7|1.5|0.2|1|1983|84|75|0|44481277|9|1|2|2
510|113|nba|CLE|1980|12|19.6|7.8|1.2|0.8|1.4|0|1986|83.4|81|0|12156733|13|0|3|3
511|410|nba|CLE|1980|8|15.2|10.3|2.4|0.9|0.5|0|1981|82.3|79|0|32225753|14|0|2|2
512|411|nba|CLE|1980|1|11.7|3.5|9.4|1.6|0.1|0|1986|81.4|72|0|53621363|6|1|3|2
513|412|nba|CLE|1980|6|13.6|5.4|4.6|1.6|0.3|0|1990|80.6|78|1|77865587|7|8|5|2
514|413|nba|CLE|1980|16|13.7|7|0.7|0.8|1.3|0|1986|77.9|83|0|21017710|14|0|3|3
515|414|nba|CLE|1980|12|15.8|6.3|1.5|1.1|0.1|0|1985|77.6|80|0|11142442|14|0|2|2
516|415|nba|CLE|1980|1|10.3|1.9|7.6|0.9|0.1|0|1982|75.6|74|0|42511022|11|0|1|2
517|416|nba|CLE|1990|24|20.5|9.2|2.4|1.1|1.1|1|1999|88.3|82|0|64359866|14|0|4|3
518|407|nba|CLE|1990|16|21.5|10.4|3.6|0.9|1.1|1|1992|88|84|0|64479968|14|0|4|2
519|406|nba|CLE|1990|24|19.2|8.6|3|0.8|2.5|1|1991|87.3|82|0|64359846|11|0|6|2
520|417|nba|CLE|1990|1|19.5|3.9|6.3|1.8|0.4|1|1997|87.1|71|1|98954488|4|6|6|2
521|405|nba|CLE|1990|1|17.3|3|7.8|1.4|0.1|1|1994|84.1|72|1|98946276|7|9|4|1
522|281|nba|CLE|1990|1|9|3.2|8.2|2.5|0.2|0|1998|82.6|70|0|53611462|7|0|6|2
523|408|nba|CLE|1990|24|13.7|7.6|2.5|1|1.7|0|1994|82.6|83|0|33237832|12|0|5|2
524|418|nba|CLE|1990|16|13.9|8.8|0.9|0.6|1.6|1|1998|82.1|87|0|21018801|12|0|4|0
525|419|nba|CLE|1990|24|13.8|10.9|0.8|0.8|0.6|1|1995|81.4|81|0|20006820|15|0|2|1
526|420|nba|CLE|1990|12|15.9|5.7|1.8|1.4|0.5|0|2000|81|79|0|13253562|7|4|3|2
527|421|nba|CLE|1990|6|14.7|4.4|2.3|1.6|0.6|0|1998|80.5|78|1|78754568|3|15|5|3
528|422|nba|CLE|1990|14|15.1|5.5|2.4|0.9|0.7|0|1996|80.1|78|1|46544344|9|7|3|3
529|423|nba|CLE|1990|6|14.6|3.6|3.8|1.4|0.4|0|1996|80.1|77|1|66763365|7|8|8|2
530|424|nba|CLE|1990|7|13.8|3.9|3.9|1.2|0.3|0|2000|79.3|77|1|77754255|10|13|4|2
531|412|nba|CLE|1990|6|12.3|4.9|3.8|1.2|0.3|0|1992|77.5|78|1|67754356|6|8|3|2
532|425|nba|CLE|1990|28|13.3|3.8|2.3|0.7|0.5|0|1996|75.8|82|1|36443215|4|13|2|3
533|426|nba|CLE|2000|13|29.7|7.3|8.6|1.6|1|1|2010|93.8|81|1|89999799|9|8|9|3
534|427|nba|CLE|2000|3|16.5|4.7|10.9|1.6|0.4|0|2002|89.1|75|0|65782587|7|2|4|4
535|221|nba|CLE|2000|6|20.6|4.9|5.5|1.6|0.5|0|2003|87.7|78|0|55694598|6|4|2|3
536|369|nba|CLE|2000|24|15.5|11.4|2|1|0.7|1|2004|85.4|81|0|32228853|12|0|3|3
537|418|nba|CLE|2000|16|16.9|8.6|1.3|0.7|2.1|1|2005|85.2|87|0|42139812|12|0|3|2
538|428|nba|CLE|2000|7|15.5|4.5|3.6|1.5|0.6|0|2006|82.6|77|0|34461573|8|5|6|1
539|429|nba|CLE|2000|28|14.4|9.2|1.6|0.9|0.9|0|2005|82.5|82|0|32146832|10|0|3|3
540|430|nba|CLE|2000|12|11.3|9.7|1.3|1|1.3|0|2001|81.4|79|0|01122831|13|0|4|4
541|431|nba|CLE|2000|3|15.8|3|5.3|1|0.3|1|2010|81.4|73|1|88854035|3|14|3|2
542|420|nba|CLE|2000|12|16.6|5.2|2.2|1|0.6|0|2002|81.3|79|1|46555344|5|8|1|0
543|432|nba|CLE|2000|24|8.6|7.6|1.1|0.9|0.9|0|2010|75.2|83|0|00004610|18|0|8|2
544|433|nba|CLE|2000|3|10.4|2.3|2.5|0.8|0.2|0|2008|70.6|74|1|66512004|3|19|3|1
545|434|nba|CLE|2000|3|4.8|2.4|4.2|0.9|0.2|0|2006|68|75|0|21320010|7|0|4|2
546|435|nba|CLE|2000|14|9|2.4|1.6|0.8|0.3|0|2007|68|80|0|00010000|10|10|4|1
547|436|nba|CLE|2000|3|6.7|1.6|2.1|0.5|0|0|2006|62.6|75|1|45301003|1|23|2|2
548|426|nba|CLE|2010|13|27.5|8.6|9.1|1.4|0.9|1|2018|92.7|81|1|89999799|12|8|6|3
549|161|nba|CLE|2010|3|22.5|3.7|5.9|1.5|0.4|1|2013|87.6|74|1|99985389|6|8|3|2
550|437|nba|CLE|2010|24|19|11.1|1.9|0.9|0.4|1|2017|85|82|1|58649845|6|14|1|1
551|438|nba|CLE|2010|12|17.2|6.3|2|0.8|0.7|1|2012|82.3|81|1|46566434|6|8|1|2
552|431|nba|CLE|2010|3|13.3|2.7|7.1|0.9|0.3|1|2011|81.1|73|0|44551023|3|11|1|1
553|439|nba|CLE|2010|24|13.8|8.7|1.1|0.6|0.7|0|2011|79.9|81|0|20006710|12|0|0|3
554|440|nba|CLE|2010|3|20.8|3.1|3|1|0.1|0|2020|79.8|75|1|87663045|9|7|1|3
555|441|nba|CLE|2010|24|11.7|9.4|1.3|0.7|0.9|0|2013|79.7|81|0|10005810|13|0|1|2
556|432|nba|CLE|2010|24|9.1|9.7|1.5|0.9|1.2|0|2011|79.2|83|0|11105821|16|0|6|0
557|292|nba|CLE|2010|3|13.3|3.1|5.2|0.7|0.1|0|2011|78.2|75|0|31340023|12|0|1|3
558|442|nba|CLE|2010|7|15.9|2.8|3|0.9|0.2|0|2014|77.6|75|1|66542023|8|8|2|2
559|443|nba|CLE|2010|6|12.7|3.5|2.5|1.4|0.4|0|2015|76.6|78|1|67643358|3|18|4|1
560|444|nba|CLE|2010|6|10.6|5.1|1.8|1.3|0.3|0|2012|75.3|78|0|11220341|11|8|3|2
561|445|nba|CLE|2010|14|13|4.7|2.6|0.8|0.1|0|2019|74|79|1|46543123|8|14|1|3
562|446|nba|CLE|2010|3|7.5|2.1|4.4|0.6|0.1|0|2016|68.7|75|1|55623003|2|15|2|2
563|447|nba|CLE|2010|7|7.2|3.8|1.5|1.3|0.3|0|2015|68.7|77|1|45310325|5|13|4|1
564|448|nba|CLE|2020|3|26.6|5.1|6.1|1.8|0.5|1|2024|88.3|74|1|99997699|5|15|5|2
565|449|nba|CLE|2020|16|17.5|13.5|2.6|1.6|1.2|1|2021|87.6|83|0|54459985|16|0|5|2
566|450|nba|CLE|2020|3|21.7|3.3|8.6|1.3|0.1|1|2022|86.2|73|1|99986179|5|12|2|2
567|451|nba|CLE|2020|24|18.5|9.3|3.2|0.9|1.6|1|2025|85.4|83|1|47759856|12|8|9|2
568|440|nba|CLE|2020|3|24.3|3.1|4.4|1|0.2|0|2021|83.6|75|1|87884058|7|7|1|0
569|156|nba|CLE|2020|16|16.5|10.5|2.7|0.7|1.1|1|2024|83.6|81|0|33239834|15|0|4|2
570|159|nba|CLE|2020|3|19.1|4.6|6.3|0.8|0.5|1|2027|83.1|77|1|99987258|5|18|1|3
571|452|nba|CLE|2020|3|13.1|4.1|6.6|1.4|0.2|0|2022|80.2|74|1|87855366|5|14|5|0
572|153|nba|CLE|2020|6|14|4.1|5.1|1.1|0.5|0|2024|78.5|79|0|35572263|7|13|4|2
573|453|nba|CLE|2020|24|9.3|6.7|3.1|1.7|0.5|0|2021|76.9|78|1|36712676|8|13|5|0
574|437|nba|CLE|2020|24|13.6|7.2|2.2|0.4|0.2|1|2022|75.9|82|1|47515414|3|20|2|1
575|454|nba|CLE|2020|14|12.2|4.8|4|0.9|0.4|0|2024|75.8|77|1|68743136|6|21|4|0
576|445|nba|CLE|2020|14|10.4|3.4|2.9|0.9|0.2|0|2021|70.9|79|0|12230020|6|18|2|2
577|455|nba|CLE|2020|7|12.8|2.6|2.4|0.6|0.1|0|2026|69.7|76|1|77522005|2|23|1|1
578|456|nba|CLE|2020|14|9.6|3.1|1.9|0.9|0.4|0|2021|68.7|76|0|01110110|10|12|2|2
579|457|nba|CLE|2020|12|9.4|3.4|1.2|0.4|0.2|0|2024|64.9|78|1|25200003|3|20|2|4
580|458|nba|DAL|1980|6|29.5|5.9|4.5|1|0.3|1|1984|88.3|78|0|44594389|13|1|2|2
581|459|nba|DAL|1980|24|16.8|13.1|1.5|1.8|1.6|0|1990|87.7|84|0|53249973|11|0|5|2
582|460|nba|DAL|1980|3|18|3|7.4|2.3|0.3|0|1990|85.4|76|1|99986598|9|6|8|4
583|461|nba|DAL|1980|12|21.4|7|2.2|1.1|0.3|0|1982|83.5|79|0|23375475|9|0|2|2
584|462|nba|DAL|1980|2|22.4|4.6|3.6|0.7|0.5|1|1984|83|78|1|88786247|14|3|2|3
585|463|nba|DAL|1980|24|15.9|7.5|2.3|1.2|0.8|0|1990|81.8|81|0|43337663|12|1|4|3
586|464|nba|DAL|1980|16|10.8|11.9|0.8|0.6|1.7|1|1987|80.6|86|0|10008901|17|0|3|2
587|465|nba|DAL|1980|6|20.3|4.9|2.5|0.6|0.2|1|1989|80.1|77|1|67564135|14|3|2|1
588|466|nba|DAL|1980|24|13.7|8.1|2.9|0.4|0.5|0|1981|78.8|82|0|21226612|10|0|1|1
589|467|nba|DAL|1980|24|13.1|8.2|2|0.8|0.3|0|1984|77.7|81|0|11115521|8|0|2|2
590|468|nba|DAL|1980|1|11.6|2.5|7.2|1|0.1|0|1983|76.9|75|1|87826035|15|3|2|3
591|469|nba|DAL|1980|6|14.4|3.6|2.8|1.4|0.2|0|1981|76.6|77|1|67753357|12|3|3|2
592|470|nba|DAL|1980|24|7.9|6.3|2.1|0.5|1.8|0|1984|74.4|82|0|01103601|10|0|4|3
593|471|nba|DAL|1980|12|9.5|4.5|2.3|0.6|0.2|1|1989|69.6|82|0|00131100|12|2|2|2
594|137|nba|DAL|1990|3|16.6|6.8|9.7|2.2|0.3|1|1996|89.5|76|1|98987798|7|10|6|2
595|472|nba|DAL|1990|14|22.6|6.3|5.3|1.3|0.4|1|2000|88.3|79|1|77898499|4|5|3|4
596|130|nba|DAL|1990|6|25.7|5.1|3.7|0.5|0.2|0|1995|86.1|78|0|34383148|9|3|0|1
597|460|nba|DAL|1990|3|19.7|3|7.1|1.9|0.2|0|1991|85.4|76|1|99996498|8|6|6|2
598|277|nba|DAL|1990|12|24.1|4.1|3.7|1|0.1|1|1995|85.2|80|0|35495168|6|7|1|1
599|473|nba|DAL|1990|16|14.6|8.7|1|0.5|2.7|0|1997|84.4|90|0|21019801|7|0|5|2
600|474|nba|DAL|1990|24|19.1|7.9|0.6|0.8|0.7|1|1997|83.4|82|0|52028623|11|0|1|0
601|475|nba|DAL|1990|6|18.9|4.8|2.7|1.4|0.5|0|1996|83.3|80|1|89887579|4|17|3|2
602|476|nba|DAL|1990|24|17.5|6.5|2.5|0.8|0.8|1|2000|83|84|1|36548524|4|9|2|3
603|477|nba|DAL|1990|28|16|7.8|1.7|0.6|0.5|0|1999|82.2|80|0|31145622|9|0|1|0
604|462|nba|DAL|1990|2|19.9|3.2|3.8|0.9|0.2|1|1991|80.9|78|1|87775055|6|3|1|3
605|478|nba|DAL|1990|28|11.3|10.8|1.9|0.8|0.4|0|1996|80.4|80|0|11133720|9|1|2|2
606|479|nba|DAL|1990|28|12.7|9.3|0.9|0.5|0.4|0|1993|77.2|81|0|10024710|11|0|0|0
607|480|nba|DAL|1990|28|7.9|9.3|0.9|0.9|0.3|1|1997|74.9|81|0|00012610|12|1|2|4
608|481|nba|DAL|1990|8|10.4|5.4|1.7|0.8|0.9|0|1993|74.1|82|0|11102510|4|0|2|2
609|482|nba|DAL|1990|24|4|8.4|1.5|0.6|1.8|0|1995|73.5|81|0|00003702|12|0|5|1
610|476|nba|DAL|2000|24|26.1|9.7|3.1|1.2|1.5|1|2005|91.3|84|1|58789979|5|5|5|4
611|472|nba|DAL|2000|14|21.5|5.2|4.4|1.4|0.4|1|2001|87|79|1|77897498|6|5|3|2
612|137|nba|DAL|2000|3|10.3|5.6|9.1|1.8|0.4|1|2010|85.2|76|1|98967689|3|20|6|4
613|483|nba|DAL|2000|3|17.7|2.9|7.3|1|0.1|1|2003|84.8|75|1|87875056|7|8|2|3
614|54|nba|DAL|2000|28|14|8.3|4.5|0.8|0.8|1|2004|84.5|81|0|44466744|11|9|2|4
615|484|nba|DAL|2000|14|18.9|6.8|1.8|1.2|0.8|1|2007|84.3|79|1|56565564|6|7|4|1
616|57|nba|DAL|2000|3|19.6|2.4|3.4|1.3|0.3|0|2009|82.2|74|1|99764256|4|13|3|4
617|139|nba|DAL|2000|3|14.4|2.3|5.3|1.4|0.1|1|2008|80|75|0|54561253|11|8|3|2
618|438|nba|DAL|2000|12|14.8|6.3|0.9|1|0.4|1|2004|79.2|81|0|01132431|11|1|1|3
619|485|nba|DAL|2000|28|12.9|7.4|1.8|0.5|0.6|1|2002|78.6|81|0|10134611|9|0|1|3
620|486|nba|DAL|2000|6|14.9|3.3|2.3|0.9|0.2|1|2005|77|78|0|12240032|7|6|2|0
621|473|nba|DAL|2000|16|7.1|7.4|0.5|0.4|2.8|0|2001|76.6|90|0|00005802|12|0|6|3
622|487|nba|DAL|2000|16|9.2|8.5|0.9|0.3|1.4|0|2005|76.5|83|0|00006801|19|0|3|2
623|488|nba|DAL|2000|7|10.2|3.6|2.8|1.1|0.2|0|2006|74.1|78|0|11230130|11|1|4|1
624|489|nba|DAL|2000|28|6.5|5.5|0.6|0.9|0.5|0|2002|68.4|80|0|00010310|18|0|3|0
625|490|nba|DAL|2000|24|2.3|4.6|0.3|0.5|1.8|0|2006|64|84|0|00002602|17|0|6|3
626|491|nba|DAL|2010|7|28.8|9.4|8.8|1|0.2|1|2020|91.6|80|0|75896799|7|14|4|2
627|476|nba|DAL|2010|24|23|7|2.6|0.5|0.6|1|2011|86|84|0|64269627|3|4|3|2
628|243|nba|DAL|2010|24|20.4|9.5|1.8|0.7|2|1|2020|86|86|1|59559928|5|14|4|1
629|492|nba|DAL|2010|3|19|3.6|5.7|1.7|0.3|0|2014|85.3|75|0|65681487|9|5|3|4
630|493|nba|DAL|2010|16|11|13.7|2|0.7|1.1|1|2019|82|83|0|11118911|23|0|4|2
631|137|nba|DAL|2010|3|7.9|4.4|8.2|1.7|0.4|1|2011|81.6|76|1|87956578|2|21|6|2
632|494|nba|DAL|2010|6|15.3|3.5|4.4|1.1|0.3|0|2013|80.6|77|1|77864154|5|11|3|3
633|495|nba|DAL|2010|12|12.1|7.8|2.4|1.1|0.7|1|2013|80.3|79|0|02242651|10|3|4|3
634|496|nba|DAL|2010|12|18.9|6.1|2|0.6|0.2|0|2018|80.2|79|1|46455234|6|9|1|4
635|363|nba|DAL|2010|24|10.3|11.5|1.1|0.6|1.2|1|2015|80.2|84|0|10006901|23|0|6|2
636|57|nba|DAL|2010|3|15.8|1.9|4.1|1.1|0.2|0|2011|79|74|1|86753144|3|10|3|4
637|136|nba|DAL|2010|14|13.4|4.1|2.4|0.9|0.5|1|2013|77|78|1|57533235|4|15|3|3
638|497|nba|DAL|2010|6|13.5|3.5|2.9|1.1|0.2|0|2017|75.8|77|1|77743147|3|18|3|2
639|498|nba|DAL|2010|3|11.6|2.9|6.3|0.5|0|0|2018|75.8|70|1|76734013|4|15|1|1
640|499|nba|DAL|2010|24|9.4|5.7|1.5|0.9|0.6|0|2020|71.8|82|0|01102410|19|5|4|2
641|172|nba|DAL|2010|12|9.5|5.7|1.6|0.6|0.5|0|2020|70.8|79|1|26312315|9|19|2|2
642|491|nba|DAL|2020|7|33.9|9.2|9.8|1.4|0.5|1|2024|93.4|80|1|99999799|3|15|5|2
643|500|nba|DAL|2020|12|24.4|6.4|6.7|2.1|0.9|0|2027|89.4|81|0|45798899|5|9|6|2
644|161|nba|DAL|2020|3|25.6|5|5.2|1.3|0.5|1|2024|86.6|74|1|99987389|4|12|4|0
645|243|nba|DAL|2020|24|19.2|7.7|2|0.7|1.7|1|2022|84|86|0|64259724|6|10|4|1
646|303|nba|DAL|2020|24|14.7|7.8|2.3|1.1|1.1|0|2025|80.8|79|1|47627656|6|11|4|2
647|501|nba|DAL|2020|28|16.6|7.3|1.8|0.4|1.1|0|2023|79.8|80|1|36447626|8|12|2|2
648|150|nba|DAL|2020|3|17.7|3.1|5.3|0.7|0.3|0|2023|79.4|77|1|88876035|5|15|2|3
649|502|nba|DAL|2020|3|16.3|3.9|4.8|0.8|0|1|2022|78.6|74|1|76753034|4|8|3|4
650|503|nba|DAL|2020|24|12.3|6.8|1.4|0.4|1.8|0|2025|77.2|82|0|11005601|19|0|4|2
651|504|nba|DAL|2020|14|15.2|4.7|3.3|1.1|0.1|0|2026|76.9|78|0|23461253|6|8|3|2
652|505|nba|DAL|2020|6|14.2|3.7|2.2|0.9|0.1|0|2022|73.9|77|1|67532025|2|19|3|2
653|172|nba|DAL|2020|12|11|4.7|1.9|1.1|0.5|0|2022|73.2|79|1|47532237|6|20|4|2
654|506|nba|DAL|2020|7|11.2|4.2|2.5|0.9|0.3|0|2025|72|77|1|56522124|4|17|2|3
655|507|nba|DAL|2020|24|7|5.9|1.2|0.5|1|0|2022|69.1|82|0|01002502|4|23|4|1
656|499|nba|DAL|2020|24|8.7|4.9|1.2|0.5|0.5|0|2022|68|82|0|00001200|20|3|3|2
657|307|nba|DAL|2020|7|8.2|3.2|2.3|0.8|0.2|0|2024|66.5|78|1|45421013|7|16|2|2
658|508|nba|DEN|1970|24|22.6|11.4|3.7|1.7|0.7|1|1979|88.8|80|0|75579999|12|0|4|2
659|509|nba|DEN|1970|6|27.2|4.9|4.5|1.2|1.2|1|1978|88.3|76|0|45593589|12|0|3|2
660|510|nba|DEN|1970|24|21.3|10.1|3.7|1.2|0.5|1|1978|86.6|81|0|64569888|10|0|3|4
661|511|nba|DEN|1970|8|15.1|8.3|3.2|2.3|2|1|1977|86.3|81|0|54447983|10|0|9|3
662|512|nba|DEN|1970|6|11.4|5.9|5.4|1.6|0.3|0|1978|79.6|78|0|23562583|8|0|4|3
663|513|nba|DEN|1970|12|10.2|7.8|2.1|1.1|0.9|0|1980|77|79|0|01232640|11|0|4|2
664|192|nba|DEN|1970|3|12|2.7|5.4|1|0.4|1|1979|75.8|77|0|32451132|9|0|2|2
665|514|nba|DEN|1970|24|10.6|6.8|3.1|0.6|0.6|0|1979|75.4|81|0|11213511|10|0|2|3
666|515|nba|DEN|1970|1|11.6|2.5|3.4|1.8|0.2|0|1978|74.6|74|0|32310351|9|0|6|0
667|516|nba|DEN|1970|3|8.2|3.2|4.5|1.5|0.2|0|1977|73.1|73|0|32420241|8|0|5|2
668|517|nba|DEN|1970|1|7.9|3.3|3.8|1.7|0.3|1|1977|72.8|75|0|32400451|8|0|6|3
669|518|nba|DEN|1970|3|11.4|1.4|4.9|1|0.1|0|1980|72.5|75|1|86744025|8|5|2|2
670|519|nba|DEN|1970|6|9.5|4.3|1.3|0.5|0.1|0|1978|66.8|77|0|00000000|10|0|0|0
671|104|nba|DEN|1970|16|3.1|4.7|1.1|0.9|1.1|0|1980|64.3|83|0|00002501|10|0|5|2
672|520|nba|DEN|1970|8|4.3|3.9|0.9|0.6|0.6|0|1978|60.9|81|0|00000200|11|0|3|2
673|521|nba|DEN|1980|4|28.4|7.3|4.8|1.4|1.5|1|1983|90.6|80|1|89998799|10|3|4|4
674|522|nba|DEN|1980|3|19.8|9.3|7.9|2.7|0.3|1|1989|90|75|0|65892799|10|1|6|3
675|523|nba|DEN|1980|12|29.4|4.8|3.1|0.7|0.6|1|1984|86.7|80|1|68788248|14|3|1|2
676|94|nba|DEN|1980|12|23.3|7.8|3.1|1|0.4|1|1985|85.5|78|0|24486578|15|0|2|0
677|510|nba|DEN|1980|24|21.9|8.5|2|1|0.7|1|1981|85.2|81|0|63259765|13|0|2|3
678|509|nba|DEN|1980|6|25.5|3.7|3|0.7|0.8|1|1981|84.5|76|0|24372237|13|0|1|2
679|524|nba|DEN|1980|1|18.5|3.7|6.4|2.2|0.1|1|1989|84.4|70|1|99956488|7|14|5|3
680|525|nba|DEN|1980|24|13.1|7.8|1|0.5|2.9|0|1986|81.3|82|0|21006701|8|0|5|2
681|526|nba|DEN|1980|16|13.9|8.2|1.3|0.8|1.1|0|1988|79.6|83|0|21118711|16|0|3|2
682|527|nba|DEN|1980|24|11.9|6.4|1.8|0.9|2|1|1990|79.4|84|0|21116711|7|0|4|2
683|528|nba|DEN|1980|16|12.4|7.3|1|0.5|1.3|0|1990|77.2|84|0|10007701|8|0|3|3
684|529|nba|DEN|1980|12|13|3.5|3.8|1.2|0.4|0|1987|76.2|79|0|13451252|9|3|6|2
685|530|nba|DEN|1980|6|5.7|7.2|2.9|2.2|0.4|0|1984|75.2|76|0|11420762|12|0|8|4
686|531|nba|DEN|1980|1|10.7|2.2|4.1|1.2|0.1|0|1981|72.5|72|1|86704136|10|3|3|3
687|532|nba|DEN|1980|3|10.1|1.5|2.9|0.8|0.1|0|1985|67.3|73|1|66512004|7|7|2|2
688|524|nba|DEN|1990|1|26.5|3.9|10.5|2.2|0.1|1|1991|91.1|70|1|99977499|6|13|4|2
689|533|nba|DEN|1990|24|21.2|10.7|1.6|1.5|2.3|1|1999|90.6|81|0|74249985|8|0|4|3
690|42|nba|DEN|1990|16|16.6|12.3|2.2|0.6|3|1|1992|87.9|86|0|43249923|15|0|6|3
691|109|nba|DEN|1990|4|25.1|6.8|2.2|1.3|0.4|0|1991|86.3|81|0|24385577|10|0|1|1
692|534|nba|DEN|1990|28|21.9|7|2.4|0.8|0.7|0|1997|86.1|80|1|57678556|7|8|1|2
693|535|nba|DEN|1990|1|10.4|5.2|12.3|1|0.2|1|1997|86.1|75|0|53622253|10|8|2|4
694|536|nba|DEN|1990|3|16.1|3.9|9|0.9|0.1|1|2000|85.3|73|1|87865046|4|11|0|3
695|537|nba|DEN|1990|3|19.2|2.4|6.8|1.1|0.1|0|1996|84.3|73|1|98975057|6|10|1|2
696|538|nba|DEN|1990|6|17|5.4|3.7|1.6|1|0|1993|83.6|79|1|88876687|8|3|5|2
697|539|nba|DEN|1990|16|7.1|11.1|0.9|0.8|2.8|0|1997|81.6|83|0|00006912|14|0|6|4
698|128|nba|DEN|1990|3|12.1|2.7|6.9|1.5|0.1|0|1995|79.9|74|0|53651253|7|6|3|0
699|540|nba|DEN|1990|6|14.9|4.2|2.6|1.2|0.4|0|1997|79.5|77|1|56653254|6|10|3|1
700|541|nba|DEN|1990|6|16.6|3.6|2|0.7|0.1|1|1997|77.7|79|1|67553023|4|15|0|4
701|351|nba|DEN|1990|7|10|3.3|6.2|0.7|0.5|0|1996|77.4|80|0|22452122|9|5|2|4
702|542|nba|DEN|1990|3|10.6|2.9|2.2|2|0.2|0|1992|73.6|77|0|21230451|7|1|5|1
703|543|nba|DEN|1990|4|9.3|4.1|0.8|0.9|0.4|0|1992|68.7|80|0|00010110|9|2|2|2
704|544|nba|DEN|2000|12|28.9|6|3.8|1.2|0.4|1|2007|90|79|0|35597489|12|3|2|2
705|545|nba|DEN|2000|3|26.4|3|7.1|2|0.1|1|2008|89.9|72|1|98995399|8|5|3|2
706|533|nba|DEN|2000|24|20.8|12.1|2.1|0.6|1.5|1|2001|89.1|81|0|63249936|9|0|2|0
707|546|nba|DEN|2000|24|12.8|11.9|2.1|1.4|3.3|0|2006|88.5|83|0|33328952|10|0|8|1
708|536|nba|DEN|2000|3|21.4|3.8|8.1|0.7|0.2|1|2002|87.7|73|1|98885049|4|9|1|2
709|427|nba|DEN|2000|3|13.7|4.3|8.2|1.3|0.2|0|2006|84.9|75|0|53661264|11|1|3|4
710|485|nba|DEN|2000|28|18.4|7.6|3|1|0.4|1|2003|84.9|81|0|53377565|5|0|3|2
711|547|nba|DEN|2000|24|14.9|7.4|1.2|0.6|3|0|2002|84.5|83|1|26318817|10|9|5|2
712|548|nba|DEN|2000|3|17.9|3|6.4|1.2|0.2|1|2009|84.3|75|1|98976166|5|13|3|2
713|140|nba|DEN|2000|24|15.5|7.3|2.4|1.4|1.1|1|2005|84|81|0|43337763|12|0|5|0
714|549|nba|DEN|2000|24|13.8|7.6|2.5|1.4|1|0|2010|82.7|83|0|33337752|18|0|5|2
715|550|nba|DEN|2000|14|10.7|5.9|2.5|1.6|0.5|0|2002|78.4|80|0|13341662|8|10|5|3
716|443|nba|DEN|2000|6|15.2|3.7|2.8|1|0.2|0|2009|78.3|78|1|77653145|6|15|3|2
717|551|nba|DEN|2000|3|15.2|2|4.3|0.8|0.1|0|2007|78|65|1|76643023|5|10|1|2
718|552|nba|DEN|2000|6|14.2|2.7|2.1|0.8|0.2|0|2004|75.6|76|1|46431013|5|10|1|1
719|553|nba|DEN|2000|24|6.4|6.2|0.4|0.6|2.5|0|2009|74|82|0|00003702|21|1|6|2
720|554|nba|DEN|2010|16|20.1|10.8|7.3|1.4|0.7|1|2019|89.3|83|0|65789999|9|7|6|3
721|544|nba|DEN|2010|12|25.2|7.6|2.8|0.9|0.6|1|2011|88.2|79|1|57688568|9|5|1|3
722|555|nba|DEN|2010|3|17.6|3.5|8.8|1.6|0.2|0|2014|86.7|71|1|97985387|7|8|3|2
723|556|nba|DEN|2010|6|13|5.3|5.4|1.7|0.7|1|2013|83.4|78|0|35662683|8|10|6|3
724|549|nba|DEN|2010|24|14.5|7.6|2|1.1|1|0|2011|82.2|83|0|32237742|18|0|5|1
725|88|nba|DEN|2010|28|19.5|5.3|2.5|0.8|0.4|0|2016|81.9|82|1|47577234|8|11|2|0
726|557|nba|DEN|2010|3|18.5|4|4.8|1.1|0.3|1|2020|81.5|76|1|88875166|5|12|2|3
727|548|nba|DEN|2010|3|16.5|2.5|5.3|1|0.2|1|2011|81.3|75|1|88865044|4|15|2|2
728|68|nba|DEN|2010|24|14.6|6.4|2.8|1|1.2|1|2018|81.2|79|1|36626655|5|8|6|1
729|558|nba|DEN|2010|6|15.7|5|4.1|1|0.6|0|2018|81|77|1|78865355|8|13|3|2
730|559|nba|DEN|2010|28|13.7|8.6|1.2|0.9|0.9|0|2014|80.5|80|0|21134731|14|0|3|2
731|560|nba|DEN|2010|7|17.5|2.6|2.9|1.8|0.2|0|2018|79.8|76|1|88763378|7|14|4|2
732|561|nba|DEN|2010|14|15.7|6.5|2|0.7|0.4|0|2017|78.9|80|1|46444423|7|11|1|1
733|427|nba|DEN|2010|3|9.7|3.3|6.7|1|0.1|0|2012|78.4|75|0|32541032|10|5|2|3
734|562|nba|DEN|2010|6|15.2|3.2|2.4|0.6|0.2|0|2012|76.7|77|1|46442012|7|10|1|2
735|563|nba|DEN|2010|7|13.2|2.9|3.5|0.8|0.5|0|2014|76.5|76|1|77643126|4|18|3|2
736|554|nba|DEN|2020|16|29.6|12.7|10.2|1.8|0.6|1|2025|93.9|83|1|69999999|6|8|6|3
737|557|nba|DEN|2020|3|25.9|4.7|5.3|1.3|0.9|1|2027|87.4|76|1|99997489|3|13|4|1
738|162|nba|DEN|2020|12|19|7.3|1.1|0.7|0.9|0|2021|81.1|82|1|68458628|6|15|2|1
739|564|nba|DEN|2020|3|13.3|4.9|6.1|1.4|0.5|1|2025|80.4|76|0|55662473|8|11|4|3
740|565|nba|DEN|2020|12|16.3|6.6|3|0.8|0.8|0|2023|80.4|80|0|14365544|13|7|2|2
741|566|nba|DEN|2020|6|14|4.7|2.7|1.9|0.4|0|2027|78.3|78|1|67753678|9|15|5|2
742|558|nba|DEN|2020|6|14.7|4.8|3.9|0.8|0.4|0|2022|78.1|77|1|77754135|5|15|2|2
743|567|nba|DEN|2020|14|14.6|4.9|2.1|0.9|1.1|0|2026|77.3|80|1|46544536|6|11|3|2
744|171|nba|DEN|2020|7|11.5|4.1|3.4|1.1|0.6|0|2023|75|76|1|56632234|7|11|4|4
745|568|nba|DEN|2020|3|12.6|3|4.4|0.7|0.2|0|2022|74.4|74|1|76633013|4|13|2|2
746|569|nba|DEN|2020|7|10.8|2.7|2.4|1.5|0.5|0|2023|72.3|77|1|66632347|3|16|5|3
747|241|nba|DEN|2020|28|10.3|3.1|1.3|0.4|0.4|0|2022|66.9|80|0|00010000|9|10|1|2
748|570|nba|DEN|2020|14|9|2.2|1.3|0.6|0.2|0|2025|63.5|78|1|25200003|4|18|1|2
749|571|nba|DEN|2020|24|6.6|3.6|0.4|0.4|0.3|0|2022|60.7|82|0|00000000|10|14|0|1
750|572|nba|DET|1960|3|27.1|4.7|6.4|1.6|0.2|1|1968|87.4|75|0|65792499|10|0|4|3
751|18|nba|DET|1960|16|18.8|13.5|1.9|0.8|1.9|1|1969|86|83|0|53249934|16|0|3|4
752|179|nba|DET|1960|12|23.6|14.4|2.5|0.9|0.8|1|1961|85.6|79|0|24388978|18|0|2|4
753|573|nba|DET|1960|3|22.6|4.3|6.8|1.6|0.2|1|1961|84.8|74|1|99996499|10|6|3|4
754|574|nba|DET|1960|24|17.6|13.5|3.1|0.9|0.8|0|1964|84.1|81|0|53349965|12|0|3|2
755|575|nba|DET|1960|12|17.9|13.5|2.3|0.9|0.8|1|1968|82.8|78|0|13356864|16|0|6|2
756|576|nba|DET|1960|8|18.1|11.8|1.3|0.7|0.8|0|1969|82|79|0|42117833|16|0|2|2
757|577|nba|DET|1960|16|12|11.6|2.3|0.9|1.5|0|1965|80|84|0|12228922|11|0|4|1
758|578|nba|DET|1960|3|19.3|3|4.1|1.3|0.2|1|1963|79.8|75|0|44470265|8|0|3|3
759|579|nba|DET|1960|24|11.9|11.1|1.3|0.7|1.8|0|1970|79.6|83|0|11107911|15|0|2|3
760|580|nba|DET|1960|3|20.8|3|3.1|1.2|0.2|1|1970|79.5|75|1|88773155|9|6|2|3
761|581|nba|DET|1960|6|18.2|6|2.5|1.1|0.2|1|1965|79.2|79|0|22362364|10|0|3|3
762|582|nba|DET|1960|3|19.6|3.8|2.8|1.2|0.2|1|1966|78.6|76|0|33360264|9|0|3|2
763|583|nba|DET|1960|24|13.6|6.8|2.2|0.8|1.1|0|1963|76.4|80|0|22215622|10|0|3|3
764|584|nba|DET|1960|16|9.5|10|1|0.7|1.4|0|1967|73.7|82|0|00006811|15|0|5|3
765|585|nba|DET|1960|8|9.1|5.2|1.6|0.8|0.4|0|1964|68.4|79|0|00100210|10|0|2|2
766|586|nba|DET|1970|16|22.5|13.3|4.2|1.4|3|1|1974|91.9|83|0|75689999|11|0|6|2
767|572|nba|DET|1970|3|22.4|3.6|7.8|1.7|0.2|1|1973|86.8|75|1|99996499|9|6|4|2
768|93|nba|DET|1970|1|15.4|2.5|13.4|1.9|0.1|0|1979|86.6|72|0|64741375|7|0|3|1
769|587|nba|DET|1970|24|21.1|8.1|3.4|1.3|1.1|1|1980|86.3|81|0|75469787|9|0|3|1
770|207|nba|DET|1970|6|18.7|7.4|3.3|2.5|0.6|0|1979|85.6|78|0|34583896|12|0|8|3
771|588|nba|DET|1970|6|19.4|4.9|3|1.9|0.4|0|1980|82.9|77|1|88875687|10|3|3|2
772|589|nba|DET|1970|12|12.3|7.6|1.6|1.3|2.7|0|1980|82.3|79|0|02232851|10|0|5|4
773|580|nba|DET|1970|3|21.3|3|4|1.3|0.2|1|1972|81.9|75|1|98884266|10|6|2|3
774|99|nba|DET|1970|3|18.6|2.8|4.7|1.6|0.2|0|1978|81.5|72|0|54570275|8|0|2|2
775|590|nba|DET|1970|24|15.5|8.9|2|1.2|0.7|0|1978|81.4|81|0|42237752|15|0|3|2
776|197|nba|DET|1970|8|16.1|9.4|2.1|0.8|0.8|1|1973|81.3|79|0|42226743|12|0|3|4
777|195|nba|DET|1970|6|12.3|3.3|4.1|2.2|0.3|0|1977|78.5|77|0|23450572|7|0|6|4
778|591|nba|DET|1970|24|11.4|8.5|0.9|0.5|0.7|0|1979|75.1|82|0|10005700|14|0|1|3
779|592|nba|DET|1970|4|10.3|6.1|1.9|1.5|0.2|0|1974|74.3|78|0|11220551|9|0|4|2
780|329|nba|DET|1970|2|11|2.4|2.5|0.9|0.1|0|1975|70.4|74|1|56511014|8|6|2|3
781|593|nba|DET|1980|1|21.2|4.5|13.9|2.3|0.3|1|1985|90.8|73|1|99966599|8|3|6|3
782|253|nba|DET|1980|6|26.5|4.6|4.1|1.2|0.3|1|1983|86.3|78|1|88897388|10|3|2|2
783|594|nba|DET|1980|16|17.5|12.4|1.9|0.8|0.9|1|1985|84.9|83|0|42239933|12|0|3|4
784|595|nba|DET|1980|16|15.7|6.8|2.9|1.2|1.1|0|1981|82.1|83|0|43348753|10|0|4|1
785|589|nba|DET|1980|12|13.4|6.9|1.7|1.4|2.2|0|1981|82.1|79|0|12243861|14|0|6|4
786|588|nba|DET|1980|6|21.9|3.7|2.1|0.9|0.4|0|1982|81.1|77|1|77564144|10|3|2|2
787|465|nba|DET|1980|6|21.5|4.1|2|0.8|0.1|1|1987|79.9|77|1|67563034|16|3|2|2
788|596|nba|DET|1980|3|17.2|2.5|5.7|0.9|0.1|1|1989|79.5|75|1|87875045|9|3|9|3
789|597|nba|DET|1980|2|15.8|4.3|3.7|1.1|0.6|0|1983|79.5|74|0|33450243|12|1|3|4
790|414|nba|DET|1980|12|14.5|7.3|1.9|1|0.3|0|1981|78.5|80|0|01243542|12|0|2|3
791|341|nba|DET|1980|28|11.6|8.7|1.3|0.9|0.5|1|1988|77|79|0|10123620|18|0|6|4
792|598|nba|DET|1980|24|10.7|8.4|0.9|0.6|0.6|0|1988|74.9|82|0|00004700|16|0|6|2
793|599|nba|DET|1980|24|8.5|4.9|1.4|0.6|1.7|0|1988|72.6|83|0|00002601|16|0|6|3
794|262|nba|DET|1980|24|8.6|6.3|1.7|0.7|0.7|0|1986|71.9|81|0|00102410|10|0|3|2
795|600|nba|DET|1990|14|21.4|9|7.3|1.8|0.6|1|1997|91.3|80|0|45797899|10|0|6|3
796|486|nba|DET|1990|6|23.6|3.8|4.5|1.3|0.4|1|2000|86.9|78|0|45593388|10|6|2|2
797|341|nba|DET|1990|28|9.8|18.7|2.3|0.8|0.9|1|1992|85.5|79|0|11224931|14|5|9|2
798|593|nba|DET|1990|1|16.2|3.3|9.3|1.6|0.2|1|1991|84.9|73|0|74741376|8|3|4|2
799|601|nba|DET|1990|24|17.3|8.4|2.2|0.8|0.8|0|1994|83.3|82|0|43238733|11|2|2|3
800|602|nba|DET|1990|24|16.2|8.9|1.2|0.9|0.7|0|1998|83|83|0|31128722|9|0|2|3
801|596|nba|DET|1990|3|23.5|1.9|4|1|0.1|1|1993|82.7|75|1|88784057|6|6|9|2
802|603|nba|DET|1990|16|13.1|12.3|0.6|0.6|1|0|1994|81.8|84|0|10018900|16|0|1|2
803|604|nba|DET|1990|6|19.7|3.7|3|0.7|0.2|1|1996|81.3|78|1|78675035|5|11|2|3
804|605|nba|DET|1990|24|14.2|8.4|1.9|0.6|0.5|1|1996|80.4|82|0|21116612|12|0|2|4
805|606|nba|DET|1990|3|11.9|3.4|3.9|1.8|0.2|0|1999|79.5|74|1|76742456|4|9|5|2
806|594|nba|DET|1990|16|11|9|1.9|0.5|0.7|1|1991|77.3|83|0|11116710|10|5|4|2
807|607|nba|DET|1990|12|8.4|9.6|0.8|1.2|0.3|0|2000|75.9|81|0|00111730|19|0|2|3
808|458|nba|DET|1990|6|14.2|4.8|1.8|0.6|0.3|1|1991|74.9|78|0|11130111|10|2|3|2
809|486|nba|DET|2000|6|29.8|3.9|5.1|1.2|0.7|1|2001|90.8|78|1|89897389|6|8|3|2
810|608|nba|DET|2000|24|9.5|12.4|1.7|1.8|3|1|2004|86.9|81|0|22215962|17|0|9|3
811|548|nba|DET|2000|3|18.5|3.1|8.6|0.9|0.1|1|2006|86.6|75|1|98987057|5|13|8|3
812|609|nba|DET|2000|6|18.7|3.9|4.9|1|0.2|1|2005|83.8|79|0|34583166|7|3|3|2
813|610|nba|DET|2000|24|15.1|6.8|2.3|1|1.6|1|2006|83.6|83|1|47638737|3|13|5|2
814|545|nba|DET|2000|3|17.4|3.1|4.9|1.6|0.1|1|2009|83|72|0|54560275|8|3|4|1
815|611|nba|DET|2000|3|16.6|3.8|4.8|1.4|0.2|0|2010|82.6|77|0|44571375|10|2|3|2
816|612|nba|DET|2000|28|14.6|4.8|2.5|1.1|1.2|1|2002|81.2|82|1|46666646|4|9|8|4
817|613|nba|DET|2000|12|14.7|5.3|3|0.7|0.9|0|2005|80.7|81|0|13264423|9|4|8|3
818|614|nba|DET|2000|24|11.3|6.7|3|1|0.6|1|2007|79.2|82|0|12324531|9|0|4|1
819|533|nba|DET|2000|24|9.6|9.8|1.3|0.7|0.8|1|2009|78.1|81|0|00004810|7|0|3|2
820|615|nba|DET|2000|1|12|2.1|4.1|0.8|0.1|0|2001|75.1|71|1|76603013|4|11|2|2
821|616|nba|DET|2000|12|13.6|4.1|1.2|0.6|0.3|0|2002|74.5|79|0|00020010|12|0|1|3
822|617|nba|DET|2000|24|7.9|5.3|0.6|0.3|1.1|0|2008|69.5|79|0|00001401|13|0|3|2
823|618|nba|DET|2000|6|5.2|1.8|1.9|0.4|0|0|2001|59.5|77|0|00000000|7|0|2|3
824|449|nba|DET|2010|16|17.8|15.8|2.8|2|1.7|1|2020|90|83|0|64469995|16|1|6|3
825|619|nba|DET|2010|24|24.5|7.5|5.4|0.7|0.4|1|2019|87.1|81|1|69879569|8|12|3|1
826|620|nba|DET|2010|24|16|9.6|3.5|1.3|0.7|0|2013|85.8|83|0|44458874|16|0|4|3
827|53|nba|DET|2010|28|16.4|6.8|3.3|1.4|1.4|0|2014|85|81|0|65477774|6|7|4|4
828|621|nba|DET|2010|1|15.5|3.1|7.6|1.3|0.1|0|2014|83.5|73|1|98936166|6|13|1|1
829|622|nba|DET|2010|3|18.8|3.2|6.2|0.7|0.1|0|2016|82.9|74|1|87875037|8|8|2|2
830|611|nba|DET|2010|3|15.5|3.1|5.2|1.1|0.1|0|2011|80.9|77|0|43571154|11|3|2|2
831|352|nba|DET|2010|3|18.1|2.4|5.6|0.8|0.3|1|2020|80.1|75|0|54471036|8|6|1|1
832|623|nba|DET|2010|12|18.1|5.1|2|0.7|0.3|0|2018|79.2|80|1|57555224|6|12|2|4
833|624|nba|DET|2010|12|14.1|5.1|2.5|0.8|0.3|0|2016|77.3|80|1|46544223|4|10|3|3
834|613|nba|DET|2010|12|14.1|4.2|2.8|0.4|0.5|0|2011|77|81|0|02252112|5|3|6|3
835|625|nba|DET|2010|3|13.3|3.3|4|0.8|0.1|0|2013|77|74|1|76633023|8|12|1|2
836|569|nba|DET|2010|7|14.5|3.7|1.8|1.4|0.2|0|2016|76.5|77|0|23230341|6|12|4|4
837|626|nba|DET|2010|1|9.4|2.9|5.2|0.8|0.4|0|2017|74.3|72|0|32400011|8|4|4|2
838|627|nba|DET|2010|14|8.7|3.7|1.6|1.4|0.2|0|2018|69.8|78|0|11120331|6|13|5|2
839|628|nba|DET|2010|14|9.6|3.7|0.9|0.7|0.5|0|2014|69.1|80|1|25211104|7|13|2|4
840|629|nba|DET|2020|7|26.1|6.1|9.1|1|0.8|1|2025|89.7|78|1|99998489|4|9|4|1
841|630|nba|DET|2020|16|19.5|10.5|2|0.8|0.8|1|2026|84.2|82|0|53249844|14|0|3|2
842|631|nba|DET|2020|12|22.3|4.6|2.8|0.6|1.1|0|2021|83|79|1|68677436|5|11|2|1
843|632|nba|DET|2020|14|10.8|8.2|5.5|1.6|1.1|0|2027|82.6|79|0|24663783|14|1|6|2
844|301|nba|DET|2020|24|10.4|9.3|3.6|0.8|0.9|0|2021|79.5|84|0|12326822|16|0|5|2
845|633|nba|DET|2020|7|17.6|4.1|4|0.9|0.4|0|2025|79.4|75|1|88764145|7|12|2|1
846|158|nba|DET|2020|12|21.6|3.8|2.6|0.6|0.1|0|2023|79.3|79|1|68675035|4|13|0|2
847|634|nba|DET|2020|12|16.1|5.4|2.8|0.9|0.2|0|2022|78.2|80|1|68765245|4|17|1|3
848|635|nba|DET|2020|3|10.4|4.6|5|1.6|0.5|0|2021|77.8|76|1|76844566|9|11|5|2
849|636|nba|DET|2020|24|11.9|7.2|2.2|1.2|0.8|0|2027|77.8|81|0|22214641|9|2|5|2
850|623|nba|DET|2020|12|13.7|5.9|2.2|1|0.8|0|2025|77.3|80|1|36544535|4|10|4|2
851|637|nba|DET|2020|3|10.3|2.9|6.2|1.4|0.4|0|2023|76.5|76|0|44551352|2|11|3|1
852|638|nba|DET|2020|24|11.3|8.1|1.4|0.4|0.7|0|2023|74.9|80|0|11004611|8|15|1|2
853|639|nba|DET|2020|6|11|4.8|1.3|1.2|0.3|0|2022|72.2|77|0|01110330|9|5|4|1
854|640|nba|DET|2020|3|8|2.7|3.6|0.6|0.3|0|2022|68|74|1|55512003|6|13|3|2
855|641|nba|DET|2020|12|8.2|4|1.2|1.2|0.3|0|2026|67.5|80|0|00110220|8|12|4|4
856|642|nba|GSW|1960|16|50.4|25.7|2.4|0.9|2.7|1|1962|96.5|85|0|74379958|14|0|6|3
857|325|nba|GSW|1960|24|21.5|19.7|3.6|1|2.6|1|1969|91.4|83|0|75479978|11|0|9|1
858|643|nba|GSW|1960|4|35.6|9.2|3.6|1|0.6|1|1967|90|79|1|79898789|11|6|5|3
859|308|nba|GSW|1960|3|18.6|5.3|10.7|2|0.2|1|1966|87.6|72|0|65782598|8|0|6|4
860|644|nba|GSW|1960|6|22.8|5.9|4.3|1.3|0.2|1|1969|84.4|76|1|88886388|9|6|4|3
861|645|nba|GSW|1960|24|15.4|14.4|2.6|0.9|1|1|1970|84|80|0|33338953|11|0|5|2
862|646|nba|GSW|1960|12|21.8|9.4|2.3|0.9|0.6|1|1968|82.7|79|0|13377766|12|0|6|3
863|647|nba|GSW|1960|6|23.2|8.6|2.4|0.9|0.6|1|1961|82.5|76|1|78665667|15|6|4|4
864|648|nba|GSW|1960|24|11.9|13.9|1.6|0.8|1.8|1|1968|80.3|82|0|21117921|13|0|6|2
865|649|nba|GSW|1960|6|13.7|9.8|4.9|1.4|0.2|1|1962|80|78|0|23563784|10|0|4|2
866|650|nba|GSW|1960|12|19|7.1|1.7|0.8|0.5|0|1968|78.5|80|1|57567534|11|6|3|2
867|651|nba|GSW|1960|12|16|9.8|1.6|0.8|0.6|1|1963|78.2|78|0|01134732|14|0|3|3
868|652|nba|GSW|1960|1|9.8|4.1|5.8|1.5|0.2|0|1968|75.8|72|0|42510352|11|0|5|2
869|653|nba|GSW|1960|3|10|3.8|3.1|1.2|0.2|0|1964|71.6|75|0|21320230|9|0|4|2
870|643|nba|GSW|1970|4|30.6|5.7|6.2|2.9|0.4|1|1975|92.3|79|1|89998799|7|6|5|4
871|325|nba|GSW|1970|24|21.4|16.1|2.9|0.9|2.4|1|1972|90.3|83|0|74369968|13|0|8|2
872|645|nba|GSW|1970|24|19.2|15.8|3.7|1|1.1|1|1971|88|80|0|64459977|11|0|4|3
873|200|nba|GSW|1970|16|17.2|12.1|1.5|1.3|2.9|1|1979|87.8|85|0|53249953|12|0|6|3
874|644|nba|GSW|1970|6|21.5|5.6|5.9|1.5|0.2|1|1972|85.6|76|0|44693499|9|0|5|2
875|654|nba|GSW|1970|3|16.1|3|9.3|1.9|0.1|0|1979|84.2|75|1|98986388|8|6|4|3
876|655|nba|GSW|1970|2|20|4.6|4.4|1.3|0.2|1|1976|83.6|76|0|44581377|9|0|8|2
877|656|nba|GSW|1970|12|17.7|7.6|2.8|1.7|0.2|1|1977|83|78|0|23474694|9|0|8|3
878|657|nba|GSW|1970|6|21.4|5.4|3.1|0.9|0.5|1|1972|82.5|77|1|78775256|10|6|4|3
879|658|nba|GSW|1970|6|15.2|5.6|3.7|1.8|0.4|0|1979|80.9|78|0|33562683|9|0|5|3
880|326|nba|GSW|1970|16|9.4|10.6|2.2|1.2|1.4|0|1975|80.6|81|0|12216941|14|0|4|4
881|648|nba|GSW|1970|24|8.1|14.5|1.1|0.7|1.1|1|1972|78.3|82|0|00005911|15|0|5|2
882|659|nba|GSW|1970|3|12.4|3.1|3.9|1.3|0.2|0|1972|75|76|1|87744247|9|6|4|3
883|660|nba|GSW|1970|3|10.9|3.9|2.9|1.7|0.1|0|1975|74.9|72|0|21320341|7|0|4|2
884|661|nba|GSW|1980|6|26.5|5.9|5.1|2.1|0.5|1|1989|89.1|79|1|99998799|12|3|5|2
885|527|nba|GSW|1980|24|24.1|8.7|2.1|1.4|2|1|1983|88.7|84|0|84379977|10|0|4|3
886|662|nba|GSW|1980|14|28|5.1|3|1.5|0.3|0|1985|86.8|79|1|88897598|8|3|2|2
887|663|nba|GSW|1980|3|18.8|3.3|10.3|1.8|0.2|1|1987|86.6|75|1|99997498|9|6|4|3
888|409|nba|GSW|1980|2|24.1|2.4|5.6|1.3|0.2|1|1981|84.9|75|1|99895178|11|3|2|2
889|90|nba|GSW|1980|4|23.2|5.9|3.6|1|0.3|1|1982|84.8|79|0|24484378|14|0|2|2
890|664|nba|GSW|1980|1|14.7|3.9|8.7|2.1|0.2|1|1990|84.6|72|0|64741485|9|2|4|2
891|665|nba|GSW|1980|6|22|5.9|4.2|1|0.2|1|1989|84.3|77|1|88886378|9|3|2|3
892|106|nba|GSW|1980|3|12.5|4.4|7.4|3.1|0.3|1|1983|84.1|77|0|54672683|7|2|6|2
893|666|nba|GSW|1980|1|14.5|4.2|6.4|2.2|0.2|0|1989|82.6|74|1|98936588|7|3|5|2
894|667|nba|GSW|1980|24|9.6|12.1|1.1|0.9|0.8|0|1981|79.1|80|0|10104820|17|0|2|2
895|337|nba|GSW|1980|12|15.5|4.3|2.8|1|0.5|0|1988|77.9|79|1|57654245|13|3|2|2
896|668|nba|GSW|1980|6|16.1|4.5|1.9|1.1|0.2|0|1990|77.4|77|1|66542245|10|3|1|2
897|118|nba|GSW|1980|3|11.1|3.7|4.9|2|0.1|0|1984|77.3|76|0|42550472|11|0|5|2
898|669|nba|GSW|1980|24|13|7.9|0.7|0.6|0.5|0|1985|75.6|82|0|10005600|11|0|0|2
899|664|nba|GSW|1990|1|22.9|4|9.7|2.6|0.1|1|1991|89.9|72|1|99976499|7|5|5|1
900|670|nba|GSW|1990|6|24.2|4.6|6.3|1.7|0.6|1|1997|89.8|77|1|89997699|8|9|3|3
901|661|nba|GSW|1990|6|25.7|5.4|4|2.1|0.8|1|1991|88.6|79|1|89897799|13|3|5|1
902|428|nba|GSW|1990|7|22.7|5.9|4.1|1.9|0.5|0|2000|88.2|77|0|55692698|5|3|4|2
903|614|nba|GSW|1990|24|17.5|9.1|3.6|1.2|2.2|1|1994|87.7|82|0|54459975|11|0|5|2
904|665|nba|GSW|1990|6|23.9|5.9|3.1|1.6|0.4|1|1991|86.2|77|1|88886698|11|3|3|2
905|130|nba|GSW|1990|6|18.9|5.6|5.1|1.2|0.1|0|1998|85.6|78|0|44683387|5|5|2|2
906|671|nba|GSW|1990|24|18.7|8.5|1.6|0.9|1.1|0|1997|85.3|82|0|53138743|8|1|1|3
907|358|nba|GSW|1990|12|15.4|8.6|2.2|1.3|1|0|1998|84.5|81|0|14365763|7|6|4|2
908|438|nba|GSW|1990|12|19.6|8.3|2.1|0.7|0.3|1|2000|84.2|81|0|12266634|7|0|0|1
909|672|nba|GSW|1990|12|15|8.1|4.1|1.1|0.8|0|1994|83.8|81|0|13475664|9|0|3|1
910|673|nba|GSW|1990|6|18.9|2.9|3.4|1.6|0.1|0|1992|80.9|77|0|33471374|14|0|4|0
911|487|nba|GSW|1990|16|11.8|8.7|1.1|0.5|1.7|0|1998|80.6|83|0|10007801|11|0|3|1
912|474|nba|GSW|1990|24|13.7|7.6|0.9|0.7|0.9|1|1995|78.9|82|0|21006610|20|0|2|2
913|674|nba|GSW|1990|28|12|6.8|1.7|0.9|0.3|0|2000|76.9|80|0|10132420|11|0|1|2
914|419|nba|GSW|1990|24|8.6|10.2|0.9|0.6|0.5|1|1993|75|81|0|00003700|15|0|1|2
915|276|nba|GSW|2000|3|21.8|4.7|7.6|2.3|0.5|1|2008|89.9|75|1|99997699|8|11|5|1
916|492|nba|GSW|2000|3|25.5|4|5.3|2.2|0.4|0|2010|89.5|75|1|98995599|9|5|3|1
917|438|nba|GSW|2000|12|24.9|8.7|2|1.4|0.3|1|2001|88.8|81|0|24387787|6|3|1|4
918|59|nba|GSW|2000|14|20.7|5.1|6.5|1.5|0.5|0|2009|88.1|80|1|89998599|7|10|2|2
919|280|nba|GSW|2000|6|23.2|5.8|3.1|1.3|0.5|0|2006|87.3|78|1|89887487|7|11|3|2
920|675|nba|GSW|2000|3|18.3|4.7|6.3|1.5|0.2|1|2003|86.4|76|1|87985487|8|8|2|1
921|676|nba|GSW|2000|3|17.5|4.5|5.9|1.9|0.2|1|2010|85.6|74|1|99975588|5|11|4|2
922|428|nba|GSW|2000|7|16.5|5.5|4.5|1.9|0.6|0|2001|85.5|77|0|45672695|6|3|4|1
923|677|nba|GSW|2000|16|11.9|11.2|2|1|1.5|0|2009|83.9|83|0|22228931|21|0|4|1
924|487|nba|GSW|2000|16|12.3|12|0.8|0.4|1.9|0|2004|83.6|83|0|10008901|17|0|3|2
925|678|nba|GSW|2000|24|15.4|10.8|1.4|0.8|0.5|0|2005|83.3|83|0|32128822|8|5|1|2
926|679|nba|GSW|2000|3|13.3|2.6|4.3|1.5|0.1|0|2006|79|73|1|86743256|4|11|4|3
927|375|nba|GSW|2000|14|13.4|5.5|2.6|1|0.3|0|2005|78.7|81|1|46654334|6|10|3|3
928|680|nba|GSW|2000|6|14.4|5|1.6|0.8|0.7|0|2009|78|77|1|46322324|10|8|2|0
929|681|nba|GSW|2000|24|5.9|7|0.8|0.5|2.7|0|2001|75.4|82|0|00003702|9|0|5|2
930|682|nba|GSW|2000|6|11.1|4.5|0.9|0.7|0.8|0|2007|73.3|78|1|35211305|9|13|3|1
931|676|nba|GSW|2010|3|30.1|5.4|6.7|2.1|0.2|1|2016|91.7|74|1|99997599|6|18|6|1
932|160|nba|GSW|2010|12|25.1|8.3|4.8|1.1|1.6|1|2017|90.2|83|1|79899889|7|10|6|1
933|492|nba|GSW|2010|3|24.1|3.5|5.6|2.1|0.3|0|2011|88.6|75|1|99995599|6|7|4|3
934|683|nba|GSW|2010|28|14|9.5|7.4|1.5|1.4|1|2016|88.3|78|1|47977896|13|10|9|2
935|684|nba|GSW|2010|24|18.5|11.2|3.5|0.8|0.3|1|2013|86.8|81|0|43458756|11|0|3|2
936|148|nba|GSW|2010|3|23.6|3.7|6.2|0.9|0.3|1|2020|85.2|75|1|99987069|2|16|1|1
937|685|nba|GSW|2010|24|16.3|8.2|3.6|1.3|1.5|1|2019|84.6|82|0|55558874|11|8|6|0
938|686|nba|GSW|2010|6|21.7|3.2|2.9|1.1|0.8|1|2015|84|77|1|89876368|4|13|3|2
939|687|nba|GSW|2010|12|16.4|5.3|3|1.5|0.8|0|2011|83.1|81|1|79877678|6|15|3|3
940|688|nba|GSW|2010|24|7.3|10|1.7|0.7|1.8|0|2014|78.7|84|0|00105901|19|0|6|1
941|556|nba|GSW|2010|6|9.3|4.7|4.2|1.5|0.3|1|2014|76.9|78|1|56743466|8|12|9|2
942|496|nba|GSW|2010|12|11.7|4.9|1.8|0.6|0.2|0|2016|72.9|79|1|25322112|6|11|1|3
943|689|nba|GSW|2010|6|9.8|3.9|1.4|0.5|0.9|0|2012|71.8|78|1|36211306|7|15|2|2
944|690|nba|GSW|2010|24|6.3|5.2|1.5|0.6|0.7|0|2019|67.1|81|0|00001300|20|0|3|2
945|691|nba|GSW|2010|3|5.9|2.3|3.3|0.6|0.3|0|2015|65.9|79|0|10220000|7|0|3|2
946|676|nba|GSW|2020|3|32|5.5|5.8|1.2|0.1|1|2021|89.7|74|1|99997289|4|19|4|2
947|692|nba|GSW|2020|4|19.3|7.4|3.6|1.1|0.8|0|2027|84|81|1|78888676|6|11|3|2
948|366|nba|GSW|2020|14|17.9|5.5|5.9|1.7|0.3|1|2025|83.8|78|0|35694697|9|5|6|1
949|683|nba|GSW|2020|28|7|7.1|8.9|1.7|0.8|1|2021|82.4|78|0|24752782|9|11|9|2
950|693|nba|GSW|2020|14|18.6|4.9|2.4|0.9|1|1|2021|80.8|78|1|68665446|6|11|3|2
951|686|nba|GSW|2020|6|21.9|4.1|2.4|0.7|0.4|1|2023|80.4|77|1|89665137|1|19|1|0
952|694|nba|GSW|2020|3|20.4|2.7|4.5|0.8|0.3|0|2023|80.4|76|1|99876046|3|16|1|3
953|695|nba|GSW|2020|7|16.2|4.5|3.6|0.9|0.5|0|2027|78.7|76|1|89755247|2|19|3|3
954|300|nba|GSW|2020|14|15.4|6|1.3|1|0.8|0|2021|78|80|0|13142531|7|13|3|2
955|696|nba|GSW|2020|28|16.1|4.8|2.2|0.7|0.5|0|2024|76.7|79|0|42253222|8|6|2|1
956|690|nba|GSW|2020|24|7|9.3|2.5|0.6|0.6|0|2023|74.1|81|0|00203710|15|0|4|3
957|697|nba|GSW|2020|15|12.1|3.3|1.6|1|0.6|0|2026|71.6|77|1|57421227|3|22|3|2
958|698|nba|GSW|2020|28|9.2|3.9|2.3|0.9|0.3|0|2026|69.1|79|1|25421123|7|16|3|2
959|699|nba|GSW|2020|6|11.1|3.2|1.6|0.8|0.3|0|2025|69|76|1|56411006|2|23|3|3
960|700|nba|GSW|2020|24|7.9|5|1.2|0.4|1.1|0|2024|68.7|81|0|00002401|18|0|4|2
961|701|nba|GSW|2020|7|7.1|3.5|0.9|1.4|0.3|0|2022|66.2|74|0|00000211|11|11|6|1
962|702|nba|HOU|1960|24|27.5|16.9|2|0.8|2.5|1|1970|91.4|81|0|74259957|12|0|6|4
963|703|nba|HOU|1960|4|22.5|9.6|2.6|0.9|0.7|1|1969|84.8|77|0|24375767|14|0|4|2
964|704|nba|HOU|1960|24|20.2|11|1.4|0.8|1.5|1|1968|83.2|81|0|63139944|14|0|3|2
965|659|nba|HOU|1960|3|14.5|4.5|4.2|1.3|0.2|0|1969|78|76|0|43460363|10|0|5|2
966|705|nba|HOU|1960|24|13.9|10.1|1.4|0.8|0.7|1|1968|76.6|77|0|21105721|17|0|4|3
967|706|nba|HOU|1960|24|11|11.7|1.8|0.8|0.7|0|1968|75.9|78|0|11104830|16|0|3|2
968|707|nba|HOU|1960|1|7.1|4.6|6.6|1.6|0.2|0|1969|75.9|73|0|42611452|8|0|6|3
969|708|nba|HOU|1960|3|14.5|3.1|3.5|1.2|0.2|0|1970|75.1|75|0|32340142|10|0|4|2
970|709|nba|HOU|1960|16|11.6|7.1|1.4|0.8|1.1|0|1968|73.6|84|0|11117610|14|0|3|0
971|710|nba|HOU|1960|4|13.4|5.8|1.2|0.7|0.5|0|1968|71.9|78|1|46322315|14|6|3|2
972|711|nba|HOU|1960|6|12.1|3.1|2.7|1.1|0.2|1|1968|71.2|77|1|56632135|7|6|3|2
973|13|nba|HOU|1960|3|9.9|2.3|3.5|1.2|0.2|0|1968|70|73|0|21320120|9|0|3|2
974|712|nba|HOU|1960|1|7.4|2.3|3.2|1.2|0.2|0|1970|66.8|73|0|21300120|10|0|4|1
975|713|nba|HOU|1960|6|8.8|2|2.4|1.1|0.2|0|1969|66.8|76|0|10220120|8|0|4|1
976|702|nba|HOU|1970|24|28.7|16.6|2.3|0.9|2.4|1|1971|92.1|81|0|84369968|12|0|6|4
977|30|nba|HOU|1970|24|24.8|17.6|1.8|1|1.5|1|1979|91.3|82|0|74259967|16|0|8|2
978|714|nba|HOU|1970|12|24.5|9|3.1|1.1|0.8|1|1974|87.7|80|1|78898788|9|6|2|2
979|715|nba|HOU|1970|3|21|2.5|7.3|1.8|0.1|1|1976|86.1|69|1|99985388|8|6|3|4
980|97|nba|HOU|1970|6|18.6|4.1|5.6|1.3|0.1|0|1976|83.4|76|1|88985277|9|6|2|2
981|654|nba|HOU|1970|3|12.4|3.1|9.4|2|0.1|0|1978|82.6|75|0|53661473|6|0|4|4
982|708|nba|HOU|1970|3|20.6|5|4.2|1.3|0.2|0|1971|82.6|75|1|98885377|11|6|5|3
983|716|nba|HOU|1970|6|18.5|6.2|3.6|1|0.6|1|1973|82.2|79|1|78776466|8|6|3|3
984|580|nba|HOU|1970|3|18|3.3|5.5|1.5|0.2|1|1973|81.9|75|1|98975376|7|6|3|3
985|717|nba|HOU|1970|24|10.9|11.7|2.1|1|1.3|0|1974|81.3|81|0|12216931|12|0|3|1
986|718|nba|HOU|1970|24|12.9|9.8|1.9|0.7|1.3|0|1976|80.9|84|0|21127911|9|0|2|3
987|259|nba|HOU|1970|6|13|5.8|3.2|1.7|0.8|0|1980|79.8|80|0|23462772|8|0|5|3
988|719|nba|HOU|1970|6|11.8|5.7|3.2|1.8|0.6|0|1975|79.2|78|1|67754678|10|6|5|2
989|27|nba|HOU|1970|24|10.6|7.8|1.3|0.9|0.5|0|1978|74.6|82|0|10104620|10|0|2|3
990|720|nba|HOU|1970|24|9.7|5.7|1.6|0.7|1|0|1974|72.9|80|0|10002511|7|0|2|2
991|721|nba|HOU|1980|24|24.3|14|2.9|2.1|4.6|1|1990|94.2|84|0|85589998|11|0|9|3
992|30|nba|HOU|1980|24|31.1|14.7|1.8|0.9|1.5|1|1982|92.4|82|0|84259967|15|0|6|3
993|722|nba|HOU|1980|24|22.1|10.4|2.7|1|2|1|1985|88.4|88|0|74379957|9|0|5|1
994|259|nba|HOU|1980|6|15.9|7.1|4.2|2|0.8|0|1981|84.5|80|0|34583895|9|0|6|2
995|605|nba|HOU|1980|24|17.1|9|3.2|0.8|0.3|1|1990|82.9|82|0|32348645|14|0|3|4
996|702|nba|HOU|1980|24|16.1|9.1|1.8|0.8|1.3|1|1982|82.7|81|0|42128833|10|0|2|4
997|723|nba|HOU|1980|12|14.4|7.1|5.4|1.1|0.7|0|1987|82.5|79|0|14574574|14|0|8|4
998|663|nba|HOU|1980|3|14.2|3.7|8.6|1.5|0.1|1|1989|82.4|75|1|98976377|7|10|4|4
999|654|nba|HOU|1980|3|15.5|2.2|8.8|1.2|0.1|0|1986|81.5|75|0|54672165|7|5|2|1
1000|724|nba|HOU|1980|3|14.8|2.5|6.7|2.1|0.2|0|1983|81.5|73|1|98965378|7|5|4|2
1001|725|nba|HOU|1980|6|17.8|3.6|3.9|1.2|0.5|0|1984|80.4|78|0|34472264|11|0|3|2
1002|726|nba|HOU|1980|4|14.8|4.6|3.1|1.3|0.8|0|1990|79.6|79|0|23362463|9|0|5|2
1003|727|nba|HOU|1980|2|15.5|4.3|1.6|1.3|0|0|1990|76.3|76|1|66531246|10|3|3|1
1004|728|nba|HOU|1980|24|11.3|6.8|1.5|0.5|1.2|0|1987|75.5|82|0|10004601|10|0|3|2
1005|721|nba|HOU|1990|24|26.1|13|3.5|1.8|4.2|1|1993|94.2|84|0|85589999|9|0|9|2
1006|729|nba|HOU|1990|12|19.2|13.5|4.7|1.3|0.5|1|1997|90.3|78|0|35687898|12|9|4|0
1007|730|nba|HOU|1990|2|19.3|7.2|5.8|2|0.5|1|1996|88.4|79|1|88997798|8|10|6|2
1008|331|nba|HOU|1990|14|14.5|6.5|5.9|2|0.7|1|1999|87|80|1|77987897|7|11|9|3
1009|731|nba|HOU|1990|3|18|5.3|6.6|1.5|0.4|1|2000|86.6|75|1|98985487|9|9|3|2
1010|605|nba|HOU|1990|24|17.3|10.5|3|0.6|0.5|1|1992|84|82|0|42348835|16|0|2|3
1011|732|nba|HOU|1990|12|12|5.8|4|1.6|1.5|0|1996|82.8|82|1|68866768|5|17|6|2
1012|733|nba|HOU|1990|1|17.7|2.1|7.1|1.4|0.1|0|1991|82.5|75|1|98956276|12|4|4|3
1013|32|nba|HOU|1990|24|16.1|8.4|1|0.7|0.5|1|1998|81.6|84|0|31028712|8|0|0|3
1014|734|nba|HOU|1990|3|17.2|3|4.1|1.3|0.4|0|1992|80.5|76|1|88874266|6|12|3|2
1015|127|nba|HOU|1990|3|14.5|3.1|4.6|0.9|0.1|1|1996|78.7|75|1|76753033|7|10|2|2
1016|735|nba|HOU|1990|6|11.7|3|4|1.2|0.2|0|1997|76.7|77|1|66742145|8|16|4|2
1017|736|nba|HOU|1990|3|9.4|2|3.7|1|0|0|1997|71.5|75|1|76623025|5|20|3|2
1018|737|nba|HOU|1990|28|7.5|5.6|0.8|0.6|0.4|0|1993|67.6|81|0|00011300|14|0|2|2
1019|738|nba|HOU|1990|28|7|2.2|0.9|0.5|0.4|0|1998|62.9|82|1|15110004|1|19|1|2
1020|739|nba|HOU|2000|6|25.7|6.2|5.7|1.7|0.7|1|2005|90.9|80|0|65796799|6|8|6|1
1021|740|nba|HOU|2000|16|25|9.4|2|0.4|2|1|2007|89.7|90|0|63269927|8|0|5|1
1022|731|nba|HOU|2000|3|21|6.2|6.2|1.7|0.5|1|2003|89.2|75|1|98995699|10|6|4|1
1023|741|nba|HOU|2000|6|21.7|4.1|2.5|1.5|0.5|0|2002|85.1|76|1|88774476|5|9|3|3
1024|742|nba|HOU|2000|12|14.9|5.6|3.8|1.8|0.6|0|2010|83.3|80|1|68876788|9|13|5|2
1025|743|nba|HOU|2000|1|19.6|2.6|5.3|0.8|0.2|0|2010|83.1|72|1|99845037|7|13|1|3
1026|344|nba|HOU|2000|14|17.1|5.2|3.3|1.5|0.3|1|2009|82.9|79|1|78875587|7|12|8|2
1027|744|nba|HOU|2000|1|12.1|4|6.7|1.6|0.2|0|2006|82.6|74|0|65621363|6|14|4|2
1028|745|nba|HOU|2000|24|16.2|8.6|2.1|0.8|0.3|0|2010|82.2|81|0|31227633|10|0|2|4
1029|746|nba|HOU|2000|28|14.1|7.2|1.9|1.2|0.9|0|2002|81.7|79|0|32244652|11|0|4|2
1030|747|nba|HOU|2000|24|13|5.5|1.5|0.4|0.6|0|2001|76.2|81|0|10004300|7|0|1|0
1031|485|nba|HOU|2000|28|11.8|6.7|1.4|0.6|0.1|1|2006|75.5|81|0|00022310|6|0|2|2
1032|748|nba|HOU|2000|14|9.3|5.1|1.9|1|1.1|0|2008|75.1|80|1|46422527|4|19|8|2
1033|749|nba|HOU|2000|1|8.1|3|4.9|1|0|0|2002|73.3|73|0|31400021|6|7|2|3
1034|750|nba|HOU|2000|24|6.1|6.8|1|0.8|1.4|0|2004|73.1|83|0|00003701|15|0|6|2
1035|751|nba|HOU|2000|7|10.9|3.2|2.4|1|0.1|0|2007|72.8|75|1|66521026|5|19|4|2
1036|159|nba|HOU|2010|3|29.1|8.1|11.2|1.5|0.5|1|2017|93.7|77|1|99998699|6|16|5|4
1037|564|nba|HOU|2010|3|27.2|7.9|7|1.6|0.4|1|2020|90.4|76|0|75793699|11|5|4|2
1038|71|nba|HOU|2010|24|18.3|12.2|1.8|0.8|1.8|1|2014|87.7|82|0|53239934|16|0|6|2
1039|752|nba|HOU|2010|1|18.6|5.4|7.9|1.7|0.2|1|2018|86.9|72|1|99957488|2|15|6|1
1040|80|nba|HOU|2010|16|16.6|12.7|1.4|0.7|1.5|0|2019|84.8|82|0|32129922|21|0|3|2
1041|753|nba|HOU|2010|3|14.3|4.5|6.6|1.6|0.3|1|2012|84.4|72|1|88965477|7|13|5|2
1042|745|nba|HOU|2010|24|18.3|8.2|2.5|0.6|0.6|0|2011|84.1|81|0|42238634|7|0|1|3
1043|754|nba|HOU|2010|7|23.5|3.2|2.5|1|0.2|0|2011|83.8|79|1|88684155|5|12|2|2
1044|755|nba|HOU|2010|12|16.6|5.5|4|1.2|0.4|0|2014|82.8|81|1|67887465|9|11|3|2
1045|154|nba|HOU|2010|3|13.4|3|6.1|1.6|0.4|0|2013|81.8|75|1|87864366|9|9|4|2
1046|742|nba|HOU|2010|12|12.8|5.6|2.5|1.9|0.2|0|2015|79.4|80|1|68754679|6|20|5|3
1047|756|nba|HOU|2010|24|11.7|6.7|1.1|0.5|1.8|0|2015|78.2|81|0|11004601|14|4|4|0
1048|757|nba|HOU|2010|3|9.5|5.9|4.2|1.5|0.4|0|2017|77.9|74|1|76833557|6|17|9|1
1049|758|nba|HOU|2010|7|18|2.5|2.2|0.6|0.4|0|2018|76.9|75|1|89543017|6|20|1|2
1050|759|nba|HOU|2010|24|12|5.9|1.8|0.8|0.5|0|2015|76.1|84|0|11114410|8|6|2|1
1051|760|nba|HOU|2010|30|7.3|5.8|1.2|1.6|0.5|0|2019|71.1|77|1|46411648|4|23|5|4
1052|761|nba|HOU|2020|24|22.2|8.8|7.1|0.9|0.9|1|2027|88.5|83|1|48989879|10|4|5|3
1053|160|nba|HOU|2020|12|26|5.5|4.8|0.8|0.9|1|2026|86.5|83|1|79899559|1|10|3|2
1054|762|nba|HOU|2020|24|19|8.4|4.1|1.4|0.6|0|2021|85.3|84|1|58879787|8|17|4|3
1055|501|nba|HOU|2020|28|21|9.6|1.7|0.8|1.2|0|2021|85.2|80|1|57568846|9|10|3|1
1056|763|nba|HOU|2020|15|18.3|7.8|5.3|1.5|0.6|0|2026|85.1|79|0|45694698|10|3|6|2
1057|764|nba|HOU|2020|3|20.6|3.2|6.9|1.1|0.8|1|2021|84.9|75|0|65682268|8|11|2|1
1058|765|nba|HOU|2020|3|17.4|3.8|8.1|1.4|0.8|1|2024|84.4|72|1|99977379|2|19|5|1
1059|766|nba|HOU|2020|7|19.2|5.3|5.7|1.4|0.3|0|2023|83.9|77|1|99987488|4|14|3|2
1060|767|nba|HOU|2020|3|21|4.6|3.4|0.9|0.3|0|2025|81.3|76|1|99875156|5|15|2|3
1061|768|nba|HOU|2020|24|15.8|6.9|1.9|0.7|0.9|0|2026|78.9|83|1|47538627|3|16|2|3
1062|769|nba|HOU|2020|12|12|6.4|1.5|1.7|0.9|0|2025|77.6|80|1|46433756|10|10|6|1
1063|758|nba|HOU|2020|7|17.8|2.1|2.6|0.5|0.5|0|2021|75.7|75|0|35240013|7|19|1|1
1064|770|nba|HOU|2020|14|11.8|5.4|2.8|0.9|0.5|0|2022|75.4|76|0|12230231|11|9|3|2
1065|771|nba|HOU|2020|12|12.7|5.5|1.5|0.5|0.4|0|2023|72.8|78|0|01021210|11|10|1|2
1066|772|nba|HOU|2020|14|14|3.7|1.7|0.8|0.2|0|2025|72.4|79|1|57432015|3|17|6|2
1067|773|nba|IND|1970|6|26.6|7.5|3.3|1.5|0.2|1|1977|87.9|78|1|88897698|10|6|2|3
1068|322|nba|IND|1970|8|19.1|8.3|4.2|1.9|1.4|0|1980|87.3|82|0|75678997|8|0|5|4
1069|774|nba|IND|1970|3|18.2|4.1|7.4|2.2|0.3|0|1978|85.6|75|1|99986598|9|6|4|3
1070|20|nba|IND|1970|24|13.4|10.2|2.5|1|1.9|1|1978|83.4|80|0|32327852|11|0|6|2
1071|775|nba|IND|1970|3|8|3.3|8.5|3.5|0.2|1|1977|82.6|76|0|43651572|7|0|9|3
1072|521|nba|IND|1970|4|16|8.1|3.3|0.9|1|1|1979|82.4|80|0|13364754|7|0|3|4
1073|91|nba|IND|1970|2|20.7|2.5|3.7|1.6|0.2|0|1977|82.1|74|0|44470276|7|0|3|2
1074|776|nba|IND|1970|24|16.7|8.5|1.1|0.7|1.3|0|1979|81.3|85|0|42038812|13|0|3|3
1075|95|nba|IND|1970|12|14.7|8|2.8|1.2|0.8|0|1979|81.2|81|0|13365663|11|0|4|4
1076|777|nba|IND|1970|3|18.3|2.4|5.7|1.2|0.3|0|1979|81|74|0|54571166|9|0|2|3
1077|778|nba|IND|1970|8|13|7.6|2.4|1.3|1|0|1977|80.2|80|0|32324662|7|0|6|4
1078|779|nba|IND|1970|24|11.9|6.9|2|0.7|0.5|0|1977|75.6|82|0|11114510|10|0|1|3
1079|780|nba|IND|1970|24|5.4|6.1|1.2|1.1|1|0|1978|69.3|81|0|00102621|13|0|5|2
1080|781|nba|IND|1980|8|20.1|10.6|2.8|1.7|0.5|0|1983|86.7|79|0|74458896|11|0|2|0
1081|782|nba|IND|1980|24|19.9|9.1|2.2|0.6|2.4|0|1986|86.4|83|0|63249835|9|0|4|2
1082|783|nba|IND|1980|7|24.6|3.6|3.8|1.3|0.2|1|1990|84.8|79|1|88896288|8|9|2|3
1083|784|nba|IND|1980|12|21.6|6.5|3.6|1|0.2|0|1989|84|80|0|24486478|8|4|1|3
1084|785|nba|IND|1980|1|13.9|4.6|7.1|1.4|0.1|0|1988|81.4|77|1|97947377|13|3|4|4
1085|776|nba|IND|1980|24|15.6|7|2.6|0.4|1.6|0|1981|81.3|85|0|32248713|10|0|3|2
1086|471|nba|IND|1980|12|16.2|7.9|3.2|0.8|0.2|1|1990|81.2|82|1|57777544|12|3|2|2
1087|786|nba|IND|1980|16|15.5|6.2|1.7|0.5|2.1|1|1990|81.1|88|0|32138702|9|0|4|4
1088|787|nba|IND|1980|16|13.2|8.3|2.2|1.3|1.2|0|1987|81.1|83|0|22338852|11|0|5|4
1089|788|nba|IND|1980|24|12.5|9.9|1.1|1|1.2|0|1989|80.3|82|0|21116831|12|0|3|3
1090|777|nba|IND|1980|3|14.4|2.2|6.3|1.3|0.2|0|1981|79|74|0|43561153|10|1|2|3
1091|789|nba|IND|1980|24|16|6.5|1.6|0.7|0.7|0|1989|78.7|81|0|31126522|12|0|2|3
1092|773|nba|IND|1980|6|17.5|5|1.9|1|0.1|1|1981|78.3|78|1|66553244|17|3|2|4
1093|513|nba|IND|1980|12|13|5.7|2.4|1|0.6|0|1984|76.8|79|1|47644346|10|3|3|2
1094|790|nba|IND|1980|24|9.5|7.2|1.6|0.8|1.4|0|1982|76.1|82|0|11104711|11|0|4|4
1095|588|nba|IND|1980|6|15.2|2.7|3.2|1.2|0.1|0|1987|75.8|77|1|77753145|5|3|2|3
1096|471|nba|IND|1990|12|19.1|9.5|6|1|0.3|1|1993|87.1|82|1|78998779|11|3|3|4
1097|791|nba|IND|1990|1|15|3.6|8.2|2.9|0.3|0|1992|85.9|74|1|98946588|11|3|8|2
1098|783|nba|IND|1990|7|21.6|3.5|3.4|0.9|0.3|1|1997|84|79|1|89786156|4|14|3|4
1099|351|nba|IND|1990|7|18.2|4.8|4|1.1|0.6|0|2000|83.8|80|1|77786365|3|5|4|3
1100|535|nba|IND|1990|1|9|4.1|9.8|1.5|0.1|1|1997|82.8|75|0|53622362|10|8|3|4
1101|786|nba|IND|1990|16|17.9|7.7|1.4|0.5|1|1|1995|82.5|88|0|42139713|11|0|2|2
1102|784|nba|IND|1990|12|18.5|5.3|4.7|0.8|0.2|0|1992|82.4|80|1|67887257|7|9|1|4
1103|792|nba|IND|1990|24|11.7|10.9|1.5|0.7|1.6|1|1994|82|83|0|11117911|14|0|3|3
1104|793|nba|IND|1990|12|13.3|4.9|3.4|1.5|0.6|0|1995|80|82|0|13473662|9|3|8|1
1105|794|nba|IND|1990|1|10.4|3.6|7.7|1.3|0.2|0|1993|79.2|73|0|52611242|8|1|3|1
1106|785|nba|IND|1990|1|12.7|3.1|5.3|1.1|0.2|0|1991|77.3|77|0|42431142|12|0|2|2
1107|795|nba|IND|1990|24|10.5|7.3|0.8|0.5|1|1|1997|75.9|81|0|10004600|15|0|3|2
1108|796|nba|IND|1990|1|9.9|2.2|4.2|1.3|0.1|0|1997|74.3|71|0|42400131|7|8|4|3
1109|788|nba|IND|1990|24|7.6|6.9|1.8|0.8|0.8|0|1991|72.8|82|0|00103610|7|0|3|2
1110|797|nba|IND|2000|24|20.1|10|2.1|0.8|2.6|1|2004|89.5|83|0|63259945|6|0|5|2
1111|798|nba|IND|2000|12|25.8|5.1|2.7|1|1.4|1|2009|88.2|81|1|79798668|5|11|3|2
1112|351|nba|IND|2000|7|20.5|5|6|0.9|0.6|0|2001|87.2|80|0|45594368|3|4|3|3
1113|344|nba|IND|2000|14|18.3|5.3|3.7|2.1|0.7|1|2004|86.4|79|0|35584795|9|7|9|1
1114|799|nba|IND|2000|3|15.4|4|6.4|2|0.3|0|2005|85.1|75|1|87975587|7|9|5|1
1115|678|nba|IND|2000|24|14.3|11.8|2.4|0.8|0.5|0|2009|84.2|83|1|47638836|6|15|3|2
1116|375|nba|IND|2000|14|19.1|5.2|3.5|1|0.4|0|2008|83.6|81|1|78787255|7|11|3|1
1117|59|nba|IND|2000|14|18.7|4.9|2.3|1.3|0.3|0|2005|82.6|80|1|77675466|6|11|3|3
1118|800|nba|IND|2000|12|19.5|6.3|1.7|0.7|0.2|1|2006|82.5|82|1|57567323|5|13|1|2
1119|783|nba|IND|2000|7|18.9|3.5|3.2|1|0.2|1|2001|82.1|79|1|88775154|3|13|2|3
1120|58|nba|IND|2000|28|15.9|6.3|1.4|0.7|0.3|0|2007|79.3|81|1|36345323|9|9|1|2
1121|801|nba|IND|2000|3|8.4|2.8|4.8|0.9|0.2|0|2005|73.6|75|0|32430021|5|7|3|2
1122|802|nba|IND|2000|24|6.4|8.7|1.7|0.7|0.4|0|2008|73.1|83|0|00103700|16|0|3|2
1123|803|nba|IND|2000|7|10.6|3.1|2.5|0.8|0.4|0|2005|72.9|76|1|46421013|7|11|3|2
1124|804|nba|IND|2000|28|10.1|4.8|1.1|0.4|0.6|0|2001|71.6|81|0|10011200|7|9|1|2
1125|244|nba|IND|2010|14|23.1|7|4.1|1.9|0.4|1|2016|88.2|80|1|89998799|4|13|8|2
1126|805|nba|IND|2010|7|23.1|5.2|4.3|2.4|0.8|1|2018|88.1|75|1|99986798|7|10|9|0
1127|806|nba|IND|2010|24|18.5|12.4|5|0.8|0.5|1|2020|87|82|0|54569868|14|2|4|2
1128|798|nba|IND|2010|12|20.5|5.4|2.6|1.1|0.8|1|2011|84.7|81|1|68788566|6|10|3|1
1129|807|nba|IND|2010|24|17.1|7.7|2.9|1|0.9|1|2013|84.5|81|0|53348654|6|0|5|3
1130|70|nba|IND|2010|3|15.3|4|7.8|1.2|0.4|1|2017|83.9|75|1|87875265|6|9|3|3
1131|808|nba|IND|2010|16|12.8|8.8|1.7|0.5|2|1|2012|82.6|86|0|11118801|10|0|6|4
1132|809|nba|IND|2010|3|16.1|4.2|5.1|1|0.3|0|2015|82|76|1|87865155|6|12|4|2
1133|810|nba|IND|2010|16|14.5|7.3|1.3|0.9|2.1|0|2017|82|83|0|32128821|8|4|5|2
1134|811|nba|IND|2010|3|16.5|4.9|7.1|0.6|0.2|0|2020|81.9|76|0|54572136|9|10|2|1
1135|812|nba|IND|2010|6|13.8|7.2|4.6|0.7|0.1|0|2014|81.2|78|1|56754343|10|9|4|2
1136|813|nba|IND|2010|1|13.2|2.8|5.1|1.1|0.2|0|2011|78.9|72|0|43410132|7|4|2|3
1137|151|nba|IND|2010|28|12.6|6.5|2.5|1.5|0.4|0|2019|77.9|80|0|33353662|13|5|5|3
1138|158|nba|IND|2010|12|18|4.1|2|0.9|0|0|2019|77|79|1|56554134|8|12|2|4
1139|814|nba|IND|2010|16|9.3|7.1|1.5|0.9|1.1|0|2016|75.8|83|0|01105611|17|0|5|2
1140|815|nba|IND|2010|6|13.5|3.1|1.1|0.9|0.4|0|2015|73.5|78|1|56321115|4|17|3|2
1141|806|nba|IND|2020|24|20.3|12|6.7|1.2|0.5|1|2021|89.1|82|0|75789899|12|5|5|2
1142|816|nba|IND|2020|3|20.7|3.7|10.4|1.6|0.4|1|2023|87.6|77|1|99998499|5|15|4|1
1143|817|nba|IND|2020|28|24|6.6|3.8|1.1|0.4|1|2026|85.2|80|1|68898488|6|8|2|3
1144|153|nba|IND|2020|6|20.7|4.6|4.9|1.5|0.7|0|2021|84.7|79|0|55694598|6|10|3|1
1145|811|nba|IND|2020|3|21.2|5.3|5.9|0.9|0.3|0|2021|84.6|76|1|99987269|8|12|2|1
1146|810|nba|IND|2020|16|18|7.5|1.4|0.6|2.3|0|2023|83.3|83|1|36339716|8|11|4|2
1147|818|nba|IND|2020|3|16.9|2.8|7.7|0.9|0.1|0|2026|80.6|76|1|97876046|4|13|1|2
1148|699|nba|IND|2020|6|16.8|5|2.8|1.2|0.3|0|2023|78.9|76|1|89854368|4|21|3|4
1149|819|nba|IND|2020|3|8.6|3.7|6.6|1.9|0.3|0|2021|77.6|73|0|43640462|9|3|6|2
1150|820|nba|IND|2020|14|16.1|5.3|1.9|0.7|0.3|0|2025|76.3|77|1|46433223|7|11|1|2
1151|821|nba|IND|2020|14|13.8|4.2|1.9|0.6|0.5|0|2026|73.2|77|1|57422116|4|18|1|2
1152|822|nba|IND|2020|12|11.6|5.1|2.5|0.8|0.3|0|2026|73|79|1|46532224|4|16|2|3
1153|823|nba|IND|2020|6|10.5|3.6|1.7|1|0.6|0|2021|71|78|1|57422227|4|23|3|3
1154|824|nba|IND|2020|24|10.3|3.9|1.6|0.6|0.5|0|2024|69.1|81|1|25301104|10|14|2|2
1155|825|nba|IND|2020|7|7.1|3|1.8|0.6|0.1|0|2026|62.7|78|1|35311003|5|19|2|2
1156|587|nba|LAC|1970|24|34.5|14.1|2.2|1.1|2.1|1|1975|94.1|81|0|84369988|13|0|4|2
1157|826|nba|LAC|1970|28|20.4|10.7|4.5|1.1|1.7|1|1971|87.7|80|0|75598988|10|0|4|3
1158|409|nba|LAC|1970|2|30.2|3.5|4.2|1.2|0.5|1|1980|87.7|75|0|45581278|11|0|1|2
1159|827|nba|LAC|1970|8|15.3|11.7|2.2|1.7|2.8|0|1974|87.6|78|0|54326983|13|0|6|2
1160|828|nba|LAC|1970|16|17.3|15.2|1.4|0.8|2.3|0|1972|87.1|84|0|42139923|13|0|3|2
1161|829|nba|LAC|1970|6|24.6|3.8|5.6|2.1|0.1|1|1978|87|75|1|99995499|8|6|4|4
1162|773|nba|LAC|1970|6|22.9|7.2|3|1.5|0.2|1|1978|85.3|78|1|88886597|12|6|3|1
1163|830|nba|LAC|1970|16|13.4|15|2.9|0.6|0.5|0|1980|84|83|0|11238923|15|0|1|3
1164|831|nba|LAC|1970|4|18.6|7.4|3.1|1.6|0.3|0|1974|83.6|77|1|78876687|9|6|3|2
1165|465|nba|LAC|1970|6|20.3|7.6|1.9|1.2|0.2|1|1977|82.9|77|1|77664575|15|6|2|2
1166|590|nba|LAC|1970|24|15.1|9.5|2.1|1.2|1.1|0|1977|82.8|81|0|43238862|13|0|4|2
1167|832|nba|LAC|1970|1|15.2|2.7|8.2|0.7|0.1|0|1974|80.8|72|1|97836025|6|6|0|1
1168|833|nba|LAC|1970|24|11.3|8.9|2|0.8|1.5|0|1971|78.2|81|0|11115821|13|0|3|1
1169|834|nba|LAC|1970|3|12.9|3.9|3.5|1.2|0.2|0|1971|75|75|1|77743246|9|6|3|2
1170|835|nba|LAC|1970|2|10.1|2.7|2.5|1.5|0.6|0|1976|73.1|75|0|12220331|10|0|5|2
1171|836|nba|LAC|1980|24|23.7|10.6|2.5|1.8|0.9|1|1983|88.8|81|0|85469998|11|0|3|2
1172|837|nba|LAC|1980|24|14.1|9.8|3.6|1|3.6|1|1983|87.3|83|0|33448953|9|0|6|0
1173|838|nba|LAC|1980|1|13.1|4.4|10|2.5|0.1|0|1990|85.6|75|0|63742584|7|1|5|0
1174|839|nba|LAC|1980|16|16.4|8.8|2|0.7|2.8|0|1989|85.2|84|0|42239823|14|0|5|2
1175|840|nba|LAC|1980|12|21.1|6.7|1.5|1.1|1.5|0|1990|84.9|82|0|13276754|13|0|4|2
1176|841|nba|LAC|1980|4|18.1|8.3|3.5|1.3|0.8|0|1989|84.6|80|0|24485686|9|0|3|2
1177|842|nba|LAC|1980|24|14.5|13|1.5|1.3|0.8|0|1988|84.3|81|0|32227962|17|0|3|3
1178|843|nba|LAC|1980|1|17|2.5|11.1|1.1|0|1|1984|84.2|74|0|64642056|7|1|1|0
1179|844|nba|LAC|1980|6|20.3|5.5|3.8|1.4|0.7|1|1986|84.1|79|0|34583587|12|0|3|0
1180|830|nba|LAC|1980|16|15.6|12.4|2.4|0.6|0.6|0|1981|83.7|83|0|22239923|17|0|1|0
1181|845|nba|LAC|1980|4|15.6|7.6|2.9|1.4|0.5|0|1982|81.9|79|0|23463673|9|0|3|2
1182|846|nba|LAC|1980|24|17.6|6.6|2.4|1|0.7|1|1983|81.4|82|0|43248544|10|0|1|3
1183|847|nba|LAC|1980|6|18|2.4|3.4|1.4|0.3|0|1988|79.3|77|1|78774266|8|3|3|3
1184|669|nba|LAC|1980|24|13.8|9.2|1.4|0.7|0.6|0|1982|79.1|82|0|21117711|17|0|1|1
1185|464|nba|LAC|1980|16|11.8|7.9|1.1|0.5|1.7|1|1984|78|86|0|10018801|17|0|3|4
1186|848|nba|LAC|1980|12|11.7|2.4|1|1|0.1|0|1986|68.2|80|0|00020010|11|0|1|2
1187|849|nba|LAC|1990|24|23.7|7|4.2|1.3|1.4|1|1994|89|82|0|85589789|8|0|4|2
1188|342|nba|LAC|1990|7|20.1|6.1|4.6|1.9|0.7|0|1994|86.9|78|0|55693798|8|5|4|2
1189|840|nba|LAC|1990|12|20|8.2|1.8|1.1|2|0|1991|86.3|82|0|14277854|10|0|5|1
1190|850|nba|LAC|1990|28|16.6|7.8|4.2|1.2|1.3|0|2000|86.3|82|0|65588775|9|5|3|2
1191|839|nba|LAC|1990|16|14.9|12|1.9|0.7|2.3|0|1991|85.8|84|0|32129922|15|0|4|2
1192|535|nba|LAC|1990|1|14.4|4.7|8.8|1.7|0.1|1|1993|84.4|75|1|98947487|10|3|4|4
1193|851|nba|LAC|1990|24|17.5|9.7|1.7|1.3|0.4|0|1995|84.4|81|0|42238863|11|0|2|2
1194|602|nba|LAC|1990|24|15.8|7.6|1.9|1.1|0.8|0|1996|82.5|83|0|42238642|12|0|3|2
1195|841|nba|LAC|1990|4|17.4|7.1|2.3|0.9|0.9|0|1991|82.2|80|0|13264543|10|1|3|2
1196|420|nba|LAC|1990|12|15.4|6.1|1.8|1.5|0.7|0|1998|82|79|0|13253662|9|5|3|3
1197|852|nba|LAC|1990|12|15.1|5.6|2.7|1.2|0.5|0|1998|81.3|79|0|14353463|11|7|1|3
1198|794|nba|LAC|1990|1|10.9|3.3|7.9|1.6|0.2|0|1995|81.1|73|1|86825366|4|9|3|2
1199|838|nba|LAC|1990|1|8.7|3.1|8.6|1.5|0.2|0|1991|78.8|75|0|53622252|4|2|3|2
1200|853|nba|LAC|1990|6|13.5|3|2.1|1.6|0.6|0|1997|77.8|80|1|56552455|7|7|4|2
1201|854|nba|LAC|1990|28|7.6|5.5|1.9|1.1|1.7|0|1997|76.1|80|0|11121721|18|0|6|2
1202|855|nba|LAC|1990|3|12.4|1.7|4.3|0.7|0.2|0|1996|74.5|74|1|76633013|7|15|1|3
1203|339|nba|LAC|2000|24|24.7|10|2.6|1|2.5|1|2006|91.5|81|0|84369978|7|0|6|2
1204|856|nba|LAC|2000|16|15.7|12.7|1.9|0.6|2.8|1|2008|88.1|84|0|32139923|11|0|5|2
1205|850|nba|LAC|2000|28|17.2|7.8|5.2|1|1.6|0|2001|87.9|82|0|65598767|7|8|5|0
1206|857|nba|LAC|2000|24|20.9|9.4|2.3|0.8|0.3|1|2009|86.1|81|0|53348656|9|3|1|1
1207|858|nba|LAC|2000|14|22.2|6|3.4|1.1|0.1|0|2005|86|78|0|34484377|8|5|2|1
1208|276|nba|LAC|2000|3|15.3|3.5|8|1.7|0.6|1|2010|85.9|75|0|65772485|9|9|4|2
1209|546|nba|LAC|2000|24|7.7|12.1|3|1.4|1.9|0|2010|84.2|83|0|12326952|14|0|6|2
1210|127|nba|LAC|2000|3|17.2|3.7|6.3|0.9|0.1|1|2006|84|75|0|54571046|2|5|2|2
1211|427|nba|LAC|2000|3|13.6|4|6.7|1.2|0.1|0|2003|82.5|75|0|43561163|7|3|2|4
1212|859|nba|LAC|2000|16|12.3|9.1|1.3|0.5|2.2|0|2003|82.5|84|0|11018801|4|0|4|2
1213|860|nba|LAC|2000|6|17.2|6.4|2.1|1|0.3|0|2004|82.4|78|1|67554354|9|10|0|2
1214|861|nba|LAC|2000|3|14.6|2.6|6.2|0.8|0.1|0|2002|80.6|76|0|43461033|3|6|1|3
1215|862|nba|LAC|2000|12|16.8|5.2|1.5|0.8|0.9|0|2009|80.5|80|0|02143422|10|2|1|3
1216|741|nba|LAC|2000|6|14.8|4.3|3|1.2|0.5|0|2006|80.4|76|1|56653354|6|8|4|1
1217|758|nba|LAC|2000|7|16.9|2.6|3|1.1|0.2|0|2010|79.1|75|1|77653145|10|13|2|2
1218|863|nba|LAC|2000|6|10.6|3|1.2|0.6|0.2|0|2001|69.4|79|1|35210003|4|14|2|2
1219|752|nba|LAC|2010|1|19.1|4.3|10.7|2.5|0.1|1|2014|90.1|72|1|97965598|3|8|9|2
1220|619|nba|LAC|2010|24|22.5|12.1|3.8|0.8|0.5|1|2011|89.7|81|0|64469869|11|0|2|2
1221|864|nba|LAC|2010|14|27.1|7.1|4.9|1.8|0.6|1|2020|89.3|78|1|89998799|4|9|8|2
1222|493|nba|LAC|2010|16|11.5|15|0.7|1|2.2|1|2015|85.7|83|0|11108921|23|0|9|4
1223|758|nba|LAC|2010|7|22.3|2.9|4.4|1.3|0.3|0|2011|85.3|75|1|88885277|7|10|2|1
1224|244|nba|LAC|2010|14|21.5|5.7|3.9|1.4|0.4|1|2020|84.4|80|1|99998589|4|16|6|1
1225|865|nba|LAC|2010|3|22.6|2.5|5.3|1.1|0.2|0|2018|84.2|74|1|99885168|6|12|1|3
1226|623|nba|LAC|2010|12|19.3|6|3.1|1.2|0.6|0|2018|83.5|80|1|79887476|6|12|3|4
1227|276|nba|LAC|2010|3|12.8|2.8|7|1.4|0.5|1|2011|82.1|75|1|87865365|6|11|3|1
1228|866|nba|LAC|2010|24|18.6|7.1|1.7|0.6|1.1|0|2020|81.5|79|0|52128623|17|0|3|3
1229|355|nba|LAC|2010|7|18.6|2.3|3.2|0.9|0.2|0|2014|79.7|77|1|88764034|3|14|1|2
1230|867|nba|LAC|2010|7|15.1|2.4|4|1.2|0.3|0|2018|77.9|76|1|88864156|8|14|2|2
1231|868|nba|LAC|2010|3|15.2|2.1|2.2|0.8|0.1|0|2014|74.6|75|1|76532014|2|15|2|2
1232|869|nba|LAC|2010|12|10.3|4.6|1.5|1|0.8|0|2013|74.2|79|1|36322426|9|16|4|2
1233|870|nba|LAC|2010|3|8.5|3|3.1|1.4|0.7|0|2013|73.8|73|0|22320331|11|4|6|2
1234|757|nba|LAC|2010|3|7.9|5.2|3.6|1.1|0.5|0|2020|73.1|74|1|66723235|5|20|8|0
1235|244|nba|LAC|2020|14|24.3|6.9|5.7|2.2|0.4|1|2022|89|80|1|99998799|4|13|6|1
1236|159|nba|LAC|2020|3|22.8|5.8|8.7|1.5|0.7|1|2025|88.5|77|1|99998699|3|17|5|3
1237|864|nba|LAC|2020|14|27.9|6.4|3.6|1.9|0.4|1|2026|87.9|78|1|89998799|3|11|6|1
1238|871|nba|LAC|2020|16|16.8|12.6|2.7|0.7|1.1|0|2025|85.1|84|0|33349934|12|0|8|2
1239|450|nba|LAC|2020|3|20.1|2.1|6.6|0.6|0.3|1|2027|81.3|73|1|99876027|2|15|0|1
1240|872|nba|LAC|2020|7|21.8|3.2|2.1|1.2|0.2|1|2025|79.9|75|1|89763158|5|15|3|2
1241|622|nba|LAC|2020|3|16.8|3.6|4.8|0.7|0.2|0|2022|79|74|0|55451025|4|13|1|2
1242|873|nba|LAC|2020|28|14.6|6.4|2|0.8|0.2|0|2027|76.5|80|1|47544324|4|15|1|2
1243|564|nba|LAC|2020|3|11.1|5|4.5|1.1|0.3|1|2024|75.9|76|0|33441242|11|7|4|2
1244|141|nba|LAC|2020|16|14.5|5.2|1.8|0.5|0.8|1|2027|75.7|85|1|26427406|5|13|2|2
1245|624|nba|LAC|2020|12|15.4|4.4|2.1|0.5|0.3|0|2022|75|80|1|46444114|1|13|1|2
1246|371|nba|LAC|2020|3|7.2|4|4.1|1.8|0.5|0|2027|73.5|75|0|33430552|8|12|6|2
1247|874|nba|LAC|2020|15|10.8|5.2|2.6|0.7|0.3|0|2022|72.8|78|0|11220220|8|10|3|3
1248|875|nba|LAC|2020|14|10.2|4.4|1.3|1|0.8|0|2027|71.6|78|1|36311326|9|16|3|2
1249|286|nba|LAC|2020|14|8.1|4.7|2.2|1|0.6|0|2021|70.6|79|1|46522325|5|22|5|2
1250|876|nba|LAC|2020|7|11.9|3.3|2.1|0.6|0.1|0|2022|70|77|1|67422004|1|22|2|2
1251|877|nba|LAL|1960|12|38.3|18.6|4.6|1.1|1|1|1962|93.3|77|0|25698999|12|0|4|2
1252|642|nba|LAL|1960|16|20.5|21.1|4.5|1.1|2.8|1|1969|92.2|85|0|65589979|14|0|6|0
1253|878|nba|LAL|1960|3|31.2|4.6|7.5|1.7|0.2|1|1970|89.8|75|1|99997499|11|6|9|2
1254|576|nba|LAL|1960|8|20.6|12.5|2|0.8|0.9|0|1970|84.9|79|0|63238955|15|0|4|2
1255|879|nba|LAL|1960|3|19.9|4.2|4.4|1.3|0.2|1|1968|81.1|74|0|54570277|10|0|3|3
1256|880|nba|LAL|1960|16|10.7|13.3|2.7|0.9|1.7|1|1967|80.3|82|0|12317932|11|0|4|3
1257|646|nba|LAL|1960|12|17.2|10.4|2.2|0.8|0.6|1|1962|79.2|79|0|12255744|13|0|3|2
1258|881|nba|LAL|1960|6|18.4|3.2|3.1|1.2|0.2|1|1964|78.6|76|0|23360154|10|0|3|3
1259|882|nba|LAL|1960|24|12.6|8.4|2|0.8|1.4|0|1970|78.2|84|0|21127821|9|0|5|2
1260|883|nba|LAL|1960|6|14.7|5.2|4.8|1.4|0.2|1|1962|78|75|0|33561374|11|0|4|3
1261|884|nba|LAL|1960|24|12.2|9.2|0.9|0.7|1.3|0|1966|75.1|83|0|10006811|12|0|3|4
1262|885|nba|LAL|1960|3|13.8|2.5|2.6|1.1|0.2|1|1968|72.2|73|0|21230121|11|0|3|2
1263|886|nba|LAL|1960|24|10|7.9|1.4|0.8|1.1|0|1962|72|80|0|10104611|11|0|3|3
1264|887|nba|LAL|1960|12|11.6|5.9|1.5|0.8|0.5|0|1968|71|77|0|00110310|11|0|2|3
1265|888|nba|LAL|1960|16|5.1|8.6|1.3|0.7|1.2|0|1965|68.6|82|0|00004801|12|0|3|2
1266|889|nba|LAL|1970|16|27.7|16.9|5|1.5|4.1|1|1976|95.4|86|0|85699999|11|0|8|3
1267|642|nba|LAL|1970|16|20.7|18.2|4.3|1.1|2.6|1|1971|91.5|85|0|65589979|11|0|6|4
1268|878|nba|LAL|1970|3|26.9|4.6|9.5|1.9|0.2|1|1971|90|75|1|99997599|11|6|9|1
1269|890|nba|LAL|1970|7|18|7.7|7.3|2.4|0.5|1|1980|87.9|81|1|99998898|13|3|6|2
1270|828|nba|LAL|1970|16|12.5|11.2|1.9|0.9|4.9|0|1974|87.6|84|0|22228921|11|0|6|3
1271|891|nba|LAL|1970|1|19.5|4.4|5.7|2.2|0.5|0|1975|86.3|74|0|65651698|10|0|5|2
1272|885|nba|LAL|1970|3|25.3|3|5.2|1.5|0.1|1|1974|86.1|73|1|98984278|9|6|2|3
1273|843|nba|LAL|1970|1|17.1|2.8|9|2.5|0.2|1|1979|85.5|74|0|74751486|9|0|5|3
1274|656|nba|LAL|1970|12|20|6.4|3|1.6|0.3|1|1980|83.6|78|1|78887696|13|3|3|2
1275|892|nba|LAL|1970|12|12.8|7.4|5.3|1.5|1.1|1|1974|83.2|80|0|14674783|8|0|5|1
1276|576|nba|LAL|1970|8|14.5|13.5|2.7|0.8|0.2|0|1974|83|79|0|21325743|13|0|2|2
1277|517|nba|LAL|1970|1|15.4|4.6|4.5|1.9|0.4|1|1974|81.7|75|0|54530584|8|0|8|2
1278|831|nba|LAL|1970|4|18.8|6.5|2.6|0.9|0.6|0|1972|81.2|77|0|13363454|9|0|4|3
1279|657|nba|LAL|1970|6|16.4|3.6|2.6|1|0.1|1|1977|77|77|1|67653144|6|6|2|1
1280|893|nba|LAL|1970|12|9.6|4.4|1.5|0.7|0.2|0|1976|69|81|0|00020100|6|0|1|3
1281|890|nba|LAL|1980|7|21.6|8.6|8.6|3.4|0.7|1|1981|91.8|81|0|65896999|11|0|6|2
1282|889|nba|LAL|1980|16|26.2|10.3|3.4|0.7|2.9|1|1981|91.2|86|0|74489949|11|0|9|3
1283|894|nba|LAL|1980|12|21.1|6|3.6|1.2|0.6|1|1990|84.8|81|0|24497477|11|1|3|3
1284|895|nba|LAL|1980|3|21.7|4.1|4.1|1.9|0.3|0|1988|84.6|76|1|99885597|8|4|5|3
1285|656|nba|LAL|1980|12|22.6|5.4|2.9|1.5|0.4|1|1981|84.6|78|0|24485587|12|0|2|2
1286|843|nba|LAL|1980|1|17.1|2.9|8.8|1.8|0.1|1|1981|84.5|74|0|74751386|8|0|3|3
1287|480|nba|LAL|1980|28|13.3|9|1.3|1.1|0.7|1|1989|79.4|81|0|21134740|15|0|8|4
1288|394|nba|LAL|1980|24|10.8|8|1.9|0.5|1.2|0|1981|77.1|83|0|11115701|8|0|3|4
1289|896|nba|LAL|1980|6|9.4|4.1|4.1|1.6|1|0|1981|76.9|79|0|23451661|8|0|8|3
1290|587|nba|LAL|1980|24|15|5.3|0.8|0.9|0.9|1|1983|76.8|81|0|31015520|11|0|2|0
1291|897|nba|LAL|1980|24|11.6|6.1|0.8|0.5|1|0|1988|73.9|82|0|10004500|12|0|1|3
1292|255|nba|LAL|1980|8|7.5|6.8|1.2|1.3|0.8|0|1983|72.7|80|0|11101630|17|0|5|2
1293|109|nba|LAL|1980|4|12.7|3|1.5|0.6|0.7|0|1990|72|81|0|00030200|15|0|3|1
1294|898|nba|LAL|1980|6|9.8|2.5|1.1|0.6|0.1|0|1984|64.8|77|0|00000000|16|0|1|2
1295|899|nba|LAL|1990|16|29.7|13.6|3.8|0.5|3|1|2000|94.3|85|0|75489949|11|0|8|2
1296|890|nba|LAL|1990|7|19.4|7|12.5|1.3|0.2|1|1991|90|81|1|98998599|9|8|5|3
1297|900|nba|LAL|1990|6|22.5|6.3|4.9|1.6|0.9|1|2000|89|78|0|45694699|7|4|9|2
1298|272|nba|LAL|1990|16|16|10.4|4.1|1.4|2.2|1|1995|88.6|85|0|44569975|10|1|6|2
1299|901|nba|LAL|1990|14|21.7|8|1.8|1|0.3|1|1995|85.1|79|1|56566565|12|4|1|1
1300|894|nba|LAL|1990|12|19.9|5.6|4.7|1.4|0.4|1|1992|84.9|81|1|78898588|7|3|3|2
1301|271|nba|LAL|1990|24|13.9|7.6|2.2|1.1|2.6|0|1996|84.8|83|0|33237842|10|0|6|3
1302|268|nba|LAL|1990|6|17.2|4.1|3.4|2.4|0.6|1|1997|84.6|78|1|88875688|10|11|6|2
1303|536|nba|LAL|1990|3|16.9|2.8|8.3|1.2|0.1|1|1995|84.2|73|1|99976156|6|15|1|3
1304|463|nba|LAL|1990|24|16.5|8.8|2.2|1|1|0|1992|83.2|81|0|43238753|11|2|3|2
1305|902|nba|LAL|1990|3|15.1|3.1|7.2|2|0.2|0|1992|83.1|74|1|98975478|8|3|5|3
1306|480|nba|LAL|1990|28|13.6|9.3|1.4|1.1|0.4|1|1992|79.8|81|0|21144741|12|2|2|4
1307|903|nba|LAL|1990|2|14.1|3.6|3.1|1.4|0.3|0|1994|77.9|76|1|77753357|6|5|3|1
1308|895|nba|LAL|1990|3|14.9|3.8|2.8|1.3|0.3|0|1992|77.7|76|1|77753256|8|5|4|2
1309|679|nba|LAL|1990|3|5.9|1.8|3.9|1.2|0|0|1999|68.7|73|0|21320121|6|12|3|4
1310|899|nba|LAL|2000|16|28.7|12.7|3.7|0.6|2.8|1|2001|94|85|0|75489949|12|0|8|2
1311|900|nba|LAL|2000|6|30|6.9|5.9|2.2|0.8|1|2003|93.3|78|1|89998899|6|5|9|3
1312|367|nba|LAL|2000|24|18.3|11.3|3.4|0.6|1.7|1|2010|88.3|84|0|53359936|12|0|4|2
1313|850|nba|LAL|2000|28|14.8|9.2|5.5|0.9|0.8|0|2006|86.6|82|1|47888855|12|7|4|2
1314|904|nba|LAL|2000|24|13.2|8.7|3.9|1.2|0.5|1|2004|83.9|81|0|23436763|9|0|6|2
1315|905|nba|LAL|2000|16|13.1|10.2|1.7|0.3|2.1|1|2008|83.3|84|0|21118901|20|0|5|1
1316|226|nba|LAL|2000|3|14.6|4.2|5.5|1.2|0.2|1|2004|82.6|76|0|44561264|11|5|6|4
1317|906|nba|LAL|2000|14|15.5|5.8|1.9|1.4|0.3|1|2005|80.7|79|0|12252562|11|4|3|2
1318|907|nba|LAL|2000|12|11.4|5|4.3|1|0.4|0|2007|78.9|80|0|13452242|11|7|2|2
1319|908|nba|LAL|2000|3|11.5|3.3|3.7|1.7|0.2|0|2006|78|76|1|76743367|9|14|5|3
1320|732|nba|LAL|2000|12|6.5|6.4|2.9|1.2|0.8|0|2003|75.3|82|0|02342631|7|12|4|3
1321|679|nba|LAL|2000|3|10.5|2.9|3.6|1.1|0.2|0|2003|74.8|73|1|66622124|3|9|3|2
1322|212|nba|LAL|2000|12|9.6|4|3.2|0.9|0.4|0|2001|74.4|79|1|36632124|7|15|2|2
1323|909|nba|LAL|2000|12|7.4|4|1.4|1|0.5|0|2004|69.6|80|0|01110210|5|10|4|2
1324|910|nba|LAL|2000|1|9.1|2.2|2.7|0.9|0.1|0|2008|69.3|74|1|56502014|7|16|3|2
1325|911|nba|LAL|2000|7|8.8|2.1|1|0.5|0.1|0|2008|63.9|79|1|35200003|3|18|2|2
1326|426|nba|LAL|2010|13|27.4|8.5|8.3|1.3|0.6|1|2019|91.2|81|1|89999799|10|9|6|2
1327|912|nba|LAL|2010|24|26.1|9.3|3.2|1.5|2.3|1|2020|90.5|82|1|58879999|9|6|9|2
1328|900|nba|LAL|2010|6|27.3|5.6|6|1.4|0.3|1|2013|90.5|78|0|55795499|6|8|6|1
1329|71|nba|LAL|2010|24|17.1|12.4|1.4|1.1|2.4|1|2013|88.5|82|0|53239953|16|0|6|3
1330|367|nba|LAL|2010|24|18.8|10.2|3.3|0.6|1.6|1|2011|87.8|84|0|53369936|8|0|4|2
1331|905|nba|LAL|2010|16|18.7|11.8|1.4|0.5|1.9|1|2012|87.7|84|0|42139923|13|0|3|0
1332|380|nba|LAL|2010|3|10.2|6.9|7.2|1.7|0.8|0|2018|83.6|77|0|55763783|7|17|6|0
1333|850|nba|LAL|2010|28|14.4|8.7|3|0.6|0.7|0|2011|82.5|82|0|33366723|10|6|3|3
1334|913|nba|LAL|2010|14|16.1|5.3|3.9|0.8|0.7|1|2018|81.1|80|0|24474344|10|4|3|2
1335|163|nba|LAL|2010|24|13.2|8.6|3.6|0.7|0.5|1|2017|80.9|81|0|22326633|12|2|2|2
1336|914|nba|LAL|2010|28|18.7|5.5|2.5|0.6|0.4|0|2019|79.6|80|0|54266234|8|12|1|2
1337|344|nba|LAL|2010|14|12.4|5|1.5|1.6|0.6|1|2013|77.8|79|1|57532658|7|16|6|2
1338|915|nba|LAL|2010|7|15.5|4|2.4|1.1|0.1|0|2016|77.5|77|1|66542144|7|9|1|3
1339|569|nba|LAL|2010|7|13.4|5.2|2.2|1.4|0.2|0|2018|77.1|77|1|77643457|5|17|4|4
1340|916|nba|LAL|2010|6|17.9|2.6|1.5|0.7|0.2|0|2014|76.7|79|1|56342013|4|13|1|1
1341|917|nba|LAL|2010|7|15.7|2.5|1.8|1.4|0.1|0|2014|76.5|76|1|77541247|8|15|3|2
1342|491|nba|LAL|2020|7|35.8|6.3|7.7|1.8|0.6|1|2027|92.8|80|1|99999799|2|17|5|2
1343|426|nba|LAL|2020|13|30.3|8.2|6.2|1.3|1.1|1|2022|91.6|81|1|99999799|9|12|5|2
1344|912|nba|LAL|2020|24|24.7|12.6|3.5|1.2|2.3|1|2024|91|82|0|85579989|10|2|9|1
1345|564|nba|LAL|2020|3|18.5|7.4|7.1|1|0.3|1|2022|85.7|76|0|55682478|9|7|2|3
1346|918|nba|LAL|2020|7|23.3|4.7|5.5|1.1|0.4|0|2026|84.8|77|1|99997289|4|14|3|2
1347|919|nba|LAL|2020|16|13.5|11.2|1.8|1|2|0|2027|83.8|86|0|22229932|19|0|5|1
1348|148|nba|LAL|2020|3|18|3.1|6.3|0.9|0.5|1|2024|81.2|75|1|99977147|3|16|2|2
1349|72|nba|LAL|2020|3|15.4|3.5|5.8|1.1|0.2|0|2021|79.6|73|1|86854144|7|9|3|2
1350|920|nba|LAL|2020|16|12.5|8|0.8|0.6|1|0|2026|76.2|84|0|10007700|12|0|2|2
1351|866|nba|LAL|2020|24|13.5|6.2|1.1|0.7|0.7|0|2021|75.4|79|0|20004410|16|0|3|3
1352|873|nba|LAL|2020|28|13.1|5|1.4|0.8|0.4|0|2025|73.3|80|1|36333214|7|14|2|2
1353|921|nba|LAL|2020|15|10|3.2|2.7|1|0.5|0|2022|71.4|76|0|12220120|8|11|3|2
1354|922|nba|LAL|2020|12|8.2|4|1.8|1.3|0.5|0|2026|69.5|79|0|02220331|7|15|4|3
1355|923|nba|LAL|2020|24|6.8|4.8|1|0.6|0.9|0|2025|66.8|84|0|00002401|18|0|4|2
1356|506|nba|LAL|2020|7|8.5|2.7|1.4|0.8|0.5|0|2025|65.7|77|1|36300105|4|17|2|2
1357|924|nba|LAL|2020|28|4.1|5.1|1.1|1|0.3|0|2025|63.3|80|0|00010210|15|8|4|1
1358|52|nba|MEM|1990|28|23|7.5|3.4|1.4|1.1|1|1999|89.7|81|0|85598788|9|1|3|4
1359|61|nba|MEM|1990|1|14.5|3.7|8.1|1.6|0.2|0|2000|84.7|73|0|64731374|5|6|2|4
1360|925|nba|MEM|1990|16|16.3|7.9|2.1|0.5|1.1|0|1998|83.2|84|0|32139713|8|0|1|2
1361|926|nba|MEM|1990|1|14|2.5|6.9|1.7|0.2|0|1996|82.2|72|1|97835366|7|11|4|2
1362|927|nba|MEM|1990|6|18.2|3.4|2.5|1.4|0.5|0|2000|81.7|77|1|67663365|6|7|3|2
1363|903|nba|MEM|1990|2|14.5|3.4|3.6|1.5|0.2|0|1997|79.8|76|1|77753367|4|11|2|1
1364|605|nba|MEM|1990|24|11.2|7.9|3.4|0.6|0.5|1|1998|79.7|82|0|11324622|11|0|2|3
1365|928|nba|MEM|1990|6|12.7|4.2|2.6|1.4|0.6|0|1996|78|76|1|56632455|7|8|4|2
1366|929|nba|MEM|1990|24|13.1|6.9|1.2|0.4|0.7|0|2000|77.1|81|0|10005500|7|0|0|3
1367|930|nba|MEM|1990|3|9.1|2.4|4.6|2|0.1|0|1996|75.7|73|0|32530352|5|8|6|2
1368|931|nba|MEM|1990|14|8.3|6.4|1.9|1.5|0.4|0|1997|75.4|80|0|01220651|12|3|4|1
1369|932|nba|MEM|1990|24|11.2|6|0.5|0.6|0.9|0|1999|75.4|81|0|10003400|10|0|1|2
1370|933|nba|MEM|1990|7|9.3|3.5|1.3|1|0.3|0|1999|70.9|77|0|00010110|13|3|2|2
1371|934|nba|MEM|1990|1|5.1|1.7|4.1|0.8|0.1|0|1997|65.9|73|1|65603003|5|19|1|2
1372|935|nba|MEM|1990|24|4.9|3.7|1.3|0.6|0.5|0|1998|63.8|82|0|00000100|4|12|2|2
1373|367|nba|MEM|2000|24|20.4|8.9|4.6|0.6|1.9|1|2006|89.6|84|0|64479848|11|0|5|2
1374|52|nba|MEM|2000|28|20.5|9.1|3.1|1.1|1|1|2001|88.1|81|0|74488877|8|1|3|4
1375|857|nba|MEM|2000|24|20.8|11.7|1.8|1|0.4|1|2010|87.3|81|0|53249865|12|1|1|3
1376|61|nba|MEM|2000|1|15.9|3.7|8.4|1.3|0.1|0|2001|85.6|73|1|97945266|2|8|2|4
1377|936|nba|MEM|2000|12|20.1|6.2|2|1.4|1|0|2008|85.2|80|1|68677675|7|9|3|3
1378|937|nba|MEM|2000|16|14.6|9.3|2.4|1|1.6|1|2010|84.7|83|0|33238843|14|0|5|2
1379|938|nba|MEM|2000|1|14.8|3|8|1.7|0.1|0|2002|84.6|73|0|75732374|3|14|2|2
1380|939|nba|MEM|2000|6|18.5|5.4|4.3|0.8|0.3|0|2007|83.9|80|1|89887256|6|16|1|2
1381|748|nba|MEM|2000|14|14.4|5.4|2.8|1.6|1|0|2002|82.4|80|1|57765676|7|9|5|4
1382|494|nba|MEM|2000|6|18.5|3.8|3.2|1.1|0.2|0|2009|81.7|77|1|77774154|5|9|2|4
1383|550|nba|MEM|2000|14|13.7|4.9|1.5|1.7|0.5|0|2004|79.5|80|1|46543656|10|12|5|2
1384|940|nba|MEM|2000|24|12|9.4|1|0.7|0.5|0|2002|78.9|83|0|10005710|11|0|1|2
1385|941|nba|MEM|2000|1|12|2.4|5.3|1.4|0.2|1|2010|78.4|73|1|86814245|9|8|3|2
1386|942|nba|MEM|2000|24|11.8|6.3|0.7|0.8|1.7|0|2002|78.4|81|0|11004611|13|0|3|2
1387|943|nba|MEM|2000|28|12.7|5.1|0.9|0.5|0.4|0|2007|74|81|0|10022200|14|0|0|3
1388|944|nba|MEM|2000|3|7.7|2.1|4.5|1|0.2|0|2005|71.8|73|0|32320010|11|9|3|3
1389|857|nba|MEM|2010|24|20.1|12.2|2.2|0.8|0.3|1|2011|87.3|81|0|52248855|11|1|1|2
1390|936|nba|MEM|2010|12|19.8|6.2|2.8|1.7|1.1|0|2011|86.4|80|1|67787785|6|5|5|2
1391|937|nba|MEM|2010|16|17.4|7.8|3.8|0.9|1.6|1|2015|86.2|83|0|44469755|6|0|6|2
1392|941|nba|MEM|2010|1|20.5|3.5|6.3|1.3|0.3|1|2017|85.2|73|1|99956278|5|13|4|2
1393|945|nba|MEM|2010|7|19.4|5.1|5.2|1.1|0.3|0|2018|84.2|78|1|89887277|11|11|3|1
1394|946|nba|MEM|2010|1|17.8|3.9|7.3|0.9|0.3|1|2020|83|74|0|65641057|11|6|2|2
1395|947|nba|MEM|2010|16|14.9|11.3|1.9|0.4|1.1|0|2020|82.1|83|0|22129912|12|4|3|2
1396|948|nba|MEM|2010|24|17.4|4.6|1.4|0.7|1.6|1|2020|79.6|82|1|58427618|6|16|6|2
1397|494|nba|MEM|2010|6|12.6|3.2|2.6|1.1|0.3|0|2012|76|77|1|56532134|5|12|4|3
1398|772|nba|MEM|2010|14|16.2|3.3|2.1|0.9|0.4|0|2020|75.8|79|1|57553134|4|12|2|2
1399|949|nba|MEM|2010|28|10.3|8.4|1.4|0.6|0.5|0|2018|75.2|81|0|11023610|12|8|1|2
1400|229|nba|MEM|2010|7|9.8|4|1.4|1.8|0.6|0|2012|74.8|76|0|11110541|15|1|9|2
1401|950|nba|MEM|2010|6|11|2.8|1.7|0.9|0.4|0|2014|71.3|77|0|11110010|5|10|4|3
1402|613|nba|MEM|2010|12|8.8|4.2|2.3|0.7|0.3|0|2013|71|81|0|00120100|6|3|6|2
1403|136|nba|MEM|2010|14|8|3.1|1.8|0.8|0.5|1|2017|67.7|78|1|36310115|5|20|4|2
1404|951|nba|MEM|2010|6|6.4|2.2|1|0.6|0.1|0|2013|61|79|1|25100002|7|16|3|1
1405|946|nba|MEM|2020|1|27.4|5.7|6.7|1.2|0.4|1|2022|89|74|1|98965389|9|7|3|1
1406|952|nba|MEM|2020|6|23.7|4.4|5.5|1|0.5|0|2024|85|78|1|99998279|6|15|3|2
1407|948|nba|MEM|2020|24|22.5|5.5|2.3|1.2|1.6|1|2024|84.9|82|0|85369766|6|10|6|1
1408|953|nba|MEM|2020|8|16.6|9.2|5.3|0.8|0.8|0|2027|84.5|82|0|65568857|7|14|3|2
1409|947|nba|MEM|2020|16|17.1|12.5|1.8|0.6|0.9|0|2021|84.2|83|0|32139923|13|2|2|2
1410|954|nba|MEM|2020|7|23.3|3.4|5.1|1|0.2|0|2027|83.5|77|1|99897168|1|13|2|0
1411|955|nba|MEM|2020|6|15.7|8.2|3.3|1.5|0.5|0|2027|82.4|77|1|88865688|4|15|5|2
1412|956|nba|MEM|2020|16|8.6|11.5|2.3|0.9|1.1|0|2023|79.4|83|0|01216921|19|0|4|0
1413|772|nba|MEM|2020|14|18.4|3.2|2.8|1.1|0.3|0|2022|78.7|79|0|24372153|5|9|6|2
1414|957|nba|MEM|2020|28|12.4|5.7|3.6|1.2|0.8|0|2021|78.5|80|1|46754555|4|13|5|2
1415|958|nba|MEM|2020|28|14|6.7|2.9|0.9|0.7|0|2026|78.4|84|1|46667535|5|14|3|2
1416|959|nba|MEM|2020|28|10.3|5.6|1.6|1|0.9|0|2021|73.9|80|0|11122521|11|5|4|1
1417|960|nba|MEM|2020|1|10.3|2.5|5.2|1|0.1|0|2023|72.8|72|1|86704024|2|15|3|3
1418|961|nba|MEM|2020|14|12.5|3.2|1.6|0.9|0.1|0|2026|70|79|1|46421014|4|17|1|3
1419|876|nba|MEM|2020|7|11|2.9|3.5|0.5|0.1|0|2024|69.7|77|1|77633014|1|23|1|1
1420|962|nba|MEM|2020|28|6|4.6|1.7|1.2|1|0|2024|69.2|80|0|11120521|9|9|5|2
1421|963|nba|MIA|1980|16|16.6|10.4|1.1|1.1|1.7|0|1990|84.8|83|0|42129942|14|0|3|2
1422|214|nba|MIA|1980|1|14.3|2.5|7.6|1.8|0.1|0|1990|81.7|72|0|63631374|11|1|4|3
1423|964|nba|MIA|1980|7|13.8|3.3|4.4|1.8|0.3|0|1989|78.7|75|0|33550463|7|1|4|2
1424|46|nba|MIA|1980|28|11.9|6.7|1.8|1.5|0.6|0|1989|77.5|80|0|22233650|15|0|4|3
1425|965|nba|MIA|1980|4|10.8|7.2|2.2|0.7|1.3|0|1989|77.2|79|0|01121621|12|0|4|3
1426|966|nba|MIA|1980|1|12.5|2.7|5.4|1.3|0.2|0|1989|76.8|74|1|87825147|5|3|3|3
1427|270|nba|MIA|1980|12|13.6|4.6|1.8|0.9|0.4|1|1990|75.1|80|0|01131121|5|2|1|2
1428|967|nba|MIA|1980|1|7.6|2.3|4.2|1.4|0.1|0|1989|69.9|74|0|31400130|7|1|4|1
1429|968|nba|MIA|1980|4|8|5.2|2.1|0.7|0.5|0|1989|69.9|78|0|00110210|12|0|2|1
1430|969|nba|MIA|1980|24|9.5|5|1.1|0.7|0.4|0|1990|69.8|82|0|00001200|10|0|2|2
1431|467|nba|MIA|1980|24|8.8|5.3|0.9|0.5|0.3|0|1989|67.6|81|0|00001200|8|0|1|0
1432|970|nba|MIA|1980|3|10.4|1.3|2|0.4|0|0|1989|64.3|74|1|56301003|4|4|0|1
1433|971|nba|MIA|1980|24|5.1|3.1|0.8|0.4|0.6|0|1989|60|82|0|00000100|8|2|3|2
1434|266|nba|MIA|1990|24|20.1|11|1.6|0.7|3.9|1|1999|91.1|82|0|63139934|9|0|9|2
1435|664|nba|MIA|1990|1|20.3|3.4|8.6|1.9|0.1|1|1997|88.6|72|1|99967388|5|14|5|2
1436|214|nba|MIA|1990|1|18.5|2.9|8.5|1.7|0.1|0|1991|85.3|72|0|74751387|12|0|3|1
1437|963|nba|MIA|1990|16|17.1|11.8|1.4|0.5|1.2|0|1993|84.6|83|0|32129913|17|0|2|2
1438|270|nba|MIA|1990|12|22.3|4.6|2.3|1.4|0.2|1|1995|84.1|80|1|78787477|7|10|3|4
1439|32|nba|MIA|1990|24|17.1|10.7|1.3|0.9|0.5|1|1995|83.9|84|0|41138833|10|0|1|2
1440|44|nba|MIA|1990|6|17.3|4.5|5.1|1.1|0.4|1|1994|82.8|80|1|88887266|7|8|3|2
1441|46|nba|MIA|1990|28|14.8|8.4|2.7|1.7|0.5|0|1992|82.7|80|1|57767787|12|3|4|3
1442|277|nba|MIA|1990|12|17.5|5|3.9|1|0.2|1|2000|82.5|80|1|57786255|4|8|2|1
1443|672|nba|MIA|1990|12|14.8|7.2|3.4|0.8|0.6|0|1996|82|81|0|12364533|9|0|3|2
1444|972|nba|MIA|1990|1|12.8|3.9|5.7|1.2|0.2|0|1996|80.2|72|1|86824144|6|10|4|3
1445|135|nba|MIA|1990|24|9.6|8.6|1.4|0.9|1.3|0|1998|79|83|0|11105811|8|0|6|4
1446|973|nba|MIA|1990|6|10.8|4.5|3.2|1.5|0.4|1|1997|77.6|78|1|67743468|7|19|6|2
1447|552|nba|MIA|1990|6|12.6|3.6|2.2|0.7|0.2|0|1998|74.5|76|1|56421013|4|14|2|1
1448|599|nba|MIA|1990|24|8.3|6.1|1.6|0.6|1.4|0|1993|73.6|83|0|00003601|12|0|4|2
1449|974|nba|MIA|1990|4|6.1|4.3|1.6|0.6|0.8|0|1996|67.8|79|1|25311306|4|20|5|1
1450|370|nba|MIA|2000|3|30.2|5|7.5|2.2|1.3|1|2009|93.5|76|0|75793799|9|5|8|2
1451|899|nba|MIA|2000|16|22.9|10.4|2.7|0.5|2.3|1|2005|90.2|85|0|64369938|16|0|6|1
1452|850|nba|MIA|2000|28|17.1|9.7|4.1|1.1|0.9|0|2004|87.5|82|0|65588876|11|6|4|3
1453|268|nba|MIA|2000|6|18.5|4.8|3.7|1.4|0.7|1|2003|84.9|78|1|89886586|5|11|5|2
1454|267|nba|MIA|2000|28|16.1|9.6|3.1|1|0.3|1|2001|84.7|80|0|42366764|9|0|4|3
1455|266|nba|MIA|2000|24|15.7|8.4|1.2|0.4|2.5|1|2002|84.5|82|0|31018812|10|0|6|0
1456|906|nba|MIA|2000|14|15.4|5.1|2.7|1.8|0.4|1|2003|82.2|79|0|23462683|10|3|5|2
1457|975|nba|MIA|2000|28|15.2|8.8|1.2|0.7|0.9|0|2001|82.1|81|0|31036722|10|0|3|3
1458|664|nba|MIA|2000|1|14.9|2.6|6.3|1.2|0.1|1|2001|81.9|72|1|98936147|2|16|3|2
1459|495|nba|MIA|2000|12|12|8.7|1.8|1.4|1.1|1|2009|81.8|79|0|02233761|11|2|4|2
1460|976|nba|MIA|2000|28|14.8|6.4|1.3|1|0.6|0|2010|79.4|81|0|32144431|8|3|3|3
1461|977|nba|MIA|2000|28|12|9|1.4|0.8|0.4|0|2008|78.6|80|0|10123620|8|0|2|2
1462|978|nba|MIA|2000|3|10|2.8|4.9|2|0.1|0|2009|77.9|74|1|76843357|7|15|5|3
1463|938|nba|MIA|2000|1|12.3|2.4|4.9|0.9|0.1|0|2006|77.3|73|1|86714024|7|15|2|1
1464|54|nba|MIA|2000|28|12.2|5.1|2|0.6|0.4|1|2006|75.8|81|1|36433214|9|14|1|4
1465|687|nba|MIA|2000|12|7.9|5|1.4|0.7|0.9|0|2008|71.2|81|0|00011401|7|1|3|0
1466|426|nba|MIA|2010|13|26.8|8|7.3|1.7|0.9|1|2013|92.7|81|1|89999899|10|6|9|3
1467|370|nba|MIA|2010|3|25.5|6.4|4.6|1.5|1.1|1|2011|90.2|76|0|65692699|10|4|6|2
1468|979|nba|MIA|2010|16|17|14.1|0.7|0.7|2.1|0|2017|87.1|84|0|42029922|12|0|6|2
1469|366|nba|MIA|2010|14|19.9|6.7|6|1.8|0.6|1|2020|86.8|78|0|45795798|9|5|6|2
1470|980|nba|MIA|2010|24|15.9|10.2|5.1|1.1|1.3|1|2020|86.2|81|0|44558876|13|0|8|3
1471|981|nba|MIA|2010|24|21.1|7|2.2|0.9|0.6|1|2015|84.9|83|1|47559545|4|7|1|2
1472|982|nba|MIA|2010|3|20.3|3.8|5.8|1.2|0.2|1|2017|84.6|76|1|98886278|7|8|3|2
1473|983|nba|MIA|2010|7|16.6|3.6|4.1|1.1|0.5|0|2019|79.5|77|1|88865255|5|14|4|2
1474|984|nba|MIA|2010|12|12.8|4.9|3.6|1|1.1|0|2017|79.4|79|1|46654545|10|11|5|1
1475|442|nba|MIA|2010|7|15.8|3.3|4.3|0.9|0.4|0|2017|79.4|75|1|77754134|9|10|3|0
1476|985|nba|MIA|2010|3|13.7|4|3.2|1.2|0.6|0|2017|78.1|75|1|76643244|7|10|5|1
1477|986|nba|MIA|2010|12|12.6|5.4|4.3|1.1|0.3|0|2019|77.8|78|1|46753254|7|11|4|0
1478|978|nba|MIA|2010|3|9.8|2.9|4.9|1.6|0.2|0|2014|76.5|74|1|76833356|10|13|4|2
1479|977|nba|MIA|2010|28|6|7.3|0.7|0.5|0.4|0|2012|68.7|80|0|00001500|9|0|2|0
1480|987|nba|MIA|2010|1|6.3|2.3|3.5|0.9|0.2|0|2015|67.6|74|0|21200010|6|10|2|3
1481|988|nba|MIA|2020|28|28.5|13.1|5.2|0.9|1.2|1|2027|91.8|83|0|85699979|13|3|6|2
1482|366|nba|MIA|2020|14|21.5|6.9|7.1|2.1|0.3|1|2021|88.3|78|0|45796799|9|4|8|2
1483|980|nba|MIA|2020|24|18.7|9|5.4|1.2|1|1|2021|86.7|81|0|65679888|10|0|8|2
1484|989|nba|MIA|2020|7|23.9|5.2|5.5|0.9|0.2|1|2025|85|77|1|99998279|3|16|2|1
1485|990|nba|MIA|2020|3|16.7|2.4|8.7|1.3|0.5|0|2027|83|72|1|99976267|7|14|2|3
1486|753|nba|MIA|2020|3|13.4|4.5|7.5|1.1|0.3|1|2022|81.2|72|1|98955156|3|20|4|2
1487|872|nba|MIA|2020|7|21.7|3.5|2.5|1.1|0.2|1|2026|80|75|1|89764156|5|15|3|2
1488|288|nba|MIA|2020|3|16.4|4.2|4.6|1|0.3|0|2024|79.2|73|1|88854145|4|13|2|2
1489|693|nba|MIA|2020|14|15.4|4.8|2.7|1.1|1|1|2026|78.7|78|1|68654557|6|13|4|2
1490|991|nba|MIA|2020|14|15.4|5|4.7|0.7|0.3|0|2026|78.4|78|0|23463144|7|6|3|3
1491|992|nba|MIA|2020|16|11.1|9|0.7|0.8|1.1|0|2026|76.7|84|1|25207816|12|11|3|2
1492|993|nba|MIA|2020|14|13.1|3.5|1.8|0.6|0.3|0|2021|71.5|79|1|68432017|2|23|2|3
1493|994|nba|MIA|2020|24|10.7|3.9|2.8|0.8|0.3|0|2025|71.3|82|1|26512114|5|18|3|0
1494|995|nba|MIA|2020|14|10|4.4|2.2|0.7|0.5|0|2024|70.6|77|1|36411114|6|13|3|2
1495|454|nba|MIA|2020|14|11.5|3.2|2.1|0.5|0.2|0|2023|69|77|1|46421005|3|23|1|2
1496|996|nba|MIA|2020|3|8.7|1.9|3.1|0.9|0.2|0|2022|67.6|74|1|66512014|3|20|3|2
1497|889|nba|MIL|1960|16|28.8|14.5|4.1|1.1|2.2|1|1970|92|86|0|85599989|11|0|8|4
1498|316|nba|MIL|1960|3|21.8|3.2|5.5|1.5|0.2|1|1970|83.2|73|1|98985278|10|6|4|3
1499|711|nba|MIL|1960|6|19.6|4.3|3.9|1.3|0.2|1|1969|81.2|77|1|88885376|8|6|3|4
1500|650|nba|MIL|1960|12|15.9|8.9|1.6|0.8|0.7|0|1969|79|80|1|47446736|11|6|2|3
1501|997|nba|MIL|1960|24|13.1|8.6|1.9|0.8|1.4|1|1969|78.7|80|0|22116721|13|0|3|3
1502|998|nba|MIL|1960|6|13.2|7.7|3.6|1|0.6|1|1970|78.5|78|0|22452553|12|0|4|2
1503|308|nba|MIL|1960|3|10.3|2.8|6.9|1.6|0.2|1|1969|77.5|72|0|43540252|7|0|4|3
1504|999|nba|MIL|1960|24|14.6|8|1.2|0.7|0.6|1|1969|76.3|80|0|21006621|12|0|2|3
1505|1000|nba|MIL|1960|12|9.8|8.7|1.9|0.8|0.7|0|1970|74.2|77|0|01111620|13|0|3|4
1506|710|nba|MIL|1960|4|12.1|5.3|0.9|0.7|0.5|0|1969|70.9|78|1|36312215|15|6|2|1
1507|717|nba|MIL|1960|24|7.4|7.5|0.8|0.7|0.6|0|1970|68.3|81|0|00002600|14|0|3|1
1508|1001|nba|MIL|1960|6|7.6|2.4|2.9|1.2|0.2|0|1970|66.7|76|0|11220120|9|0|4|2
1509|1002|nba|MIL|1960|16|4.6|5.7|0.8|0.7|1|0|1969|64.3|82|0|00002501|13|0|3|2
1510|1003|nba|MIL|1960|2|4.1|2|1.1|1|0.2|0|1969|57.3|75|0|00000000|13|0|3|1
1511|889|nba|MIL|1970|16|34.8|16.6|4.6|1.1|2.5|1|1972|94.8|86|0|85699989|11|0|6|3
1512|844|nba|MIL|1970|6|25.6|7.6|3|1.5|1.2|1|1979|88.2|79|0|35494798|11|0|4|2
1513|828|nba|MIL|1970|16|15.6|11.4|1.2|1|3.1|0|1976|86.6|84|0|42129932|14|0|6|2
1514|1004|nba|MIL|1970|3|19.4|5.7|8.2|1.8|0.2|1|1971|86.4|77|1|99997699|11|6|5|2
1515|998|nba|MIL|1970|6|21.5|7.4|2.8|1.5|0.5|1|1976|85.6|78|1|88886697|10|6|4|2
1516|891|nba|MIL|1970|1|17.6|4|5.2|1.9|0.3|0|1974|83.2|74|0|64640486|9|0|5|2
1517|517|nba|MIL|1970|1|14.9|3.8|5.4|2.2|0.5|1|1975|83|75|1|98945588|10|6|6|2
1518|1005|nba|MIL|1970|6|19.9|3.1|4.9|1.6|0.3|1|1978|82.9|76|1|88885387|6|6|3|3
1519|830|nba|MIL|1970|16|13|12|1.5|0.8|0.7|0|1977|81|83|0|11118921|14|0|2|2
1520|1006|nba|MIL|1970|24|14.7|6.7|3|1.1|0.6|0|1978|79.8|80|0|33335453|10|0|2|2
1521|1007|nba|MIL|1970|6|17.6|3.7|2.9|1.2|0.2|0|1980|78.7|77|1|77763255|8|3|3|4
1522|595|nba|MIL|1970|16|12.3|7.1|2.5|1.1|1|0|1979|78.6|83|0|22227631|10|0|4|2
1523|1008|nba|MIL|1970|24|9|8.7|2.3|1.3|1.2|0|1974|78.1|79|0|12203751|8|0|5|2
1524|206|nba|MIL|1970|3|10.7|3.6|5.7|2|0.1|0|1980|77.8|75|0|42551472|8|0|8|3
1525|711|nba|MIL|1970|6|15.8|2.7|3.7|1.3|0.2|1|1971|76.9|77|1|77763256|5|6|3|3
1526|1009|nba|MIL|1970|12|7.1|4.8|1.5|0.4|0.3|0|1979|65.2|81|0|00010100|6|0|1|2
1527|836|nba|MIL|1980|24|23.6|9.1|2.9|1.5|0.8|1|1985|87.6|81|0|75479898|8|0|4|3
1528|844|nba|MIL|1980|6|21.4|7|4.5|1.3|0.7|1|1983|86.1|79|0|45594598|9|0|4|2
1529|1010|nba|MIL|1980|3|21.7|5.4|5.2|1.6|0.5|1|1985|85.8|76|1|99996598|13|3|9|2
1530|1011|nba|MIL|1980|6|14.3|5|7.8|2.1|0.9|0|1986|85.1|77|1|89976798|11|3|9|2
1531|1012|nba|MIL|1980|2|14.2|6.9|5.5|2.6|0.2|1|1990|84.6|76|0|43671794|10|0|8|4
1532|1013|nba|MIL|1980|24|16.5|8.6|3.4|1.1|1|1|1988|84|83|0|44458864|8|0|4|3
1533|654|nba|MIL|1980|3|17.5|2.9|6.7|1.7|0.1|0|1987|82.5|75|1|98985387|7|6|4|3
1534|1014|nba|MIL|1980|3|15.3|3.3|5.8|1.9|0.1|0|1990|81.5|75|0|54671484|9|2|5|2
1535|1015|nba|MIL|1980|3|23|2.8|2.3|0.8|0.1|1|1990|80.7|76|1|77563035|12|4|1|1
1536|586|nba|MIL|1980|16|14.3|6.2|2.7|1.1|1.2|1|1981|80.5|83|0|33337742|10|0|5|1
1537|1007|nba|MIL|1980|6|16.8|3.8|3|1.1|0.4|0|1981|78.8|77|1|77764255|9|3|3|1
1538|1016|nba|MIL|1980|24|9.9|8|1.6|0.6|2.1|0|1985|78.2|84|0|11105801|13|0|5|4
1539|1017|nba|MIL|1980|16|12|6.8|1.3|0.6|1.3|0|1988|76.7|87|0|11017601|10|0|3|3
1540|1018|nba|MIL|1980|3|10.6|2.3|4.3|1.2|0|0|1985|72|74|1|76733136|7|6|4|2
1541|1019|nba|MIL|1980|24|4.2|6.1|1.3|0.4|2.4|0|1981|71|81|0|00002602|9|0|6|2
1542|1020|nba|MIL|1980|24|6.2|5.2|1.3|0.4|0.4|0|1985|64.9|84|0|00002300|8|0|3|2
1543|1021|nba|MIL|1990|24|21|10.3|2.7|1|1.4|1|1997|89|83|0|74369967|13|1|3|4
1544|127|nba|MIL|1990|3|18.6|3.7|9|1.3|0.1|1|2000|87.2|75|0|64682278|4|2|2|0
1545|417|nba|MIL|1990|1|16.8|3.5|7.7|2.2|0.3|1|1998|87|71|0|75741486|5|4|5|1
1546|56|nba|MIL|1990|12|23.4|5.5|2.8|1.2|0.6|1|1998|87|79|0|24486477|3|1|2|3
1547|223|nba|MIL|1990|6|22.1|4.4|3.8|1.3|0.2|1|2000|85.5|77|1|88885387|5|9|2|4
1548|1012|nba|MIL|1990|2|13.6|5.7|5.5|3|0.2|1|1991|84.2|76|0|44661684|9|2|9|3
1549|930|nba|MIL|1990|3|15.3|3.2|6.7|2.4|0.1|0|1994|83.8|73|1|98965478|7|5|5|3
1550|1022|nba|MIL|1990|24|16.9|6.1|3|1.2|0.7|0|1993|82.1|81|0|53347564|12|1|3|2
1551|1014|nba|MIL|1990|3|15.2|2.8|6.7|1.6|0.1|0|1991|81.4|75|0|54671274|7|5|4|2
1552|30|nba|MIL|1990|24|15.6|9.1|1.1|0.9|0.8|1|1992|81.2|82|0|31128832|14|0|1|2
1553|928|nba|MIL|1990|6|16.9|4.7|2.6|1.6|0.5|0|1993|81|76|0|24351573|13|3|4|4
1554|1023|nba|MIL|1990|7|16|3.9|1.6|1.3|0.8|0|1995|79.2|78|1|67542456|7|13|3|3
1555|539|nba|MIL|1990|16|8|8.5|0.7|1|2|0|1998|78.4|83|0|00005812|14|0|5|4
1556|275|nba|MIL|1990|6|10.8|2.4|1.9|1.1|0.2|0|1996|71.1|79|0|11120120|9|8|3|4
1557|1024|nba|MIL|1990|28|10.8|3.4|1.6|0.8|0.4|0|1991|70.4|82|1|36332105|10|3|2|4
1558|1025|nba|MIL|1990|24|9.1|3.5|1.6|0.6|0.9|0|1993|69.7|83|1|26302307|6|12|2|2
1559|56|nba|MIL|2000|12|22|6.9|3.3|1.1|0.8|1|2001|87.6|79|0|25487587|4|4|2|2
1560|223|nba|MIL|2000|6|22|5.2|4.6|1.5|0.2|1|2001|87.3|77|1|99997498|6|11|3|3
1561|1026|nba|MIL|2000|6|25.4|4.3|2.9|1.2|0.1|1|2006|86.7|78|1|88785277|7|9|2|1
1562|127|nba|MIL|2000|3|19.7|4.2|6.7|1.2|0.2|1|2002|86.6|75|1|87885278|2|5|2|2
1563|688|nba|MIL|2000|24|15.9|10.2|1.8|0.6|2.5|0|2010|86.3|84|0|42138913|12|0|6|2
1564|431|nba|MIL|2000|3|17.3|4.8|6.1|1.3|0.1|1|2007|85|73|1|87874276|6|7|2|2
1565|621|nba|MIL|2000|1|15.5|3.4|5.7|1.3|0.2|0|2010|82.3|73|1|97835256|6|10|4|3
1566|1027|nba|MIL|2000|1|12.2|4.3|6.6|1.4|0.1|0|2006|82.3|72|0|53621263|10|4|3|0
1567|1028|nba|MIL|2000|6|19.9|3.2|3.3|1.1|0.1|0|2010|82.1|78|1|77774165|7|10|4|3
1568|138|nba|MIL|2000|12|19.6|4.6|2.4|0.8|0.2|0|2009|81.7|79|1|56565144|7|7|2|4
1569|1029|nba|MIL|2000|14|17.2|3.9|2.7|0.7|0.3|0|2005|79.9|77|0|12251023|11|0|1|2
1570|267|nba|MIL|2000|28|9.6|7.9|4.2|0.7|0.3|1|2002|78.9|80|0|01342532|10|0|2|2
1571|1030|nba|MIL|2000|28|14.1|4.9|2.1|1|0.4|0|2004|78.8|82|1|36554233|7|7|2|2
1572|671|nba|MIL|2000|24|10.9|8.5|1|0.6|1.2|0|2004|78.8|82|0|10005701|9|0|2|2
1573|340|nba|MIL|2000|12|11.6|4.2|3.7|1.3|0.5|0|2003|78.6|82|1|46764446|8|15|3|1
1574|1031|nba|MIL|2000|7|13.5|2.9|3|1.2|0|0|2007|76.3|75|1|66642135|7|12|2|2
1575|988|nba|MIL|2010|28|29.5|13.6|5.6|1|1|1|2020|92.5|83|0|95699989|13|7|9|3
1576|492|nba|MIL|2010|3|19.2|3.9|6|2.1|0.4|0|2013|86.9|75|0|65782597|8|7|5|3
1577|688|nba|MIL|2010|24|12.8|11.1|2|0.7|2.6|0|2011|85.7|84|0|22128912|11|0|6|0
1578|621|nba|MIL|2010|1|19.1|3.4|5.5|1.6|0.3|0|2012|85.6|73|1|99945377|7|11|4|2
1579|625|nba|MIL|2010|3|17.8|4.3|5.4|1.6|0.2|0|2015|84.5|74|1|98975487|7|12|3|2
1580|870|nba|MIL|2010|3|17.8|3.9|5.1|2|0.6|0|2018|84.4|73|1|98974587|8|12|6|2
1581|1032|nba|MIL|2010|14|20.1|5.2|4|1.5|0.3|1|2018|84.3|79|1|78887587|4|10|3|2
1582|1033|nba|MIL|2010|12|20.1|6.2|2.8|1|0.4|0|2017|83.3|79|1|56677365|11|7|1|0
1583|620|nba|MIL|2010|24|15.3|8.8|2.3|0.9|0.8|0|2016|82.4|83|0|32238733|15|0|2|2
1584|1034|nba|MIL|2010|24|9.8|9.5|1.2|0.7|2.8|0|2013|82.1|83|0|10006912|17|0|6|0
1585|1035|nba|MIL|2010|24|13|8.8|1.2|0.7|0.7|0|2012|79.9|81|0|21105710|11|6|1|2
1586|1036|nba|MIL|2010|24|11.1|7.1|1.6|0.6|1.7|0|2014|78.6|81|0|11104611|12|0|3|2
1587|141|nba|MIL|2010|16|12|4.6|1.5|0.7|2.4|1|2020|77.4|85|0|23116702|6|16|8|3
1588|811|nba|MIL|2010|3|15.6|4.5|3.2|0.7|0.2|0|2019|76.8|76|1|76643023|14|10|3|1
1589|1037|nba|MIL|2010|12|7.7|5.3|0.7|0.9|0.5|0|2012|69.8|80|0|00010210|17|0|3|2
1590|1038|nba|MIL|2010|6|8.5|3.1|1.2|0.7|0.2|0|2017|65.7|78|1|35200003|4|21|2|3
1591|988|nba|MIL|2020|28|29.9|11.6|5.8|1.1|1.4|1|2022|92.6|83|0|95799989|11|6|9|2
1592|1039|nba|MIL|2020|3|24.9|4.7|7.1|1.2|0.2|1|2025|86.8|74|1|99997289|4|17|3|1
1593|766|nba|MIL|2020|7|17.4|5.2|7.4|2.2|0.5|0|2026|85.5|77|0|55793797|7|9|6|1
1594|248|nba|MIL|2020|7|19.3|5.1|7.4|1.2|0.4|1|2023|85|76|1|99987388|5|13|9|2
1595|1032|nba|MIL|2020|14|20.1|5.4|5.4|1.2|0.3|1|2022|84.3|79|1|89997388|2|14|3|1
1596|989|nba|MIL|2020|7|22|4.3|4.6|1.1|0.2|1|2027|83.2|77|1|99987278|5|14|1|2
1597|1040|nba|MIL|2020|1|17.3|4.6|5.6|1.5|0.4|0|2026|82.2|75|1|99946488|5|14|3|2
1598|141|nba|MIL|2020|16|15.9|6.7|1.3|0.5|2.5|1|2023|81.5|85|1|36329707|8|13|9|2
1599|1041|nba|MIL|2020|24|14.6|9.1|1.2|0.7|0.7|0|2022|79.3|81|1|36317726|6|12|1|2
1600|810|nba|MIL|2020|16|7.9|6.4|2.5|0.5|2.3|0|2027|76.1|83|0|12214702|4|20|5|2
1601|914|nba|MIL|2020|28|14.5|5.6|2.2|0.5|0.4|0|2025|75.4|80|0|32243312|6|12|0|2
1602|1042|nba|MIL|2020|7|10.4|3.3|2.3|0.9|0.2|0|2023|69.6|75|1|56511015|5|21|4|2
1603|1043|nba|MIL|2020|7|9.9|4.2|1.3|0.9|0.2|0|2022|69|77|1|46311015|4|23|3|2
1604|1044|nba|MIL|2020|7|11.1|2.3|1.2|1|0.1|0|2025|67.2|77|1|56311016|2|21|3|2
1605|74|nba|MIL|2020|14|8.2|3.6|1.9|1|0.2|0|2025|67.1|78|1|46410125|4|21|3|1
1606|1045|nba|MIL|2020|7|10.4|2.7|1.9|0.5|0.1|0|2026|66.1|76|1|67411005|0|23|0|3
1607|1046|nba|MIN|1980|6|23.2|5.5|2.6|1.4|0.4|0|1990|84.8|79|0|34383586|10|1|2|2
1608|50|nba|MIN|1980|6|14.7|7.4|2.6|2.1|0.5|0|1990|82.4|78|0|23451783|10|0|6|3
1609|794|nba|MIN|1980|1|11.4|2.6|6.8|1.6|0.3|0|1990|78.8|73|0|53621352|6|2|4|3
1610|1047|nba|MIN|1980|14|12.7|5.8|1.1|0.8|0.7|0|1990|75.2|78|0|00020320|14|0|2|4
1611|1017|nba|MIN|1980|16|10.2|5.7|1.6|0.6|1.5|0|1990|75.1|87|0|00015601|6|0|3|3
1612|1048|nba|MIN|1980|24|8.3|6.9|1.3|0.9|0.7|0|1990|72.7|81|0|00102510|9|2|3|2
1613|1049|nba|MIN|1980|3|2.3|2|4.2|0.9|0.1|0|1990|61.3|72|0|20310010|6|1|4|2
1614|1050|nba|MIN|1980|4|6.8|1.6|1.6|0.7|0.1|0|1990|61|80|0|00010000|7|4|3|2
1615|1051|nba|MIN|1980|4|5.9|2.1|0.7|0.5|0.1|0|1990|57.7|80|0|00000000|14|0|2|2
1616|219|nba|MIN|1990|24|22.9|11.8|5|1.5|1.6|1|2000|92.1|83|0|85689999|5|1|9|4
1617|1052|nba|MIN|1990|28|20.6|8.7|4.1|1.6|1.1|1|1997|89.3|82|0|85698898|8|2|4|2
1618|417|nba|MIN|1990|1|14.2|3.9|9.8|1.9|0.3|1|1999|87.8|71|0|64731474|4|3|5|2
1619|43|nba|MIN|1990|24|16.8|8.6|4.4|1.2|1.2|1|1994|86.2|83|0|54568876|10|0|4|3
1620|122|nba|MIN|1990|3|17.7|2.8|8.6|1.3|0.1|1|1998|86.2|74|0|65682177|11|8|1|3
1621|50|nba|MIN|1990|6|18|7.2|4.2|2|0.6|0|1991|85.7|78|0|34583796|10|0|5|4
1622|794|nba|MIN|1990|1|17.1|3.5|9|1.6|0.2|0|1991|85.3|73|0|75751377|6|3|3|3
1623|791|nba|MIN|1990|1|15.1|3.6|8.7|2.2|0.3|0|1993|85.2|74|1|98946588|9|4|6|0
1624|1046|nba|MIN|1990|6|21.8|4.5|2.8|1.6|0.6|0|1991|84.3|79|1|88786586|9|3|3|2
1625|671|nba|MIN|1990|24|13.7|8.2|1.6|0.7|1.5|0|1999|82.7|82|0|21117711|8|0|3|2
1626|45|nba|MIN|1990|6|20.4|3.3|3.3|0.9|0.3|0|1995|82|77|1|77774045|7|10|0|2
1627|784|nba|MIN|1990|12|16.8|5.6|4.4|0.9|0.4|0|1993|81.8|80|1|68877355|5|8|0|3
1628|1053|nba|MIN|1990|6|19.3|3.1|2.9|1.1|0.3|0|1993|80.2|78|1|77774154|10|3|1|2
1629|1047|nba|MIN|1990|14|14.6|6.3|1.6|0.8|0.7|0|1991|78.1|78|0|01131421|12|0|2|4
1630|1054|nba|MIN|1990|3|9.4|2.6|5.5|1.1|0.2|1|1996|75.4|75|0|33441131|7|12|2|4
1631|1055|nba|MIN|1990|16|7.1|7.9|0.3|0.6|1.5|0|1991|72.8|84|0|00005701|18|0|3|2
1632|219|nba|MIN|2000|24|24.2|13.9|5|1.5|2.2|1|2004|94|83|0|85699999|6|0|9|4
1633|222|nba|MIN|2000|24|23.1|11|1.6|0.8|1.7|0|2009|89.4|82|0|73149945|10|0|3|2
1634|127|nba|MIN|2000|3|19.8|3.3|7.3|1.3|0.2|1|2004|87.2|75|0|65682278|2|4|4|2
1635|417|nba|MIN|2000|1|16|3.8|7.5|2.1|0.3|1|2001|86.5|71|0|65741485|5|2|5|1
1636|221|nba|MIN|2000|6|19.1|4.6|4.8|1.2|0.2|0|2006|85.1|78|0|44583287|7|6|2|3
1637|224|nba|MIN|2000|14|20.1|4.8|2.8|0.5|0.4|1|2006|83|79|1|56575135|6|8|1|2
1638|437|nba|MIN|2000|24|14|11|2.3|0.7|0.4|1|2010|82.8|82|0|22227822|12|5|1|2
1639|670|nba|MIN|2000|6|16.8|3.8|3.5|1.1|0.3|1|2004|81.8|77|1|66763154|4|7|3|4
1640|563|nba|MIN|2000|7|16.3|3.1|4.3|1|0.4|0|2009|81|76|1|77764144|7|10|2|2
1641|1056|nba|MIN|2000|3|14.2|2.3|5.7|0.8|0.1|0|2003|79.6|73|1|76743023|5|9|1|0
1642|1057|nba|MIN|2000|16|11.2|6.5|1.5|0.5|1.5|0|2003|78|84|0|10016601|10|0|3|3
1643|1058|nba|MIN|2000|6|13|3.4|2.4|1.4|0.4|0|2010|76.8|81|1|56553445|9|8|4|1
1644|1059|nba|MIN|2000|12|12.6|5.8|1.8|0.8|0.1|0|2008|75.7|79|0|01131220|7|6|1|3
1645|1060|nba|MIN|2000|7|14.9|2.7|2.2|0.9|0.2|0|2008|75.7|76|1|66532024|5|12|1|2
1646|1061|nba|MIN|2000|7|8.3|3|4.1|1.3|0.4|0|2008|73.9|79|0|22441241|8|8|4|2
1647|903|nba|MIN|2000|2|10.5|2.6|2.6|1.2|0.2|0|2001|73.1|76|1|56521135|3|11|3|3
1648|437|nba|MIN|2010|24|26.1|12.5|4.4|0.8|0.5|1|2014|91.2|82|1|69879879|7|11|3|1
1649|1062|nba|MIN|2010|24|26.5|10.8|4.4|0.9|1.2|1|2020|90.1|84|1|79989979|9|14|4|2
1650|366|nba|MIN|2010|14|22.2|5.3|4.9|2|0.4|1|2018|87.1|78|1|78897698|7|7|8|2
1651|452|nba|MIN|2010|3|10.6|4.2|8.2|2.2|0.2|0|2012|84.2|74|0|54751573|7|8|6|1
1652|693|nba|MIN|2010|14|22.4|5.2|3.7|0.7|0.9|1|2020|84.1|78|1|79787458|7|11|2|3
1653|976|nba|MIN|2010|28|19.2|5.6|2.2|0.7|0.7|0|2011|82.8|81|0|63267334|5|4|1|2
1654|1063|nba|MIN|2010|16|16.3|8.8|0.9|0.7|0.8|0|2013|82.1|83|0|31029712|16|0|1|0
1655|70|nba|MIN|2010|3|14.2|3|7|1.5|0.3|1|2018|81.8|75|1|87865365|5|9|3|2
1656|151|nba|MIN|2010|28|14.3|5.1|2.8|1.8|0.4|0|2015|80.7|80|0|43463672|11|3|4|3
1657|1064|nba|MIN|2010|12|12.4|5.7|2.8|1.5|1|1|2013|80.7|81|0|13353662|15|7|6|2
1658|1065|nba|MIN|2010|24|9.7|8.3|2|1|1.7|0|2015|80|82|0|11215821|11|0|4|3
1659|368|nba|MIN|2010|7|18.9|3.4|3|0.9|0.2|1|2017|79.9|77|1|88764045|7|14|1|2
1660|1066|nba|MIN|2010|3|11.8|2.8|5.4|1.3|0.1|0|2011|78.3|74|1|76843145|4|9|3|2
1661|373|nba|MIN|2010|28|12.2|7.1|1.2|0.8|0.7|0|2018|76.4|81|0|11023510|13|1|2|3
1662|1058|nba|MIN|2010|6|12.3|2.6|1.7|1.9|0.4|0|2014|75.3|81|0|12240542|13|8|6|3
1663|1067|nba|MIN|2010|14|13.5|4.1|1.2|0.5|0.2|0|2015|73.1|77|0|00010000|10|4|0|1
1664|1062|nba|MIN|2020|24|24.8|10.6|4.5|0.8|1.1|1|2021|89.2|84|1|69889969|8|12|3|1
1665|1068|nba|MIN|2020|6|28.8|5|3.7|1.4|0.8|1|2026|87.5|76|1|99987488|5|13|4|3
1666|1069|nba|MIN|2020|16|14|12.9|1.3|0.7|2.1|1|2024|84.5|85|0|21129911|21|0|9|3
1667|163|nba|MIN|2020|24|21.1|6.7|5|1.1|0.2|1|2026|84.3|81|0|65678488|7|9|3|3
1668|1070|nba|MIN|2020|12|18.2|6.3|3.6|1.3|1|0|2027|83.3|81|1|68888675|7|10|6|3
1669|148|nba|MIN|2020|3|18.1|3.3|7.1|1|0.3|1|2022|82.8|75|1|99977157|3|17|1|2
1670|295|nba|MIN|2020|3|17.3|4.4|5.7|1.6|0.2|1|2027|82.2|79|1|99998499|3|20|5|1
1671|386|nba|MIN|2020|7|19.2|4.3|3.9|1.4|0.3|0|2027|81.6|76|1|89875377|9|12|6|2
1672|1071|nba|MIN|2020|7|19.6|4.4|2.4|0.8|0.2|0|2021|79.1|76|1|89654036|5|17|1|2
1673|298|nba|MIN|2020|24|13.6|6.2|2.2|1|1|0|2026|77.9|81|1|47626637|4|17|4|4
1674|957|nba|MIN|2020|28|9.4|5.3|4.9|1.1|0.9|0|2023|77.1|80|0|23452552|7|7|6|2
1675|1072|nba|MIN|2020|7|12.2|4.1|3.8|1.3|0.4|0|2026|75.7|76|1|89844359|2|23|4|2
1676|941|nba|MIN|2020|1|11.4|2.9|5.9|1.2|0.2|1|2024|75.7|73|1|98816147|2|20|5|2
1677|83|nba|MIN|2020|7|9.4|3.2|2.7|0.6|0.4|0|2025|68.5|77|1|46422004|4|20|3|3
1678|1073|nba|MIN|2020|3|5|2.1|3.8|1|0.1|0|2021|64.5|71|0|21310010|10|12|3|1
1679|752|nba|NOP|2000|1|22.8|5.5|11|2.8|0.1|1|2009|92.6|72|0|85872599|7|4|9|2
1680|276|nba|NOP|2000|3|22.9|4.3|7.5|2.4|0.4|1|2004|90.8|75|0|85893699|8|13|5|0
1681|277|nba|NOP|2000|12|21.6|6.1|5.6|1|0.2|1|2003|87.7|80|1|67898379|4|6|2|0
1682|807|nba|NOP|2000|24|20.6|8.9|2.3|0.8|1.3|1|2008|86.9|81|0|63249846|8|0|3|2
1683|1074|nba|NOP|2000|16|13.6|10.3|1|0.5|1.2|1|2004|82.3|83|0|21018910|13|0|2|1
1684|363|nba|NOP|2000|24|9.5|12.4|0.9|0.5|1.8|1|2007|81.8|84|0|00006901|19|0|4|2
1685|210|nba|NOP|2000|3|16.7|2.4|3.4|1.5|0.1|0|2003|80.5|72|1|87752256|4|10|4|2
1686|135|nba|NOP|2000|24|10.7|9|1.9|0.9|1|0|2003|80.2|83|0|11115820|9|0|6|3
1687|1075|nba|NOP|2000|1|13.2|2.7|5.2|1.1|0.1|0|2005|79|72|1|86714034|6|10|2|2
1688|1076|nba|NOP|2000|1|12.3|2.7|4.8|1.5|0.1|0|2006|78.9|71|0|42510252|8|2|4|1
1689|800|nba|NOP|2000|12|16.4|4.3|1.2|0.7|0.1|1|2008|76.6|82|1|67444115|3|17|1|0
1690|1029|nba|NOP|2000|14|13.7|4.6|1.5|0.7|0.3|0|2007|75.7|77|0|00020110|13|0|1|2
1691|1077|nba|NOP|2000|6|11.2|3.3|0.9|0.6|0.7|0|2009|71.1|79|1|36211206|4|14|2|3
1692|550|nba|NOP|2000|14|8.9|4.8|1.1|0.8|0.3|0|2009|70.1|80|1|25211114|6|19|3|3
1693|931|nba|NOP|2000|14|4.5|4.4|1.3|0.8|0.2|0|2003|63.9|80|0|00010100|11|7|4|2
1694|685|nba|NOP|2010|24|25.2|12.9|5.4|1.6|1.6|1|2018|92.6|82|1|79999999|10|11|6|1
1695|912|nba|NOP|2010|24|28.1|11.1|2.3|1.5|2.6|1|2018|92.3|82|0|85479998|10|3|9|2
1696|752|nba|NOP|2010|1|15.9|4.1|9.8|2.4|0.1|1|2011|88.2|72|0|75742486|4|6|8|3
1697|248|nba|NOP|2010|7|21.2|5|7.7|1.6|0.8|1|2019|87.6|76|0|65794699|9|10|8|1
1698|913|nba|NOP|2010|14|23.8|6.1|4.2|1|0.6|1|2020|85.8|80|1|89898479|7|11|3|2
1699|945|nba|NOP|2010|7|16.6|5.3|6.6|1.3|0.5|0|2015|85.5|78|0|55683486|15|6|3|1
1700|807|nba|NOP|2010|24|18.9|7.6|2.3|1|0.9|1|2011|85|81|0|53348654|5|0|4|2
1701|163|nba|NOP|2010|24|21.4|8.7|3.1|0.7|0.6|1|2019|84.8|81|0|64359747|12|5|2|2
1702|1078|nba|NOP|2010|3|13.9|4.3|9|0.8|0.1|0|2013|84.1|78|1|86876144|5|8|1|3
1703|152|nba|NOP|2010|3|15.6|3.9|6.3|0.7|0.2|0|2012|82.8|75|0|43561035|3|6|2|1
1704|742|nba|NOP|2010|12|10.8|5.2|3.3|1.7|0.6|0|2012|79.5|80|0|13452662|9|7|5|2
1705|1079|nba|NOP|2010|24|16.2|6.4|1.2|0.5|0.4|0|2013|79|81|1|47417416|5|16|0|1
1706|758|nba|NOP|2010|7|17|1.8|3.3|1.1|0.2|0|2013|78.9|75|0|34350143|8|9|1|0
1707|1080|nba|NOP|2010|12|7.3|7.7|1.4|1.2|0.7|0|2013|74.8|81|0|01121630|13|1|4|3
1708|1081|nba|NOP|2010|24|9.9|4.9|0.9|0.5|1|0|2012|72.6|84|0|00003500|6|0|2|0
1709|1082|nba|NOP|2010|7|12.5|2.9|2.3|1|0.1|0|2018|72.5|75|1|56521024|6|12|2|2
1710|1083|nba|NOP|2020|28|24.6|7.2|5.3|1.2|0.9|1|2025|87.9|78|0|85698699|12|0|4|0
1711|913|nba|NOP|2020|14|24.7|5.5|5.8|0.7|0.4|1|2023|86|80|1|77898269|3|6|2|1
1712|79|nba|NOP|2020|3|17.5|6.5|7.4|2|0.4|1|2025|86|76|0|75783798|5|11|4|0
1713|947|nba|NOP|2020|16|17.8|11.4|2.6|0.6|0.8|0|2022|84.5|83|0|43349935|9|5|2|4
1714|1084|nba|NOP|2020|14|21.5|5.7|3.8|1.5|0.4|0|2026|83.9|80|1|99998699|6|17|3|2
1715|84|nba|NOP|2020|3|20.9|4.4|5.7|0.9|0.5|0|2023|83.7|75|1|99987158|3|13|2|2
1716|380|nba|NOP|2020|3|14.6|4.8|5.7|1.5|0.6|0|2021|81.7|77|1|99977589|4|21|4|1
1717|1085|nba|NOP|2020|3|15.9|4.6|5.5|1.4|0.4|0|2027|81.3|75|0|55671375|8|9|2|4
1718|1086|nba|NOP|2020|14|13.4|7.8|4.1|1.1|0.3|0|2022|80.4|77|1|56754564|11|12|4|1
1719|1087|nba|NOP|2020|24|11.7|7.1|3.7|1|0.9|0|2026|78.6|81|0|23425642|11|3|4|4
1720|634|nba|NOP|2020|12|17.7|5.6|2.5|0.9|0.1|0|2026|78.4|80|1|67665244|7|14|1|2
1721|1088|nba|NOP|2020|24|9.1|8.2|1.4|0.5|1.3|0|2025|74.9|83|0|00004701|19|0|1|2
1722|1089|nba|NOP|2020|14|11|3.6|2.6|1.4|0.8|0|2024|74.2|79|1|56642446|8|15|9|2
1723|287|nba|NOP|2020|3|11.9|2.3|4.2|0.9|0.2|0|2022|73.2|73|1|88733016|2|23|2|2
1724|1090|nba|NOP|2020|1|10.3|2.4|4.6|1.3|0.3|0|2025|73.1|72|1|87814137|3|19|3|2
1725|504|nba|NOP|2020|14|7.7|4.6|2.8|0.8|0.3|0|2021|69.4|78|0|01220120|9|13|4|2
1726|11|nba|NYK|1960|2|29.5|6.4|6.9|1.6|0.2|1|1962|88.7|76|1|99997599|10|6|4|4
1727|18|nba|NYK|1960|16|23.2|16|3|0.9|1.9|1|1966|88.5|83|0|74479968|14|0|2|4
1728|1091|nba|NYK|1960|24|21.1|14.5|2.3|0.9|2|1|1969|88|82|0|74359956|12|0|6|3
1729|1092|nba|NYK|1960|1|20.9|6|8.2|1.8|0.2|1|1970|86.8|76|0|75772699|11|0|9|2
1730|186|nba|NYK|1960|12|25|11.6|2.6|0.9|0.7|1|1962|85.2|78|1|68778878|11|6|3|2
1731|575|nba|NYK|1960|12|16.4|11.4|2.7|0.9|0.8|1|1969|82.5|78|0|13355864|14|0|9|3
1732|881|nba|NYK|1960|6|23.1|4.1|3.5|1.2|0.2|1|1966|81.9|76|0|34482277|11|0|2|3
1733|705|nba|NYK|1960|24|18.1|12.1|1.9|0.8|0.7|1|1963|81.5|77|0|42228844|16|0|2|4
1734|1093|nba|NYK|1960|1|15.7|2.8|6.2|1.5|0.2|0|1967|80|73|1|98935267|8|6|2|3
1735|1094|nba|NYK|1960|1|14.1|3.1|5.8|1.5|0.2|0|1964|79.5|72|0|53520263|9|0|3|2
1736|657|nba|NYK|1960|6|18.3|4.2|2.3|0.9|0.4|1|1969|77.9|77|0|22251133|10|0|3|2
1737|1095|nba|NYK|1960|6|15.1|7|3.1|1.2|0.2|1|1967|77.5|77|0|22351463|13|0|2|3
1738|649|nba|NYK|1960|6|12|7.1|4.3|1.1|0.5|1|1963|77.3|78|0|22452463|10|0|3|2
1739|1096|nba|NYK|1960|6|14.5|3.6|4|1|0.4|1|1970|76.2|77|1|77754145|8|6|5|2
1740|1097|nba|NYK|1960|4|9.5|5.1|1.1|0.7|0.4|0|1963|66.8|78|0|00010200|12|0|2|2
1741|587|nba|NYK|1970|24|26.5|12.8|3.8|1.3|1.6|1|1978|91.4|81|0|85579999|10|0|4|2
1742|106|nba|NYK|1970|3|15.3|6.6|10.1|3.2|0.4|1|1980|88.8|77|0|65783796|9|3|9|3
1743|1092|nba|NYK|1970|1|21.5|6|6.1|2.4|0.2|1|1975|88.3|76|1|99976699|10|6|9|2
1744|645|nba|NYK|1970|24|16.7|13.1|4.1|1.1|2.1|1|1972|87.8|80|0|54558986|10|0|6|2
1745|1091|nba|NYK|1970|24|20.9|13.7|2|0.8|2.1|1|1971|87.7|82|0|63249946|12|0|6|0
1746|107|nba|NYK|1970|3|20.9|5|6.2|2|0.3|0|1980|86.3|75|0|65792699|10|0|5|3
1747|1098|nba|NYK|1970|24|19.9|11.3|1.2|0.7|1|1|1976|85.2|80|0|52129833|14|0|2|1
1748|349|nba|NYK|1970|16|21.7|8.9|2|0.6|1.2|1|1980|85.2|85|0|53259825|14|0|1|2
1749|575|nba|NYK|1970|12|18.1|10.7|3.6|0.9|0.5|1|1974|84.9|78|0|13476776|10|0|9|3
1750|1099|nba|NYK|1970|3|20.9|4.2|3.5|1.4|0.4|1|1975|83.8|75|1|88874376|9|6|3|2
1751|1100|nba|NYK|1970|4|19.1|6.1|1.9|1.4|1.1|0|1980|83|81|1|68677666|8|3|3|2
1752|1096|nba|NYK|1970|6|16.1|3.7|4.5|1.1|0.4|1|1973|79.4|77|1|78874255|7|6|4|3
1753|1101|nba|NYK|1970|24|10.3|8.6|2|0.5|1.5|0|1975|78.1|82|0|11105811|8|0|3|3
1754|1102|nba|NYK|1970|24|10.8|7.7|1.7|1.1|0.7|0|1975|76.9|80|0|11103630|12|0|4|3
1755|881|nba|NYK|1970|6|15.5|2.9|2.7|1.1|0.2|1|1971|75|76|0|22240132|7|0|4|2
1756|1103|nba|NYK|1980|16|28.6|10.9|2.2|1|4|1|1990|92.9|84|0|74379968|13|0|6|2
1757|90|nba|NYK|1980|4|32.9|5.8|3.7|1.3|0.3|1|1985|89.4|79|0|34595499|13|0|2|0
1758|106|nba|NYK|1980|3|16.4|6.9|7.9|2.9|0.4|1|1981|88|77|0|65783797|9|3|9|3
1759|535|nba|NYK|1980|1|13.6|4.8|10.6|2.5|0.1|1|1988|86.2|75|0|64742584|6|4|6|3
1760|107|nba|NYK|1980|3|19.7|4.1|5.5|2.3|0.5|0|1981|85.6|75|1|99985697|10|3|6|2
1761|1104|nba|NYK|1980|24|15.8|11.3|2.2|0.9|0.9|1|1982|83.9|81|0|42238843|12|0|2|3
1762|332|nba|NYK|1980|24|14.6|11.9|2.4|1|0.3|1|1990|83.1|81|0|21327853|14|0|2|2
1763|349|nba|NYK|1980|16|20.1|7.5|1.4|0.6|1|1|1981|82.8|85|0|52149713|15|0|2|0
1764|1105|nba|NYK|1980|6|19.1|3.7|4.4|1.1|0.2|0|1987|81|78|0|34482176|7|1|2|4
1765|467|nba|NYK|1980|24|15.7|9|1.5|0.9|0.4|0|1986|80.2|81|0|31127632|10|0|2|0
1766|1106|nba|NYK|1980|3|13.5|3.4|5|2|0.3|0|1985|79.4|76|0|43561473|10|0|5|4
1767|275|nba|NYK|1980|6|16|2.5|2|1.4|0.3|0|1989|76|79|1|67553356|8|9|4|3
1768|966|nba|NYK|1980|1|10.4|2.4|6.8|1.3|0.1|0|1984|75.9|74|1|87826147|7|3|3|3
1769|1107|nba|NYK|1980|12|12.7|4.9|1.7|1.3|0.3|0|1985|74.7|80|0|01131440|11|0|3|2
1770|1108|nba|NYK|1980|2|11.4|1.9|2.4|1.7|0.2|0|1987|71.9|77|1|66632348|6|7|5|2
1771|1109|nba|NYK|1980|12|10.4|5|1.1|0.7|0.7|0|1987|71.2|80|0|00010300|10|0|2|2
1772|1103|nba|NYK|1990|16|26.6|11.2|3|1|3.2|1|1991|92.2|84|0|75479969|11|0|6|2
1773|267|nba|NYK|1990|28|14.6|9.3|4.4|0.8|0.4|1|1996|84.1|80|0|32466654|14|0|6|3
1774|1110|nba|NYK|1990|2|19|3.1|5.9|1.6|0.1|1|1994|84|77|1|98996387|5|11|6|3
1775|670|nba|NYK|1990|6|18.6|4.3|4|1.3|0.3|1|2000|83.6|77|0|34572375|5|3|4|2
1776|332|nba|NYK|1990|24|11.8|11.8|2.7|1.3|0.2|1|1994|82.4|81|0|11325862|12|0|9|2
1777|535|nba|NYK|1990|1|11.3|3.8|8.6|1.4|0.2|1|1992|81.2|75|0|53622263|9|1|5|3
1778|604|nba|NYK|1990|6|19.7|3.3|2.7|0.8|0.2|1|2000|81.1|78|1|66563034|3|6|3|4
1779|269|nba|NYK|1990|12|15.5|5.7|2.1|0.6|0.2|1|1998|79.1|79|0|01142222|13|2|2|2
1780|460|nba|NYK|1990|3|14|2.5|4.3|1.6|0.1|0|1996|78.9|76|1|86864266|5|11|4|4
1781|546|nba|NYK|1990|24|10.2|7.8|0.8|0.7|2|0|2000|78.7|83|0|10005701|14|0|6|2
1782|1111|nba|NYK|1990|1|7.6|3.4|5.4|2.1|0.2|0|1999|78.2|74|1|86814467|7|14|6|2
1783|1112|nba|NYK|1990|3|9.3|2.9|6.1|1.2|0.2|0|1997|77.2|75|1|76844145|7|11|4|2
1784|840|nba|NYK|1990|12|12.4|5.3|1.8|0.6|1.2|0|1993|76.3|82|0|01132501|11|0|5|2
1785|926|nba|NYK|1990|1|6.6|2.4|5.7|1.6|0.2|0|1993|72.7|72|0|42500241|8|2|6|2
1786|1113|nba|NYK|1990|3|11|1.2|2.9|0.7|0.1|0|1994|69.1|77|1|66523013|5|8|3|2
1787|122|nba|NYK|2000|3|19.8|3.1|9.3|1.4|0.1|1|2004|88.6|74|0|75782288|8|6|3|2
1788|684|nba|NYK|2000|24|20.2|11.7|3.6|1|0.5|1|2010|88.5|81|0|64469878|13|0|3|2
1789|546|nba|NYK|2000|24|12|11.5|0.8|1|2.2|0|2001|84.4|83|0|21107921|17|0|6|0
1790|857|nba|NYK|2000|24|17.6|10.3|2|0.9|0.2|1|2008|84.3|81|0|32238744|10|2|1|1
1791|355|nba|NYK|2000|7|20.6|2.6|5|1|0.2|0|2008|83.8|77|1|88886067|3|11|1|2
1792|58|nba|NYK|2000|28|20.7|6.3|1.4|1.2|0.3|0|2009|83.7|81|1|68577456|8|12|2|2
1793|670|nba|NYK|2000|6|19.4|3.7|3.9|1.2|0.2|1|2002|83.6|77|1|88875276|4|9|2|3
1794|604|nba|NYK|2000|6|22.5|2.8|2.7|0.7|0.1|1|2003|82.9|78|1|77674035|1|10|1|1
1795|125|nba|NYK|2000|12|16.4|7.3|1.8|1.1|0.4|0|2004|82.6|82|1|46566544|8|8|2|2
1796|1114|nba|NYK|2000|24|14|7.9|2|1|1.2|0|2003|82.6|81|0|32226742|6|0|4|3
1797|1115|nba|NYK|2000|1|17.2|3.9|4.1|1.3|0.1|0|2009|82.1|69|0|65530254|8|12|3|2
1798|362|nba|NYK|2000|24|19.5|7|0.8|0.4|0.5|0|2007|81.8|84|0|41038513|18|0|0|2
1799|561|nba|NYK|2000|14|14.4|5.4|2.1|0.9|0.9|0|2009|79.7|80|0|13242532|7|9|3|1
1800|365|nba|NYK|2000|3|11.1|3.1|7.2|0.9|0.1|0|2009|79.6|73|1|86844024|9|15|1|2
1801|860|nba|NYK|2000|6|13|7.2|2.2|0.7|0.1|0|2007|78.2|78|1|56533323|7|15|2|1
1802|1116|nba|NYK|2000|28|5.5|4.3|1.6|1|1.1|0|2010|69.5|83|0|11121511|16|7|4|1
1803|1117|nba|NYK|2010|24|25.3|8.2|2.6|0.9|1.9|1|2011|90|82|0|74369858|8|0|3|1
1804|544|nba|NYK|2010|12|27.4|8.1|3.1|1.2|0.7|1|2014|89.8|79|1|79898688|5|8|2|2
1805|282|nba|NYK|2010|3|17.1|3.6|9|1.8|0.2|0|2011|87.3|73|1|98975487|6|10|3|2
1806|243|nba|NYK|2010|24|22.7|6.6|1.2|0.8|2.4|1|2018|86.5|86|1|57459827|4|8|4|0
1807|163|nba|NYK|2010|24|19.5|9.7|3.1|0.8|0.3|1|2020|84.1|81|0|54458756|10|7|1|3
1808|154|nba|NYK|2010|3|14.6|3.1|6.2|1.6|0.3|0|2012|83.2|75|0|54661374|9|6|5|0
1809|443|nba|NYK|2010|6|18.1|5.3|2.7|1.3|0.3|0|2013|82.7|78|1|77764476|4|11|3|2
1810|561|nba|NYK|2010|14|16.4|5.9|1.7|0.7|1.4|0|2011|81.8|80|1|46445626|6|11|3|2
1811|363|nba|NYK|2010|24|11.3|9.9|0.9|0.9|1.4|1|2012|81|84|0|11007911|23|0|8|2
1812|352|nba|NYK|2010|3|18|3.8|4.4|0.7|0.3|1|2017|80.9|75|0|43460035|11|2|1|1
1813|505|nba|NYK|2010|6|17.5|3.9|2.7|1.1|0.2|0|2018|79.1|77|0|35361153|6|15|2|2
1814|1118|nba|NYK|2010|7|11.8|4.2|3.3|1.2|0.3|0|2015|76.8|73|1|66622235|6|11|2|2
1815|1119|nba|NYK|2010|14|9.7|6.4|1.9|1|0.2|0|2011|74.7|79|1|35422334|9|12|3|4
1816|447|nba|NYK|2010|7|9.5|3.2|2.8|1.7|0.1|0|2012|74.2|77|0|22330352|8|9|5|1
1817|950|nba|NYK|2010|6|12|2.9|2.4|1.1|0.2|0|2018|72.8|77|1|56531134|4|12|3|2
1818|1120|nba|NYK|2010|12|8.3|3|1.2|0.7|0.2|0|2015|66|80|0|00010000|6|1|1|1
1819|1062|nba|NYK|2020|24|24.4|12.8|3.1|1|0.7|1|2025|88.8|84|1|58879978|10|9|3|3
1820|163|nba|NYK|2020|24|24.1|10.2|6|0.9|0.3|1|2021|88.8|81|1|69989789|4|9|4|2
1821|502|nba|NYK|2020|3|28.7|3.6|6.7|0.9|0.2|1|2024|87.2|74|1|99997069|3|10|2|2
1822|1086|nba|NYK|2020|14|13.6|9.6|5.9|1.5|0.4|0|2025|84|77|1|67965795|11|10|6|3
1823|1121|nba|NYK|2020|14|20|5.8|3|0.6|0.2|0|2022|81|78|1|67666246|8|11|1|2
1824|1122|nba|NYK|2020|12|18|4.8|2.2|1.5|0.9|0|2025|80.9|79|1|79766677|9|14|6|2
1825|165|nba|NYK|2020|14|17.6|3.2|3.7|0.9|0.5|0|2025|78.5|78|1|68775145|5|13|2|4
1826|1072|nba|NYK|2020|7|15.5|3.7|2.7|1.3|0.4|0|2024|76.9|76|1|89754359|5|23|5|3
1827|352|nba|NYK|2020|3|14.9|2.9|4.2|0.9|0.4|1|2021|76.9|75|1|76753033|6|7|3|0
1828|1123|nba|NYK|2020|3|14.9|4.2|3.4|1|0.2|0|2023|76.6|74|1|87743135|3|16|3|3
1829|1124|nba|NYK|2020|16|7.4|9.4|0.9|0.9|1.8|0|2023|76.6|84|0|00006911|23|0|5|1
1830|1125|nba|NYK|2020|16|7.8|8.3|2.5|1.2|1.1|0|2024|76.6|84|0|02215731|18|0|6|3
1831|1126|nba|NYK|2020|7|11.7|4.9|3|1|0.3|0|2022|74.8|77|1|66633135|3|17|4|2
1832|1127|nba|NYK|2020|3|12|2.4|2.6|0.9|0.2|0|2026|70.2|74|1|77622016|1|22|3|1
1833|1128|nba|NYK|2020|6|11.3|3.2|2.1|0.7|0.4|0|2023|70.1|77|1|56421015|7|22|3|2
1834|160|nba|OKC|2000|12|30.1|7.6|2.8|1.4|1|1|2010|91.1|83|1|78799788|7|7|4|3
1835|564|nba|OKC|2000|3|16.1|4.9|8|1.3|0.4|1|2010|86.3|76|0|54682386|11|2|3|4
1836|241|nba|OKC|2000|28|16.5|6.7|2|1|0.4|0|2009|81.5|80|1|46556443|9|7|2|3
1837|1129|nba|OKC|2000|24|8.2|6.9|0.9|0.7|0.7|0|2009|72.7|82|0|00003500|16|0|3|2
1838|142|nba|OKC|2000|24|9.7|5.5|0.6|0.5|1.1|0|2009|72.6|84|0|00003501|7|0|2|1
1839|944|nba|OKC|2000|3|6.6|2.7|5.8|0.7|0.2|0|2009|72.5|73|0|21420011|9|6|1|2
1840|159|nba|OKC|2000|3|9.9|3.2|1.8|1.1|0.3|1|2010|71.3|77|1|45411124|9|14|5|3
1841|77|nba|OKC|2000|14|6|4.7|1.8|1.2|0.6|0|2010|70|78|0|01110330|10|9|8|2
1842|1130|nba|OKC|2000|24|8.4|5.3|0.9|0.5|0.3|0|2009|68.9|82|0|00001200|15|0|1|1
1843|1029|nba|OKC|2000|14|7.5|4|1.2|0.4|0.8|0|2009|67.8|77|0|00000200|11|0|2|0
1844|1131|nba|OKC|2000|24|6.3|5.4|0.1|0.3|1.3|0|2010|67.4|83|0|00002501|13|0|6|2
1845|1132|nba|OKC|2000|2|5.3|2.3|1.8|0.8|0.4|0|2009|63.4|78|0|00010000|10|12|4|0
1846|1133|nba|OKC|2000|3|4.5|1.7|3.4|0.5|0.1|0|2010|62.4|75|0|10210000|6|6|2|2
1847|564|nba|OKC|2010|3|31.6|10.7|10.4|1.6|0.4|1|2017|94.6|76|1|99998899|8|10|6|3
1848|160|nba|OKC|2010|12|32|7.4|5.5|1.3|0.7|1|2014|92.5|83|1|89999699|6|9|5|2
1849|244|nba|OKC|2010|14|28|8.2|4.1|2.2|0.4|1|2019|89.9|80|1|99998899|6|15|9|3
1850|752|nba|OKC|2010|1|17.6|5|6.7|1.6|0.2|1|2020|84.1|72|1|98945487|1|11|6|3
1851|1131|nba|OKC|2010|24|15.1|8.8|1|0.5|2.7|0|2014|84.1|83|0|32018811|9|2|9|3
1852|1134|nba|OKC|2010|7|19|5.9|3.3|1.1|0.7|1|2020|82.6|78|1|77775475|8|8|4|3
1853|956|nba|OKC|2010|16|13.9|9.5|1.6|1.5|1|0|2019|81.7|83|0|32228851|18|0|4|3
1854|159|nba|OKC|2010|3|16.8|4.1|3.7|1|0.2|1|2012|81.5|77|1|87764154|9|15|3|4
1855|72|nba|OKC|2010|3|18.9|3.6|4|0.7|0.2|0|2020|79.5|73|1|87753025|6|11|1|3
1856|241|nba|OKC|2010|28|15.2|5.6|1.8|0.8|0.4|0|2011|78.8|80|0|32143322|7|8|2|0
1857|622|nba|OKC|2010|3|13.1|3.9|4.1|1.1|0.1|0|2014|77.9|74|1|76743144|8|8|3|2
1858|631|nba|OKC|2010|12|13.6|5.2|1|0.8|1.3|0|2019|76.2|79|1|36323516|12|11|4|3
1859|77|nba|OKC|2010|14|7.6|3.9|1.5|1.3|0.5|0|2013|70.3|78|1|36410335|8|18|5|2
1860|1135|nba|OKC|2010|6|6.6|5.1|1|1.2|1|0|2017|70.3|79|0|01110521|14|13|8|0
1861|228|nba|OKC|2010|24|5.1|6.6|1.2|0.4|1.1|0|2012|69.6|82|0|00002501|14|0|3|1
1862|1129|nba|OKC|2010|24|5.1|4.1|1.5|0.6|0.4|0|2013|64.5|82|0|00000100|15|0|3|2
1863|1134|nba|OKC|2020|7|32.7|5|6.4|1.7|1|1|2025|91.1|78|1|99998699|5|8|6|2
1864|1136|nba|OKC|2020|14|21.6|5.3|5.1|1.6|0.7|1|2025|85.5|77|1|89997698|5|9|8|2
1865|379|nba|OKC|2020|15|16.6|7.9|6.2|0.8|0.4|0|2023|83.8|79|0|34584567|8|6|3|2
1866|1137|nba|OKC|2020|24|16.5|7.9|2.4|0.6|2.3|1|2024|83.5|85|1|37549817|8|12|5|0
1867|1125|nba|OKC|2020|16|11.2|10.7|3.8|0.8|1.1|0|2025|81.6|84|0|12338932|10|1|6|1
1868|60|nba|OKC|2020|24|14.2|6.7|3.4|0.9|0.9|1|2021|80.1|80|1|47736547|4|14|4|2
1869|1138|nba|OKC|2020|7|17.5|3.7|3.8|1.1|0.4|0|2027|79.4|76|0|44461154|7|7|3|1
1870|1139|nba|OKC|2020|15|17.2|4.2|1.7|0.9|0.4|0|2022|77.2|76|1|68543125|5|17|2|2
1871|1140|nba|OKC|2020|28|13.7|7.2|1.8|0.5|0.5|0|2021|76.4|81|0|22134511|8|13|1|2
1872|1141|nba|OKC|2020|16|10|7.1|1.9|0.1|1.7|0|2027|75.2|86|0|01116701|18|0|4|2
1873|1142|nba|OKC|2020|7|8.4|3.4|2.5|1.8|0.5|0|2025|71.7|75|1|56621447|7|14|6|3
1874|1143|nba|OKC|2020|24|8.1|4.7|1.9|0.6|1.3|0|2023|71|84|1|15303506|8|13|4|0
1875|1144|nba|OKC|2020|15|12|3.9|1.8|0.8|0.2|0|2025|70.8|77|1|46421013|8|15|3|2
1876|1145|nba|OKC|2020|24|7.2|5.5|2.4|0.5|0.6|0|2026|68.9|81|1|26402305|3|23|5|1
1877|1146|nba|OKC|2020|30|8|4.9|2|0.8|0.3|0|2023|68.7|79|0|01110110|9|12|3|2
1878|1147|nba|OKC|2020|3|11.1|2.5|1.3|0.7|0.2|0|2026|66.7|76|1|56311005|2|23|3|3
1879|33|nba|ORL|1980|3|18.9|2.9|5.4|0.8|0.2|1|1990|81.2|78|1|88886046|8|3|0|3
1880|1148|nba|ORL|1980|8|19.4|7.6|1|0.5|0.2|0|1990|80.4|80|0|41025423|11|0|0|2
1881|1149|nba|ORL|1980|6|12.8|4.8|2.7|1.4|1|0|1990|78.5|80|0|13351552|11|0|4|1
1882|1150|nba|ORL|1980|6|13.5|4.6|2.3|1.2|0.9|0|1990|77.7|77|0|13240441|12|1|4|2
1883|1151|nba|ORL|1980|3|11.2|3.1|5.6|1|0.3|0|1990|76.2|74|1|87844035|10|3|3|1
1884|1152|nba|ORL|1980|24|10.4|8.1|1.4|0.7|0.4|0|1990|74.9|81|0|00003610|11|0|1|2
1885|1153|nba|ORL|1980|6|11.5|3.9|1.5|0.9|0.4|0|1990|71.8|78|0|00120110|14|0|2|3
1886|1154|nba|ORL|1980|1|7.7|2.3|4.8|0.5|0.1|0|1990|68.4|73|0|31300000|6|9|0|2
1887|1155|nba|ORL|1980|4|8.7|5|0.6|0.3|0.2|0|1990|65.9|79|0|00000100|15|0|0|2
1888|1156|nba|ORL|1980|1|5.7|1.3|2.9|1.1|0.1|0|1990|63.2|76|0|21200120|5|7|3|0
1889|1157|nba|ORL|1980|24|4.5|5.4|0.8|0.5|0.3|0|1990|62.4|83|0|00001200|10|0|1|2
1890|1158|nba|ORL|1980|12|5.1|3.8|0.9|0.4|0.2|0|1990|60|81|0|00000000|7|1|1|1
1891|899|nba|ORL|1990|16|29.3|13.2|2.4|0.9|2.9|1|1994|93.4|85|0|74379958|16|0|5|2
1892|1159|nba|ORL|1990|7|21.7|4.3|7.1|2|0.5|1|1996|88.9|79|0|65794699|10|7|5|2
1893|963|nba|ORL|1990|16|17.3|9.5|1.2|0.7|1.4|0|1997|85|83|0|42129822|15|0|2|2
1894|1153|nba|ORL|1990|6|19.9|6|3.4|1.6|0.7|0|1993|85|78|1|88886696|9|6|5|2
1895|1160|nba|ORL|1990|1|13.8|3.6|6.7|2.2|0.1|0|1999|84.8|73|1|97935477|7|12|6|2
1896|1154|nba|ORL|1990|1|17.2|3.4|8.4|1.1|0.1|0|1991|83.7|73|1|98946157|8|7|2|3
1897|333|nba|ORL|1990|24|13.4|9.2|2.7|1|1.2|1|1996|83.4|82|0|32337842|11|0|8|2
1898|854|nba|ORL|1990|28|9.5|7.8|2.6|1.3|2.2|0|1998|82.3|80|0|22333852|17|0|6|2
1899|1161|nba|ORL|1990|12|17.5|3.8|3|1.1|0.4|0|1996|81|80|1|89876258|3|18|2|1
1900|1162|nba|ORL|1990|6|14.6|4.7|3.1|1.1|0.7|0|1992|79.1|78|1|67754356|9|3|4|2
1901|204|nba|ORL|1990|3|6.4|3.1|5.2|0.9|0.2|0|1995|71.3|78|0|22431020|6|12|3|3
1902|1051|nba|ORL|1990|4|9.1|4|2.8|0.6|0.2|0|1995|70.8|80|0|00130010|12|0|2|2
1903|1158|nba|ORL|1990|12|8.6|5.1|1.4|0.4|0.1|0|1991|67.4|81|0|00010100|8|0|1|1
1904|1163|nba|ORL|1990|16|4.8|7.2|0.7|0.3|1|0|1991|67.3|83|0|00004601|14|0|3|2
1905|739|nba|ORL|2000|6|32.1|6.5|5.5|1.7|0.8|1|2003|93.2|80|1|99998799|7|8|5|2
1906|71|nba|ORL|2000|24|20.6|13.8|1.4|1|2.9|1|2009|91|82|0|63249954|15|0|9|4
1907|731|nba|ORL|2000|3|21.3|5.8|7|1.4|0.4|1|2005|89|75|0|65792499|9|3|3|2
1908|1160|nba|ORL|2000|1|15.9|4.6|7|1.8|0.2|0|2001|85.9|73|1|98946487|4|13|4|3
1909|1164|nba|ORL|2000|12|19.5|5.7|5|0.9|0.3|0|2008|85.2|82|1|68898358|9|11|3|3
1910|600|nba|ORL|2000|14|19.7|4.7|3.3|1.4|0.4|1|2005|84.5|80|0|24484475|7|0|4|0
1911|1165|nba|ORL|2000|1|16.7|3.5|5.4|1.2|0.1|1|2009|82.7|72|1|98835155|6|11|5|2
1912|1166|nba|ORL|2000|12|17.7|5.7|2.6|1|0.6|1|2009|82.6|82|1|79777447|4|16|4|3
1913|485|nba|ORL|2000|28|17|7|2|0.7|0.3|1|2004|82.1|81|0|31155423|6|0|0|3
1914|939|nba|ORL|2000|6|16.4|5.8|2.8|0.7|0.3|0|2003|81.2|80|1|66665333|7|11|1|2
1915|1167|nba|ORL|2000|28|11.1|4.2|1.2|0.8|0.4|0|2002|72.7|81|1|36322105|1|17|2|2
1916|1168|nba|ORL|2000|6|11|2.9|2|0.7|0.2|0|2006|71.6|77|0|00120000|11|0|2|2
1917|230|nba|ORL|2000|24|7.9|5.6|0.6|0.6|0.8|0|2006|70.5|83|0|00002400|8|0|2|1
1918|1169|nba|ORL|2000|6|8.7|3.2|1.3|0.7|0.1|0|2008|66.8|77|1|35300003|5|23|3|2
1919|71|nba|ORL|2010|24|22.9|14.1|1.4|1.4|2.4|1|2011|91.8|82|0|84259975|14|0|9|2
1920|377|nba|ORL|2010|16|20.8|12|3.8|1|1.1|1|2019|88|81|1|47869978|7|5|5|2
1921|805|nba|ORL|2010|7|17.9|4.2|4.1|1.7|0.3|1|2015|83.6|75|1|87874485|12|7|4|2
1922|1165|nba|ORL|2010|1|14.7|3.7|7.4|1.3|0.1|1|2013|83.5|72|1|98936267|6|15|2|2
1923|565|nba|ORL|2010|12|17.6|7.9|2.3|1|0.8|0|2018|83.1|80|1|58667656|7|13|2|2
1924|1170|nba|ORL|2010|3|12.8|4.7|6.5|1.1|0.5|0|2017|81.5|75|0|44551253|12|5|3|2
1925|623|nba|ORL|2010|12|17.1|6.3|1.8|1|0.5|0|2015|81.3|80|1|46555443|8|8|2|2
1926|1171|nba|ORL|2010|24|15.1|7.2|2.1|0.9|0.6|0|2013|81.2|81|0|32226532|8|0|2|1
1927|1172|nba|ORL|2010|28|11.9|6.8|1.4|1.6|2.3|0|2020|80.9|82|0|33244852|10|9|6|0
1928|1079|nba|ORL|2010|24|16.1|7.7|0.9|0.8|0.4|0|2012|80.7|81|1|57417526|8|18|1|2
1929|562|nba|ORL|2010|6|18.2|3.6|3.4|0.5|0|0|2014|79.4|77|1|66664024|4|9|1|2
1930|1173|nba|ORL|2010|6|17.8|3.2|2.9|0.8|0.3|0|2018|78.5|78|1|77664034|5|13|1|2
1931|868|nba|ORL|2010|3|15.1|2.4|4.4|0.6|0.1|0|2013|77.8|75|1|87754013|4|17|1|2
1932|1174|nba|ORL|2010|6|15.1|3.5|1.7|0.9|0.4|0|2019|74.5|78|1|68533126|1|18|3|2
1933|289|nba|ORL|2010|1|11.7|2.5|5.3|0.6|0|0|2019|73.2|71|1|76704013|7|15|2|3
1934|1175|nba|ORL|2010|12|8.2|4.4|0.7|1.2|0.8|0|2013|71|79|0|01010421|15|6|4|2
1935|377|nba|ORL|2020|16|24.5|11.8|3.8|1|0.6|1|2021|88.9|81|1|69879889|4|10|3|3
1936|1176|nba|ORL|2020|14|24.5|6.8|7.9|1.2|0.3|0|2027|88.5|82|0|45798599|5|8|3|2
1937|1177|nba|ORL|2020|28|25.9|7.5|4.8|0.8|0.6|1|2025|87.3|82|0|85599669|6|9|3|2
1938|1178|nba|ORL|2020|24|15|10.5|2.8|0.6|0.7|0|2022|82.1|82|0|33338823|9|10|3|2
1939|1179|nba|ORL|2020|3|14.7|4.8|5.1|1.7|0.8|0|2027|81.7|79|1|88876687|4|13|5|2
1940|952|nba|ORL|2020|6|20.1|4.1|4.1|1|0.5|0|2026|81.4|78|1|88886266|6|11|3|3
1941|1180|nba|ORL|2020|1|16.3|5.4|5.7|0.7|0.3|0|2022|81.3|74|1|88835136|4|14|2|2
1942|1181|nba|ORL|2020|3|13.8|3.9|5.5|1.8|0.7|0|2026|80.5|77|1|99976588|4|18|6|1
1943|565|nba|ORL|2020|12|14.6|6.6|4.2|0.6|0.8|0|2021|80.2|80|1|46666534|8|11|2|2
1944|1173|nba|ORL|2020|6|19.7|2.9|3.7|1|0.3|0|2021|80|78|1|89885156|3|17|3|1
1945|1174|nba|ORL|2020|6|15.6|3.4|2.3|1|0.5|0|2021|76.1|78|1|67553135|1|14|2|2
1946|1182|nba|ORL|2020|24|12.9|4.9|1.4|0.8|0.4|0|2025|73|83|0|21113210|13|10|4|1
1947|1183|nba|ORL|2020|16|7.2|6.6|2|0.7|1.4|0|2025|73|83|0|01104601|17|2|6|2
1948|1184|nba|ORL|2020|14|8.6|5|1.7|1.4|0.6|0|2022|72.1|79|0|13220542|3|21|5|1
1949|1185|nba|ORL|2020|14|14.4|3.6|1.6|0.4|0.2|0|2027|71.5|80|1|68433006|2|23|0|3
1950|560|nba|ORL|2020|7|11.1|2|1.8|1|0.1|0|2022|68.3|76|1|56411015|4|18|3|1
1951|642|nba|PHI|1960|16|33.5|24.6|5.2|1.2|2.7|1|1966|95.1|85|0|85699989|10|0|8|3
1952|1186|nba|PHI|1960|12|26.1|13.6|4.3|1.1|1|1|1970|89.8|78|0|25598999|12|0|5|3
1953|1187|nba|PHI|1960|24|23.6|12.2|3.7|1|0.7|1|1961|85.7|80|0|74569889|10|0|4|1
1954|1188|nba|PHI|1960|3|23.3|6.1|4.7|1.4|0.2|1|1964|85.4|74|1|98985489|10|6|3|3
1955|1189|nba|PHI|1960|24|16.8|12.7|3.4|1|1.6|1|1964|85.1|81|0|54449965|11|0|4|4
1956|879|nba|PHI|1960|3|19.7|4|5|1.4|0.2|1|1970|81.8|74|0|54571277|9|0|4|3
1957|880|nba|PHI|1960|16|13.6|9.5|2.7|0.9|1.6|1|1970|81.1|82|0|22328832|11|0|5|3
1958|310|nba|PHI|1960|6|19.3|8.1|2.3|0.9|0.6|1|1967|80.4|79|0|23262655|13|0|4|4
1959|1190|nba|PHI|1960|24|14.8|12.9|1.2|0.7|0.8|1|1965|79.4|81|0|21118922|16|0|3|1
1960|1191|nba|PHI|1960|1|14.5|3.9|5.5|1.5|0.2|1|1961|78.1|73|0|53520364|11|0|4|0
1961|1192|nba|PHI|1960|4|18.6|6.6|1.2|0.7|0.5|1|1963|77.2|79|0|11142423|8|0|3|1
1962|710|nba|PHI|1960|4|16.7|7.9|1.4|0.8|0.5|0|1962|76.2|78|1|56444535|15|6|4|2
1963|1193|nba|PHI|1960|1|14.4|2.6|3.5|1.2|0.2|0|1965|75.6|73|0|42310132|10|0|3|3
1964|1194|nba|PHI|1960|3|13.2|3.1|3.6|1.2|0.2|0|1969|74.7|74|1|77743136|8|6|4|3
1965|1195|nba|PHI|1960|3|10.3|3.5|3.3|1.2|0.2|0|1962|70.4|75|0|21330130|9|0|4|2
1966|508|nba|PHI|1970|24|23|12.6|4.7|2.6|0.5|1|1976|91.2|80|0|75789999|10|0|6|3
1967|1196|nba|PHI|1970|12|26.9|7.4|4.6|2.2|1.8|1|1980|91|79|0|35698899|12|0|6|3
1968|1186|nba|PHI|1970|12|23.3|12.2|5.9|1.2|0.9|1|1972|89.9|78|0|35698899|12|0|4|1
1969|1197|nba|PHI|1970|3|21.4|4.8|5.7|1.4|0.3|0|1974|85.5|75|0|55681388|8|0|3|3
1970|1198|nba|PHI|1970|12|14.9|10.5|1.9|2.6|0.5|1|1974|84.4|79|0|13354982|10|0|6|2
1971|879|nba|PHI|1970|3|21.3|4.8|5.4|1.4|0.2|1|1971|84.1|74|0|54681388|11|0|4|3
1972|4|nba|PHI|1970|24|13.2|13.5|2.5|0.9|1|1|1972|82.9|78|0|22216952|15|0|6|3
1973|1199|nba|PHI|1970|6|20.8|4|2.5|1.4|0.3|1|1976|82.3|78|1|78774376|10|6|3|0
1974|704|nba|PHI|1970|24|17.9|9.2|2|0.8|0.7|1|1973|82.1|81|0|42238744|12|0|2|2
1975|115|nba|PHI|1970|16|14.7|8.7|1.9|0.6|1.8|0|1980|81.8|83|0|22128812|12|0|4|2
1976|1188|nba|PHI|1970|3|18.6|4.5|4.6|1.4|0.2|1|1971|81.5|74|1|98874376|9|6|4|2
1977|884|nba|PHI|1970|24|13.7|10.8|2|0.8|0.8|0|1973|80.5|83|0|21227822|9|0|2|2
1978|1200|nba|PHI|1970|24|7.4|11.9|2.1|0.5|2|0|1980|79.7|83|0|01105902|10|0|6|4
1979|409|nba|PHI|1970|2|16.3|3|3.4|1|0.3|1|1977|77.8|75|0|22350133|11|0|2|2
1980|1201|nba|PHI|1970|1|10.2|3.4|4.4|1.3|0.1|0|1977|74.3|73|0|31400131|9|0|3|4
1981|1202|nba|PHI|1970|3|10.5|2.6|3.7|1.3|0.2|0|1973|72.4|74|0|21330131|7|0|3|2
1982|729|nba|PHI|1980|12|23|14.6|4.9|1.8|1.5|1|1987|91.9|78|0|35798999|16|3|6|3
1983|30|nba|PHI|1980|24|24.5|15.3|1.3|1.1|2|1|1983|90.9|82|0|74259965|15|0|9|2
1984|1196|nba|PHI|1980|12|24.6|8|4.4|2.1|1.8|1|1981|90.5|79|0|35698899|13|0|6|2
1985|112|nba|PHI|1980|16|16.9|10.5|1.8|0.8|1.8|0|1988|85|83|0|42139933|11|0|3|4
1986|1203|nba|PHI|1980|1|15.4|2.9|9.2|2.5|0.3|1|1986|85|73|1|98946488|14|3|9|3
1987|110|nba|PHI|1980|28|19|6.5|2.1|1.3|0.6|0|1988|82.5|81|0|63377564|8|0|2|0
1988|1204|nba|PHI|1980|1|14.3|3|7.4|1.5|0.1|0|1990|81.3|74|1|98936267|8|3|3|2
1989|273|nba|PHI|1980|6|18.5|3.7|3.2|1.6|0.3|1|1990|81.3|75|1|88763477|8|5|4|4
1990|1205|nba|PHI|1980|2|20.4|2.5|4.8|0.9|0.3|1|1984|81.1|75|1|88874047|12|3|1|1
1991|511|nba|PHI|1980|8|14.4|5.2|2.5|1.3|1.5|1|1982|80.5|81|0|43334752|16|0|9|3
1992|1200|nba|PHI|1980|24|7.2|10|1.5|0.7|1.7|0|1981|77.3|83|0|00105901|13|0|9|4
1993|1206|nba|PHI|1980|6|16.2|5|1.7|0.9|0.3|0|1989|77|79|1|56443234|9|3|1|3
1994|1207|nba|PHI|1980|3|11|2.3|3.9|1.3|0.2|1|1982|73.2|75|0|32330131|8|0|4|3
1995|790|nba|PHI|1980|24|6.8|6.4|0.8|0.5|0.9|0|1983|68.7|82|0|00002501|10|0|3|3
1996|1208|nba|PHI|1980|2|7.6|3.2|2.2|0.9|0.2|0|1983|66.5|75|0|10110010|9|0|4|2
1997|545|nba|PHI|1990|3|26.8|4.9|4.6|2.3|0.1|1|1999|90.8|72|0|75681599|7|6|5|3
1998|729|nba|PHI|1990|12|27.6|10.1|4.2|1.6|0.5|1|1991|90.7|78|0|35698899|13|4|5|2
1999|123|nba|PHI|1990|24|18.1|10.1|3.4|0.9|1.3|1|1997|87.7|82|0|54459856|9|4|3|0
2000|218|nba|PHI|1990|3|20.6|3.3|7.5|1.8|0|1|1995|86.8|71|1|99986388|8|12|4|3
2001|430|nba|PHI|1990|12|18.4|10.1|2.3|1.2|1.4|0|1994|86.7|79|0|14366874|12|0|3|4
2002|1209|nba|PHI|1990|2|19.1|4.3|6.9|1.7|0.3|1|1993|85.7|76|1|99996598|6|6|3|4
2003|273|nba|PHI|1990|6|22.1|3.9|3.7|2.2|0.5|1|1991|85.6|75|1|89885687|9|7|6|4
2004|486|nba|PHI|1990|6|20.7|4.2|3.1|1.1|0.8|1|1997|84.8|78|0|35483466|12|8|1|2
2005|1210|nba|PHI|1990|24|11.2|8.1|0.6|0.9|3|1|1999|82.9|82|0|11005812|8|0|8|2
2006|129|nba|PHI|1990|28|16.9|8.1|1.5|0.6|1|0|1992|81.6|81|1|47448726|11|3|1|3
2007|434|nba|PHI|1990|3|8.6|3.4|6.3|2.1|0|0|1999|79.9|75|0|42641462|10|2|6|3
2008|1204|nba|PHI|1990|1|12|2.8|6.9|1.1|0.1|0|1992|78.2|74|1|87826145|6|3|1|0
2009|1206|nba|PHI|1990|6|14.6|4.5|1.4|0.8|0.2|0|1991|74.7|79|1|56332123|10|3|1|3
2010|1211|nba|PHI|1990|24|9|5.1|1.2|0.8|1|0|1994|72.3|81|0|11002501|7|10|2|2
2011|545|nba|PHI|2000|3|30.7|4|7.9|2.4|0.1|1|2005|92.9|72|0|85892499|8|6|5|2
2012|614|nba|PHI|2000|24|20.2|9.9|3.4|1.4|0.8|1|2006|88.8|82|0|75569887|7|1|3|2
2013|556|nba|PHI|2000|6|19.9|5.4|4.8|2.1|0.6|1|2008|87.3|78|0|55694798|8|8|6|4
2014|1210|nba|PHI|2000|24|12.4|8.3|1.2|0.6|3.7|1|2001|84.7|82|0|21006811|8|0|6|0
2015|427|nba|PHI|2000|3|17|4|6.9|1.3|0.1|0|2008|84.6|75|0|54671276|8|0|3|4
2016|42|nba|PHI|2000|16|11.5|10.8|1|0.4|2.4|1|2002|83|86|0|10008901|11|0|8|3
2017|123|nba|PHI|2000|24|15.1|8.8|1.7|0.7|0.9|1|2002|82.5|82|0|32127722|10|3|3|0
2018|434|nba|PHI|2000|3|12.9|3.7|6.6|1.6|0.1|0|2003|82.5|75|0|43661373|9|1|8|2
2019|746|nba|PHI|2000|28|13.6|10.1|1.5|1.1|0.4|0|2004|82.3|79|0|21134751|13|0|2|2
2020|1212|nba|PHI|2000|16|10.5|10.4|0.5|0.5|2.3|0|2008|81.1|83|0|10007901|15|0|4|2
2021|1213|nba|PHI|2000|6|11.6|4.1|5|1.4|0.1|0|2001|79.4|77|0|23551362|6|7|5|2
2022|865|nba|PHI|2000|3|14|2.9|4.2|1.3|0.2|0|2010|78.9|74|1|76753144|10|10|3|2
2023|151|nba|PHI|2000|28|15.3|5|1.1|1.3|0.3|0|2009|78.3|80|0|32143441|11|5|3|2
2024|76|nba|PHI|2000|14|11.5|4.6|2.2|1.3|0.4|1|2005|76.5|79|1|68633449|1|23|5|3
2025|1214|nba|PHI|2000|7|12.4|2.5|2|0.7|0.3|0|2008|72.3|76|0|11120000|8|6|2|2
2026|1028|nba|PHI|2000|6|7.5|2.7|2.7|0.9|0.2|0|2006|69|78|0|10220010|10|5|3|2
2027|1215|nba|PHI|2010|16|27.5|13.6|3.7|0.7|1.9|1|2019|91.6|84|0|75489959|9|7|8|0
2028|1216|nba|PHI|2010|3|15.8|8.1|8.2|1.7|0.9|1|2018|88.2|82|0|55794897|13|0|6|1
2029|248|nba|PHI|2010|7|17.7|4.2|8|1.6|0.4|1|2013|87.1|76|1|87986487|7|6|6|3
2030|1217|nba|PHI|2010|3|16.7|6.2|6.3|1.9|0.6|0|2014|86.8|78|0|65783797|9|6|4|2
2031|556|nba|PHI|2010|6|14.1|5.8|6.3|1.5|0.6|1|2011|84.9|78|0|35673684|7|7|8|2
2032|151|nba|PHI|2010|28|17.9|6|2.3|2.1|0.5|0|2014|84.1|80|0|65475783|10|7|4|3
2033|626|nba|PHI|2010|1|14.7|4.3|7|1.3|0.4|0|2016|83.5|72|0|64631364|9|5|2|2
2034|366|nba|PHI|2010|14|18.2|5.3|4|1.8|0.5|1|2019|83.2|78|1|67886696|9|7|6|2
2035|339|nba|PHI|2010|24|15|8.3|1.5|1.1|1.3|1|2011|83.1|81|0|32127742|5|0|4|2
2036|1218|nba|PHI|2010|3|16.9|2.9|5.2|1.6|0.3|0|2015|82.9|78|0|55682385|14|10|3|0
2037|1219|nba|PHI|2010|6|17.4|6|3.7|1|0.1|0|2014|82.4|78|0|33472365|7|5|2|4
2038|1220|nba|PHI|2010|24|13|8.5|3.3|0.6|1.3|0|2014|82.4|85|1|36638817|7|11|3|2
2039|1221|nba|PHI|2010|24|9.9|8.1|1.7|1.8|1.9|0|2015|81.7|82|0|22215951|13|0|6|0
2040|1222|nba|PHI|2010|14|12.9|6.5|1.5|1.9|1|0|2017|80.2|79|1|57533868|8|18|6|2
2041|1223|nba|PHI|2010|24|14.6|6.7|2.6|0.7|0.3|0|2018|78.6|82|1|36636424|7|14|2|3
2042|819|nba|PHI|2010|3|6.9|3.1|6.6|1.7|0.1|0|2017|75.8|73|0|42530351|10|3|5|3
2043|1215|nba|PHI|2020|16|34.7|11|5.6|1.2|1.7|1|2024|93.5|84|1|59999999|6|5|6|0
2044|1224|nba|PHI|2020|3|28.3|4.1|6.6|1.9|0.8|1|2026|89.1|74|1|99997699|6|13|5|2
2045|159|nba|PHI|2020|3|21|6.1|10.7|1.2|0.5|1|2023|88.7|77|1|99998499|4|16|4|2
2046|426|nba|PHI|2020|13|17.4|6.9|6.8|1.1|0.6|1|2027|84.8|81|1|77998578|8|9|5|2
2047|1216|nba|PHI|2020|3|14.3|7.2|6.9|1.6|0.6|1|2021|84.5|82|0|54694785|15|0|9|2
2048|235|nba|PHI|2020|14|21.4|6|3.4|1.3|0.4|1|2027|83.7|78|1|78887487|7|9|3|2
2049|623|nba|PHI|2020|12|19.5|6.8|3.5|0.9|0.8|0|2021|83.5|80|1|57788566|6|7|4|2
2050|244|nba|PHI|2020|14|16.2|5.3|4.3|1.8|0.5|1|2025|81.8|80|1|89987688|3|15|4|0
2051|1225|nba|PHI|2020|3|16|5.6|4.2|1.4|0.5|0|2026|80.9|76|1|88865477|6|13|4|3
2052|300|nba|PHI|2020|14|15.1|6.1|1.8|1.5|0.5|0|2025|78.6|80|0|24252662|9|10|3|2
2053|1226|nba|PHI|2020|7|15|3.4|4|0.8|0.2|0|2022|76.6|73|1|88743025|1|16|2|2
2054|1128|nba|PHI|2020|6|13.4|3.6|3.3|0.9|0.4|0|2026|74.5|77|1|56643134|7|16|2|3
2055|1227|nba|PHI|2020|7|11.1|3.7|3|1.6|0.4|0|2024|74.3|74|1|77732448|5|19|5|1
2056|1228|nba|PHI|2020|7|13|2.3|3.1|0.6|0.3|0|2021|71.9|77|1|56532013|5|10|2|2
2057|1229|nba|PHI|2020|6|9.5|3.8|1.7|1.3|0.8|0|2021|71.8|78|1|57522438|1|23|5|2
2058|1230|nba|PHI|2020|7|5.7|2.3|1.1|1.7|1.1|0|2022|67.2|77|0|12110422|11|16|8|2
2059|892|nba|PHX|1960|12|24.6|10.4|4.8|1.1|0.8|1|1970|88|80|0|25698899|12|0|2|2
2060|885|nba|PHX|1960|3|23.8|5.4|6.4|1.6|0.2|1|1969|86.9|73|0|65791499|11|0|3|3
2061|1095|nba|PHX|1960|6|21|6.9|4.8|1.4|0.2|1|1969|84.6|77|0|44693598|10|0|2|3
2062|1231|nba|PHX|1960|24|13.8|13.3|2.8|0.9|1.9|0|1969|84.1|82|0|33338943|13|0|3|3
2063|1232|nba|PHX|1960|24|11.6|12.3|1.9|0.8|1.8|0|1969|80.9|80|0|21106931|14|0|3|2
2064|12|nba|PHX|1960|24|12.8|11.7|2.7|0.9|0.9|1|1970|80.6|79|0|22316842|15|0|6|3
2065|1233|nba|PHX|1960|12|11.1|8.9|1.2|0.7|0.7|0|1969|74.2|79|0|00012710|10|0|1|2
2066|403|nba|PHX|1960|6|12.1|4|2.6|0.9|0.4|0|1969|72.7|77|0|11230121|11|0|2|4
2067|319|nba|PHX|1960|12|11.8|5.4|1.6|0.8|0.5|0|1969|72.1|79|0|00121220|11|0|1|3
2068|1234|nba|PHX|1960|16|8.2|5.5|1|0.7|1.1|0|1970|69|82|0|00003501|13|0|2|3
2069|1235|nba|PHX|1960|6|9.3|3.1|1.5|0.8|0.4|0|1969|66.6|77|0|00010000|12|0|2|2
2070|1236|nba|PHX|1960|3|7.8|1.9|2.8|1.2|0.2|0|1970|66.1|76|0|21220120|7|0|2|3
2071|1237|nba|PHX|1960|24|5.8|5|1.7|0.8|0.5|0|1969|65.2|79|0|00100210|11|0|1|1
2072|1238|nba|PHX|1960|4|8.3|2.8|0.7|0.7|0.4|0|1970|62.7|77|0|00000000|9|0|1|1
2073|1239|nba|PHX|1970|24|19|9.1|5.6|1.5|1.5|1|1976|88.7|81|0|75679898|7|0|5|2
2074|1234|nba|PHX|1970|16|20.2|12.4|3.5|1|2|0|1973|88.5|82|0|64469978|10|0|4|4
2075|192|nba|PHX|1970|3|25.4|4.3|5.2|1.9|0.4|1|1974|87.8|77|0|65692599|9|0|3|2
2076|1240|nba|PHX|1970|3|20.5|3.2|5.4|2.6|0.5|1|1976|86.5|76|1|99996597|11|6|6|4
2077|12|nba|PHX|1970|24|17.5|11.9|4.3|1.1|0.9|1|1972|86.1|79|0|54558887|13|0|8|4
2078|1241|nba|PHX|1970|6|23.6|4.7|4.3|1.9|0.3|1|1979|85.8|78|1|89997698|10|6|5|3
2079|892|nba|PHX|1970|12|20.9|9.1|4.5|1.1|0.7|1|1971|85.8|80|1|79898788|10|6|5|2
2080|1008|nba|PHX|1970|24|13.4|11.9|2.4|1.4|1|0|1975|84.1|79|0|33327872|12|0|4|1
2081|1095|nba|PHX|1970|6|21.9|3.9|4.1|1.3|0.2|1|1971|82.6|77|1|88885287|11|6|4|2
2082|17|nba|PHX|1970|24|17.3|9.4|1.7|0.7|0.7|1|1980|81.9|79|0|42128733|14|0|2|2
2083|827|nba|PHX|1970|8|12.4|9.9|1.8|1.4|1.1|0|1976|81.5|78|0|32214861|13|0|4|2
2084|309|nba|PHX|1970|3|17.8|4|4.7|1.4|0.2|0|1971|80.8|75|0|54571375|10|0|4|3
2085|317|nba|PHX|1970|6|14.6|6.3|3.1|1|0.3|0|1974|78.8|77|1|67754355|9|6|2|1
2086|1242|nba|PHX|1970|16|9.9|8.6|4.2|0.7|0.6|0|1975|78.7|82|0|01325722|9|0|3|2
2087|775|nba|PHX|1970|3|8.4|3|4.8|2.3|0.2|1|1978|75.3|76|1|87844469|8|6|9|4
2088|1243|nba|PHX|1980|1|20.4|4.2|12.2|1.7|0.3|1|1989|89.1|73|1|99966499|12|3|4|2
2089|406|nba|PHX|1980|24|21.1|9.9|3.1|1.1|2.4|1|1988|88.8|82|0|75469977|11|0|6|2
2090|846|nba|PHX|1980|24|25.7|8.4|2.9|1.1|0.7|1|1989|87.6|82|0|75479778|9|1|3|4
2091|202|nba|PHX|1980|3|19.5|5.1|4.6|1.3|0.7|1|1982|84.1|76|1|99885487|12|3|9|3
2092|17|nba|PHX|1980|24|18.8|9.6|2.5|0.8|0.5|1|1981|83.9|79|0|43338755|11|0|2|3
2093|1239|nba|PHX|1980|24|15.1|7.4|4.5|1.4|1|1|1982|83.8|81|0|44557784|7|0|6|3
2094|1241|nba|PHX|1980|6|23.6|3.1|4.6|1.2|0.1|1|1987|83.6|78|1|88896178|7|3|2|1
2095|1209|nba|PHX|1980|2|17.6|4.7|5|1.7|0.2|1|1990|83.1|76|1|88985487|8|3|5|3
2096|1104|nba|PHX|1980|24|16.5|10.4|2.8|0.7|0.6|1|1983|83.1|81|0|32338834|10|0|2|2
2097|1244|nba|PHX|1980|6|21.5|4.4|2.3|0.7|0.1|0|1989|80.3|79|1|67574135|8|4|1|2
2098|776|nba|PHX|1980|24|15.7|7.8|1.7|0.3|0.7|0|1988|79|85|0|31138702|10|0|0|0
2099|1245|nba|PHX|1980|1|14.2|3.2|4.7|1.7|0.1|0|1982|78.7|75|1|97835368|6|3|5|3
2100|1014|nba|PHX|1980|3|12.7|3|7.1|1.2|0.1|0|1988|78.7|75|0|42551153|10|1|3|3
2101|1246|nba|PHX|1980|6|6|3.6|1.8|0.7|0.9|0|1982|66.4|79|0|00010301|13|0|5|3
2102|729|nba|PHX|1990|12|25.6|12.2|5.1|1.6|1|1|1993|91.8|78|0|35798999|12|5|5|2
2103|137|nba|PHX|1990|3|16.9|6.8|10.8|2.3|0.4|1|1999|91.5|76|0|65883798|8|5|9|2
2104|1243|nba|PHX|1990|1|22.2|3.5|10.1|2.1|0.1|1|1991|89|73|1|99966499|12|3|5|1
2105|1052|nba|PHX|1990|28|17|8.9|2.8|1.4|0.5|1|1999|86.1|82|0|53487874|9|0|3|1
2106|1209|nba|PHX|1990|2|20.1|5|5.1|2|0.4|1|1992|85.9|76|1|99986698|7|5|6|4
2107|1159|nba|PHX|1990|7|16.9|5.8|5.3|1.6|0.6|1|2000|85.7|79|0|45683696|8|4|6|1
2108|849|nba|PHX|1990|24|17.9|6|3.3|0.9|1.2|1|1995|84.1|82|0|54358645|12|1|3|1
2109|612|nba|PHX|1990|28|16.4|4.5|2.6|1.5|1.2|1|1999|83.9|82|1|47676665|7|7|6|4
2110|533|nba|PHX|1990|24|15.1|7.6|1.3|1.2|1.7|1|1998|83.7|81|0|42127842|12|0|5|2
2111|846|nba|PHX|1990|24|19.9|6.4|2.6|0.9|0.7|1|1991|83.2|82|0|64358545|9|1|2|2
2112|973|nba|PHX|1990|6|17.3|5.9|3.3|1.6|0.5|1|1992|82.8|78|1|78875687|9|6|6|4
2113|901|nba|PHX|1990|14|19.1|6.5|1.7|1.1|0.4|1|1994|82.4|79|0|12263463|14|0|2|0
2114|480|nba|PHX|1990|28|14.7|9.2|1.7|0.9|0.5|1|1994|81.2|81|0|31145732|11|1|1|4
2115|258|nba|PHX|1990|7|15.9|2.5|3|1|0.2|0|1998|78.4|76|1|77653034|3|10|2|1
2116|421|nba|PHX|1990|6|13.5|3.7|1.5|1.1|0.3|0|1997|75.7|78|1|56432236|5|15|3|3
2117|1247|nba|PHX|1990|24|7.7|6.9|0.5|0.4|2|0|1991|73.4|82|0|00003702|19|0|5|3
2118|495|nba|PHX|2000|12|21.8|11.8|1.8|2|1.7|1|2006|91|79|1|67678995|10|7|6|3
2119|137|nba|PHX|2000|3|16.9|6.4|9.8|2.2|0.3|1|2001|90|76|0|65883698|7|7|9|3
2120|1117|nba|PHX|2000|24|26|8.9|1.6|1|1.6|1|2005|89.9|82|0|74259856|13|0|4|2
2121|122|nba|PHX|2000|3|20.8|3.4|8.3|1.9|0.1|1|2004|89.1|74|0|75792399|8|6|3|4
2122|483|nba|PHX|2000|3|18.8|4.2|10.5|0.8|0.2|1|2006|88.8|75|1|98987058|6|10|2|3
2123|283|nba|PHX|2000|30|13.3|6.9|6.2|0.7|1|0|2006|84.9|80|0|13565544|12|1|5|4
2124|899|nba|PHX|2000|16|17.8|8.4|1.7|0.7|1.4|1|2009|84.7|85|0|42149823|16|0|3|2
2125|55|nba|PHX|2000|6|16.7|4.7|4.4|1.1|0.3|1|2004|83.4|79|0|34573265|6|7|2|4
2126|612|nba|PHX|2000|28|16.4|4.1|2.9|1.1|1|1|2001|82.1|82|1|46676545|5|6|6|4
2127|1248|nba|PHX|2000|3|18.1|2.7|4|1.2|0.2|0|2007|81.8|75|1|98864156|9|13|3|2
2128|1159|nba|PHX|2000|7|12|4.4|4.1|1.5|0.4|1|2002|79.7|79|0|33461472|7|2|5|0
2129|280|nba|PHX|2000|6|16.4|4.5|1.9|1.1|0.4|0|2009|79.6|78|1|67553245|9|11|2|2
2130|600|nba|PHX|2000|14|13.1|5|2.9|0.9|0.8|1|2008|78.9|80|0|13352432|9|4|4|2
2131|1249|nba|PHX|2000|6|14.7|3.2|2.6|1|0.3|0|2006|77.8|77|1|78643136|2|15|6|2
2132|854|nba|PHX|2000|28|4.7|4.6|1.7|0.8|1.1|0|2002|68.5|80|0|00010411|23|0|5|3
2133|1250|nba|PHX|2000|16|6.6|5.2|0.9|0.6|0.4|0|2004|67.5|83|0|00002200|18|0|2|1
2134|1251|nba|PHX|2010|7|26.6|4.1|6.8|0.9|0.2|1|2019|87.2|77|0|65694079|6|10|0|2
2135|870|nba|PHX|2010|3|20.4|4|6.1|2|0.6|0|2016|87.2|73|1|98985588|7|8|5|1
2136|483|nba|PHX|2010|3|14.7|3.5|11.4|0.6|0.1|1|2011|86|75|1|86865025|4|8|1|3
2137|982|nba|PHX|2010|3|20.3|3.2|5.9|1.4|0.3|1|2014|85.4|76|1|98886388|9|9|3|3
2138|920|nba|PHX|2010|16|18.2|11.5|1.9|0.7|1.5|0|2020|85.4|84|0|43249924|13|0|3|2
2139|625|nba|PHX|2010|3|19.6|3.9|5.1|1.2|0.4|0|2016|84.3|74|1|99875267|5|13|2|0
2140|1252|nba|PHX|2010|16|15.4|10|0.9|0.7|1.5|0|2012|83.9|83|0|31019912|12|0|3|3
2141|452|nba|PHX|2010|3|13|4.7|8.8|1.4|0.2|0|2020|82.7|74|1|86965375|7|10|4|2
2142|300|nba|PHX|2010|14|18.7|6.4|1.5|1.3|0.7|0|2020|81.4|80|1|67565565|9|12|3|2
2143|1253|nba|PHX|2010|12|19.6|5.1|1.3|1|0.6|0|2018|80.8|80|0|13164343|10|2|1|0
2144|1254|nba|PHX|2010|24|15.3|6.2|2.3|1.2|0.5|0|2015|80.8|81|0|43336452|6|5|3|3
2145|1255|nba|PHX|2010|24|12.7|6.7|1.2|0.6|1|0|2011|77.9|84|1|36316608|2|17|3|1
2146|1256|nba|PHX|2010|14|12.7|4.6|1.7|0.8|0.3|0|2012|75.4|78|1|35321123|6|10|2|2
2147|760|nba|PHX|2010|30|9.4|6.5|1.7|1.4|0.3|0|2014|75.1|77|0|01210541|10|10|5|4
2148|1257|nba|PHX|2010|16|9|7.6|1.2|0.5|0.8|0|2016|73.7|84|0|00005700|12|0|1|2
2149|624|nba|PHX|2010|12|10.4|4.8|1.6|0.8|0.2|0|2015|72|80|1|35321113|4|13|2|3
2150|160|nba|PHX|2020|12|27.1|6.6|5|0.9|1.2|1|2024|88.4|83|1|79899669|3|9|3|2
2151|1251|nba|PHX|2020|7|27.1|4.5|6.9|0.9|0.4|1|2024|87.4|77|1|99997179|4|10|2|2
2152|752|nba|PHX|2020|1|14.7|4.4|10.8|1.9|0.3|1|2022|86.2|72|0|75742585|0|9|6|2
2153|920|nba|PHX|2020|16|18|10|1.7|0.6|0.8|0|2023|82.6|84|0|42139823|8|0|2|2
2154|1258|nba|PHX|2020|16|10.9|11|4|1.1|1.1|0|2024|82.4|83|0|13437952|14|4|5|2
2155|1259|nba|PHX|2020|7|18.2|4.4|5|1|0.5|1|2024|81.4|76|1|88875266|6|10|3|1
2156|165|nba|PHX|2020|14|17.2|4.3|3.6|1.2|0.8|0|2023|80.5|78|1|78875466|4|11|6|4
2157|296|nba|PHX|2020|12|13.9|7.2|3.1|0.9|0.6|0|2027|79.1|79|0|14354543|6|15|3|3
2158|772|nba|PHX|2020|14|20.2|3.6|1.8|1|0.2|0|2026|78.1|79|1|68564145|2|12|2|2
2159|1042|nba|PHX|2020|7|16.5|3|3.8|1.4|0.3|0|2026|78.1|75|1|99864269|2|22|4|2
2160|1260|nba|PHX|2020|3|12.7|4.1|4.6|1.2|0.2|0|2026|76.3|73|1|99844248|1|22|4|2
2161|1261|nba|PHX|2020|3|10.8|3|4.9|0.7|0.3|0|2022|73.6|74|1|66633013|5|11|3|1
2162|240|nba|PHX|2020|12|9.4|5.3|1.9|1.4|0.4|0|2022|72.9|78|1|46521447|1|22|6|2
2163|169|nba|PHX|2020|14|9.8|4.8|2.7|1.1|0.4|0|2026|72.4|78|1|68733238|1|23|4|4
2164|167|nba|PHX|2020|28|12.5|4.1|1.5|0.9|0.2|0|2022|71.9|80|1|47432116|3|21|3|2
2165|1262|nba|PHX|2020|24|6.5|5.1|3.4|0.5|0.8|0|2027|70.1|83|0|01212400|13|0|4|3
2166|837|nba|POR|1970|24|18.6|14.4|3.8|1|3.2|1|1977|90.8|83|0|64469967|11|0|9|0
2167|193|nba|POR|1970|24|23.8|10.9|5.5|1.2|0.8|1|1973|89.3|80|0|75689899|10|0|3|3
2168|1104|nba|POR|1970|24|20.4|10.4|3.1|1|1.2|1|1979|86.7|81|0|64469877|9|0|8|2
2169|884|nba|POR|1970|24|15.9|12.3|3.2|1|1.9|0|1971|85.6|83|0|44449954|11|0|4|2
2170|1263|nba|POR|1970|3|24.9|3.5|4.4|1.3|0.2|1|1973|85|76|0|54591288|7|0|2|2
2171|1264|nba|POR|1970|24|18.5|9|3.7|0.7|0.7|0|1979|84|82|0|53458746|10|0|2|3
2172|1265|nba|POR|1970|24|13.4|11.8|1.8|0.8|1.9|0|1973|83|79|0|22117932|13|0|3|2
2173|194|nba|POR|1970|24|13.4|10.5|2.1|0.9|1.6|1|1980|82.7|80|0|22217842|20|0|8|2
2174|1266|nba|POR|1970|16|11.7|10.6|3.5|1|1.7|0|1972|82.5|82|0|23437942|9|0|3|2
2175|897|nba|POR|1970|24|14.7|8.3|2.4|0.9|1.8|0|1979|82.5|82|0|33238832|10|0|4|0
2176|391|nba|POR|1970|4|16.4|7.5|4.1|1|0.4|1|1974|82.3|79|1|67877565|8|6|2|2
2177|1207|nba|POR|1970|3|15.9|3.4|4.7|1.9|0.4|1|1978|81.1|75|0|44560474|9|0|9|2
2178|1267|nba|POR|1970|6|12.7|5.6|3.5|1.4|0.7|0|1978|78.8|78|1|67754577|10|6|8|2
2179|1268|nba|POR|1970|6|9.7|3.8|4|2.7|0.4|0|1974|78|77|0|22440672|9|0|6|2
2180|1269|nba|POR|1970|2|15.7|2.6|2.6|1.2|0.6|0|1980|76.7|76|1|77653245|8|3|3|3
2181|712|nba|POR|1970|1|12.6|3.5|4.7|1.4|0.2|0|1971|76.5|73|0|42410252|11|0|3|3
2182|730|nba|POR|1980|2|27.2|7.9|5.8|2.7|0.7|1|1989|91.4|79|0|65794899|10|2|6|3
2183|897|nba|POR|1980|24|20.8|11.7|4|0.9|1.4|0|1982|88.6|82|0|64469968|10|0|3|3
2184|1054|nba|POR|1980|3|17.7|4.5|9.5|1.8|0.1|1|1989|86.2|75|1|98986498|8|6|4|4
2185|1270|nba|POR|1980|12|19.2|8.3|3.1|1.6|0.8|0|1988|85.5|79|0|24486796|11|0|4|3
2186|523|nba|POR|1980|12|26.9|3.2|2.8|0.7|0.2|1|1987|83.5|80|1|67686037|12|3|0|1
2187|94|nba|POR|1980|12|20.4|7.5|2.1|0.8|0.4|1|1983|82.7|78|0|12265455|16|0|1|2
2188|111|nba|POR|1980|24|11.8|8.6|2.6|0.6|2.5|0|1986|82|85|0|22227812|10|0|5|0
2189|1271|nba|POR|1980|3|21.7|2.1|2.9|1.7|0.2|1|1983|81.5|78|1|88784386|13|3|4|2
2190|121|nba|POR|1980|1|16.1|2.4|7.1|1.2|0.1|0|1982|80.9|73|0|53531155|8|1|1|3
2191|1272|nba|POR|1980|24|16.8|7.2|2|0.6|1|1|1987|80.6|82|0|42138623|16|0|2|1
2192|1273|nba|POR|1980|16|18.1|8|0.8|0.7|0.6|1|1989|80.5|84|0|41039712|11|0|0|3
2193|410|nba|POR|1980|8|15.6|7.8|1.9|0.8|0.4|0|1984|79.4|79|0|31114532|17|0|2|1
2194|1274|nba|POR|1980|3|12.5|2.5|6.2|2.1|0.1|0|1983|79.1|73|0|43650363|10|0|5|1
2195|525|nba|POR|1980|24|9.7|7.6|1.5|0.3|1.7|0|1983|75.8|82|0|00004701|9|0|3|3
2196|1200|nba|POR|1980|24|4.2|5.2|1|0.4|1.3|0|1988|65.4|83|0|00002501|10|0|4|3
2197|730|nba|POR|1990|2|25|6.6|6.7|1.8|0.9|1|1992|90.3|79|1|99998799|10|7|6|2
2198|1275|nba|POR|1990|3|18.9|5|8.8|1.9|0.1|0|1995|88.1|75|0|65792598|9|4|5|2
2199|126|nba|POR|1990|1|17.5|4.4|7.1|2|0.2|1|1997|86.9|73|1|98955487|10|10|5|2
2200|1276|nba|POR|1990|16|16|10|3|0.9|1.1|0|1998|86|87|0|43359944|11|4|5|2
2201|612|nba|POR|1990|28|20.1|6.7|1.9|1.4|1.4|1|1994|85.6|82|0|74388774|9|1|5|4
2202|1054|nba|POR|1990|3|17|3.5|8|2|0.1|1|1991|84.9|75|1|98986488|9|11|6|2
2203|610|nba|POR|1990|24|16.4|7|1.8|1.1|1.3|1|2000|83.3|83|0|43238742|8|1|5|2
2204|45|nba|POR|1990|6|19.7|4.7|3.1|0.7|0.3|0|1998|83.1|77|0|34362135|4|10|1|2
2205|331|nba|POR|1990|14|12.5|6.3|5|1.4|0.5|1|2000|82.4|80|0|24563573|8|10|8|3
2206|1270|nba|POR|1990|12|14.8|6.6|3.1|1.4|1|0|1991|82|79|0|14464673|11|0|5|2
2207|108|nba|POR|1990|24|11.7|9.4|1.2|0.6|0.6|1|1991|77.4|80|0|10004710|19|0|9|4
2208|1273|nba|POR|1990|16|15.8|6.6|1.1|0.4|0.4|1|1991|77.1|84|0|20028402|8|0|1|3
2209|1277|nba|POR|1990|24|5.5|9.3|0.4|0.5|1.5|0|1995|73.4|83|0|00004801|12|0|3|2
2210|1278|nba|POR|1990|14|10.4|4.6|1.4|0.9|0.6|0|1994|72.6|80|0|00020310|6|0|4|3
2211|1279|nba|POR|1990|24|6|4.1|0.5|0.5|0.3|0|1993|62|81|0|00000100|11|0|2|2
2212|857|nba|POR|2000|24|23.6|10.1|2.2|0.8|0.2|1|2007|87.9|81|0|52259757|9|1|1|2
2213|610|nba|POR|2000|24|19.2|7.8|2.8|1.2|1.8|1|2001|87.7|83|0|75469865|7|4|5|2
2214|1280|nba|POR|2000|6|22.6|4.7|5.1|1.1|0.3|1|2009|86.9|78|1|77896289|9|5|3|2
2215|1281|nba|POR|2000|24|18.1|7.5|1.9|1|1|1|2009|84.2|83|0|53248643|7|0|3|2
2216|1282|nba|POR|2000|6|17|6|2.8|1.5|0.3|0|2002|83.3|77|0|34461574|9|5|4|2
2217|52|nba|POR|2000|28|16.8|7.3|2.1|0.9|0.5|1|2005|82.6|81|0|42266543|11|1|2|2
2218|1283|nba|POR|2000|1|15.8|3.8|5.7|1.1|0|0|2005|82.4|70|1|98835156|4|14|2|3
2219|331|nba|POR|2000|14|10.6|5.2|5.9|1.6|0.6|1|2002|82|80|0|24663672|7|9|6|2
2220|1210|nba|POR|2000|24|7.3|7.3|0.6|0.8|4.4|1|2004|81.5|82|0|00003802|11|0|8|2
2221|1284|nba|POR|2000|7|13.6|3.6|4.5|1.3|0.1|0|2004|80.2|77|0|44561263|4|14|3|1
2222|792|nba|POR|2000|24|9.5|8.8|1.2|0.8|1.1|1|2002|78|83|0|10005811|14|0|3|3
2223|1285|nba|POR|2000|1|11|2.5|5|1|0.1|0|2009|76.1|75|1|87715035|3|16|3|2
2224|1286|nba|POR|2000|12|13.3|4.6|1.3|0.7|0.8|0|2008|76|81|0|01032310|4|3|3|2
2225|1287|nba|POR|2000|14|11.6|3.9|2|1.5|0.3|0|2005|75.8|77|0|11230440|18|1|4|2
2226|1288|nba|POR|2000|16|6.4|7.7|1|0.3|2.1|0|2005|74.8|85|0|00005802|20|0|5|1
2227|1289|nba|POR|2000|6|10.7|3.9|1.2|0.6|0.4|0|2008|70.8|79|1|36211104|4|16|2|2
2228|1039|nba|POR|2010|3|30|4.3|8|1.1|0.3|1|2020|89.8|74|1|99997189|8|16|2|3
2229|1281|nba|POR|2010|24|23.2|11.1|2.6|0.9|1|1|2014|89.1|83|0|74369968|5|0|3|2
2230|979|nba|POR|2010|16|15.5|13.5|1.2|0.4|2.9|0|2020|86.3|84|0|31029912|15|0|4|2
2231|1258|nba|POR|2010|16|15.6|10.4|3.2|1|1.4|0|2019|84.6|83|0|33449954|15|1|5|1
2232|84|nba|POR|2010|3|23|3.6|3.6|0.9|0.5|0|2017|84|75|1|89774147|5|10|2|3
2233|286|nba|POR|2010|14|14.3|5.6|4.9|1.2|1.1|0|2013|83.8|79|1|79876678|5|17|4|3
2234|427|nba|POR|2010|3|12.7|3.7|7|1.4|0.1|0|2011|82|75|0|43661263|7|1|4|4
2235|278|nba|POR|2010|14|13.3|6.6|2.7|1.5|0.6|1|2012|81.5|79|0|23352672|14|7|6|2
2236|301|nba|POR|2010|24|11.1|8|4|0.9|1.2|0|2017|81.2|84|0|22436732|17|0|5|4
2237|439|nba|POR|2010|24|12.7|10.4|1.1|0.6|0.6|0|2013|80.3|81|0|10006810|16|0|1|2
2238|497|nba|POR|2010|6|15.9|3.7|2.3|1.3|0.2|0|2015|78.6|77|1|89753258|4|19|5|3
2239|376|nba|POR|2010|16|11.1|8.5|0.9|0.3|1.7|0|2014|78.4|85|0|10007801|16|0|3|2
2240|1080|nba|POR|2010|12|9.3|7.6|1.2|1.1|0.6|0|2018|74.8|81|1|36423626|6|19|4|2
2241|1175|nba|POR|2010|12|10|4.4|1.1|1.1|0.9|0|2017|72.7|79|0|02110421|14|10|3|2
2242|1219|nba|POR|2010|6|9|3.8|3.2|0.8|0.4|0|2017|71.8|78|0|11230120|5|7|3|2
2243|1290|nba|POR|2010|24|6.5|7.4|1.1|0.7|0.9|0|2016|71.5|81|0|00002601|21|0|4|2
2244|1039|nba|POR|2020|3|32.2|4.8|7.3|0.9|0.3|1|2023|89.8|74|1|99997169|6|18|2|1
2245|1291|nba|POR|2020|14|24.2|6.9|6.7|0.8|0.6|1|2026|87.3|80|0|45697579|8|12|4|2
2246|84|nba|POR|2020|3|23.1|3.9|4.7|0.9|0.4|0|2021|83.9|75|1|99887158|3|15|2|2
2247|1258|nba|POR|2020|16|15|11.1|2.8|1.1|0.6|0|2022|83.3|83|0|33348853|14|3|3|1
2248|920|nba|POR|2020|16|16.7|11.1|1.6|1|0.8|0|2024|83.2|84|0|42239943|7|0|3|1
2249|1292|nba|POR|2020|16|11.2|11.3|2.1|0.6|2.3|0|2027|82.6|86|1|16418917|13|10|6|3
2250|1293|nba|POR|2020|3|22.6|3.6|5.5|0.5|0.1|0|2024|82.2|75|1|99887038|4|16|0|2
2251|631|nba|POR|2020|12|20.5|4.5|2.4|0.8|0.8|0|2023|80.9|79|1|68677346|7|13|1|1
2252|1294|nba|POR|2020|7|20.8|4.3|2.6|1.4|0.1|0|2026|80.6|77|1|88774376|6|11|3|1
2253|248|nba|POR|2020|7|16.3|4.6|6.1|1|0.1|1|2026|80.3|76|1|89976166|4|17|6|2
2254|1295|nba|POR|2020|1|14|3.1|5.4|0.8|0.2|0|2024|76.4|75|0|54421023|6|11|0|1
2255|1296|nba|POR|2020|24|11.3|5.8|2.2|1.5|0.6|0|2025|76|79|1|36613667|8|16|8|3
2256|1222|nba|POR|2020|14|8.5|6.7|1.7|1.4|1.2|0|2021|75.5|79|1|46523748|5|23|6|3
2257|1297|nba|POR|2020|28|8.9|7.1|1|0.6|0.3|0|2024|70.2|79|0|00001400|11|9|1|2
2258|1298|nba|POR|2020|14|5.8|3.6|1.4|0.9|0.4|0|2026|63.6|80|0|00010110|11|14|4|2
2259|1004|nba|SAC|1960|3|31.4|9.9|11|2.1|0.2|1|1964|93.8|77|1|99998899|13|6|5|2
2260|645|nba|SAC|1960|24|18.3|18.4|4.1|1.1|1.2|1|1969|88.8|80|0|64559987|11|0|2|2
2261|997|nba|SAC|1960|24|19.8|13|2.4|0.9|1.6|1|1962|84.4|80|0|64349966|14|0|3|3
2262|1299|nba|SAC|1960|6|25.3|8.5|2.8|0.9|0.5|1|1961|83.9|78|0|24383678|13|0|2|3
2263|1300|nba|SAC|1960|6|22.8|6.5|2.2|0.8|0.6|1|1970|82.2|77|0|23262446|14|0|3|2
2264|1301|nba|SAC|1960|24|16.3|9|2.7|0.9|1.4|0|1969|82.2|81|0|43338844|8|0|2|3
2265|705|nba|SAC|1960|24|15.6|10.8|1.4|0.8|0.8|1|1970|80.1|77|0|31107832|17|0|3|3
2266|1302|nba|SAC|1960|2|15.8|4.7|4.6|1.4|0.2|0|1962|78.3|76|0|33561374|8|0|3|2
2267|1303|nba|SAC|1960|2|18.4|3.6|3.2|1.2|0.2|1|1966|78.1|73|1|87753155|9|6|3|3
2268|311|nba|SAC|1960|12|14.3|11.1|1.3|0.7|0.7|1|1963|77.3|80|0|01134821|14|0|2|4
2269|576|nba|SAC|1960|8|17.4|7.4|1.2|0.7|0.5|0|1968|76.6|79|0|41115522|14|0|1|2
2270|887|nba|SAC|1960|12|9.4|6.9|1.3|0.7|0.5|0|1963|69|77|0|00000410|16|0|2|3
2271|398|nba|SAC|1960|16|7.6|4.9|0.6|0.7|1|0|1969|66.6|83|0|00002501|14|0|1|2
2272|1304|nba|SAC|1960|24|5.9|5|1|0.7|0.9|0|1963|64.1|81|0|00001401|10|0|2|3
2273|92|nba|SAC|1970|1|34|2.8|11.4|2.1|0.2|1|1973|93|73|1|99976399|11|6|3|2
2274|1305|nba|SAC|1970|16|11.5|14.2|5.3|1.7|2.1|1|1975|88.5|82|0|24648983|9|0|6|4
2275|324|nba|SAC|1970|3|16|7.1|10.1|2|0.2|1|1971|87.1|73|1|98976698|11|6|8|3
2276|1306|nba|SAC|1970|6|22.2|3.9|4.1|1.5|0.2|0|1977|84.2|74|1|88884387|7|6|2|4
2277|1307|nba|SAC|1970|1|15.9|2.3|8.6|2.2|0.1|0|1979|83.6|74|1|98946388|10|6|4|3
2278|116|nba|SAC|1970|2|22.7|4|2.5|1.7|0.3|1|1980|83.3|75|0|44370475|10|0|4|2
2279|515|nba|SAC|1970|1|17|3.3|4.4|2.8|0.2|0|1977|83.2|74|1|98844488|9|6|8|2
2280|1300|nba|SAC|1970|6|22.9|6.1|2.2|0.8|0.5|1|1971|82.4|77|0|23262346|11|0|2|3
2281|208|nba|SAC|1970|6|19|5.7|2.1|1.2|0.7|1|1980|81.6|79|1|78665465|12|3|8|3
2282|580|nba|SAC|1970|3|19.8|2.8|4.2|1.1|0.1|1|1974|81|75|1|88874156|7|6|1|3
2283|705|nba|SAC|1970|24|16.7|8.7|1.2|0.7|0.7|1|1971|79.1|77|0|31106622|16|0|2|2
2284|1308|nba|SAC|1970|6|15.5|4.2|2.2|1.8|0.4|0|1974|78.8|77|1|77653578|9|6|4|4
2285|1309|nba|SAC|1970|24|13|8.5|1|0.8|1.1|0|1977|78.5|83|0|21017710|10|0|2|2
2286|1310|nba|SAC|1970|8|13.4|7.8|1.3|1.3|0.2|0|1979|77.4|79|0|21112650|10|0|3|3
2287|1311|nba|SAC|1970|6|9.1|3.1|5.1|1.4|0.2|0|1973|73.8|77|1|67843257|6|6|2|2
2288|605|nba|SAC|1980|24|20.8|10.2|3.2|0.8|0.7|1|1988|86.2|82|0|64369857|10|0|2|4
2289|110|nba|SAC|1980|28|20.2|8.5|1.9|1.2|1.6|0|1982|85.9|81|0|74278864|10|0|4|1
2290|33|nba|SAC|1980|3|18.3|3.7|9.6|1.4|0.2|1|1986|85.5|78|1|98997388|9|3|2|2
2291|1312|nba|SAC|1980|1|20.1|2.8|8.1|1.7|0.1|0|1983|85.2|73|1|98966288|10|3|3|2
2292|116|nba|SAC|1980|2|24.6|3.6|3.3|1.3|0.3|1|1981|84.4|75|0|44481277|13|0|3|2
2293|723|nba|SAC|1980|12|16.6|8.2|4.6|0.7|0.9|0|1990|84.1|79|0|13476656|12|1|6|2
2294|789|nba|SAC|1980|24|22.3|7.5|1.4|0.7|0.7|0|1990|84|81|0|62138634|10|0|1|3
2295|107|nba|SAC|1980|3|15.4|4.5|7.9|1.7|0.4|0|1983|84|75|0|54772585|8|2|3|2
2296|203|nba|SAC|1980|3|17.9|4.3|6|1.5|0.2|1|1990|83.5|77|1|98986487|6|8|4|2
2297|1307|nba|SAC|1980|1|17.5|1.9|8.8|1.5|0.1|0|1981|83.5|74|1|98957276|9|3|2|2
2298|1244|nba|SAC|1980|6|22.9|5|3.3|1|0.3|0|1985|83.4|79|1|88786267|9|3|1|4
2299|733|nba|SAC|1980|1|17.3|2.8|7.7|1.3|0.1|0|1989|82.6|75|0|64652176|8|3|2|2
2300|788|nba|SAC|1980|24|11.8|10.4|1.6|1.2|1.6|0|1985|81.8|82|0|22216941|15|0|4|3
2301|1313|nba|SAC|1980|12|14.9|9.7|1.5|1.3|0.5|0|1981|81.5|78|0|12243762|18|0|3|2
2302|847|nba|SAC|1980|6|18.2|3.1|3.1|1.7|0.7|0|1983|81.1|77|0|34471574|12|0|5|3
2303|1314|nba|SAC|1980|12|12.3|6.1|2.2|1.2|1|0|1989|77.9|79|1|47644657|7|11|4|3
2304|614|nba|SAC|1990|24|20|13|4.1|1.4|2.1|1|1999|92.2|82|0|75579998|8|1|5|2
2305|665|nba|SAC|1990|6|25.9|3.9|4.2|1.5|0.3|1|1997|88.2|77|1|99996488|6|10|3|2
2306|1315|nba|SAC|1990|6|17.1|8.1|4.3|1.7|1.7|0|1992|87.1|79|0|35584896|11|0|6|2
2307|272|nba|SAC|1990|16|14.3|10|4.3|0.9|1|1|1999|86.5|85|0|23459944|9|2|4|4
2308|789|nba|SAC|1990|24|20|7.7|2|0.7|0.8|0|1991|83.5|81|0|53248634|8|0|2|1
2309|1316|nba|SAC|1990|14|16.4|4.5|4.1|1.6|0.8|0|1995|83.3|80|1|67886685|8|9|5|2
2310|616|nba|SAC|1990|12|17.7|5.6|2.9|1|0.6|0|1998|83.3|79|0|13374354|10|0|2|3
2311|39|nba|SAC|1990|28|20.1|5.5|2.5|0.6|1.3|0|1991|83.1|81|0|63277535|9|0|2|2
2312|36|nba|SAC|1990|1|16|2.9|7.1|1.6|0.3|0|1992|82.9|66|1|98946377|8|6|3|2
2313|938|nba|SAC|1990|1|12.8|3.1|6|1.9|0|0|1999|82.3|73|0|65621363|4|17|4|3
2314|603|nba|SAC|1990|16|12.5|9.4|2.2|0.6|1|0|1997|81.7|84|0|11128812|9|0|2|3
2315|975|nba|SAC|1990|28|14.4|7|1.6|0.5|1.3|0|1996|80.4|81|0|31135611|11|0|2|1
2316|672|nba|SAC|1990|12|10.5|7.5|2.8|1.2|0.5|0|1998|79.3|81|0|02342641|8|3|4|2
2317|1317|nba|SAC|1990|28|6.6|9.5|2.4|1|0.7|0|1997|77.3|80|0|11222730|19|0|4|2
2318|1318|nba|SAC|1990|16|8|7.3|0.7|0.6|2.7|0|1992|76.8|84|0|00005802|16|0|5|1
2319|1319|nba|SAC|1990|12|9.4|6.1|1.6|1.2|0.3|0|1992|73.1|80|0|00120430|9|0|2|1
2320|614|nba|SAC|2000|24|27.1|11.1|4.2|1.3|1.7|1|2001|93|82|0|85689999|7|0|5|1
2321|61|nba|SAC|2000|1|19.6|4.2|6.8|1.6|0.4|0|2005|87.5|73|1|98955488|5|9|3|2
2322|344|nba|SAC|2000|14|20.5|5.8|3.5|2.3|0.7|1|2008|87.3|79|1|78897797|9|7|6|1
2323|800|nba|SAC|2000|12|24.2|6.3|2.1|1.3|0.2|1|2004|87.2|82|1|89788578|6|13|2|2
2324|945|nba|SAC|2000|7|20.1|5.3|5.8|1.5|0.4|0|2010|87.1|78|0|55693598|14|4|4|2
2325|360|nba|SAC|2000|24|15.6|9.3|3.9|1.2|1.2|1|2005|86.6|83|0|44558864|11|1|5|2
2326|754|nba|SAC|2000|7|24.6|3.6|2.7|1.2|0.2|0|2009|85.3|79|1|88785276|5|11|1|1
2327|1282|nba|SAC|2000|6|13.6|7.7|2.8|1.8|0.5|0|2006|83.3|77|0|23451782|13|2|5|1
2328|741|nba|SAC|2000|6|17.8|3.9|3.4|1.2|0.5|0|2005|82.6|76|1|89764266|4|12|2|2
2329|272|nba|SAC|2000|16|11.1|8.4|3.7|1|1.2|1|2002|82.5|85|0|12437832|13|0|5|4
2330|1028|nba|SAC|2000|6|18.3|4.2|3.7|1.1|0.2|0|2009|82.5|78|1|77775265|8|9|2|4
2331|1320|nba|SAC|2000|7|12.3|4.4|3.6|2.3|0.6|0|2001|81.6|78|1|66753687|8|10|8|2
2332|1321|nba|SAC|2000|3|15.2|3.7|3.1|1.2|0.1|0|2003|79.4|73|1|76642145|8|10|4|1
2333|1322|nba|SAC|2000|3|12.9|2.8|4.7|1.1|0.1|0|2010|77.9|75|0|43440132|5|7|3|2
2334|1323|nba|SAC|2000|6|12.7|3.4|2.3|1.2|1|0|2009|77.5|79|1|56542446|6|11|3|1
2335|746|nba|SAC|2000|28|9.1|7.5|2|0.9|0.5|0|2006|76.4|79|0|10122520|13|0|3|2
2336|685|nba|SAC|2010|24|27.8|10.6|4.8|1.4|1.3|1|2017|92|82|1|69989999|9|8|6|2
2337|220|nba|SAC|2010|3|11.9|6|11.7|2|0.1|1|2016|87.5|73|0|54751584|9|7|6|2
2338|1324|nba|SAC|2010|1|21.1|3.8|6.8|1.5|0.5|1|2020|85.7|75|0|75762488|8|7|3|2
2339|936|nba|SAC|2010|12|21.1|5.9|3.7|1|0.6|0|2015|85.6|80|1|57788377|5|6|2|1
2340|945|nba|SAC|2010|7|17.8|4.8|5.6|1.5|0.5|0|2011|85.6|78|0|55683597|8|5|4|1
2341|232|nba|SAC|2010|1|20.3|2.9|6.3|1.3|0.1|1|2014|85.1|69|1|98955168|5|11|3|2
2342|813|nba|SAC|2010|1|16.1|3.2|5.6|1.5|0.3|0|2015|82.8|72|1|97834365|7|9|4|2
2343|1325|nba|SAC|2010|7|18.7|3.7|1.9|1.4|0.2|0|2012|81.4|76|1|77652356|7|12|2|2
2344|699|nba|SAC|2010|6|20.7|5|2.5|0.7|0.4|0|2019|80.8|76|1|89765137|5|15|1|4
2345|1322|nba|SAC|2010|3|13.7|3.4|4.9|1.2|0.1|0|2011|79.6|75|0|43551153|5|7|3|2
2346|1326|nba|SAC|2010|24|12.8|7|2.4|1.1|0.9|0|2018|79.5|84|0|22236632|13|0|3|2
2347|85|nba|SAC|2010|6|15.1|3.4|3.4|1|0.2|0|2020|76.4|77|1|78754147|3|19|3|2
2348|1327|nba|SAC|2010|24|10.9|6.7|1|0.6|0.7|0|2013|75.1|83|0|10004500|9|0|1|4
2349|1328|nba|SAC|2010|12|11.8|5.9|1.4|0.8|0.2|0|2016|74.1|81|1|36323313|8|14|2|2
2350|1329|nba|SAC|2010|7|12.1|2.9|1.7|0.9|0.2|0|2015|72.1|75|1|46410014|6|15|2|2
2351|806|nba|SAC|2020|24|19.4|13.7|8.2|0.9|0.6|1|2024|89.8|82|0|65789979|13|2|5|2
2352|1324|nba|SAC|2020|1|26.6|4.6|5.6|2|0.4|1|2024|87.9|75|1|99977699|3|12|5|2
2353|1330|nba|SAC|2020|1|25.2|3.5|7.2|0.8|0.2|0|2027|85.9|74|0|85662059|2|13|0|2
2354|816|nba|SAC|2020|3|14.3|3.9|7.4|1.7|0.7|1|2022|83.2|77|1|99977588|3|14|4|2
2355|378|nba|SAC|2020|14|22.2|3.9|4.4|0.8|0.4|1|2025|82.5|78|0|35484158|1|6|2|4
2356|564|nba|SAC|2020|3|15.2|5.4|6.7|1.3|0.2|1|2026|81.7|76|1|98976376|3|15|2|2
2357|1331|nba|SAC|2020|7|17.2|3.8|5.6|0.9|0.6|0|2025|80.8|75|0|55572246|4|15|2|2
2358|368|nba|SAC|2020|7|22.4|3.5|3.8|0.6|0.1|1|2025|80.7|77|1|99876037|6|14|1|1
2359|1332|nba|SAC|2020|16|14.2|8.3|1.7|0.6|1.6|0|2021|80.5|81|0|21118712|11|0|3|1
2360|496|nba|SAC|2020|12|16.1|6.6|3.5|0.7|0.2|0|2021|79.5|79|1|56665344|8|13|1|4
2361|699|nba|SAC|2020|6|16.6|4.7|3.6|0.9|0.4|0|2021|79.2|76|1|89855147|2|23|1|4
2362|1333|nba|SAC|2020|12|15.2|5.5|1.7|1|0.8|0|2024|77.6|80|1|58545437|3|17|2|2
2363|87|nba|SAC|2020|6|15.2|3.3|2.9|1.1|0.3|0|2023|75.9|78|1|78754147|3|19|3|2
2364|990|nba|SAC|2020|3|11.5|2.2|4.2|0.7|0.3|0|2022|72.4|72|0|33320011|5|12|1|3
2365|1334|nba|SAC|2020|7|8.3|2.7|1.5|1.5|0.8|0|2025|69.2|76|1|46410327|2|23|6|2
2366|1335|nba|SAC|2020|24|6.5|4.6|1.2|0.6|0.3|0|2025|64.2|81|1|15200103|4|21|2|2
2367|1336|nba|SAS|1970|6|33.1|5.2|2.6|1.4|1|1|1980|89.7|79|1|89797688|13|3|2|4
2368|1337|nba|SAS|1970|12|21.9|11.3|2.9|2.1|0.8|1|1977|88.9|81|1|79899998|9|6|4|3
2369|1338|nba|SAS|1970|24|15.8|8.4|2.7|0.5|2.4|0|1978|83.8|83|0|33238823|10|0|4|4
2370|1339|nba|SAS|1970|3|10.3|3.3|5.8|2.3|0.6|0|1977|79.8|76|1|88855578|9|6|6|2
2371|1340|nba|SAS|1970|3|17.7|2.2|4.5|0.8|0.2|0|1980|78.2|73|1|87754024|14|3|1|1
2372|1341|nba|SAS|1970|12|10.6|5.6|4.4|0.9|0.3|0|1980|75.9|80|0|01452232|9|0|2|3
2373|1342|nba|SAS|1970|6|11.4|4.2|2.9|1.1|0|0|1977|73.3|79|0|11340141|8|0|2|3
2374|1009|nba|SAS|1970|12|10.7|4.7|2.3|0.7|0.1|0|1980|71|81|1|36432113|9|3|1|3
2375|1343|nba|SAS|1970|24|8.4|4.5|1.8|1.1|0.7|0|1977|70.9|82|0|11101420|7|0|3|3
2376|1344|nba|SAS|1970|24|6.3|5.3|3|1|0.6|0|1980|70.6|81|0|01211320|14|0|4|3
2377|1345|nba|SAS|1970|24|7.5|4.7|1.5|0.5|1.6|0|1979|70.4|82|0|00002501|9|0|4|2
2378|1346|nba|SAS|1970|1|9.1|1.5|3.5|1.1|0.2|0|1978|68.9|72|0|21300020|7|0|3|4
2379|532|nba|SAS|1970|3|6.2|1.4|2.9|0.8|0.1|0|1980|62.4|73|0|10210000|6|3|2|2
2380|1347|nba|SAS|1980|16|24.3|12|2|1.7|3.9|1|1990|92.5|85|0|85379987|14|0|8|3
2381|1012|nba|SAS|1980|2|19.6|6.1|6.8|3|0.8|1|1988|88.9|76|0|55793798|8|2|8|3
2382|1336|nba|SAS|1980|6|32.3|5|2.4|1|0.6|1|1982|88.4|79|1|78686367|12|3|2|3
2383|836|nba|SAS|1980|24|22.4|8.4|2.7|1.4|0.6|1|1990|86.6|81|0|74469787|9|1|3|3
2384|321|nba|SAS|1980|16|18|12|1.5|0.5|2.3|1|1983|86.4|86|0|42139913|18|0|6|3
2385|1348|nba|SAS|1980|1|12.8|4.6|10|2.8|0.2|0|1985|85.5|73|0|64731584|8|3|6|1
2386|1349|nba|SAS|1980|6|18.6|5.1|4.6|1.9|0.8|0|1989|84.7|79|0|45693796|9|0|5|3
2387|392|nba|SAS|1980|4|23.3|7.2|1.2|0.8|0.9|1|1984|84.3|79|0|13164544|8|0|1|2
2388|1275|nba|SAS|1980|3|14.2|4.3|8|1.8|0.2|0|1990|83.5|75|0|54671484|9|1|5|3
2389|1022|nba|SAS|1980|24|16|6.9|3.8|1.1|0.5|0|1988|81.8|81|0|43457564|10|0|2|2
2390|1204|nba|SAS|1980|1|15.8|3.1|7.4|1.4|0|0|1988|81.6|74|1|98946266|7|3|1|0
2391|1350|nba|SAS|1980|12|14.9|7.6|3.4|1|0.3|0|1983|80.4|79|0|12363563|11|0|2|4
2392|1351|nba|SAS|1980|24|13.7|8.2|0.7|1.2|1.3|0|1989|80|82|0|31117830|12|0|3|4
2393|323|nba|SAS|1980|24|11.6|9.9|3|0.9|0.6|0|1987|79.9|81|0|12325842|10|0|3|1
2394|1341|nba|SAS|1980|12|13.8|6.5|3|0.8|0.4|0|1982|78.2|80|1|47655434|11|3|2|2
2395|334|nba|SAS|1980|16|10.1|7.7|1.6|0.4|1.5|0|1982|76.3|83|0|00006701|12|0|3|4
2396|1347|nba|SAS|1990|16|29.8|10.7|4.8|1.7|3.3|1|1994|94.4|85|0|85699999|11|0|8|2
2397|1352|nba|SAS|1990|24|23.2|12.4|3.2|0.9|2.2|1|2000|91.5|83|0|74479968|7|0|9|3
2398|1275|nba|SAS|1990|3|13.8|4.6|8.6|2.1|0.3|0|1992|84.9|75|0|54772584|10|0|5|1
2399|1353|nba|SAS|1990|1|13.1|2.5|9.6|1.5|0.3|0|1996|84.1|70|0|64631263|10|1|4|3
2400|1354|nba|SAS|1990|6|20|5.1|2.7|0.9|0.4|1|1996|83.1|80|1|78676255|7|11|3|1
2401|29|nba|SAS|1990|12|18.2|6.4|1.9|0.6|0.5|1|1997|82.1|80|0|13154423|12|8|0|2
2402|341|nba|SAS|1990|28|7.1|16.8|2|0.6|0.5|1|1995|82|79|0|00112820|19|0|9|3
2403|836|nba|SAS|1990|24|17.3|9|1.5|0.8|0.5|1|1992|81.9|81|0|42128733|9|0|1|2
2404|1349|nba|SAS|1990|6|13.1|5.3|5.3|0.9|0.9|0|1992|80.8|79|0|23463453|8|2|5|1
2405|1355|nba|SAS|1990|7|14.5|3.3|3.8|1|0.1|0|1996|78.1|76|0|32350033|6|5|4|2
2406|348|nba|SAS|1990|24|8.7|9.8|0.6|0.5|1.6|0|1997|78.1|84|0|00005901|21|0|2|2
2407|541|nba|SAS|1990|6|16.7|3.8|1.3|1|0.2|1|1993|76.4|79|1|56442134|7|9|2|3
2408|784|nba|SAS|1990|12|10.9|5.2|1.3|0.6|0.3|0|1996|72.6|80|1|46312205|5|21|2|2
2409|257|nba|SAS|1990|24|9.9|5.8|0.8|0.5|0.4|0|1993|70.3|81|0|00002300|11|0|2|2
2410|1356|nba|SAS|1990|6|8.8|2.6|1.9|0.7|0.1|0|1998|67.8|76|1|35310003|3|15|3|3
2411|1352|nba|SAS|2000|24|25.5|12.7|3.7|0.7|2.5|1|2002|92.9|83|0|75479959|8|0|9|3
2412|1357|nba|SAS|2000|1|22|3.1|6.9|0.9|0.1|1|2009|86.6|74|0|64551059|11|1|3|2
2413|1358|nba|SAS|2000|6|19.5|4.8|4.5|1.5|0.4|1|2008|85.3|78|1|89886597|7|13|6|2
2414|1347|nba|SAS|2000|16|14.4|8.6|1.5|1|2.5|1|2001|85.1|85|0|32129922|11|0|6|2
2415|1284|nba|SAS|2000|7|15.5|4.4|3.7|1.5|0.2|0|2001|81.8|77|1|76764475|7|8|5|2
2416|1057|nba|SAS|2000|16|8.7|7.7|1.4|0.6|2|0|2004|78.4|84|0|00006701|9|0|6|3
2417|59|nba|SAS|2000|14|11.8|3.6|2.3|1.6|0.4|0|2003|76.8|80|0|13340452|10|12|5|2
2418|1359|nba|SAS|2000|12|10.4|6.4|1.6|0.7|0.5|0|2003|75.2|79|0|00111410|13|0|3|2
2419|138|nba|SAS|2000|12|12.3|4.4|2|0.6|0.5|0|2010|74.8|79|0|01121110|9|8|3|3
2420|809|nba|SAS|2000|3|12.4|2.6|2.9|0.9|0.3|0|2010|74.5|76|1|56532023|9|8|4|2
2421|1360|nba|SAS|2000|7|9.4|2.1|3.8|0.8|0.2|0|2001|72|76|0|22320010|5|10|3|4
2422|1361|nba|SAS|2000|14|7.5|3.9|1.5|1|0.4|0|2006|69.3|79|1|35310114|3|15|9|3
2423|472|nba|SAS|2000|14|10.1|3.2|1.5|0.5|0.1|1|2006|69|79|1|25210002|2|13|3|3
2424|1362|nba|SAS|2000|24|8.2|4.8|1|0.6|0.3|0|2009|68.4|82|1|25201204|3|16|3|2
2425|732|nba|SAS|2000|12|6|3.6|1.1|0.9|0.8|0|2005|67|82|0|01010301|6|12|6|2
2426|345|nba|SAS|2000|7|8.5|2.1|1.8|0.7|0.2|0|2007|66.6|78|1|46311003|3|22|4|2
2427|1352|nba|SAS|2010|24|17.8|9.9|2.7|0.7|2.7|1|2013|88.3|83|0|53349935|8|0|8|2
2428|864|nba|SAS|2010|14|25.5|5.8|3.5|1.8|0.7|1|2017|88.2|78|1|89897798|4|9|9|1
2429|1281|nba|SAS|2010|24|23.1|8.5|2|0.6|1.2|1|2018|86.3|83|0|74259836|7|2|2|2
2430|378|nba|SAS|2010|14|21.2|6|6.2|1.1|0.5|1|2019|85.9|78|0|35695389|6|1|3|4
2431|1357|nba|SAS|2010|1|20.3|3|7.6|0.8|0.1|1|2013|85.9|74|0|64551048|9|2|2|2
2432|1358|nba|SAS|2010|6|17.4|3.7|4.9|1.5|0.4|1|2011|83.8|78|1|88885486|6|14|5|2
2433|367|nba|SAS|2010|24|12.4|7.8|2.3|0.4|1.1|1|2017|78.8|84|0|22227701|6|5|4|2
2434|79|nba|SAS|2010|3|10.9|5.8|4.1|1.7|0.3|1|2020|78.1|76|0|33540572|8|5|6|1
2435|936|nba|SAS|2010|12|13.7|6.8|2.6|0.8|0.5|0|2019|77.7|80|1|36545434|5|8|3|2
2436|1229|nba|SAS|2010|6|11.7|4.2|2|1.2|1.1|0|2015|76.9|78|1|68533548|4|20|6|2
2437|1363|nba|SAS|2010|24|10.3|6.4|1.6|0.8|0.8|0|2013|75.8|83|0|10104510|19|0|4|2
2438|283|nba|SAS|2010|30|9.1|4.1|2.8|0.6|0.4|0|2014|71.7|80|0|01230110|9|6|4|3
2439|1364|nba|SAS|2010|7|11.4|2.8|2.2|0.6|0.1|0|2014|70.7|77|1|46421003|5|14|3|2
2440|1365|nba|SAS|2010|3|9.5|1.8|3.5|0.8|0|0|2017|69.1|74|1|66622014|4|19|3|2
2441|1366|nba|SAS|2010|3|11.8|2.9|2.1|0.5|0|0|2019|68.6|74|1|56411003|2|17|1|3
2442|1362|nba|SAS|2010|24|7.3|3.6|0.9|0.4|0.3|0|2011|64.4|82|1|15200004|2|20|2|2
2443|1367|nba|SAS|2020|16|30.9|12.6|3.1|1.5|3.9|1|2027|94.1|88|0|95589989|10|10|7|2
2444|79|nba|SAS|2020|3|21.1|8.3|9.2|2|0.3|1|2022|90|76|0|75893799|6|7|6|2
2445|378|nba|SAS|2020|14|21.6|4.2|6.9|0.9|0.2|1|2021|84.7|78|0|34694179|5|2|3|3
2446|1368|nba|SAS|2020|7|17.6|5.5|6.6|1|0.4|0|2027|83.2|78|1|99987277|5|14|4|3
2447|1369|nba|SAS|2020|16|13.5|9.3|2.8|0.7|1.7|0|2022|82.4|84|0|22238822|13|0|4|2
2448|1324|nba|SAS|2020|1|18.6|3.8|6.2|1.2|0.3|1|2026|82.1|75|1|98856277|5|12|4|2
2449|1370|nba|SAS|2020|14|22|5|2.9|0.7|0.2|0|2023|81.3|78|0|35373146|7|12|0|3
2450|1371|nba|SAS|2020|7|18.3|5.3|4.5|0.9|0.1|0|2027|80.9|77|1|76775256|9|8|4|2
2451|1372|nba|SAS|2020|7|19.5|3.8|4.1|1.1|0.3|0|2024|80.7|77|1|89885166|4|14|2|2
2452|245|nba|SAS|2020|7|14.4|3.5|5.6|1|0.9|0|2022|80.2|76|0|45562343|4|15|6|2
2453|384|nba|SAS|2020|1|12.9|3.6|6.6|1.3|0.1|0|2023|78.7|73|0|53621253|7|7|2|2
2454|1373|nba|SAS|2020|28|11.6|6.4|3.4|0.8|0.5|0|2024|76.2|80|0|22343432|9|9|2|2
2455|1374|nba|SAS|2020|24|11.6|6.4|2.9|0.6|0.8|0|2023|76.1|81|0|12214511|8|8|3|1
2456|1375|nba|SAS|2020|14|11.1|5.8|1.5|0.8|0.5|0|2026|72.6|79|1|47422317|4|23|4|2
2457|496|nba|SAS|2020|12|12.3|3.8|1.7|0.5|0.2|0|2025|69.9|79|1|36321003|7|17|0|4
2458|1376|nba|SAS|2020|7|10.2|2.7|1.9|0.5|0.1|0|2023|66.1|76|0|10110000|4|13|0|2
2459|2|nba|SEA|1960|1|22.4|6.2|8.2|1.8|0.2|1|1969|88.1|73|0|75761599|11|0|4|3
2460|1377|nba|SEA|1960|24|24|11.5|1.7|0.8|1.7|1|1969|87.1|81|0|73249956|12|0|3|3
2461|10|nba|SEA|1960|3|24|4.2|6.2|1.5|0.2|1|1968|85.5|74|0|65691389|10|0|3|3
2462|651|nba|SEA|1960|12|14|10|2.4|0.9|0.7|1|1969|79.5|78|0|02243742|14|0|2|4
2463|311|nba|SEA|1960|12|15.2|8.7|1.3|0.7|0.7|1|1970|77.6|80|1|46436726|11|6|2|4
2464|403|nba|SEA|1960|6|13.6|4.1|4.4|1.3|0.2|0|1970|76.7|77|1|77864266|8|6|2|4
2465|1378|nba|SEA|1960|3|15.2|4|3.5|1.2|0.2|0|1968|76.2|76|0|32450253|10|0|2|0
2466|1379|nba|SEA|1960|24|12.6|7.4|1.9|0.8|0.6|0|1970|75.2|79|0|11104521|13|0|2|2
2467|1236|nba|SEA|1960|3|12.4|3.8|3.2|1.2|0.2|0|1969|74|76|0|21340242|8|0|2|3
2468|1380|nba|SEA|1960|8|13.1|7.5|1.4|0.8|0.5|0|1968|73.6|80|0|20103520|9|0|2|3
2469|1381|nba|SEA|1960|2|9.7|4.7|3.7|1.3|0.2|0|1968|72.4|77|0|21430351|10|0|3|2
2470|891|nba|SEA|1960|1|9.8|2.6|4.2|1.3|0.2|0|1970|71.7|74|0|32410131|10|0|2|3
2471|1382|nba|SEA|1960|24|7.3|7.4|0.8|0.7|0.5|0|1968|66.2|80|0|00002500|15|0|2|2
2472|1098|nba|SEA|1970|24|29.2|12.9|2.5|0.9|1|1|1973|90.4|80|0|74369978|11|0|2|2
2473|2|nba|SEA|1970|1|19.8|4.5|9.2|1.9|0.2|1|1971|86.9|73|1|99966499|13|6|4|2
2474|1383|nba|SEA|1970|3|22.1|3.4|4.8|2.4|0.5|1|1980|85.9|74|0|65681588|9|0|6|3
2475|1384|nba|SEA|1970|1|13|4.5|8.1|3.2|0.2|0|1976|85.8|73|0|64731584|10|0|9|2
2476|1385|nba|SEA|1970|3|21|4.2|3.5|2.3|0.2|1|1975|85|75|1|98884587|8|6|5|3
2477|1013|nba|SEA|1970|24|15.6|12.4|3.2|1|0.8|1|1979|84.8|83|0|43448954|11|0|4|4
2478|1386|nba|SEA|1970|16|14|12.6|2.5|0.6|2|0|1978|84.7|85|0|22239912|15|0|4|2
2479|202|nba|SEA|1970|3|19|5.1|4.1|1.8|1|1|1980|84.6|76|0|55581686|10|1|9|4
2480|1387|nba|SEA|1970|16|15.6|9|2.2|0.9|1.8|0|1976|83.8|86|0|33249833|13|0|4|4
2481|717|nba|SEA|1970|24|13.8|11.3|2.1|0.8|1.8|0|1972|82.8|81|0|32227932|11|0|4|0
2482|1231|nba|SEA|1970|24|11.4|11.2|2.4|0.9|1.8|0|1973|81.8|82|0|22217931|13|0|3|2
2483|403|nba|SEA|1970|6|18.1|4.1|3.6|1.2|0.4|0|1974|80.9|77|1|78775265|7|6|3|3
2484|391|nba|SEA|1970|4|11.3|5.3|5.2|0.9|0.4|1|1980|77.4|79|1|57854245|8|3|3|3
2485|1388|nba|SEA|1970|12|11.8|6.3|1.5|0.8|0.5|0|1976|74.7|80|0|00121410|9|0|2|3
2486|12|nba|SEA|1970|24|5.8|8.1|1.8|0.8|0.2|1|1978|69.5|79|0|00101520|13|0|6|4
2487|1013|nba|SEA|1980|24|19.6|12.7|3.4|1.2|1.3|1|1982|88.5|83|0|64469977|9|0|8|3
2488|1383|nba|SEA|1980|3|23.4|3.1|6.9|2.2|0.5|1|1982|87.7|74|0|65791599|9|0|6|3
2489|217|nba|SEA|1980|12|23|8.6|2.5|1.4|0.6|1|1987|86.4|79|0|24487797|10|0|2|3
2490|541|nba|SEA|1980|6|24.9|5.5|2.9|1.3|0.4|1|1987|85.3|79|1|88786487|12|5|2|2
2491|846|nba|SEA|1980|24|23.3|6.6|3|1|0.6|1|1987|85.1|82|0|75469567|9|3|2|3
2492|1389|nba|SEA|1980|3|7.1|5.2|9.3|2.1|0.6|0|1989|81.7|77|0|44752782|9|4|6|3
2493|793|nba|SEA|1980|12|15.9|5.7|2.7|1.3|0.9|0|1989|80.8|82|1|68777666|11|3|3|3
2494|1016|nba|SEA|1980|24|11.6|9.4|1.5|0.4|2.4|0|1987|80.8|84|0|11017901|11|0|4|3
2495|1390|nba|SEA|1980|24|14|7.4|1.2|0.9|1.7|0|1981|80.4|81|0|31116721|10|0|4|3
2496|1391|nba|SEA|1980|24|14.9|6.3|3.1|1.2|0.5|1|1982|80.1|80|0|33335463|8|0|8|1
2497|205|nba|SEA|1980|1|13.4|2.4|7.1|1.8|0.1|0|1985|79.7|74|0|53631363|9|1|4|3
2498|1392|nba|SEA|1980|6|15|3.5|3|1.1|0.7|0|1985|77.3|78|0|23351342|8|1|3|3
2499|1385|nba|SEA|1980|3|15.5|2.2|3|1.1|0.2|1|1981|75.6|75|1|77643135|7|3|3|3
2500|1393|nba|SEA|1980|4|5.8|5.7|2|1|0.8|0|1985|69.8|79|0|01110420|10|0|8|3
2501|226|nba|SEA|1990|3|24.2|6.5|8.9|1.9|0.2|1|2000|91.6|76|1|99997699|6|10|9|4
2502|416|nba|SEA|1990|24|18.1|10.8|2.6|1.8|2.1|1|1994|88.9|82|0|64459985|12|0|6|3
2503|1021|nba|SEA|1990|24|19.2|8|1.9|1.1|1|1|1998|85.8|83|0|63249754|11|0|2|2
2504|471|nba|SEA|1990|12|19.2|6.2|3.8|1.1|0.4|1|1995|84.4|82|1|57798466|9|6|3|2
2505|1015|nba|SEA|1990|3|21.7|3|3.1|1.1|0.3|1|1992|82.1|76|1|88774155|9|3|2|2
2506|839|nba|SEA|1990|16|14|8.1|1.2|0.6|1.9|0|1992|81|84|0|21018801|11|0|3|2
2507|793|nba|SEA|1990|12|15.3|5.8|2.3|1.2|0.8|0|1991|80.1|82|1|57666556|11|3|3|2
2508|273|nba|SEA|1990|6|15.6|3.6|2.7|1.8|0.2|1|1996|80|75|1|77752467|7|13|5|4
2509|124|nba|SEA|1990|6|14.1|3.4|3.5|1.9|0.4|0|1994|79.6|77|0|34451572|8|4|5|2
2510|345|nba|SEA|1990|7|11.8|4.7|3.6|1.3|0.4|0|2000|78.4|78|1|77744367|4|18|5|2
2511|1389|nba|SEA|1990|3|7.5|4.2|5.3|2.4|0.5|0|1993|77.9|77|0|43541672|9|4|7|1
2512|1244|nba|SEA|1990|6|17.1|3.6|2|0.7|0.1|0|1992|76.4|79|1|56453023|8|3|1|4
2513|842|nba|SEA|1990|24|8.8|8.9|1.1|1.2|0.7|0|1992|76|81|0|10103730|15|0|3|4
2514|463|nba|SEA|1990|24|12.7|4.9|1.6|0.9|0.5|0|1995|75.6|81|1|36413225|7|15|3|4
2515|1394|nba|SEA|1990|6|9.9|2.5|2.5|0.7|0.2|0|1995|69.5|78|0|00120010|10|6|2|2
2516|226|nba|SEA|2000|3|22.1|4.8|9|1.6|0.3|1|2002|90.3|76|0|75793499|8|4|9|4
2517|223|nba|SEA|2000|6|26.4|4.5|4.1|1.5|0.2|1|2007|88.5|77|1|99997498|5|12|2|2
2518|1166|nba|SEA|2000|12|22.4|6.6|2.4|1.1|0.7|1|2007|86.5|82|1|79788566|5|12|2|2
2519|345|nba|SEA|2000|7|14.4|5.4|5.3|1.8|0.5|0|2002|84.4|78|1|88976698|6|16|6|2
2520|160|nba|SEA|2000|12|20.3|4.4|2.4|1|0.9|1|2008|83.6|83|0|24386544|7|5|2|2
2521|1066|nba|SEA|2000|3|11.5|3|7|1.6|0.3|0|2006|81.9|74|0|44651362|5|6|2|2
2522|1029|nba|SEA|2000|14|14.1|6.4|1.8|0.9|0.4|0|2003|79.3|77|0|11131331|7|2|2|3
2523|1287|nba|SEA|2000|14|13|5|2.1|1.4|0.6|0|2001|79|77|0|12230451|14|1|4|2
2524|1130|nba|SEA|2000|24|13.5|7.7|1|0.9|0.5|0|2007|79|82|0|20015620|13|0|2|2
2525|944|nba|SEA|2000|3|10.7|2.9|6.8|0.9|0.1|0|2008|78.2|73|0|32530022|7|5|2|2
2526|1129|nba|SEA|2000|24|9.8|9.4|1.4|0.6|0.8|0|2008|77.6|82|0|00005800|13|0|2|3
2527|1395|nba|SEA|2000|28|12|5.3|1.8|1|0.5|0|2004|77|82|1|36444325|5|15|2|2
2528|1396|nba|SEA|2000|24|4.9|9.3|0.7|0.7|0.2|0|2005|70|80|0|00001610|20|0|2|2
2529|1397|nba|SEA|2000|6|9.2|3.2|2|0.8|0.3|0|2008|69.8|78|0|01110010|5|7|3|2
2530|1398|nba|SEA|2000|16|6|5.1|0.4|0.5|0.6|0|2008|65.3|84|0|00002300|6|0|2|2
2531|136|nba|TOR|1990|14|25.7|5.8|3.9|1.3|1.1|1|2000|89.4|78|1|78897699|6|4|4|4
2532|1283|nba|TOR|1990|1|20.2|4.1|8.8|1.5|0.2|0|1997|88.7|70|1|99967389|7|11|2|2
2533|1320|nba|TOR|1990|7|16.5|5.2|3.6|2.4|0.7|0|1998|85.4|78|0|45572794|8|9|6|2
2534|546|nba|TOR|1990|24|12.1|7.4|1.8|1.1|3.7|0|1998|85.3|83|0|22216831|11|0|5|1
2535|739|nba|TOR|1990|6|15.4|6.3|3.3|1.1|1.9|1|2000|84.7|80|0|24463763|8|2|5|2
2536|1399|nba|TOR|1990|24|12.9|7.4|2.9|1.4|1.9|0|1996|83.9|81|0|33336862|12|0|5|2
2537|1316|nba|TOR|1990|14|16.4|5|2.7|1.3|0.8|0|1997|82.5|80|1|79766567|7|14|4|2
2538|32|nba|TOR|1990|24|12|8.3|1.6|0.7|0.7|1|1999|79.8|84|0|11116710|8|0|1|2
2539|795|nba|TOR|1990|24|11.5|8.8|1.3|0.5|1.3|1|2000|79.3|81|0|10005811|11|0|2|3
2540|1400|nba|TOR|1990|14|16.2|4.3|1.6|1.1|0.5|0|1996|79|79|1|57443245|6|10|1|3
2541|1401|nba|TOR|1990|12|14|4.5|1.3|0.8|1.2|0|1998|78.4|80|0|01032510|8|0|1|3
2542|213|nba|TOR|1990|3|12.2|2.9|3.3|1.2|0.5|0|1998|77|74|1|76632235|3|16|3|2
2543|332|nba|TOR|1990|24|7|7.5|3.4|0.9|0.4|1|1999|76.5|81|0|01312530|3|0|6|4
2544|478|nba|TOR|1990|28|7.8|8.6|1.1|0.7|0.5|0|1997|74.3|80|0|00012610|10|0|1|0
2545|1402|nba|TOR|1990|28|9.8|5.4|0.7|0.8|1.2|0|1997|74.3|83|0|11022601|13|5|3|0
2546|136|nba|TOR|2000|14|27.6|5.5|3.9|1.5|1.1|1|2001|90.7|78|1|89898699|7|7|4|2
2547|981|nba|TOR|2000|24|22.6|10.7|2.5|0.6|1.3|1|2007|89|83|0|64269937|9|1|3|2
2548|358|nba|TOR|2000|12|16.2|10.7|1.4|1.2|1.6|0|2004|86.6|81|1|47557957|9|10|5|2
2549|1403|nba|TOR|2000|3|20.3|3.3|5.8|0.9|0|0|2006|85.1|74|1|98875048|7|10|0|2
2550|795|nba|TOR|2000|24|14.5|9.6|2|0.7|1.1|1|2002|83.4|81|0|22127822|9|0|2|2
2551|1027|nba|TOR|2000|1|14|3.1|7.9|1.3|0.1|0|2007|83.4|72|0|53631154|8|2|3|1
2552|351|nba|TOR|2000|7|16.2|4|5.5|0.8|0.4|0|2004|83.3|80|1|76786145|4|7|2|2
2553|1404|nba|TOR|2000|3|12.8|2.9|8.9|1.1|0.1|0|2009|83.1|75|1|86865144|5|10|3|2
2554|744|nba|TOR|2000|1|14.2|3.5|6.4|1.5|0.1|0|2005|82.7|74|1|97835266|8|13|3|2
2555|1405|nba|TOR|2000|24|17.2|6.2|1.2|0.3|1.4|0|2010|81.2|84|1|36328606|5|9|1|2
2556|1406|nba|TOR|2000|6|16.8|4.6|2.3|1.3|0.2|0|2006|81|79|1|77664367|6|13|2|3
2557|1407|nba|TOR|2000|3|13.2|3.1|5.3|1.4|0.3|0|2003|80.7|77|0|44561363|4|5|3|2
2558|607|nba|TOR|2000|12|9.7|9.2|1.3|1.6|0.4|0|2003|79|81|0|01122851|15|0|3|2
2559|1408|nba|TOR|2000|6|10.7|4|3.4|1.3|0.2|0|2009|76.1|78|1|56642355|4|10|4|3
2560|1409|nba|TOR|2000|14|7.7|3.7|0.6|0.4|0.2|0|2009|64.1|79|0|00000000|11|1|1|3
2561|864|nba|TOR|2010|14|26.6|7.3|3.3|1.8|0.4|1|2019|88|78|1|89897798|7|8|8|1
2562|753|nba|TOR|2010|3|21.2|4.7|6.4|2.1|0.4|1|2016|88|72|1|99986599|6|15|6|2
2563|378|nba|TOR|2010|14|27.3|5.2|3.9|1.1|0.2|1|2017|87.4|78|0|34594289|4|2|2|3
2564|817|nba|TOR|2010|28|22.9|7.3|3.5|1|0.9|1|2020|86|80|1|69899678|7|11|4|3
2565|936|nba|TOR|2010|12|19.5|6.4|2.8|1.7|0.7|0|2013|85.8|80|0|25486785|6|6|4|2
2566|765|nba|TOR|2010|3|17.6|3.8|6.6|1.9|0.3|1|2020|83.9|72|1|99976489|8|16|6|2
2567|1405|nba|TOR|2010|24|21.4|5.2|1.8|0.5|0.7|0|2011|83.2|84|1|36458314|5|6|0|0
2568|1404|nba|TOR|2010|3|10.5|3|8.8|0.9|0.1|0|2012|81.2|75|1|76845033|3|11|2|2
2569|1131|nba|TOR|2010|24|15|8.1|1.3|0.4|1.4|0|2019|79.6|83|0|32018712|7|6|3|2
2570|947|nba|TOR|2010|16|12.8|9.1|0.7|0.4|1.3|0|2016|79|83|0|10008801|15|0|2|2
2571|1410|nba|TOR|2010|24|10|7.5|1.5|1|1.4|0|2013|78.5|81|0|11104721|13|0|4|3
2572|872|nba|TOR|2010|7|16|3.7|1.8|1.2|0.4|1|2020|76.4|75|1|67532236|9|15|4|2
2573|984|nba|TOR|2010|12|9.1|4.7|2|1.1|1.4|0|2012|76.1|79|0|02221631|11|3|6|1
2574|1122|nba|TOR|2010|12|10.6|5.3|1.6|1.4|0.7|0|2020|74.4|79|1|36422546|12|13|5|2
2575|1411|nba|TOR|2010|24|9.1|5.1|1.3|0.9|0.7|0|2014|72.3|80|0|11101311|5|10|3|2
2576|1174|nba|TOR|2010|6|10.9|3.1|1|0.8|0.3|0|2014|69.7|78|1|46310004|3|18|3|3
2577|817|nba|TOR|2020|28|22.8|8.5|5.3|1.3|0.6|1|2022|88|80|1|68999799|6|6|4|2
2578|1412|nba|TOR|2020|30|19.9|8.2|6.1|1.3|1.5|1|2024|87.8|80|1|79998899|7|10|5|2
2579|765|nba|TOR|2020|3|20.3|4.4|6.7|1.7|0.5|1|2022|85.9|72|1|99987589|2|19|5|2
2580|1121|nba|TOR|2020|14|21.1|6.3|5.4|0.8|0.3|0|2025|84.2|78|1|78887369|10|10|2|2
2581|753|nba|TOR|2020|3|17.2|5.4|7.3|1|0.3|1|2021|83.7|72|1|99976167|4|18|3|1
2582|913|nba|TOR|2020|14|21.5|5.6|3.7|0.8|0.7|1|2026|83.1|80|1|78787457|4|9|3|2
2583|1369|nba|TOR|2020|16|14.5|9.6|2.8|1.2|1.2|0|2025|82.9|84|0|33348853|14|0|5|1
2584|1123|nba|TOR|2020|3|18.6|4.8|6.8|0.9|0.2|0|2024|82.8|74|1|99976158|3|16|2|2
2585|1122|nba|TOR|2020|12|17.1|5.5|2.6|1.5|0.5|0|2022|80.9|79|1|79766578|7|15|6|1
2586|1044|nba|TOR|2020|7|18.3|2.7|2|1.7|0.3|0|2022|78.7|77|1|89763469|2|16|4|2
2587|1413|nba|TOR|2020|30|13.6|6.7|1.1|0.6|1.9|0|2021|78.7|80|1|36324617|10|13|4|2
2588|1414|nba|TOR|2020|14|14.4|3.6|1.8|0.9|0.2|0|2025|73.1|79|1|56432024|5|16|2|2
2589|1415|nba|TOR|2020|7|11.8|4|2.2|1.1|0.3|0|2027|72.7|76|1|67622137|3|23|3|2
2590|1416|nba|TOR|2020|24|9.1|6.5|1.1|0.5|0.6|0|2022|70.7|80|0|00002400|9|8|2|2
2591|1417|nba|TOR|2020|1|7.5|1.9|6.3|0.9|0.2|0|2027|70.7|73|0|42401011|5|15|2|4
2592|16|nba|UTA|1970|2|31.1|5.1|5.4|1.2|0.3|1|1977|89.7|77|1|99997389|9|6|2|1
2593|17|nba|UTA|1970|24|22.7|15.7|2.1|0.9|1|1|1978|89.2|79|0|74249967|14|0|2|2
2594|1418|nba|UTA|1970|24|15.7|12.8|3.6|1.6|2.1|0|1979|88.2|84|0|54569984|11|0|6|3
2595|465|nba|UTA|1970|6|28|7.6|2.8|1.4|0.2|1|1980|87.8|77|1|88886698|18|3|2|2
2596|1098|nba|UTA|1970|24|24|9.6|2.1|0.9|1.6|1|1979|87.7|80|0|74259867|8|0|2|2
2597|1419|nba|UTA|1970|1|16.9|2.7|5.7|1.9|0.6|0|1979|82.3|75|0|65651485|11|0|4|2
2598|579|nba|UTA|1970|24|9|9.8|2.7|1|1.7|0|1976|80.4|83|0|12316931|10|0|6|2
2599|885|nba|UTA|1970|3|16.1|2.2|4.8|1|0.3|1|1978|78.1|73|0|43450034|10|0|2|1
2600|1420|nba|UTA|1970|6|16|2.8|4|1|0.3|0|1980|77.5|76|1|77763144|6|3|1|2
2601|1421|nba|UTA|1970|24|11.5|8.4|2.1|1|0.4|0|1976|77.5|81|0|11214631|10|0|3|1
2602|1308|nba|UTA|1970|6|14.3|4.5|1.9|1.3|0.2|0|1975|76.6|77|1|66532346|10|6|4|4
2603|1422|nba|UTA|1970|3|12.5|3.1|2.6|1.2|0.1|0|1976|73.8|75|0|21230131|8|0|3|2
2604|1423|nba|UTA|1970|8|8.1|7.1|1.4|1.1|0.5|0|1975|72.7|80|0|00101520|10|0|6|2
2605|1424|nba|UTA|1970|4|12.2|5.3|1.4|0.5|0.3|0|1978|71.9|80|0|00020200|7|0|1|2
2606|1344|nba|UTA|1970|24|5.3|6.2|2.1|1.1|0.5|0|1978|69.1|81|0|00201420|11|0|5|3
2607|1425|nba|UTA|1970|12|5.5|5.3|1.4|0.6|1.1|0|1980|67.6|80|0|00010501|10|0|3|2
2608|904|nba|UTA|1980|24|31|11.1|2.8|1.5|0.6|1|1990|91.5|81|0|85479999|16|0|6|4
2609|1426|nba|UTA|1980|1|17.2|2.6|14.5|2.7|0.2|1|1990|89.8|73|1|99956488|12|4|6|4
2610|465|nba|UTA|1980|6|30.7|6.4|4|1.4|0.2|1|1981|89.3|77|1|88897499|17|3|2|1
2611|1427|nba|UTA|1980|16|9.7|11.3|1.5|0.4|5.6|1|1985|86.6|88|0|00008902|11|0|9|4
2612|1428|nba|UTA|1980|1|14.3|2.9|8.9|2.8|0.1|1|1983|84.5|72|0|64731474|8|0|5|2
2613|1429|nba|UTA|1980|2|22.2|3.9|3.5|1.8|0.4|0|1983|84.2|76|0|45581587|8|2|3|2
2614|1430|nba|UTA|1980|12|19.6|6.5|1.9|0.6|1.5|0|1988|83.1|83|1|57578627|9|3|3|4
2615|526|nba|UTA|1980|16|12.4|9|3.3|0.8|1.4|0|1983|81.5|83|0|12338832|10|0|3|3
2616|19|nba|UTA|1980|12|21.2|5.3|2.2|0.8|0.2|1|1983|81.2|78|0|12264245|13|0|0|3
2617|1431|nba|UTA|1980|24|9.5|7.7|2|0.8|2.1|0|1981|78.8|81|0|11104721|12|0|5|3
2618|1432|nba|UTA|1980|24|11.5|7.4|1.6|0.5|0.5|0|1983|74.6|83|0|10004600|8|0|1|3
2619|1418|nba|UTA|1980|24|7.2|7.3|2.5|1|0.7|0|1983|73.6|84|0|01214620|11|0|4|2
2620|1433|nba|UTA|1980|2|8.7|3|2.4|0.9|0.1|0|1986|67.4|78|0|10120010|7|2|3|2
2621|904|nba|UTA|1990|24|27.4|9.9|4.5|1.4|0.6|1|1997|91.9|81|0|85689899|11|0|9|4
2622|1426|nba|UTA|1990|1|17.2|2.9|14.2|2.9|0.2|1|1991|90.1|73|1|99956488|9|5|8|4
2623|1209|nba|UTA|1990|2|16.5|2.6|4.3|1.6|0.2|1|1995|80.8|76|1|76873375|9|7|5|4
2624|1434|nba|UTA|1990|6|14.1|5.2|1.9|1.6|0.3|0|2000|79.2|79|1|56543566|8|9|5|3
2625|1435|nba|UTA|1990|2|20.2|2.9|2.2|0.7|0.1|1|1992|78.6|76|1|77552023|8|3|1|3
2626|50|nba|UTA|1990|6|11.6|6.3|2.1|1.3|0.4|0|1993|76.7|78|1|56633457|12|3|4|4
2627|1430|nba|UTA|1990|12|12.4|5|1.5|0.6|1.1|0|1991|75.2|83|1|36334507|8|3|3|4
2628|1436|nba|UTA|1990|16|5.7|7.3|0.5|0.3|2.7|0|1999|74.9|86|0|00005802|17|0|6|2
2629|928|nba|UTA|1990|6|12.6|3.7|1.7|1|0.6|0|1992|74.1|76|0|12120220|10|4|4|2
2630|1427|nba|UTA|1990|16|5.1|8.3|0.6|0.5|2.4|1|1991|74|88|0|00006802|16|0|6|3
2631|1437|nba|UTA|1990|12|10.4|5.2|0.8|0.6|0.7|0|1995|72.1|80|0|00011300|10|6|2|2
2632|1438|nba|UTA|1990|3|8.6|2.1|4.2|0.7|0.1|0|2000|70.6|74|0|21320000|3|8|2|4
2633|1439|nba|UTA|1990|28|7.8|5.5|1.1|0.7|0.3|0|1998|69.8|81|0|00010200|16|0|2|3
2634|39|nba|UTA|1990|28|9.6|3.4|0.9|0.3|0.9|0|1995|68.6|81|0|00010300|12|0|2|3
2635|1440|nba|UTA|1990|24|7.7|5.8|1|0.5|0.4|0|1992|68|81|0|00001300|14|0|1|3
2636|904|nba|UTA|2000|24|22.4|8.6|4.3|1.9|0.7|1|2002|90|81|0|75689899|7|0|6|4
2637|1064|nba|UTA|2000|12|15.3|8|4.3|1.5|3.2|1|2006|89.2|81|0|25586984|13|5|9|2
2638|147|nba|UTA|2000|3|18.7|4|10.5|1.3|0.2|1|2010|88.7|75|1|97986288|8|8|3|3
2639|369|nba|UTA|2000|24|20.9|11.7|3|0.9|0.3|1|2007|88.3|81|0|53359867|13|0|3|1
2640|1441|nba|UTA|2000|24|18|9.1|2.4|0.5|0.9|1|2006|85.2|83|1|36549824|6|6|2|3
2641|1426|nba|UTA|2000|1|13.4|3.2|8.2|1.9|0.3|1|2002|84.7|73|0|64631473|10|3|6|4
2642|358|nba|UTA|2000|12|14.8|7.6|1.7|0.9|1.2|0|2002|82.3|81|0|02144632|16|2|3|2
2643|68|nba|UTA|2000|24|13.5|8.6|1.8|1|1|1|2009|81.9|79|0|22215741|17|0|3|4
2644|1442|nba|UTA|2000|6|16.2|8|2|0.7|0.1|0|2004|81.8|79|0|11241433|11|2|1|2
2645|1443|nba|UTA|2000|6|13.7|3.7|2.2|1.7|0.4|0|2009|78.3|79|0|22250561|14|3|5|2
2646|1434|nba|UTA|2000|6|12|4.2|2.1|1.2|0.3|0|2001|76|79|1|46532244|8|10|4|2
2647|1436|nba|UTA|2000|16|6.8|7.4|1.6|0.4|1.8|0|2004|75.5|86|0|00005702|19|0|4|3
2648|1444|nba|UTA|2000|6|10.6|1.9|1.7|0.4|0.1|0|2006|67.8|78|0|00010000|5|5|0|1
2649|1445|nba|UTA|2000|24|6.4|4.2|0.8|0.4|0.3|0|2002|64.1|83|0|00000100|14|0|1|1
2650|147|nba|UTA|2010|3|21.3|3.9|9.7|1.2|0.2|1|2011|89.2|75|1|98996289|7|10|2|2
2651|222|nba|UTA|2010|24|19.2|9.6|2.2|0.8|1.7|0|2012|87.5|82|0|53249845|6|0|4|3
2652|1069|nba|UTA|2010|16|15.9|12.9|2|0.8|2.3|1|2019|86.4|85|0|32249923|23|0|9|2
2653|68|nba|UTA|2010|24|16.6|8.8|2.3|1.8|0.8|1|2012|85.8|79|0|54337883|9|1|5|3
2654|448|nba|UTA|2010|3|23.8|4.1|4.2|1.4|0.4|1|2019|84.9|74|1|99885378|6|11|4|4
2655|236|nba|UTA|2010|14|19.3|4.9|4.1|1.4|0.4|1|2015|84.6|79|1|78886486|5|10|4|3
2656|1446|nba|UTA|2010|24|16.4|8.1|1.5|1.2|1.5|0|2016|83.7|81|0|43228852|10|0|5|2
2657|452|nba|UTA|2010|3|13.1|4.6|5.3|1.6|0.1|0|2018|80.3|74|1|86854376|4|11|5|2
2658|809|nba|UTA|2010|3|16.9|3.4|4.2|1|0.2|0|2017|80|76|1|87764144|5|12|4|1
2659|1064|nba|UTA|2010|12|11.7|5.1|3|1.3|1.2|1|2011|79.9|81|0|13353651|12|6|4|2
2660|1447|nba|UTA|2010|12|12.1|4|5.7|1.2|0.2|0|2019|77.8|80|1|68863257|5|20|4|4
2661|1448|nba|UTA|2010|1|12.8|3|5.7|0.6|0.1|0|2014|77.7|72|1|86715013|4|12|0|2
2662|1449|nba|UTA|2010|24|13.8|7.8|0.5|0.5|0.3|0|2015|76.6|82|0|10005500|14|1|0|3
2663|1450|nba|UTA|2010|14|14.5|3.4|2.7|0.9|0.2|0|2016|76.2|80|1|57653024|3|15|3|1
2664|1126|nba|UTA|2010|7|14|3.3|2.7|0.9|0.2|0|2014|76|77|0|22240022|9|5|2|1
2665|169|nba|UTA|2010|14|6.3|5.5|2.5|0.8|0.5|0|2020|69.2|78|1|36412224|5|22|5|4
2666|448|nba|UTA|2020|3|25.9|4.2|5.3|1.5|0.2|1|2022|86.8|74|1|99997389|4|15|3|2
2667|1069|nba|UTA|2020|16|15.6|14.7|1.1|0.7|2.1|1|2022|86.4|85|0|32129912|21|0|9|3
2668|372|nba|UTA|2020|28|25.6|8.6|1.9|0.6|0.6|1|2023|85.6|85|1|79689727|6|14|1|1
2669|1451|nba|UTA|2020|1|23.6|3.7|6.1|1.1|0.3|0|2026|84.6|76|1|99967179|2|13|1|2
2670|69|nba|UTA|2020|28|19|8.2|2|1|1|0|2025|83.1|81|1|47578755|6|9|3|1
2671|919|nba|UTA|2020|16|11.1|12.2|1.7|0.6|2.4|0|2025|82.9|86|0|11118902|17|2|4|1
2672|1258|nba|UTA|2020|16|10.9|10.4|4.8|1.3|0.5|0|2026|81.7|83|0|13546863|7|6|5|1
2673|941|nba|UTA|2020|1|16.2|3.5|6|1.4|0.2|1|2021|81.1|73|1|99936268|3|17|5|2
2674|915|nba|UTA|2020|7|20.8|4|4.4|0.5|0.2|0|2023|80.8|77|1|88776037|3|14|0|2
2675|1452|nba|UTA|2020|2|16.3|4.4|3.9|1.1|0.6|0|2027|79.6|78|0|45472364|1|13|3|2
2676|440|nba|UTA|2020|3|18.7|2.6|4.9|0.8|0.2|0|2024|79|75|1|87774036|5|10|1|2
2677|1453|nba|UTA|2020|3|11.7|2.5|7.2|1.1|0.3|0|2026|76.9|76|0|43551142|6|6|1|2
2678|1454|nba|UTA|2020|24|11.4|7.2|2.6|0.9|0.5|0|2026|76.1|83|0|12224521|7|11|2|3
2679|158|nba|UTA|2020|12|18.1|4.3|1.7|0.5|0|0|2022|76|79|1|57444013|4|16|0|3
2680|1455|nba|UTA|2020|14|14.9|3.1|1.9|0.7|0.2|0|2026|72.4|78|1|56432014|3|17|0|2
2681|169|nba|UTA|2020|14|7|6.8|2.5|0.8|0.5|0|2021|71.6|78|1|36522425|5|23|5|4
2682|18|nba|WAS|1960|16|31.6|19|2.7|0.9|2.1|1|1962|91.7|83|0|74379969|15|0|4|4
2683|1456|nba|WAS|1960|24|16.2|16.7|3.5|1|2.4|1|1970|88.4|79|0|54448975|12|0|6|4
2684|1099|nba|WAS|1960|3|25.8|3.5|4.9|1.4|0.2|1|1969|85.5|75|0|54591289|8|0|5|4
2685|1457|nba|WAS|1960|12|17.3|13.9|3.4|1|1|1|1970|85.5|78|0|14466976|12|0|9|1
2686|581|nba|WAS|1960|6|25.5|8|3.1|0.9|0.6|1|1963|85|79|0|34484678|14|0|2|2
2687|1458|nba|WAS|1960|3|22.6|3.3|4.8|1.4|0.2|0|1969|83.6|75|1|98885288|9|6|4|2
2688|179|nba|WAS|1960|12|19.2|10.9|2.6|0.9|0.7|1|1965|83.2|79|1|68778865|15|6|2|4
2689|574|nba|WAS|1960|24|16.4|13.7|2.1|0.8|0.8|0|1968|81.6|81|0|42238943|14|0|4|3
2690|884|nba|WAS|1960|24|14.9|12|2.1|0.8|1.6|0|1967|81.2|83|0|32238933|11|0|3|3
2691|578|nba|WAS|1960|3|20.6|3.8|4|1.3|0.2|1|1966|80.9|75|0|54470277|9|0|3|2
2692|716|nba|WAS|1960|6|19.7|6.5|2.6|0.9|0.6|1|1970|80.9|79|1|78676455|9|6|4|4
2693|1459|nba|WAS|1960|3|13.8|6.1|4.9|1.4|0.2|0|1962|78|74|0|43550473|10|0|3|2
2694|583|nba|WAS|1960|24|7.3|5.1|1.7|0.8|0.9|0|1966|67.4|80|0|00101410|11|0|3|1
2695|702|nba|WAS|1970|24|21.4|18.1|2|1.1|3|1|1974|91.9|81|0|74359976|12|0|8|4
2696|1456|nba|WAS|1970|24|13|17.6|3.7|1|2.6|1|1972|88.4|79|0|33427963|12|0|5|2
2697|879|nba|WAS|1970|3|25.1|3.5|8|1.7|0.2|1|1972|88.1|74|0|75792399|10|0|4|2
2698|1457|nba|WAS|1970|12|18.2|17.1|2.9|0.9|1.2|1|1971|87.6|78|0|13367966|13|0|9|0
2699|1460|nba|WAS|1970|2|21.8|3.8|3.2|2.3|0.8|1|1975|85.9|75|1|89884687|9|6|6|1
2700|998|nba|WAS|1970|6|20.4|5.7|4.7|0.9|0.7|1|1979|84.1|78|1|88887378|10|6|9|1
2701|716|nba|WAS|1970|6|22.3|6.8|2.2|0.8|0.6|1|1972|83.1|79|1|77676456|11|6|3|3
2702|1461|nba|WAS|1970|6|18.1|4.9|5.2|1.2|0.5|0|1973|82.7|76|1|88876376|8|6|8|2
2703|572|nba|WAS|1970|3|16.2|2.9|6|1.4|0.3|1|1976|81.9|75|0|54571265|10|0|3|2
2704|1099|nba|WAS|1970|3|21.4|2.6|4.4|1.3|0.2|1|1971|81.7|75|1|98884177|9|6|4|2
2705|93|nba|WAS|1970|1|11.6|1.9|8|1.9|0.1|0|1975|80.5|72|0|53621362|8|0|5|2
2706|1462|nba|WAS|1970|4|15.6|7.8|1.9|1.1|0.4|0|1980|79.9|79|0|12252552|10|1|3|4
2707|1463|nba|WAS|1970|24|15.9|6.9|1.1|0.4|0.6|0|1978|77.1|81|0|21016512|14|0|1|1
2708|23|nba|WAS|1970|3|11.1|2.8|5.2|1.4|0.2|0|1977|76.2|75|0|32540252|10|0|3|2
2709|1464|nba|WAS|1970|6|15.5|3.6|2.4|0.7|0.2|0|1979|74.8|77|0|11140022|8|0|1|2
2710|1465|nba|WAS|1970|1|9.3|1.9|4.1|0.9|0.2|0|1979|69.6|73|0|31300010|9|0|3|2
2711|1466|nba|WAS|1980|24|22.2|12.3|3.9|0.9|1|1|1984|88.8|82|0|74479979|15|0|4|0
2712|30|nba|WAS|1980|24|24.1|11.3|1.6|0.8|1.3|1|1987|87.9|82|0|73249946|14|0|1|3
2713|1383|nba|WAS|1980|3|20|2.5|7.7|2.3|0.4|1|1985|85.8|74|0|75792488|7|3|5|3
2714|702|nba|WAS|1980|24|17.8|9.7|1.2|0.8|2.1|1|1981|85.1|81|0|52128833|12|0|4|4
2715|1462|nba|WAS|1980|4|18.8|8|3.2|1.7|0.3|0|1982|84.6|79|1|78887797|8|3|6|4
2716|1106|nba|WAS|1980|3|9.5|8.8|8|1.7|0.4|0|1990|84|76|0|43752783|10|1|6|2
2717|110|nba|WAS|1980|28|18.7|8.7|2.4|1.3|0.6|0|1986|83.9|81|0|63377775|9|0|3|2
2718|90|nba|WAS|1980|4|22.4|4.9|4.6|0.6|0.1|1|1990|83.7|79|1|77887148|8|3|0|2
2719|1467|nba|WAS|1980|12|13.7|7|4.3|1.7|0.9|0|1989|82.6|80|0|14574783|9|2|6|1
2720|1435|nba|WAS|1980|2|24.3|2.7|3.2|0.6|0.1|1|1990|82|76|1|87674026|6|3|0|3
2721|598|nba|WAS|1980|24|12.2|8.8|1.9|0.7|1.7|0|1982|80.5|82|0|21116811|10|0|5|3
2722|1468|nba|WAS|1980|1|12.5|2.6|8.1|1.6|0.1|0|1983|80|73|0|53621263|7|2|4|0
2723|1464|nba|WAS|1980|6|17.2|2.9|4|0.9|0.2|0|1981|78.4|77|1|77764044|6|4|3|1
2724|1148|nba|WAS|1980|8|13.1|7.2|0.7|0.6|0.2|0|1987|74.1|80|0|10002410|12|0|0|2
2725|1469|nba|WAS|1980|24|3.2|6.2|1.7|0.6|2.4|0|1990|71.4|81|0|00002702|14|0|6|1
2726|614|nba|WAS|1990|24|20.1|10.3|4.6|1.7|1.9|1|1997|91|82|0|85679998|13|4|6|0
2727|1275|nba|WAS|1990|3|17.8|5.3|10.5|1.7|0.3|0|1998|89.7|75|0|65782598|10|1|4|2
2728|1470|nba|WAS|1990|24|20|11.2|2.9|0.9|2.7|0|1992|89.3|81|0|64359967|12|0|5|0
2729|90|nba|WAS|1990|4|28.4|5|4.6|0.9|0.3|1|1991|87.8|79|0|34595279|8|0|1|0
2730|485|nba|WAS|1990|28|22.1|8.1|4.4|0.8|0.5|1|1996|87.7|81|0|74498669|8|0|1|2
2731|128|nba|WAS|1990|3|18.1|4.3|7.8|2|0|0|1996|87|74|0|65782497|8|7|4|0
2732|1052|nba|WAS|1990|28|17.1|9.3|3.5|2.2|0.7|1|1994|86.9|82|0|65588995|8|4|5|3
2733|524|nba|WAS|1990|1|18.1|4|7.6|1.9|0.1|1|1992|85.5|70|1|98956487|6|10|4|2
2734|1471|nba|WAS|1990|16|14.5|9.6|0.7|0.7|2.3|0|1996|84|91|0|21019911|15|0|4|0
2735|1278|nba|WAS|1990|14|18.2|7.2|2.6|1.2|0.8|0|1991|83.5|80|0|24374674|9|0|4|2
2736|1472|nba|WAS|1990|6|16.6|4.1|2.3|1|0.3|0|1995|78.9|79|1|56553143|7|8|2|3
2737|258|nba|WAS|1990|7|18.2|2.4|3.1|1|0.1|0|1994|78.9|76|1|77663044|7|6|1|0
2738|1400|nba|WAS|1990|14|15.1|3.4|1|0.8|0.3|0|1998|75.6|79|1|46332014|3|13|2|3
2739|1473|nba|WAS|1990|6|13.2|2.7|1.9|0.7|0.1|0|1992|71.4|77|0|00120010|8|1|1|1
2740|1474|nba|WAS|1990|1|7.8|1.6|3.8|0.7|0.1|0|2000|68.2|72|1|65503003|2|16|2|2
2741|675|nba|WAS|2000|3|29.3|3.5|6.1|2|0.3|1|2006|91.4|76|1|99997599|6|10|4|0
2742|428|nba|WAS|2000|7|22|6.3|4.7|2.9|0.3|0|2005|89.7|77|0|55693798|7|6|9|1
2743|330|nba|WAS|2000|6|22.9|5.7|5.2|1.4|0.4|1|2002|88.5|78|0|45694599|3|1|6|2
2744|906|nba|WAS|2000|14|20.3|6.7|4.9|2.2|0.3|1|2008|88.1|79|1|77997798|7|6|6|2
2745|438|nba|WAS|2000|12|21.4|10.2|1.5|1.3|0.4|1|2008|86.9|81|1|57578874|6|8|2|2
2746|486|nba|WAS|2000|6|21.5|3.7|4.5|0.9|0.4|1|2003|85.5|78|0|45483167|5|6|1|0
2747|485|nba|WAS|2000|28|18.2|7|2.9|0.9|0.4|1|2001|84.1|81|0|53377455|6|0|1|3
2748|609|nba|WAS|2000|6|20|3.4|2.7|0.6|0.2|1|2002|81.4|79|0|22261024|4|1|0|2
2749|1275|nba|WAS|2000|3|12.2|3.2|7|1.3|0.1|0|2001|81.3|75|0|43551253|8|1|2|1
2750|1475|nba|WAS|2000|24|14.1|6.3|2.1|1|0.9|0|2010|80.4|83|0|32236632|9|1|3|2
2751|1476|nba|WAS|2000|16|9.8|10.3|0.4|0.4|2.1|0|2010|79.8|84|0|00007901|20|0|3|2
2752|1477|nba|WAS|2000|24|10.9|7.4|1.5|0.9|0.7|0|2004|77.9|83|0|11114610|13|0|2|1
2753|43|nba|WAS|2000|24|8.3|6.6|3.1|1.1|0.5|1|2003|76.6|83|0|01323530|6|1|5|2
2754|1478|nba|WAS|2000|24|8.9|6.7|0.9|0.5|1.6|0|2004|75.6|81|0|00003601|14|0|3|0
2755|1168|nba|WAS|2000|6|11.2|2.9|3.1|0.8|0.2|0|2008|73.3|77|1|56532014|5|17|2|2
2756|1360|nba|WAS|2000|7|8.4|2.9|4.8|1|0|0|2008|73|76|0|21430021|9|5|3|3
2757|764|nba|WAS|2010|3|23.1|4.2|10.7|2|0.6|1|2017|91|75|0|75893699|10|6|6|1
2758|1259|nba|WAS|2010|7|30.5|4.2|6.1|1.2|0.4|1|2020|89.1|76|1|99997289|6|12|1|2
2759|1475|nba|WAS|2010|24|16.8|8.2|2.3|1.5|0.8|0|2011|84.8|83|0|53358773|10|0|3|0
2760|1479|nba|WAS|2010|16|11.9|8.8|0.6|0.6|2.5|0|2012|81.9|84|0|10008801|16|0|4|3
2761|1252|nba|WAS|2010|16|13.2|9.5|1.7|0.5|1.5|0|2014|81.8|83|0|21118811|11|0|3|4
2762|549|nba|WAS|2010|24|14.2|5.5|2.9|1.2|0.9|0|2014|80.8|83|0|33346642|10|0|5|1
2763|742|nba|WAS|2010|12|14.4|6.2|2.5|1.6|0.3|0|2014|80.7|80|1|68765678|7|17|5|2
2764|1480|nba|WAS|2010|12|14.7|6.4|2|1.5|0.5|0|2018|79.9|80|1|57655667|5|11|4|2
2765|1254|nba|WAS|2010|24|14|6.5|1.7|1.1|0.6|0|2017|78.6|81|0|33215431|8|7|3|2
2766|1481|nba|WAS|2010|16|13.2|7.2|1.8|0.5|1.1|0|2020|77.5|81|0|22117611|11|7|2|1
2767|1482|nba|WAS|2010|24|8.4|6.5|0.8|1|0.9|0|2012|73.9|80|0|00002520|12|0|3|2
2768|1483|nba|WAS|2010|7|8.9|3.5|5|1|0.2|0|2019|73|79|0|22441131|9|10|3|3
2769|300|nba|WAS|2010|14|11.8|4.5|1.2|1|0.4|0|2018|72.9|80|1|36322224|6|15|3|3
2770|1289|nba|WAS|2010|6|11.4|3.9|1.9|0.6|0.2|0|2013|72.3|79|1|46422013|6|17|3|2
2771|1484|nba|WAS|2010|24|7.9|4.9|0.6|0.3|1.3|0|2012|70|81|0|00002501|9|0|2|2
2772|1485|nba|WAS|2010|7|7.3|2.7|1.8|0.9|0.2|0|2016|65.8|77|1|35310013|7|17|3|2
2773|564|nba|WAS|2020|3|22.2|11.5|11.7|1.4|0.4|1|2021|92.1|76|0|75894899|5|7|5|3
2774|1259|nba|WAS|2020|7|31.3|4.7|4.4|1.2|0.4|1|2021|88.6|76|1|99896389|5|8|2|1
2775|912|nba|WAS|2020|24|25.3|10.1|2.3|1.2|1.2|1|2027|88.4|82|0|85369877|8|4|6|1
2776|243|nba|WAS|2020|24|23.2|8.4|2.7|0.9|1.5|1|2023|86.7|86|1|59779857|4|11|4|1
2777|914|nba|WAS|2020|28|22.2|6.6|4.2|0.5|0.7|0|2024|84.2|80|1|69888548|5|11|1|2
2778|67|nba|WAS|2020|1|17.6|2.6|8.8|1.4|0.1|1|2027|83.2|74|1|99957277|2|17|1|0
2779|1486|nba|WAS|2020|16|16.3|7.4|2.7|0.8|2|0|2026|82.9|84|1|26549836|7|7|3|2
2780|694|nba|WAS|2020|3|20.5|3|4.5|1.3|0.4|0|2025|81.8|76|1|99987278|4|19|2|2
2781|1487|nba|WAS|2020|14|17.6|4.6|4.4|0.8|1.1|0|2027|81.6|80|1|79887448|5|14|2|2
2782|1488|nba|WAS|2020|4|16.7|7.1|3.1|1.1|0.4|0|2027|81|81|0|24474564|7|8|1|2
2783|1291|nba|WAS|2020|14|14.7|7.2|3.8|0.8|0.5|1|2024|79.8|80|1|56766543|9|9|3|3
2784|503|nba|WAS|2020|24|10.9|8|1.5|1|2.2|0|2024|79.7|82|0|21105821|19|0|6|2
2785|1489|nba|WAS|2020|14|12.3|5|3.4|1.3|0.7|0|2025|77.2|79|0|24452462|7|11|3|2
2786|873|nba|WAS|2020|28|13.8|5.5|1.4|0.8|0.1|0|2021|73.9|80|0|21132220|6|7|1|1
2787|1490|nba|WAS|2020|3|9.8|4.2|4.4|0.7|0.3|0|2025|72.6|76|1|66734024|2|18|1|4
2788|1491|nba|WAS|2020|14|8.8|5.7|1|1|0.6|0|2025|70.5|78|1|25311324|9|15|3|1
2789|642|star|EAST|1960|16|50.4|25.7|2.4|0.9|2.7|1|1962|96.5|85|0|74269937|14|0|6|4
2790|1004|star|EAST|1960|3|31.4|9.9|11|2.1|0.2|1|1964|93.8|77|1|99998699|13|6|5|3
2791|889|star|EAST|1960|16|28.8|14.5|4.1|1.1|2.2|1|1970|92|86|0|74489968|11|0|8|4
2792|174|star|EAST|1960|16|15|24.7|4.7|1.1|2.8|1|1964|91|82|0|12327942|10|0|9|3
2793|1186|star|EAST|1960|12|26.1|13.6|4.3|1.1|1|1|1970|89.8|78|0|24487888|12|0|5|3
2794|645|star|EAST|1960|24|18.3|18.4|4.1|1.1|1.2|1|1969|88.8|80|0|22326952|11|0|2|2
2795|11|star|EAST|1960|2|29.5|6.4|6.9|1.6|0.2|1|1962|88.7|76|1|98996399|10|6|4|3
2796|1091|star|EAST|1960|24|21.1|14.5|2.3|0.9|2|1|1969|88|82|0|32128922|12|0|6|3
2797|175|star|EAST|1960|6|24.2|7.8|6.8|1.6|0.2|1|1970|87.9|77|1|88996498|10|6|8|4
2798|572|star|EAST|1960|3|27.1|4.7|6.4|1.6|0.2|1|1968|87.4|75|0|54590288|10|0|4|3
2799|1456|star|EAST|1960|24|13.8|18.2|2.6|0.9|2.5|1|1969|87.2|79|0|11104921|15|0|6|4
2800|1092|star|EAST|1960|1|20.9|6|8.2|1.8|0.2|1|1970|86.8|76|0|53641485|11|0|9|3
2801|1187|star|EAST|1960|24|23.6|12.2|3.7|1|0.7|1|1961|85.7|80|0|43348765|10|0|4|2
2802|1099|star|EAST|1960|3|25.8|3.5|4.9|1.4|0.2|1|1969|85.5|75|0|43470166|8|0|5|4
2803|1457|star|EAST|1960|12|17.3|13.9|3.4|1|1|1|1970|85.5|78|0|01222841|12|0|9|1
2804|1188|star|EAST|1960|3|23.3|6.1|4.7|1.4|0.2|1|1964|85.4|74|1|87763265|10|6|3|3
2805|186|star|EAST|1960|12|25|11.6|2.6|0.9|0.7|1|1962|85.2|78|1|57557644|11|6|3|2
2806|176|star|EAST|1960|6|25.9|5.1|2.8|1.2|0.2|1|1965|84.3|76|1|66562144|10|6|5|2
2807|997|star|EAST|1960|24|18.6|12.3|2.3|0.9|1.6|1|1963|84.2|80|0|21105820|14|0|3|3
2808|1189|star|EAST|1960|24|15.7|13|2.7|0.9|1.7|1|1963|83.4|81|0|11104811|11|0|5|4
2809|177|star|EAST|1960|1|18.1|4.4|7.7|1.7|0.2|1|1961|83.4|73|0|43520263|10|0|7|3
2810|316|star|EAST|1960|3|21.8|3.2|5.5|1.5|0.2|1|1970|83.2|73|1|87753156|10|6|4|3
2811|575|star|EAST|1960|12|17.9|13.5|2.3|0.9|0.8|1|1968|82.8|78|0|00121820|16|0|6|3
2812|647|star|EAST|1960|6|23.2|8.6|2.4|0.9|0.6|1|1961|82.5|76|1|56432324|15|6|4|4
2813|1300|star|EAST|1960|6|22.8|6.5|2.2|0.8|0.6|1|1970|82.2|77|0|11130112|14|0|3|3
2814|178|star|EAST|1960|12|22.1|9.5|2.1|0.8|0.6|1|1962|81.9|79|1|46435524|12|6|6|3
2815|705|star|EAST|1960|24|18.1|12.1|1.9|0.8|0.7|1|1963|81.5|77|0|10003710|16|0|2|4
2816|711|star|EAST|1960|6|19.6|4.3|3.9|1.3|0.2|1|1969|81.2|77|1|66642145|8|6|3|2
2817|1299|star|EAST|1960|6|19.8|7.5|2.7|0.9|0.5|1|1963|80.8|78|1|45432224|12|6|3|3
2818|310|star|EAST|1960|6|19.3|8.1|2.3|0.9|0.6|1|1967|80.4|79|0|01120320|13|0|4|4
2819|649|star|EAST|1960|6|13.7|9.8|4.9|1.4|0.2|1|1962|80|78|0|11430561|10|0|4|2
2820|580|star|EAST|1960|3|20.8|3|3.1|1.2|0.2|1|1970|79.5|75|1|66531025|9|6|2|3
2821|179|star|EAST|1960|12|20|8.4|1.3|0.7|0.6|1|1967|79.4|79|0|00021410|13|0|4|4
2822|1190|star|EAST|1960|24|14.8|12.9|1.2|0.7|0.8|1|1965|79.4|81|0|00003800|16|0|3|2
2823|578|star|EAST|1960|3|20.3|3.3|2.9|1.2|0.2|1|1967|78.8|75|0|21130021|10|0|2|2
2824|999|star|EAST|1960|24|17.1|9.8|1.1|0.7|0.6|1|1964|78.8|80|0|00002500|14|0|1|2
2825|1191|star|EAST|1960|1|14.5|3.9|5.5|1.5|0.2|1|1961|78.1|73|0|31400130|11|0|4|2
2826|1303|star|EAST|1960|2|18.4|3.6|3.2|1.2|0.2|1|1966|78.1|73|1|55510015|9|6|3|4
2827|1192|star|EAST|1960|4|18.6|6.6|1.2|0.7|0.5|1|1963|77.2|79|0|00010200|8|0|3|1
2828|881|star|EAST|1960|6|18|2.9|3|1.2|0.2|1|1968|77|76|0|10120010|10|0|3|3
2829|587|star|EAST|1970|24|34.5|14.1|2.2|1.1|2.1|1|1975|94.1|81|0|74259966|13|0|4|2
2830|702|star|EAST|1970|24|21.4|18.1|2|1.1|3|1|1974|91.9|81|0|42128942|12|0|8|4
2831|30|star|EAST|1970|24|24.8|17.6|1.8|1|1.5|1|1979|91.3|82|0|53139943|16|0|8|2
2832|508|star|EAST|1970|24|23|12.6|4.7|2.6|0.5|1|1976|91.2|80|0|54558896|10|0|6|3
2833|175|star|EAST|1970|6|28.9|9|7.5|1.4|0.7|1|1971|91.2|77|1|89998499|12|6|8|4
2834|188|star|EAST|1970|24|20.5|16.2|4.1|1.1|2.5|1|1973|91.1|81|0|33338953|8|0|6|3
2835|1196|star|EAST|1970|12|26.9|7.4|4.6|2.2|1.8|1|1980|91|79|0|25596897|12|0|6|3
2836|1186|star|EAST|1970|12|23.3|12.2|5.9|1.2|0.9|1|1972|89.9|78|0|24586787|12|0|4|3
2837|16|star|EAST|1970|2|31.1|5.1|5.4|1.2|0.3|1|1977|89.7|77|1|88895179|9|6|2|1
2838|1336|star|EAST|1970|6|33.1|5.2|2.6|1.4|1|1|1980|89.7|79|1|78584475|13|3|2|3
2839|17|star|EAST|1970|24|22.7|15.7|2.1|0.9|1|1|1978|89.2|79|0|42118833|14|0|2|2
2840|106|star|EAST|1970|3|15.3|6.6|10.1|3.2|0.4|1|1980|88.8|77|0|44661692|9|3|9|3
2841|1456|star|EAST|1970|24|13|17.6|3.7|1|2.6|1|1972|88.4|79|0|11204932|12|0|5|2
2842|1092|star|EAST|1970|1|21.5|6|6.1|2.4|0.2|1|1975|88.3|76|1|98845598|10|6|9|2
2843|189|star|EAST|1970|12|21.3|10.4|4.5|1.7|0.6|1|1980|88.2|81|1|67877787|7|3|6|3
2844|879|star|EAST|1970|3|25.2|3.5|8|1.7|0.2|1|1972|88.1|74|0|54681288|10|0|4|3
2845|6|star|EAST|1970|6|25.4|5.4|3.3|2.5|0.4|1|1974|87.9|77|1|78773587|9|6|5|0
2846|1091|star|EAST|1970|24|20.9|13.7|2|0.8|2.1|1|1971|87.7|82|0|31118912|12|0|6|0
2847|826|star|EAST|1970|28|20.4|10.7|4.5|1.1|1.7|1|1971|87.7|80|0|33366753|10|0|4|2
2848|714|star|EAST|1970|12|24.5|9|3.1|1.1|0.8|1|1974|87.7|80|1|57677555|9|6|2|3
2849|1337|star|EAST|1970|12|22.1|9.8|4.1|1.9|0.2|1|1979|87.7|81|1|67787787|7|6|4|3
2850|1457|star|EAST|1970|12|18.2|17.1|2.9|0.9|1.2|1|1971|87.6|78|0|01222931|13|0|9|1
2851|586|star|EAST|1970|16|23.6|9.3|2.6|0.9|1.4|1|1979|87.4|83|0|43139623|11|0|3|1
2852|829|star|EAST|1970|6|24.6|3.8|5.6|2.1|0.1|1|1978|87|75|1|88883387|8|6|4|4
2853|2|star|EAST|1970|1|20.5|4.6|8.4|1.8|0.2|1|1973|86.9|73|1|97935377|10|6|5|2
2854|19|star|EAST|1970|12|21.6|8.6|1.9|1.8|0.4|1|1976|86|78|0|12241672|16|0|3|3
2855|1460|star|EAST|1970|2|21.8|3.8|3.2|2.3|0.8|1|1975|85.9|75|1|77651568|9|6|6|2
2856|190|star|EAST|1970|1|23.1|5.6|5.3|1.4|0.2|1|1972|85.8|75|1|97834265|8|6|5|3
2857|390|star|EAST|1970|4|21.9|6.8|4.7|1.3|0.3|1|1979|85.6|80|0|23472364|8|0|3|1
2858|773|star|EAST|1970|6|22.9|7.2|3|1.5|0.2|1|1978|85.3|78|1|66663375|12|6|3|2
2859|20|star|EAST|1970|24|16.5|10.3|2.3|1.2|1.7|1|1980|85.2|80|0|11103731|15|0|9|2
2860|349|star|EAST|1970|16|21.7|8.9|2|0.6|1.2|1|1980|85.2|85|0|31028602|14|0|1|3
2861|575|star|EAST|1970|12|18.1|10.7|3.6|0.9|0.5|1|1974|84.9|78|0|01231532|10|0|9|2
2862|1198|star|EAST|1970|12|15.6|10.9|2.2|1.7|0.5|1|1975|84.3|79|0|01221751|12|0|4|2
2863|998|star|EAST|1970|6|20.4|5.7|4.7|0.9|0.7|1|1979|84.1|78|1|67654235|10|6|9|1
2864|391|star|EAST|1970|4|17|7.7|5.1|1.2|0.7|1|1972|84|79|0|12451352|8|0|4|3
2865|1099|star|EAST|1970|3|20.9|4.2|3.5|1.4|0.4|1|1975|83.8|75|1|76642245|9|6|3|1
2866|716|star|EAST|1970|6|22.3|6.8|2.2|0.8|0.6|1|1972|83.1|79|1|46443214|11|6|3|4
2867|393|star|EAST|1970|2|21.9|3.6|3.8|1.1|0.2|1|1974|82.8|76|1|76652034|7|6|2|2
2868|1300|star|EAST|1970|6|22.9|6.1|2.2|0.8|0.5|1|1971|82.4|77|0|11030112|11|0|2|2
2869|1199|star|EAST|1970|6|20.8|4|2.5|1.4|0.3|1|1976|82.3|78|1|56441246|10|6|3|2
2870|396|star|EAST|1970|1|15.4|4.1|6.7|1.6|0.2|1|1972|82|75|0|42410251|10|0|4|2
2871|572|star|EAST|1970|3|16.2|2.9|6|1.4|0.3|1|1976|81.9|75|0|32430131|10|0|3|2
2872|22|star|EAST|1970|2|18.5|2.5|4.7|1.5|0.3|1|1980|81|74|1|76731137|9|3|8|2
2873|715|star|EAST|1970|3|20.2|2.1|4.3|1.4|0.1|1|1979|80.8|69|1|76631036|6|6|2|3
2874|92|star|EAST|1970|1|14.1|2.5|8.4|1.3|0.1|1|1980|80.7|73|1|86815036|12|3|3|2
2875|12|star|EAST|1970|24|10.6|12.5|2.7|0.7|0.3|1|1975|80.1|79|0|00101610|11|0|9|4
2876|1096|star|EAST|1970|6|16.1|3.7|4.5|1.1|0.4|1|1973|79.4|77|1|56631025|7|6|4|4
2877|705|star|EAST|1970|24|16.7|8.7|1.2|0.7|0.7|1|1971|79.1|77|0|00001400|16|0|2|3
2878|704|star|EAST|1970|24|14.8|7.7|1.5|0.8|0.7|1|1973|78.2|81|0|00001300|12|0|2|2
2879|330|star|EAST|1980|6|35|5.5|5.9|3.2|1.6|1|1988|93.9|78|1|89997799|14|3|9|4
2880|1103|star|EAST|1980|16|28.6|10.9|2.2|1|4|1|1990|92.9|84|0|63159835|13|0|6|3
2881|189|star|EAST|1980|12|28.7|10.5|6.6|1.6|1.2|1|1985|92.3|81|1|79999799|8|3|6|3
2882|729|star|EAST|1980|12|23|14.6|4.9|1.8|1.5|1|1987|91.9|78|0|25587996|16|3|6|2
2883|30|star|EAST|1980|24|24.5|15.3|1.3|1.1|2|1|1983|90.9|82|0|53139943|15|0|9|2
2884|593|star|EAST|1980|1|21.2|4.5|13.9|2.3|0.3|1|1985|90.8|73|1|98946488|8|3|6|3
2885|1196|star|EAST|1980|12|24.6|8|4.4|2.1|1.8|1|1981|90.5|79|0|25485896|13|0|6|4
2886|29|star|EAST|1980|12|30.3|7.9|2.6|1.8|0.6|1|1986|89.8|80|1|68688686|11|3|3|3
2887|199|star|EAST|1980|24|26.1|9.9|2.6|0.5|2.2|1|1987|89.4|82|0|53139724|16|0|9|2
2888|90|star|EAST|1980|4|32.9|5.8|3.7|1.3|0.3|1|1985|89.4|79|0|24393277|13|0|2|0
2889|1466|star|EAST|1980|24|22.2|12.3|3.9|0.9|1|1|1984|88.8|82|0|43348844|15|0|4|0
2890|106|star|EAST|1980|3|20.1|5.6|8.2|3|0.3|1|1985|88.7|77|0|54671694|8|2|6|4
2891|200|star|EAST|1980|16|19.9|10.8|1.8|0.9|2.4|1|1982|87.7|85|0|21028811|14|0|5|4
2892|836|star|EAST|1980|24|23.6|9.1|2.9|1.5|0.8|1|1985|87.6|81|0|53348673|8|0|4|3
2893|20|star|EAST|1980|24|18.6|11.8|2.7|1|1.5|1|1982|87.2|80|0|21115831|13|0|9|2
2894|331|star|EAST|1980|14|16.5|6.7|5.4|2.6|1.2|1|1990|87.2|80|0|24561882|8|3|6|3
2895|321|star|EAST|1980|16|18.5|10.2|1.7|0.6|2.7|1|1982|86.7|86|0|11018801|16|0|6|4
2896|33|star|EAST|1980|3|23.8|3.7|5.9|1.7|0.2|1|1983|86.3|78|1|98885386|9|3|3|2
2897|844|star|EAST|1980|6|21.4|7|4.5|1.3|0.7|1|1983|86.1|79|0|23461363|9|0|4|2
2898|1010|star|EAST|1980|3|21.7|5.4|5.2|1.6|0.5|1|1985|85.8|76|1|88864476|13|3|9|2
2899|108|star|EAST|1980|24|17|12.5|1.5|1.1|1.3|1|1983|85.6|80|0|11104820|19|0|6|4
2900|535|star|EAST|1980|1|16.9|4.7|8.6|1.9|0.1|1|1989|85.4|75|1|97926378|7|7|4|3
2901|406|star|EAST|1980|24|17.2|8|2.2|0.8|2.8|1|1989|85.4|82|0|11004701|13|0|9|2
2902|1203|star|EAST|1980|1|15.4|2.9|9.2|2.5|0.3|1|1986|85|73|1|97915369|14|3|9|3
2903|594|star|EAST|1980|16|17.5|12.4|1.9|0.8|0.9|1|1985|84.9|83|0|10007800|12|0|3|4
2904|31|star|EAST|1980|1|14.2|4.6|9.3|1.8|0.5|1|1988|84.9|76|0|43621462|11|1|6|3
2905|783|star|EAST|1980|7|24.6|3.6|3.8|1.3|0.2|1|1990|84.8|79|1|77674164|8|9|2|4
2906|405|star|EAST|1980|1|18.9|3|8.4|1.5|0.1|1|1989|84.6|72|1|97825156|10|6|4|2
2907|407|star|EAST|1980|16|18.9|9.2|3.7|0.8|0.5|1|1989|84.5|84|0|11226512|13|0|3|1
2908|392|star|EAST|1980|4|24.5|6.1|1.7|0.8|0.6|1|1981|84.4|79|0|11041123|8|0|1|4
2909|253|star|EAST|1980|6|21.6|5.4|3.3|1.1|0.2|1|1982|83.3|78|0|21250142|12|0|2|2
2910|22|star|EAST|1980|2|19.1|2.4|5.4|1.7|0.1|1|1981|82.3|74|0|32440252|10|0|6|2
2911|202|star|EAST|1980|3|15.7|4|6.8|1.2|0.5|1|1985|81.9|76|1|76744135|9|3|8|3
2912|1435|star|EAST|1980|2|22|2.7|3.7|0.9|0.2|1|1987|81.1|76|1|66542013|8|3|2|3
2913|1205|star|EAST|1980|2|20.4|2.5|4.8|0.9|0.3|1|1984|81.1|75|1|66642013|12|3|1|2
2914|203|star|EAST|1980|3|15.7|3.1|6.2|1.4|0.2|1|1988|80.8|77|1|76744146|6|12|3|2
2915|511|star|EAST|1980|8|14.4|5.2|2.5|1.3|1.5|1|1982|80.5|81|0|11100521|16|0|9|3
2916|116|star|EAST|1980|2|19.8|2.5|3.9|1.2|0.2|1|1984|80.3|75|0|21230021|9|0|3|1
2917|596|star|EAST|1980|3|17.8|2.8|4.9|0.8|0|1|1990|79.4|75|1|65633013|8|3|9|2
2918|92|star|EAST|1980|1|13.8|2.2|7.7|0.9|0.2|1|1981|79.1|73|1|86705014|14|3|2|2
2919|586|star|EAST|1980|16|13.5|5.2|3|1|0.8|1|1982|78.1|83|0|00111300|12|0|4|1
2920|341|star|EAST|1980|28|8.8|9.7|0.9|0.6|0.7|1|1990|75|79|0|00000500|20|0|9|4
2921|899|star|EAST|1990|16|29.3|13.2|2.4|0.9|2.9|1|1994|93.4|85|0|63269936|16|0|5|3
2922|330|star|EAST|1990|6|32.6|6.7|5.5|2.8|0.8|1|1993|93|78|1|89997799|10|3|9|3
2923|1103|star|EAST|1990|16|26.6|11.2|3|1|3.2|1|1991|92.2|84|0|64259845|11|0|6|4
2924|600|star|EAST|1990|14|21.4|9|7.3|1.8|0.6|1|1997|91.3|80|0|34694695|10|0|6|3
2925|614|star|EAST|1990|24|20.1|10.3|4.6|1.7|1.9|1|1997|91|82|0|44447873|13|4|6|0
2926|331|star|EAST|1990|14|22|8.7|5.6|2.9|0.8|1|1994|90.9|80|0|35684895|10|5|9|3
2927|266|star|EAST|1990|24|23.2|10.4|2.3|1|2.7|1|1996|90.8|82|0|53138833|13|0|6|2
2928|729|star|EAST|1990|12|27.6|10.1|4.2|1.6|0.5|1|1991|90.7|78|0|25486698|13|4|5|2
2929|54|star|EAST|1990|28|22.4|10.2|3.3|1.7|0.7|1|1998|90|81|0|54377773|9|5|3|3
2930|545|star|EAST|1990|3|28.4|3.8|4.7|2.1|0.1|1|2000|89.9|72|1|87782387|7|5|4|2
2931|136|star|EAST|1990|14|25.7|5.8|3.9|1.3|1.1|1|2000|89.4|78|1|56675475|6|4|4|3
2932|29|star|EAST|1990|12|25.9|9|3.3|1.5|0.8|1|1991|89.3|80|1|68688585|11|5|3|2
2933|189|star|EAST|1990|12|19.4|8.5|7.2|1.8|1|1|1991|89.3|81|1|68987787|6|6|6|1
2934|123|star|EAST|1990|24|20.2|11.3|3.4|0.9|1.8|1|1994|89.1|82|0|33227822|9|3|5|2
2935|1021|star|EAST|1990|24|21|10.3|2.7|1|1.4|1|1997|89|83|0|32228722|13|1|3|3
2936|1159|star|EAST|1990|7|21.7|4.3|7.1|2|0.5|1|1996|88.9|79|0|45682594|10|7|5|2
2937|664|star|EAST|1990|1|20.3|3.4|8.6|1.9|0.1|1|1997|88.6|72|1|98936279|5|14|5|3
2938|407|star|EAST|1990|16|21.5|10.4|3.6|0.9|1.1|1|1992|88|84|0|32249723|14|0|4|2
2939|90|star|EAST|1990|4|28.4|5|4.6|0.9|0.3|1|1991|87.8|79|0|23383057|8|0|1|0
2940|126|star|EAST|1990|1|18.8|3.9|9.6|1.9|0.2|1|1994|87.8|73|1|97926368|8|3|4|2
2941|268|star|EAST|1990|6|20.1|4.8|4.2|2.7|0.7|1|2000|87.7|78|1|77763688|6|10|8|2
2942|485|star|EAST|1990|28|22.1|8.1|4.4|0.8|0.5|1|1996|87.7|81|0|32375334|8|0|1|3
2943|32|star|EAST|1990|24|18.3|15.5|2.1|0.9|0.7|1|1992|87.7|84|0|10117910|11|1|1|3
2944|41|star|EAST|1990|1|13.8|5.2|9.7|2.6|0.5|1|1994|87.5|72|1|97916579|6|10|9|3
2945|269|star|EAST|1990|12|22.1|10.5|4.3|0.6|0.3|1|1993|87.4|79|0|12364534|12|1|1|2
2946|471|star|EAST|1990|12|19.1|9.5|6|1|0.3|1|1993|87.1|82|1|56776544|11|3|3|4
2947|417|star|EAST|1990|1|19.5|3.9|6.3|1.8|0.4|1|1997|87.1|71|1|86823366|4|6|6|2
2948|416|star|EAST|1990|24|18|9.3|2.5|1.4|1.1|1|1998|87|82|0|21214630|11|0|5|3
2949|42|star|EAST|1990|16|13.3|11.6|1.4|0.6|3.3|1|1997|86.9|86|0|00007902|14|0|9|3
2950|486|star|EAST|1990|6|23.6|3.8|4.5|1.3|0.4|1|2000|86.9|78|0|34471164|10|6|2|2
2951|218|star|EAST|1990|3|20.6|3.3|7.5|1.8|0|1|1995|86.8|71|1|98964268|8|12|4|3
2952|270|star|EAST|1990|12|26.8|4|2|0.9|0.3|1|1997|86.3|80|1|68464024|9|9|0|3
2953|43|star|EAST|1990|24|18.1|8.8|2.7|1.2|0.8|1|1997|86.1|83|0|22214520|10|2|4|3
2954|406|star|EAST|1990|24|16.5|8.7|2.9|0.7|2.6|1|1993|86|82|0|11114701|12|0|8|1
2955|333|star|EAST|1990|24|15.1|11|3.4|1.1|1.2|1|1994|85.8|82|0|11214820|11|0|8|2
2956|273|star|EAST|1990|6|22.1|3.9|3.7|2.2|0.5|1|1991|85.6|75|1|77752477|9|7|6|4
2957|223|star|EAST|1990|6|22.1|4.4|3.8|1.3|0.2|1|2000|85.5|77|1|77653155|5|9|2|4
2958|524|star|EAST|1990|1|18.1|4|7.6|1.9|0.1|1|1992|85.5|70|1|97825368|6|10|4|2
2959|341|star|EAST|1990|28|9.8|18.7|2.3|0.8|0.9|1|1992|85.5|79|0|00112910|14|5|9|2
2960|593|star|EAST|1990|1|16.2|3.3|9.3|1.6|0.2|1|1991|84.9|73|0|53511152|8|3|4|2
2961|201|star|EAST|1990|6|20.8|4.8|2.3|1.5|1.3|1|1992|84.6|79|1|57442547|9|3|5|4
2962|56|star|EAST|1990|12|20.9|6|2.4|1|0.5|1|2000|84.6|79|1|35332123|3|5|1|3
2963|44|star|EAST|1990|6|20.1|4.2|4|1|0.4|1|1998|84.6|80|1|45553023|7|8|2|2
2964|1012|star|EAST|1990|2|13.6|5.7|5.5|3|0.2|1|1991|84.2|76|0|32530572|9|2|9|4
2965|405|star|EAST|1990|1|17.3|3|7.8|1.4|0.1|1|1994|84.1|72|1|86815136|7|9|4|2
2966|1110|star|EAST|1990|2|19|3.1|5.9|1.6|0.1|1|1994|84|77|1|76863267|5|11|6|2
2967|131|star|EAST|1990|24|12.9|13.6|1|0.7|0.8|1|1998|83.9|81|0|00003800|12|0|0|0
2968|199|star|EAST|1990|24|18.4|7.1|1.9|0.4|2.1|1|1991|83.8|82|0|11004601|14|1|6|2
2969|596|star|EAST|1990|3|23.5|1.9|4|1|0.1|1|1993|82.7|75|1|76652023|6|6|9|3
2970|783|star|EAST|1990|7|21.1|2.8|3.3|1|0.2|1|1996|82.5|79|1|66552024|5|12|3|4
2971|200|star|EAST|1990|16|14.9|10.6|0.8|0.8|1.3|1|1991|82.4|85|0|00006800|19|0|3|4
2972|332|star|EAST|1990|24|11.8|11.8|2.7|1.3|0.2|1|1994|82.4|81|0|00201730|12|0|9|2
2973|786|star|EAST|1990|16|16.7|6.9|1.4|0.5|1.2|1|1998|82.2|88|0|00004500|3|0|3|2
2974|419|star|EAST|1990|24|13.8|10.9|0.8|0.8|0.6|1|1995|81.4|81|0|00002600|15|0|2|1
2975|604|star|EAST|1990|6|19.7|3.3|2.7|0.8|0.2|1|2000|81.1|78|1|35321012|3|6|3|4
2976|792|star|EAST|1990|24|10|9.9|0.9|0.7|1.3|1|2000|79|83|0|00002701|12|0|3|3
2977|1015|star|EAST|1990|3|20.5|2.4|2.2|0.8|0.2|1|1991|78.7|76|1|55320003|9|3|1|2
2978|346|star|EAST|1990|3|14.8|2.1|3.9|1|0.1|1|1994|76.6|74|1|55511004|6|4|3|4
2979|426|star|EAST|2000|13|29.7|7.3|8.6|1.6|1|1|2010|93.8|81|1|89998699|9|8|9|3
2980|370|star|EAST|2000|3|30.2|5|7.5|2.2|1.3|1|2009|93.5|76|0|75792699|9|5|8|2
2981|739|star|EAST|2000|6|32.1|6.5|5.5|1.7|0.8|1|2003|93.2|80|1|89898599|7|8|5|2
2982|545|star|EAST|2000|3|30.7|4|7.9|2.4|0.1|1|2005|92.9|72|0|75791399|8|6|5|2
2983|675|star|EAST|2000|3|29.3|3.5|6.1|2|0.3|1|2006|91.4|76|1|99996498|6|10|4|2
2984|211|star|EAST|2000|6|25.9|7.3|4.4|1.8|0.8|1|2003|91|79|0|45593696|8|8|5|4
2985|71|star|EAST|2000|24|20.6|13.8|1.4|1|2.9|1|2009|91|82|0|32118921|15|0|9|4
2986|486|star|EAST|2000|6|29.8|3.9|5.1|1.2|0.7|1|2001|90.8|78|1|88796278|6|8|3|3
2987|276|star|EAST|2000|3|22.9|4.3|7.5|2.4|0.4|1|2004|90.8|75|0|75782596|8|13|5|0
2988|136|star|EAST|2000|14|27.6|5.5|3.9|1.5|1.1|1|2001|90.7|78|1|79786486|7|7|4|2
2989|137|star|EAST|2000|3|18.7|6.3|8.9|2.2|0.3|1|2003|90.2|76|1|87965597|6|9|8|3
2990|899|star|EAST|2000|16|22.9|10.4|2.7|0.5|2.3|1|2005|90.2|85|0|32139813|16|0|6|2
2991|54|star|EAST|2000|28|22.1|8.8|5|1.5|0.5|1|2002|89.8|81|1|69887588|8|12|3|4
2992|797|star|EAST|2000|24|20.1|10|2.1|0.8|2.6|1|2004|89.5|83|0|21017711|6|0|5|2
2993|981|star|EAST|2000|24|22.6|10.7|2.5|0.6|1.3|1|2007|89|83|0|42138813|9|1|3|2
2994|122|star|EAST|2000|3|23.9|3.1|7.6|1.2|0.1|1|2001|88.8|74|0|55571056|9|8|1|2
2995|52|star|EAST|2000|28|21.2|9|3.1|1.3|1.1|1|2002|88.7|81|0|43265652|9|1|3|4
2996|330|star|EAST|2000|6|22.9|5.7|5.2|1.4|0.4|1|2002|88.5|78|0|34482375|3|1|6|2
2997|684|star|EAST|2000|24|20.2|11.7|3.6|1|0.5|1|2010|88.5|81|0|22226733|13|0|3|3
2998|798|star|EAST|2000|12|25.8|5.1|2.7|1|1.4|1|2009|88.2|81|1|69577438|5|11|3|2
2999|906|star|EAST|2000|14|20.3|6.7|4.9|2.2|0.3|1|2008|88.1|79|1|56774696|7|6|6|1
3000|219|star|EAST|2000|24|18.8|9.2|3.4|1.4|1.3|1|2008|87.9|83|0|22326742|6|0|9|2
3001|277|star|EAST|2000|12|21.6|6.1|5.6|1|0.2|1|2003|87.7|80|1|46774144|4|6|2|0
3002|139|star|EAST|2000|3|21.3|3.3|6.9|1.7|0.2|1|2009|87.6|75|0|54570274|11|7|3|2
3003|56|star|EAST|2000|12|22|6.9|3.3|1.1|0.8|1|2001|87.6|79|0|13253343|4|4|2|2
3004|223|star|EAST|2000|6|22|5.2|4.6|1.5|0.2|1|2001|87.3|77|1|88764277|6|11|3|3
3005|55|star|EAST|2000|6|25|4.2|4.4|1.1|0.2|1|2007|87.3|79|1|77784055|6|9|1|2
3006|220|star|EAST|2000|3|13.7|4.4|9.8|2.3|0.1|1|2010|87.2|73|0|43640462|14|2|9|2
3007|140|star|EAST|2000|24|16.7|9.5|2.5|1.5|1.3|1|2004|87|81|0|22213740|11|0|6|2
3008|278|star|EAST|2000|14|18.2|10|2.1|1.5|1.1|1|2010|86.9|79|0|12221650|16|4|9|2
3009|438|star|EAST|2000|12|21.4|10.2|1.5|1.3|0.4|1|2008|86.9|81|1|45444644|6|8|2|3
3010|608|star|EAST|2000|24|9.5|12.4|1.7|1.8|3|1|2004|86.9|81|0|11103942|17|0|9|3
3011|548|star|EAST|2000|3|18.5|3.1|8.6|0.9|0.1|1|2006|86.6|75|1|87855024|5|13|8|3
3012|344|star|EAST|2000|14|18.3|5.3|3.7|2.1|0.7|1|2004|86.4|79|0|24340672|9|7|9|2
3013|352|star|EAST|2000|3|20.8|3.8|6|0.7|0.3|1|2010|85.4|75|0|32350013|8|1|2|2
3014|418|star|EAST|2000|16|16.9|8.6|1.3|0.7|2.1|1|2005|85.2|87|0|10006701|12|0|3|3
3015|600|star|EAST|2000|14|13.8|6.3|6.3|1.3|0.5|1|2001|84.8|80|0|12451351|8|0|6|0
3016|267|star|EAST|2000|28|16.1|9.6|3.1|1|0.3|1|2001|84.7|80|0|00221420|9|0|4|4
3017|1210|star|EAST|2000|24|12.4|8.3|1.2|0.6|3.7|1|2001|84.7|82|0|00002702|8|0|6|0
3018|266|star|EAST|2000|24|15.7|8.4|1.2|0.4|2.5|1|2002|84.5|82|0|00003601|10|0|6|0
3019|42|star|EAST|2000|16|10|13.5|1|0.4|2.7|1|2001|84.5|86|0|00007902|12|0|9|3
3020|1026|star|EAST|2000|6|21.7|5|2.3|1|0.1|1|2004|84.4|78|1|45431023|7|8|2|3
3021|610|star|EAST|2000|24|15.1|6.8|2.3|1|1.6|1|2006|83.6|83|1|25403618|3|13|5|3
3022|670|star|EAST|2000|6|17.7|4.5|3.5|1.4|0.4|1|2001|83.4|77|0|12230230|6|3|5|4
3023|60|star|EAST|2000|24|14.2|9.9|2.3|0.7|1.1|1|2010|83.4|80|0|00002600|10|0|3|2
3024|795|star|EAST|2000|24|13.7|10.1|1.4|0.3|1.9|1|2001|83.4|81|0|00002701|12|0|2|3
3025|609|star|EAST|2000|6|19.8|3.8|3.8|0.8|0.2|1|2007|82.9|79|0|11240012|7|3|2|2
3026|1165|star|EAST|2000|1|16.7|3.5|5.4|1.2|0.1|1|2009|82.7|72|1|86713025|6|11|5|1
3027|1166|star|EAST|2000|12|17.7|5.7|2.6|1|0.6|1|2009|82.6|82|1|47533218|4|16|4|3
3028|1074|star|EAST|2000|16|13.6|10.3|1|0.5|1.2|1|2004|82.3|83|0|00004700|13|0|2|1
3029|360|star|EAST|2000|24|13.1|8.3|2.6|0.9|0.6|1|2003|81.5|83|0|00102400|11|0|4|2
3030|431|star|EAST|2000|3|17.8|3.4|4.1|0.9|0.1|1|2009|81.3|73|1|66522004|3|12|3|2
3031|604|star|EAST|2000|6|18.7|3.6|2.2|0.7|0.1|1|2001|80.1|78|1|35220002|2|6|3|3
3032|426|star|EAST|2010|13|27.5|8.6|9.1|1.4|0.9|1|2018|92.7|81|1|89998599|12|8|6|2
3033|988|star|EAST|2010|28|29.5|13.6|5.6|1|1|1|2020|92.5|83|0|85599979|13|7|9|2
3034|71|star|EAST|2010|24|22.9|14.1|1.4|1.4|2.4|1|2011|91.8|82|0|53129953|14|0|9|3
3035|1215|star|EAST|2010|16|27.5|13.6|3.7|0.7|1.9|1|2019|91.6|84|0|64369937|9|7|8|1
3036|764|star|EAST|2010|3|23.1|4.2|10.7|2|0.6|1|2017|91|75|0|65792497|10|6|6|2
3037|370|star|EAST|2010|3|25.5|6.4|4.6|1.5|1.1|1|2011|90.2|76|0|45470486|10|4|6|2
3038|67|star|EAST|2010|1|29.6|4.3|9.3|1.1|0.1|1|2020|90.1|74|1|99968069|5|15|1|3
3039|1117|star|EAST|2010|24|25.3|8.2|2.6|0.9|1.9|1|2011|90|82|0|53148634|8|0|3|2
3040|352|star|EAST|2010|3|25|4.1|7.7|1|0.6|1|2011|89.8|75|1|88885158|8|8|4|2
3041|544|star|EAST|2010|12|27.4|8.1|3.1|1.2|0.7|1|2014|89.8|79|1|68677465|5|8|2|1
3042|449|star|EAST|2010|16|15|16|3|1.5|1.6|1|2018|89|83|0|12217941|18|0|6|4
3043|366|star|EAST|2010|14|23.9|6.2|5.5|1.9|0.4|1|2017|88.8|78|1|67885596|8|6|6|2
3044|147|star|EAST|2010|3|21|3.3|8.7|1.2|0.4|1|2012|88.7|75|1|88876055|5|11|1|2
3045|244|star|EAST|2010|14|23.1|7|4.1|1.9|0.4|1|2016|88.2|80|1|79886689|4|13|8|2
3046|805|star|EAST|2010|7|23.1|5.2|4.3|2.4|0.8|1|2018|88.1|75|1|88763688|7|10|9|1
3047|220|star|EAST|2010|3|13.7|5.6|11.1|1.8|0.2|1|2013|88.1|73|0|43640362|10|3|6|0
3048|377|star|EAST|2010|16|20.8|12|3.8|1|1.1|1|2019|88|81|1|25638844|7|5|5|2
3049|864|star|EAST|2010|14|26.6|7.3|3.3|1.8|0.4|1|2019|88|78|1|78775596|7|8|8|0
3050|753|star|EAST|2010|3|21.2|4.7|6.4|2.1|0.4|1|2016|88|72|1|99965479|6|15|6|2
3051|232|star|EAST|2010|1|28.9|2.7|5.9|0.9|0.2|1|2017|88|69|1|99846038|9|14|2|2
3052|1259|star|EAST|2010|7|25.6|5|5.5|1.5|0.7|1|2019|87.8|76|1|99886387|8|12|3|3
3053|367|star|EAST|2010|24|18.5|11.8|2.7|0.3|1.9|1|2015|87.7|84|0|21117801|9|0|4|2
3054|161|star|EAST|2010|3|23.8|5|6.9|1.5|0.5|1|2019|87.7|74|1|99976277|6|11|5|0
3055|1216|star|EAST|2010|3|16.4|7.8|8|2.1|0.6|1|2020|87.6|82|0|43673783|18|0|9|2
3056|68|star|EAST|2010|24|17.1|9|3.3|1.8|1.7|1|2016|87.4|79|0|23313762|10|7|8|2
3057|378|star|EAST|2010|14|27.3|5.2|3.9|1.1|0.2|1|2017|87.4|78|0|23382166|4|2|2|3
3058|359|star|EAST|2010|24|12.6|11.3|5.4|1.2|1.5|1|2014|87.2|83|0|12424841|14|0|9|2
3059|248|star|EAST|2010|7|17.7|4.2|8|1.6|0.4|1|2013|87.1|76|1|76853365|7|6|6|2
3060|619|star|EAST|2010|24|24.5|7.5|5.4|0.7|0.4|1|2019|87.1|81|1|58758337|8|12|3|1
3061|234|star|EAST|2010|1|25.6|4.4|5.9|1.2|0.4|1|2019|87|72|1|99846157|7|14|2|3
3062|806|star|EAST|2010|24|18.5|12.4|5|0.8|0.5|1|2020|87|82|0|12325723|14|2|4|2
3063|243|star|EAST|2010|24|22.7|6.6|1.2|0.8|2.4|1|2018|86.5|86|1|36328607|4|8|4|0
3064|233|star|EAST|2010|14|23.4|7|3|1.4|0.9|1|2020|86.3|80|1|79676568|7|12|5|3
3065|980|star|EAST|2010|24|15.9|10.2|5.1|1.1|1.3|1|2020|86.2|81|0|12424742|13|0|8|4
3066|817|star|EAST|2010|28|22.9|7.3|3.5|1|0.9|1|2020|86|80|1|58667446|7|11|4|2
3067|211|star|EAST|2010|6|19.4|5.2|4.5|1.1|0.4|1|2012|85.4|79|1|55653144|7|10|4|3
3068|437|star|EAST|2010|24|19|11.1|1.9|0.9|0.4|1|2017|85|82|1|36415615|6|14|1|2
3069|148|star|EAST|2010|3|21.1|3.9|7|1.2|0.2|1|2019|84.9|75|1|99866057|3|13|3|1
3070|60|star|EAST|2010|24|15.3|9.3|3.5|0.8|1|1|2011|84.9|80|0|01202510|6|0|4|1
3071|981|star|EAST|2010|24|21.1|7|2.2|0.9|0.6|1|2015|84.9|83|1|35326313|4|7|1|1
3072|141|star|EAST|2010|16|19.4|6.9|0.9|0.4|2.1|1|2013|84.6|85|0|20017601|10|0|3|0
3073|70|star|EAST|2010|3|15.9|2.5|7|1.7|0.4|1|2015|84.1|75|1|75743256|10|7|4|3
3074|219|star|EAST|2010|24|14.9|8.9|2.4|1.3|0.8|1|2011|83.9|83|0|11113520|7|0|9|2
3075|556|star|EAST|2010|6|12.4|6.1|5.5|1.7|0.5|1|2012|83.7|78|1|55742566|6|10|6|2
3076|1032|star|EAST|2010|14|20.9|6.2|4.3|0.9|0.1|1|2020|83.4|79|1|67654134|3|12|4|3
3077|808|star|EAST|2010|16|12.8|8.8|1.7|0.5|2|1|2012|82.6|86|0|00004701|10|0|6|4
3078|55|star|EAST|2010|6|18.8|3.7|3.9|0.8|0.2|1|2012|82.5|79|1|56532013|3|11|2|2
3079|353|star|EAST|2010|12|16.5|6.3|3|1.1|0.4|1|2013|82.5|81|0|01230220|8|7|6|2
3080|982|star|EAST|2010|3|17.3|4.1|4.8|0.8|0.2|1|2018|80.9|76|1|65533013|7|9|2|2
3081|363|star|EAST|2010|24|10.4|10.7|0.9|0.6|1.1|1|2013|79.5|84|0|00003800|23|0|9|2
3082|223|star|EAST|2010|6|16.5|3.4|2.7|1|0.2|1|2011|79|77|1|45410015|4|12|4|2
3083|76|star|EAST|2010|14|12.1|4.1|2.6|0.7|0.6|1|2015|75.5|79|1|47411108|1|23|3|3
3084|1215|star|EAST|2020|16|34.7|11|5.6|1.2|1.7|1|2024|93.5|84|1|48899889|6|5|6|0
3085|988|star|EAST|2020|28|29.9|11.6|5.8|1.1|1.4|1|2022|92.6|83|0|85599879|11|6|9|2
3086|159|star|EAST|2020|3|24.6|7.9|10.8|1.2|0.8|1|2021|91.3|77|1|99998489|6|15|5|2
3087|160|star|EAST|2020|12|29.9|7.4|6.4|0.9|0.9|1|2022|90.7|83|1|79899459|3|8|4|1
3088|233|star|EAST|2020|14|30.1|8.8|4.6|1.1|0.7|1|2023|90.1|80|1|89898479|6|14|4|3
3089|629|star|EAST|2020|7|26.1|6.1|9.1|1|0.8|1|2025|89.7|78|1|89998379|4|9|4|2
3090|67|star|EAST|2020|1|28.4|3.7|9.7|0.9|0.1|1|2022|89.5|74|1|99968049|4|13|1|3
3091|78|star|EAST|2020|8|22.5|10.3|7.9|1.2|0.4|1|2026|89.2|80|1|57868687|7|9|4|1
3092|1224|star|EAST|2020|3|28.3|4.1|6.6|1.9|0.8|1|2026|89.1|74|1|99997499|6|13|5|2
3093|806|star|EAST|2020|24|20.3|12|6.7|1.2|0.5|1|2021|89.1|82|0|34557765|12|5|5|2
3094|1062|star|EAST|2020|24|24.4|12.8|3.1|1|0.7|1|2025|88.8|84|1|47659845|10|9|3|2
3095|163|star|EAST|2020|24|24.1|10.2|6|0.9|0.3|1|2021|88.8|81|1|58868557|4|9|4|3
3096|1259|star|EAST|2020|7|31.3|4.7|4.4|1.2|0.4|1|2021|88.6|76|1|88784168|5|8|2|1
3097|161|star|EAST|2020|3|26.9|4.8|6|1.4|0.7|1|2021|88.4|74|1|99886278|5|11|4|0
3098|377|star|EAST|2020|16|23.4|11.7|3.8|0.9|0.7|1|2021|88.4|81|1|48749746|4|10|3|3
3099|448|star|EAST|2020|3|26.6|5.1|6.1|1.8|0.5|1|2024|88.3|74|1|99986489|5|15|5|2
3100|235|star|EAST|2020|14|28.7|6.9|5.1|1|0.4|1|2026|88.2|78|1|78797268|4|8|3|2
3101|1412|star|EAST|2020|30|19.9|8.2|6.1|1.3|1.5|1|2024|87.8|80|1|57876667|7|10|5|2
3102|816|star|EAST|2020|3|20.7|3.7|10.4|1.6|0.4|1|2023|87.6|77|1|99988379|5|15|4|2
3103|817|star|EAST|2020|28|24.2|7.8|5.8|0.9|0.5|1|2023|87.5|80|0|64487357|5|7|3|3
3104|295|star|EAST|2020|3|20.1|6.7|7.6|1.6|0.4|1|2022|87.5|79|1|99978489|5|15|4|1
3105|378|star|EAST|2020|14|27.9|5.2|4.9|0.9|0.3|1|2022|87.3|78|0|24483057|4|3|2|3
3106|502|star|EAST|2020|3|28.7|3.6|6.7|0.9|0.2|1|2024|87.2|74|1|99886048|3|10|2|2
3107|368|star|EAST|2020|7|27.4|5|4.9|0.8|0.5|1|2021|86.9|77|1|99787037|8|14|2|2
3108|1039|star|EAST|2020|3|24.9|4.7|7.1|1.2|0.2|1|2025|86.8|74|1|99987167|4|17|3|1
3109|366|star|EAST|2020|14|21.4|5.9|5.5|1.6|0.5|1|2022|86.3|78|0|24572484|8|4|6|2
3110|450|star|EAST|2020|3|21.7|3.3|8.6|1.3|0.1|1|2022|86.2|73|1|98965057|5|12|2|2
3111|980|star|EAST|2020|24|19.3|10.4|3.9|1.1|0.9|1|2024|86.2|81|0|22325742|7|1|9|3
3112|1177|star|EAST|2020|28|22.6|6.9|5.4|0.9|0.6|1|2024|86|82|1|46787335|6|8|3|2
3113|765|star|EAST|2020|3|20.3|4.4|6.7|1.7|0.5|1|2022|85.9|72|1|99955369|2|19|5|2
3114|451|star|EAST|2020|24|18.5|9.3|3.2|0.9|1.6|1|2025|85.4|83|1|25426615|12|8|9|2
3115|989|star|EAST|2020|7|23.9|5.2|5.5|0.9|0.2|1|2025|85|77|1|99876046|3|16|2|1
3116|248|star|EAST|2020|7|19.3|5.1|7.4|1.2|0.4|1|2023|85|76|1|88855156|5|13|9|2
3117|1216|star|EAST|2020|3|14.3|7.2|6.9|1.6|0.6|1|2021|84.5|82|0|33562562|15|0|9|2
3118|1032|star|EAST|2020|14|20.1|5.4|5.4|1.2|0.3|1|2022|84.3|79|1|78864156|2|14|3|2
3119|630|star|EAST|2020|16|19.5|10.5|2|0.8|0.8|1|2026|84.2|82|0|11017710|14|0|3|3
3120|156|star|EAST|2020|16|16.1|10.8|1.6|0.8|1.3|1|2022|83.4|81|0|00005700|17|0|4|2
3121|913|star|EAST|2020|14|21.5|5.6|3.7|0.8|0.7|1|2026|83.1|80|1|46554225|4|9|3|1
3122|872|star|EAST|2020|7|21.7|3.5|2.5|1.1|0.2|1|2026|80|75|1|77531016|5|15|3|2
3123|642|star|WEST|1960|16|44.8|24.3|3.4|1|2.7|1|1963|96.3|85|0|74379959|14|0|5|4
3124|877|star|WEST|1960|12|38.3|18.6|4.6|1.1|1|1|1962|93.3|77|0|24498889|12|0|4|2
3125|1004|star|WEST|1960|3|30.8|12.5|11.4|2.1|0.2|1|1962|93.2|77|1|99998899|12|6|4|3
3126|18|star|WEST|1960|16|31.6|19|2.7|0.9|2.1|1|1962|91.7|83|0|74269947|15|0|4|4
3127|702|star|WEST|1960|24|27.5|16.9|2|0.8|2.5|1|1970|91.4|81|0|63139935|12|0|6|4
3128|325|star|WEST|1960|24|20.5|22|4.2|1.1|2.5|1|1968|91|83|0|33348953|10|0|8|1
3129|1|star|WEST|1960|24|31.1|18.7|3.7|1|1|1|1962|91|81|0|74369979|11|0|3|3
3130|643|star|WEST|1960|4|35.6|9.2|3.6|1|0.6|1|1967|90|79|1|78688468|11|6|5|3
3131|878|star|WEST|1960|3|31.2|4.6|7.5|1.7|0.2|1|1970|89.8|75|1|98996399|11|6|9|2
3132|2|star|WEST|1960|1|22.4|6.2|8.2|1.8|0.2|1|1969|88.1|73|0|64640486|11|0|4|3
3133|892|star|WEST|1960|12|24.6|10.4|4.8|1.1|0.8|1|1970|88|80|0|24487677|12|0|2|1
3134|308|star|WEST|1960|3|18.6|5.3|10.7|2|0.2|1|1966|87.6|72|0|43650473|8|0|6|4
3135|885|star|WEST|1960|3|23.8|5.4|6.4|1.6|0.2|1|1969|86.9|73|0|54570276|11|0|3|3
3136|1377|star|WEST|1960|24|24.6|10.3|1.8|0.8|1.7|1|1970|86.8|81|0|52128723|10|0|3|0
3137|179|star|WEST|1960|12|23.6|14.4|2.5|0.9|0.8|1|1961|85.6|79|0|12155843|18|0|2|4
3138|10|star|WEST|1960|3|24|4.2|6.2|1.5|0.2|1|1968|85.5|74|0|44570276|10|0|3|3
3139|4|star|WEST|1960|24|14.8|14.4|4.2|1.1|1|1|1970|85.3|78|0|12313851|12|0|8|4
3140|1457|star|WEST|1960|12|18.6|13|3.6|1|0.8|1|1965|85.1|78|0|02232842|14|0|2|1
3141|3|star|WEST|1960|16|20.7|13.6|1.6|0.8|1.7|1|1966|85.1|81|0|21018911|15|0|4|2
3142|581|star|WEST|1960|6|25.5|8|3.1|0.9|0.6|1|1963|85|79|0|23261344|14|0|2|2
3143|703|star|WEST|1960|4|22.5|9.6|2.6|0.9|0.7|1|1969|84.8|77|0|12141533|14|0|4|2
3144|573|star|WEST|1960|3|22.6|4.3|6.8|1.6|0.2|1|1961|84.8|74|1|88874276|10|6|3|4
3145|5|star|WEST|1960|6|22.1|9.3|4.9|1.1|0.6|1|1961|84.8|76|1|77765465|12|6|5|3
3146|1095|star|WEST|1960|6|21|6.9|4.8|1.4|0.2|1|1969|84.6|77|0|22461263|10|0|2|3
3147|644|star|WEST|1960|6|22.8|5.9|4.3|1.3|0.2|1|1969|84.4|76|1|77763165|9|6|4|3
3148|997|star|WEST|1960|24|19.8|13|2.4|0.9|1.6|1|1962|84.4|80|0|21117821|14|0|3|3
3149|6|star|WEST|1960|6|25.4|4.7|3.5|1|0.5|1|1970|84|77|1|67563144|10|6|2|3
3150|7|star|WEST|1960|24|22|10.1|2.6|0.9|1.3|1|1961|84|81|0|32127623|9|0|5|1
3151|646|star|WEST|1960|12|21.8|9.4|2.3|0.9|0.6|1|1968|82.7|79|0|01142532|12|0|6|2
3152|310|star|WEST|1960|6|21.5|7.7|2.5|0.9|0.6|1|1970|82.7|79|1|56443325|13|6|3|4
3153|575|star|WEST|1960|12|18.2|11.8|2.8|0.9|0.7|1|1967|82.3|78|0|01121721|15|0|6|3
3154|1299|star|WEST|1960|6|22.9|8|2.7|0.9|0.5|1|1962|82.2|78|1|56453334|12|6|2|4
3155|311|star|WEST|1960|12|21.5|9.8|1.6|0.8|0.6|1|1968|81.8|80|0|01032512|13|0|3|3
3156|8|star|WEST|1960|6|21.1|5|3.5|1.2|0.2|1|1970|81.5|77|0|21240142|11|0|8|3
3157|879|star|WEST|1960|3|19.9|4.2|4.4|1.3|0.2|1|1968|81.1|74|0|32330132|10|0|3|3
3158|578|star|WEST|1960|3|20.6|3.8|4|1.3|0.2|1|1966|80.9|75|0|32340132|9|0|3|2
3159|314|star|WEST|1960|6|16.8|7.9|3.5|1.2|0.2|1|1969|80.9|77|0|10220330|11|0|9|2
3160|648|star|WEST|1960|24|11.9|13.9|1.6|0.8|1.8|1|1968|80.3|82|0|00004901|13|0|6|2
3161|880|star|WEST|1960|16|10.7|13.3|2.7|0.9|1.7|1|1967|80.3|82|0|00105911|11|0|4|3
3162|1492|star|WEST|1960|16|11.7|14.1|1.9|0.8|1.6|1|1961|79.2|84|0|00006901|14|0|3|2
3163|1493|star|WEST|1960|3|16.6|4.5|4.2|1.3|0.2|1|1968|78.7|74|1|65622126|10|6|4|0
3164|582|star|WEST|1960|3|19.6|3.8|2.8|1.2|0.2|1|1966|78.6|76|0|21120020|9|0|3|3
3165|651|star|WEST|1960|12|16|9.8|1.6|0.8|0.6|1|1963|78.2|78|0|00010510|14|0|3|3
3166|883|star|WEST|1960|6|14.7|5.2|4.8|1.4|0.2|1|1962|78|75|0|11320230|11|0|4|3
3167|1494|star|WEST|1960|1|11|3.7|4.4|1.3|0.2|1|1961|73.2|76|0|21300120|10|0|4|3
3168|889|star|WEST|1970|16|27.7|16.9|5|1.5|4.1|1|1976|95.4|86|0|75599989|11|0|8|3
3169|92|star|WEST|1970|1|34|2.8|11.4|2.1|0.2|1|1973|93|73|1|99976399|11|6|3|1
3170|643|star|WEST|1970|4|30.6|5.7|6.2|2.9|0.4|1|1975|92.3|79|1|89998699|7|6|5|3
3171|702|star|WEST|1970|24|28.7|16.6|2.3|0.9|2.4|1|1971|92.1|81|0|63249945|12|0|6|4
3172|586|star|WEST|1970|16|22.5|13.3|4.2|1.4|3|1|1974|91.9|83|0|44459975|11|0|6|3
3173|642|star|WEST|1970|16|20.7|18.2|4.3|1.1|2.6|1|1971|91.5|85|0|33359943|11|0|6|1
3174|837|star|WEST|1970|24|18.6|14.4|3.8|1|3.2|1|1977|90.8|83|0|23328932|11|0|9|0
3175|1098|star|WEST|1970|24|29.2|12.9|2.5|0.9|1|1|1973|90.4|80|0|63249856|11|0|2|2
3176|878|star|WEST|1970|3|26.9|4.6|9.5|1.9|0.2|1|1971|90|75|1|98996499|11|6|9|2
3177|325|star|WEST|1970|24|17.1|17.1|3.5|1|2.6|1|1973|89.9|83|0|22227921|11|0|8|2
3178|321|star|WEST|1970|16|22.9|13.1|3.2|0.5|2.2|1|1978|89.7|86|0|33249914|12|0|8|4
3179|193|star|WEST|1970|24|23.8|10.9|5.5|1.2|0.8|1|1973|89.3|80|0|54568787|10|0|3|3
3180|508|star|WEST|1970|24|22.6|11.4|3.7|1.7|0.7|1|1979|88.8|80|0|43448884|12|0|4|2
3181|1239|star|WEST|1970|24|19|9.1|5.6|1.5|1.5|1|1976|88.7|81|0|34545773|7|0|5|3
3182|1305|star|WEST|1970|16|11.5|14.2|5.3|1.7|2.1|1|1975|88.5|82|0|13525971|9|0|6|4
3183|509|star|WEST|1970|6|27.2|4.9|4.5|1.2|1.2|1|1978|88.3|76|0|34381366|12|0|3|3
3184|844|star|WEST|1970|6|25.6|7.6|3|1.5|1.2|1|1979|88.2|79|0|24371574|11|0|4|2
3185|645|star|WEST|1970|24|19.2|15.8|3.7|1|1.1|1|1971|88|80|0|22327942|11|0|4|2
3186|890|star|WEST|1970|7|18|7.7|7.3|2.4|0.5|1|1980|87.9|81|1|88977788|13|3|6|1
3187|773|star|WEST|1970|6|26.6|7.5|3.3|1.5|0.2|1|1977|87.9|78|1|77674385|10|6|2|2
3188|465|star|WEST|1970|6|28|7.6|2.8|1.4|0.2|1|1980|87.8|77|1|77674375|18|3|2|2
3189|192|star|WEST|1970|3|25.4|4.3|5.2|1.9|0.4|1|1974|87.8|77|0|44580496|9|0|3|2
3190|409|star|WEST|1970|2|30.2|3.5|4.2|1.2|0.5|1|1980|87.7|75|0|34370157|11|0|1|2
3191|2|star|WEST|1970|1|19.8|4.5|9.2|1.9|0.2|1|1971|86.9|73|1|97935378|13|6|4|2
3192|572|star|WEST|1970|3|22.4|3.6|7.8|1.7|0.2|1|1973|86.8|75|1|98885276|9|6|4|2
3193|1104|star|WEST|1970|24|20.4|10.4|3.1|1|1.2|1|1979|86.7|81|0|32227732|9|0|8|2
3194|1004|star|WEST|1970|3|19.4|5.7|8.2|1.8|0.2|1|1971|86.4|77|1|87976487|11|6|5|2
3195|511|star|WEST|1970|8|15.1|8.3|3.2|2.3|2|1|1977|86.3|81|0|22312861|10|0|9|4
3196|1240|star|WEST|1970|3|25.2|2.1|5.5|1.7|0.4|1|1978|86.1|76|1|98884276|10|6|4|3
3197|885|star|WEST|1970|3|25.3|3|5.2|1.5|0.1|1|1974|86.1|73|1|87773165|9|6|2|3
3198|12|star|WEST|1970|24|17.5|11.9|4.3|1.1|0.9|1|1972|86.1|79|0|12314752|13|0|8|4
3199|1241|star|WEST|1970|6|23.6|4.7|4.3|1.9|0.3|1|1979|85.8|78|1|78774487|10|6|5|3
3200|892|star|WEST|1970|12|20.9|9.1|4.5|1.1|0.7|1|1971|85.8|80|1|57766555|10|6|5|2
3201|312|star|WEST|1970|12|25.2|8.5|2.3|0.9|0.7|1|1971|85.7|80|1|56467434|10|6|6|3
3202|998|star|WEST|1970|6|21.5|7.4|2.8|1.5|0.5|1|1976|85.6|78|1|66653466|10|6|4|2
3203|510|star|WEST|1970|24|22.3|8.8|2.2|1.2|0.4|1|1977|85.5|81|0|31126442|11|0|3|4
3204|1013|star|WEST|1970|24|15.6|12.4|3.2|1|0.8|1|1979|84.8|83|0|11214820|11|0|4|4
3205|1263|star|WEST|1970|3|24.8|3.4|4.8|1.4|0.2|1|1971|84.8|76|0|43470165|9|0|3|2
3206|1385|star|WEST|1970|3|23.1|4.2|2.7|1.9|0.2|1|1976|84.8|75|1|77651367|8|6|4|3
3207|202|star|WEST|1970|3|19|5.1|4.1|1.8|1|1|1980|84.6|76|0|33340562|10|1|9|4
3208|517|star|WEST|1970|1|16.1|4|5.7|2.2|0.5|1|1975|84.1|75|1|87814468|10|6|6|2
3209|655|star|WEST|1970|2|20|4.6|4.4|1.3|0.2|1|1976|83.6|76|0|22340142|9|0|8|3
3210|116|star|WEST|1970|2|22.7|4|2.5|1.7|0.3|1|1980|83.3|75|0|22240352|10|0|4|2
3211|324|star|WEST|1970|3|12.6|5.4|6.6|2|0.3|1|1976|83|73|0|32530461|10|0|9|3
3212|1005|star|WEST|1970|6|19.9|3.1|4.9|1.6|0.3|1|1978|82.9|76|1|77752257|6|6|3|3
3213|656|star|WEST|1970|12|17.8|8.8|2|1.2|0.4|1|1976|82.9|78|0|00120430|10|0|8|3
3214|310|star|WEST|1970|6|22|7.3|2.2|0.8|0.6|1|1971|82.8|79|1|46433214|13|6|4|3
3215|194|star|WEST|1970|24|13.4|10.5|2.1|0.9|1.6|1|1980|82.7|80|0|00002711|20|0|8|2
3216|1095|star|WEST|1970|6|21.9|3.9|4.1|1.3|0.2|1|1971|82.6|77|1|66662155|11|6|4|3
3217|775|star|WEST|1970|3|8|3.3|8.5|3.5|0.2|1|1977|82.6|76|0|32540472|7|0|9|4
3218|644|star|WEST|1970|6|20.8|4.5|4.4|1.3|0.2|1|1971|82.6|76|1|66752145|8|6|3|2
3219|657|star|WEST|1970|6|21.4|5.4|3.1|0.9|0.5|1|1972|82.5|77|1|56542124|10|6|4|2
3220|580|star|WEST|1970|3|21.3|3|4|1.3|0.2|1|1972|81.9|75|1|76642135|10|6|2|3
3221|208|star|WEST|1970|6|19|5.7|2.1|1.2|0.7|1|1980|81.6|79|1|46421225|12|3|8|2
3222|197|star|WEST|1970|8|16|8.7|2.3|0.6|0.6|1|1976|81.1|79|0|00001400|10|0|1|3
3223|1207|star|WEST|1970|3|15.9|3.4|4.7|1.9|0.4|1|1978|81.1|75|0|32430351|9|0|9|2
3224|721|star|WEST|1980|24|24.3|14|2.9|2.1|4.6|1|1990|94.2|84|0|64369984|11|0|9|2
3225|1347|star|WEST|1980|16|24.3|12|2|1.7|3.9|1|1990|92.5|85|0|64259963|14|0|8|4
3226|30|star|WEST|1980|24|31.1|14.7|1.8|0.9|1.5|1|1982|92.4|82|0|73149945|15|0|6|3
3227|890|star|WEST|1980|7|22.5|7.9|12.8|1.8|0.3|1|1989|91.7|81|1|98998698|10|5|6|2
3228|904|star|WEST|1980|24|31|11.1|2.8|1.5|0.6|1|1990|91.5|81|0|74369787|16|0|6|4
3229|730|star|WEST|1980|2|27.2|7.9|5.8|2.7|0.7|1|1989|91.4|79|0|55693899|10|2|6|3
3230|889|star|WEST|1980|16|26.2|10.3|3.4|0.7|2.9|1|1981|91.2|86|0|53269826|11|0|9|3
3231|521|star|WEST|1980|4|28.4|7.3|4.8|1.4|1.5|1|1983|90.6|80|1|78898688|10|3|4|4
3232|1426|star|WEST|1980|1|17.2|2.6|14.5|2.7|0.2|1|1990|89.8|73|1|97926379|12|4|6|4
3233|465|star|WEST|1980|6|30.7|6.4|4|1.4|0.2|1|1981|89.3|77|1|78785287|17|3|2|2
3234|522|star|WEST|1980|3|18.9|8.1|7.8|2.7|0.3|1|1988|89.1|75|0|43661693|9|1|8|2
3235|661|star|WEST|1980|6|26.5|5.9|5.1|2.1|0.5|1|1989|89.1|79|1|88897697|12|3|5|2
3236|1243|star|WEST|1980|1|22.5|3.6|11.4|1.3|0.2|1|1990|89|73|1|98946166|12|3|3|2
3237|1012|star|WEST|1980|2|19.6|6.1|6.8|3|0.8|1|1988|88.9|76|0|44661793|8|2|8|3
3238|1013|star|WEST|1980|24|19.6|12.7|3.4|1.2|1.3|1|1982|88.5|83|0|22338842|9|0|8|4
3239|722|star|WEST|1980|24|22.1|10.4|2.7|1|2|1|1985|88.4|88|0|43249823|9|0|5|3
3240|1336|star|WEST|1980|6|32.3|5|2.4|1|0.6|1|1982|88.4|79|1|67474145|12|3|2|3
3241|458|star|WEST|1980|6|29.5|5.9|4.5|1|0.3|1|1984|88.3|78|0|34382168|13|1|2|3
3242|1383|star|WEST|1980|3|23.4|3.1|6.9|2.2|0.5|1|1982|87.7|74|0|54680486|9|0|6|3
3243|846|star|WEST|1980|24|25.7|8.4|2.9|1.1|0.7|1|1989|87.6|82|0|53258444|9|1|3|4
3244|523|star|WEST|1980|12|29.4|4.8|3.1|0.7|0.6|1|1984|86.7|80|1|57577125|14|3|1|2
3245|406|star|WEST|1980|24|19.9|8.8|2.6|1.4|1.7|1|1985|86.6|82|0|32226741|16|0|5|2
3246|663|star|WEST|1980|3|18.8|3.3|10.3|1.8|0.2|1|1987|86.6|75|1|87965277|9|6|4|4
3247|321|star|WEST|1980|16|18|12|1.5|0.5|2.3|1|1983|86.4|86|0|10018901|18|0|6|2
3248|527|star|WEST|1980|24|21.2|7.3|2.6|1.1|1.5|1|1987|85.7|84|0|32137622|10|0|3|3
3249|94|star|WEST|1980|12|23.3|7.8|3.1|1|0.4|1|1985|85.5|78|0|12253243|15|0|2|2
3250|541|star|WEST|1980|6|27.5|4.2|2|1.3|0.3|1|1989|85.2|79|1|67463154|7|6|2|2
3251|217|star|WEST|1980|12|21.4|6.6|3.4|1.2|0.7|1|1988|85.1|79|0|13252353|10|1|2|4
3252|90|star|WEST|1980|4|23.2|5.9|3.6|1|0.3|1|1982|84.8|79|0|12261143|14|0|2|2
3253|894|star|WEST|1980|12|21.1|6|3.6|1.2|0.6|1|1990|84.8|81|0|13362242|11|1|3|3
3254|656|star|WEST|1980|12|22.6|5.4|2.9|1.5|0.4|1|1981|84.6|78|0|12251363|12|0|2|4
3255|116|star|WEST|1980|2|24.6|3.6|3.3|1.3|0.3|1|1981|84.4|75|0|33250143|13|0|3|1
3256|202|star|WEST|1980|3|19.5|5.1|4.6|1.3|0.7|1|1982|84.1|76|1|77743245|12|3|9|3
3257|844|star|WEST|1980|6|20.3|5.5|3.8|1.4|0.7|1|1986|84.1|79|0|23350352|12|0|3|0
3258|17|star|WEST|1980|24|18.8|9.6|2.5|0.8|0.5|1|1981|83.9|79|0|10103510|11|0|2|3
3259|1428|star|WEST|1980|1|13.2|2.8|9.2|2.7|0.2|1|1984|83.9|72|1|87815369|9|3|6|3
3260|1241|star|WEST|1980|6|23.6|3.1|4.6|1.2|0.1|1|1987|83.6|78|1|77773054|7|3|2|2
3261|843|star|WEST|1980|1|17.6|2.1|8|1.6|0.1|1|1982|83.2|74|1|87825157|8|3|3|3
3262|1104|star|WEST|1980|24|16.5|10.4|2.8|0.7|0.6|1|1983|83.1|81|0|00103610|10|0|2|3
3263|1271|star|WEST|1980|3|21.7|2.1|2.9|1.7|0.2|1|1983|81.5|78|1|76552257|13|3|4|4
3264|462|star|WEST|1980|2|21.5|3.5|3.3|1|0.3|1|1986|81.5|78|1|66542024|12|3|1|4
3265|1273|star|WEST|1980|16|18.1|8|0.8|0.7|0.6|1|1989|80.5|84|0|00005400|11|0|0|3
3266|1427|star|WEST|1980|16|6.2|10.3|1|0.5|3.8|1|1989|80.5|88|0|00005802|12|0|9|4
3267|1391|star|WEST|1980|24|14.9|6.3|3.1|1.2|0.5|1|1982|80.1|80|0|01210220|8|0|8|1
3268|1240|star|WEST|1980|3|16.7|1.9|4.1|1.3|0.4|1|1981|78.6|76|1|66632126|10|3|3|0
3269|480|star|WEST|1980|28|12.9|8.7|1.1|0.8|0.6|1|1990|78.1|81|0|00011400|12|1|6|4
3270|509|star|WEST|1980|6|15.9|3.6|3|0.6|0.4|1|1983|76.4|76|0|00010000|12|0|2|0
3271|1272|star|WEST|1980|24|15.4|5.6|1.3|0.4|0.7|1|1988|76.4|82|0|00001200|13|0|1|1
3272|464|star|WEST|1980|16|7|9.3|0.8|0.5|1.3|1|1988|73.9|86|0|00004701|17|0|3|2
3273|1347|star|WEST|1990|16|29.8|10.7|4.8|1.7|3.3|1|1994|94.4|85|0|75599999|11|0|8|4
3274|899|star|WEST|1990|16|29.7|13.6|3.8|0.5|3|1|2000|94.3|85|0|64379938|11|0|8|3
3275|721|star|WEST|1990|24|26.1|13|3.5|1.8|4.2|1|1993|94.2|84|0|74479986|9|0|9|3
3276|614|star|WEST|1990|24|24.5|10.5|4.6|1.6|1.7|1|2000|92.1|82|0|65569886|6|2|6|2
3277|219|star|WEST|1990|24|22.9|11.8|5|1.5|1.6|1|2000|92.1|83|0|54569886|5|1|9|3
3278|904|star|WEST|1990|24|27.4|9.9|4.5|1.4|0.6|1|1997|91.9|81|0|64479688|11|0|9|4
3279|729|star|WEST|1990|12|25.6|12.2|5.1|1.6|1|1|1993|91.8|78|0|35597898|12|5|5|2
3280|226|star|WEST|1990|3|24.2|6.5|8.9|1.9|0.2|1|2000|91.6|76|1|99997598|6|10|9|4
3281|1352|star|WEST|1990|24|23.2|12.4|3.2|0.9|2.2|1|2000|91.5|83|0|43249934|7|0|9|4
3282|730|star|WEST|1990|2|25|6.6|6.7|1.8|0.9|1|1992|90.3|79|1|88997698|10|7|6|2
3283|1426|star|WEST|1990|1|17.2|2.9|14.2|2.9|0.2|1|1991|90.1|73|1|97926379|9|5|8|4
3284|890|star|WEST|1990|7|19.4|7|12.5|1.3|0.2|1|1991|90|81|1|87988375|9|8|5|3
3285|664|star|WEST|1990|1|22.9|4|9.7|2.6|0.1|1|1991|89.9|72|1|98956498|7|5|5|3
3286|670|star|WEST|1990|6|24.2|4.6|6.3|1.7|0.6|1|1997|89.8|77|1|88885486|8|9|3|3
3287|137|star|WEST|1990|3|16.6|6.8|9.7|2.2|0.3|1|1996|89.5|76|1|87965588|7|10|6|2
3288|1052|star|WEST|1990|28|20.6|8.7|4.1|1.6|1.1|1|1997|89.3|82|0|44475663|8|2|4|2
3289|1243|star|WEST|1990|1|22.2|3.5|10.1|2.1|0.1|1|1991|89|73|1|98946387|12|3|5|2
3290|900|star|WEST|1990|6|22.5|6.3|4.9|1.6|0.9|1|2000|89|78|0|34472584|7|4|9|2
3291|416|star|WEST|1990|24|18.1|10.8|2.6|1.8|2.1|1|1994|88.9|82|0|22216861|12|0|6|4
3292|661|star|WEST|1990|6|25.7|5.4|4|2.1|0.8|1|1991|88.6|79|1|78785697|13|3|5|3
3293|472|star|WEST|1990|14|22.6|6.3|5.3|1.3|0.4|1|2000|88.3|79|1|56785275|4|5|3|4
3294|665|star|WEST|1990|6|25.9|3.9|4.2|1.5|0.3|1|1997|88.2|77|1|88784277|6|10|3|3
3295|42|star|WEST|1990|16|16.6|12.3|2.2|0.6|3|1|1992|87.9|86|0|11018901|15|0|6|3
3296|849|star|WEST|1990|24|20.6|6.8|3.8|1.5|1.2|1|1994|87.2|82|0|33335552|8|0|5|1
3297|1209|star|WEST|1990|2|20.1|5|5.1|2|0.4|1|1992|85.9|76|1|77863578|7|5|6|4
3298|1021|star|WEST|1990|24|19.2|8|1.9|1.1|1|1|1998|85.8|83|0|21114510|11|0|2|2
3299|612|star|WEST|1990|28|20.1|6.7|1.9|1.4|1.4|1|1994|85.6|82|0|32143630|9|1|5|4
3300|901|star|WEST|1990|14|21.7|8|1.8|1|0.3|1|1995|85.1|79|1|35332333|12|4|1|1
3301|1054|star|WEST|1990|3|17|3.5|8|2|0.1|1|1991|84.9|75|1|87854368|9|11|6|4
3302|894|star|WEST|1990|12|19.9|5.6|4.7|1.4|0.4|1|1992|84.9|81|1|57774356|7|3|3|2
3303|268|star|WEST|1990|6|17.2|4.1|3.4|2.4|0.6|1|1997|84.6|78|1|66631568|10|11|6|3
3304|471|star|WEST|1990|12|19.2|6.2|3.8|1.1|0.4|1|1995|84.4|82|1|35553223|9|6|3|3
3305|605|star|WEST|1990|24|17.3|10.5|3|0.6|0.5|1|1992|84|82|0|00114610|16|0|2|3
3306|610|star|WEST|1990|24|16.4|7|1.8|1.1|1.3|1|2000|83.3|83|0|11003510|8|1|5|3
3307|474|star|WEST|1990|24|19|7.9|0.6|0.8|0.7|1|1997|83.3|82|0|10003400|11|0|1|1
3308|846|star|WEST|1990|24|19.9|6.4|2.6|0.9|0.7|1|1991|83.2|82|0|21114311|9|1|2|2
3309|1354|star|WEST|1990|6|20|5.1|2.7|0.9|0.4|1|1996|83.1|80|1|56432014|7|11|3|2
3310|973|star|WEST|1990|6|17.3|5.9|3.3|1.6|0.5|1|1992|82.8|78|1|56632457|9|6|6|3
3311|536|star|WEST|1990|3|13.8|3|6.9|1|0.1|1|1998|81.5|73|1|75723014|7|14|2|2
3312|1273|star|WEST|1990|16|15.8|6.6|1.1|0.4|0.4|1|1991|77.1|84|0|00002200|8|0|1|4
3313|219|star|WEST|2000|24|24.2|13.9|5|1.5|2.2|1|2004|94|83|0|65579987|6|0|9|4
3314|899|star|WEST|2000|16|28.7|12.7|3.7|0.6|2.8|1|2001|94|85|0|64379928|12|0|8|2
3315|900|star|WEST|2000|6|30|6.9|5.9|2.2|0.8|1|2003|93.3|78|1|88897799|6|5|9|2
3316|614|star|WEST|2000|24|27.1|11.1|4.2|1.3|1.7|1|2001|93|82|0|74479877|7|0|5|2
3317|1352|star|WEST|2000|24|25.5|12.7|3.7|0.7|2.5|1|2002|92.9|83|0|53259936|8|0|9|4
3318|752|star|WEST|2000|1|22.8|5.5|11|2.8|0.1|1|2009|92.6|72|0|75751597|7|4|9|2
3319|339|star|WEST|2000|24|24.7|10|2.6|1|2.5|1|2006|91.5|81|0|53239844|7|0|6|3
3320|476|star|WEST|2000|24|26.1|9.7|3.1|1.2|1.5|1|2005|91.3|84|1|46569755|5|5|5|3
3321|160|star|WEST|2000|12|30.1|7.6|2.8|1.4|1|1|2010|91.1|83|1|67698566|7|7|4|3
3322|495|star|WEST|2000|12|21.8|11.8|1.8|2|1.7|1|2006|91|79|1|45446885|10|7|6|4
3323|739|star|WEST|2000|6|25.7|6.2|5.7|1.7|0.7|1|2005|90.9|80|0|45694598|6|8|6|1
3324|226|star|WEST|2000|3|22.1|4.8|9|1.6|0.3|1|2002|90.3|76|0|55681386|8|4|9|4
3325|545|star|WEST|2000|3|26.3|3|7.2|1.9|0.2|1|2007|90.2|72|0|65680288|7|5|3|2
3326|904|star|WEST|2000|24|22.4|8.6|4.3|1.9|0.7|1|2002|90|81|0|44457784|7|0|6|4
3327|137|star|WEST|2000|3|16.9|6.4|9.8|2.2|0.3|1|2001|90|76|0|44661583|7|7|9|3
3328|544|star|WEST|2000|12|28.9|6|3.8|1.2|0.4|1|2007|90|79|0|24384277|12|3|2|2
3329|1117|star|WEST|2000|24|26|8.9|1.6|1|1.6|1|2005|89.9|82|0|63139633|13|0|4|1
3330|740|star|WEST|2000|16|25|9.4|2|0.4|2|1|2007|89.7|90|0|42039713|8|0|5|0
3331|367|star|WEST|2000|24|20.4|8.9|4.6|0.6|1.9|1|2006|89.6|84|0|33347613|11|0|5|2
3332|731|star|WEST|2000|3|21|6.2|6.2|1.7|0.5|1|2003|89.2|75|1|86864475|10|6|4|2
3333|1064|star|WEST|2000|12|16.5|8.1|3.1|1.9|2.8|1|2004|89.1|81|0|13342862|14|7|8|2
3334|533|star|WEST|2000|24|20.8|12.1|2.1|0.6|1.5|1|2001|89.1|81|0|21017812|9|0|2|1
3335|483|star|WEST|2000|3|18.8|4.2|10.5|0.8|0.2|1|2006|88.8|75|1|86855023|6|10|2|3
3336|147|star|WEST|2000|3|18.7|4|10.5|1.3|0.2|1|2010|88.7|75|1|86865154|8|8|3|2
3337|122|star|WEST|2000|3|22.3|3.2|8.1|1.3|0.2|1|2003|88.7|74|0|54571155|10|6|3|4
3338|223|star|WEST|2000|6|26.4|4.5|4.1|1.5|0.2|1|2007|88.5|77|1|89785278|5|12|2|2
3339|369|star|WEST|2000|24|20.9|11.7|3|0.9|0.3|1|2007|88.3|81|0|21226632|13|0|3|1
3340|610|star|WEST|2000|24|19.2|7.8|2.8|1.2|1.8|1|2001|87.7|83|0|33225721|7|4|5|3
3341|857|star|WEST|2000|24|20.8|11.7|1.8|1|0.4|1|2010|87.3|81|0|21116621|12|1|1|2
3342|800|star|WEST|2000|12|24.2|6.3|2.1|1.3|0.2|1|2004|87.2|82|1|78566247|6|13|2|2
3343|127|star|WEST|2000|3|19.8|3.3|7.3|1.3|0.2|1|2004|87.2|75|0|44550143|2|4|4|2
3344|472|star|WEST|2000|14|21.5|5.2|4.4|1.4|0.4|1|2001|87|79|1|55673264|6|5|3|3
3345|807|star|WEST|2000|24|20.6|8.9|2.3|0.8|1.3|1|2008|86.9|81|0|21116511|8|0|3|2
3346|1280|star|WEST|2000|6|22.6|4.7|5.1|1.1|0.3|1|2009|86.9|78|1|65774154|9|5|3|2
3347|1357|star|WEST|2000|1|22|3.1|6.9|0.9|0.1|1|2009|86.6|74|0|43430024|11|1|3|2
3348|360|star|WEST|2000|24|14.1|10.3|4.3|0.9|1.2|1|2004|86.5|83|0|11314711|10|1|4|2
3349|1347|star|WEST|2000|16|14.4|8.6|1.5|1|2.5|1|2001|85.1|85|0|00005801|11|0|6|3
3350|856|star|WEST|2000|16|18.5|9.3|1.6|0.5|1.2|1|2010|84.8|84|0|10017600|9|0|1|0
3351|484|star|WEST|2000|14|18.9|6.8|1.8|1.2|0.8|1|2007|84.3|79|1|35321434|6|7|4|2
3352|548|star|WEST|2000|3|17.7|3|6.4|1.2|0.2|1|2009|84.2|75|1|87744036|5|13|3|2
3353|1166|star|WEST|2000|12|20.5|5.5|1.3|1.1|0.9|1|2005|84|82|1|47334417|5|12|2|3
3354|1358|star|WEST|2000|6|16|4.4|3.9|1.6|0.4|1|2005|82.8|78|1|45631355|10|11|6|2
3355|224|star|WEST|2000|14|18.7|4.8|3.1|0.8|0.3|1|2002|82.6|79|1|35431013|6|5|2|2
3356|272|star|WEST|2000|16|12|8.3|2.9|1.1|1.1|1|2001|82.3|85|0|01113610|12|0|5|4
3357|1441|star|WEST|2000|24|17.6|7.2|2|0.5|0.5|1|2007|82.1|83|1|25303304|6|10|1|3
3358|564|star|WEST|2010|3|31.6|10.7|10.4|1.6|0.4|1|2017|94.6|76|1|99998699|8|10|6|4
3359|159|star|WEST|2010|3|29.1|8.1|11.2|1.5|0.5|1|2017|93.7|77|1|99998499|6|16|5|3
3360|685|star|WEST|2010|24|25.2|12.9|5.4|1.6|1.6|1|2018|92.6|82|1|69879998|10|11|6|0
3361|160|star|WEST|2010|12|32|7.4|5.5|1.3|0.7|1|2014|92.5|83|1|79899489|6|9|5|2
3362|912|star|WEST|2010|24|28.1|11.1|2.3|1.5|2.6|1|2018|92.3|82|0|74259875|10|3|9|2
3363|676|star|WEST|2010|3|30.1|5.4|6.7|2.1|0.2|1|2016|91.7|74|1|99997499|6|18|6|3
3364|491|star|WEST|2010|7|28.8|9.4|8.8|1|0.2|1|2020|91.6|80|0|65795489|7|14|4|2
3365|426|star|WEST|2010|13|27.4|8.5|8.3|1.3|0.6|1|2019|91.2|81|1|89998499|10|9|6|2
3366|437|star|WEST|2010|24|26.1|12.5|4.4|0.8|0.5|1|2014|91.2|82|1|58769848|7|11|3|1
3367|900|star|WEST|2010|6|27.3|5.6|6|1.4|0.3|1|2013|90.5|78|0|45693288|6|8|6|1
3368|752|star|WEST|2010|1|19.1|4.3|10.7|2.5|0.1|1|2014|90.1|72|1|96935477|3|8|9|2
3369|244|star|WEST|2010|14|28|8.2|4.1|2.2|0.4|1|2019|89.9|80|1|89898799|6|15|9|2
3370|1062|star|WEST|2010|24|24.4|12.4|3.4|0.9|1.6|1|2019|89.9|84|1|47659936|8|9|4|2
3371|1039|star|WEST|2010|3|30|4.3|8|1.1|0.3|1|2020|89.8|74|1|99997069|8|16|2|3
3372|619|star|WEST|2010|24|22.5|12.1|3.8|0.8|0.5|1|2011|89.7|81|0|32338734|11|0|2|1
3373|864|star|WEST|2010|14|27.1|7.1|4.9|1.8|0.6|1|2020|89.3|78|1|89897598|4|9|8|2
3374|554|star|WEST|2010|16|20.1|10.8|7.3|1.4|0.7|1|2019|89.3|83|0|34668774|9|7|6|4
3375|1281|star|WEST|2010|24|23.2|11.1|2.6|0.9|1|1|2014|89.1|83|0|42138823|5|0|3|2
3376|147|star|WEST|2010|3|20.1|4|10.3|1.2|0.2|1|2011|89.1|75|1|86865054|7|10|2|2
3377|71|star|WEST|2010|24|17.1|12.4|1.4|1.1|2.4|1|2013|88.5|82|0|11005921|16|0|6|2
3378|683|star|WEST|2010|28|14|9.5|7.4|1.5|1.4|1|2016|88.3|78|1|36853676|13|10|9|3
3379|544|star|WEST|2010|12|25.6|7.3|2.9|0.9|0.6|1|2011|88.3|79|1|45466234|9|5|1|2
3380|1352|star|WEST|2010|24|17.8|9.9|2.7|0.7|2.7|1|2013|88.3|83|0|11115701|8|0|8|2
3381|367|star|WEST|2010|24|18.8|10.2|3.3|0.6|1.6|1|2011|87.8|84|0|21127712|8|0|4|3
3382|905|star|WEST|2010|16|18.7|11.8|1.4|0.5|1.9|1|2012|87.7|84|0|10018801|13|0|3|0
3383|366|star|WEST|2010|14|22.2|5.3|4.9|2|0.4|1|2018|87.1|78|1|66774595|7|7|8|2
3384|1251|star|WEST|2010|7|26.6|4.2|6.5|0.7|0.3|1|2020|86.9|77|1|88786038|6|10|1|3
3385|684|star|WEST|2010|24|18.5|11.2|3.5|0.8|0.3|1|2013|86.8|81|0|10214622|11|0|3|2
3386|937|star|WEST|2010|16|17.4|7.8|3.8|0.9|1.6|1|2015|86.2|83|0|12225611|6|0|6|2
3387|476|star|WEST|2010|24|23|7|2.6|0.5|0.6|1|2011|86|84|0|42137303|3|4|3|3
3388|1357|star|WEST|2010|1|20.3|3|7.6|0.8|0.1|1|2013|85.9|74|0|42420013|9|2|2|2
3389|913|star|WEST|2010|14|23.8|6.1|4.2|1|0.6|1|2020|85.8|80|1|78776245|7|11|3|2
3390|1069|star|WEST|2010|16|15.1|13.5|1.5|0.8|2|1|2020|85.6|85|0|00007901|23|0|9|4
3391|236|star|WEST|2010|14|21.9|5.4|3.5|1|0.3|1|2017|84.3|79|1|56553134|6|10|4|2
3392|448|star|WEST|2010|3|24|4.4|4.3|1|0.2|1|2020|84.3|74|1|88753034|4|11|2|2
3393|493|star|WEST|2010|16|12.7|13.8|1.2|0.6|1.7|1|2017|84.2|83|0|00006901|23|0|6|3
3394|483|star|WEST|2010|3|12.5|3|10.7|0.6|0.1|1|2012|84.2|75|0|32431001|5|8|1|2
3395|686|star|WEST|2010|6|21.7|3.2|2.9|1.1|0.8|1|2015|84|77|1|79542229|4|13|3|3
3396|1358|star|WEST|2010|6|17.4|3.7|4.9|1.5|0.4|1|2011|83.8|78|1|66752257|6|14|5|2
3397|857|star|WEST|2010|24|15.4|11.2|1.4|0.8|0.4|1|2013|83.3|81|0|00002600|11|0|2|2
3398|740|star|WEST|2010|16|10.2|5.4|0.8|0|1.6|1|2011|73.4|90|0|00002501|4|0|4|0
3399|554|star|WEST|2020|16|29.6|12.7|10.2|1.8|0.6|1|2025|93.9|83|1|59999999|6|8|6|3
3400|491|star|WEST|2020|7|33.9|9.2|9.8|1.4|0.5|1|2024|93.4|80|1|99999599|3|15|5|2
3401|1367|star|WEST|2020|16|24.3|11|3.7|1.1|3.8|1|2025|91.7|88|1|69769949|5|15|6|2
3402|426|star|WEST|2020|13|30.3|8.2|6.2|1.3|1.1|1|2022|91.6|81|1|99999589|9|12|5|1
3403|1134|star|WEST|2020|7|32.7|5|6.4|1.7|1|1|2025|91.1|78|1|99997599|5|8|6|3
3404|912|star|WEST|2020|24|24.7|12.6|3.5|1.2|2.3|1|2024|91|82|0|64359965|10|2|9|2
3405|79|star|WEST|2020|3|21.1|8.3|9.2|2|0.3|1|2022|90|76|0|65782696|6|7|6|2
3406|1039|star|WEST|2020|3|32.2|4.8|7.3|0.9|0.3|1|2023|89.8|74|1|99997059|6|18|2|1
3407|676|star|WEST|2020|3|32|5.5|5.8|1.2|0.1|1|2021|89.7|74|1|99986179|4|19|4|1
3408|160|star|WEST|2020|12|29.1|6.7|5|0.7|1.4|1|2023|89.3|83|1|68799538|3|8|4|2
3409|946|star|WEST|2020|1|27.4|5.7|6.7|1.2|0.4|1|2022|89|74|1|97854179|9|7|3|2
3410|1062|star|WEST|2020|24|24.6|9.8|3.6|1|1.1|1|2022|88.6|84|1|48659746|9|10|4|1
3411|159|star|WEST|2020|3|22.8|5.8|8.7|1.5|0.7|1|2025|88.5|77|1|99988489|3|17|5|3
3412|806|star|WEST|2020|24|19.1|12.3|7.3|0.8|0.5|1|2023|88.5|82|0|23547734|13|2|4|3
3413|864|star|WEST|2020|14|27.9|6.4|3.6|1.9|0.4|1|2026|87.9|78|1|89786598|3|11|6|1
3414|161|star|WEST|2020|3|27.1|5.1|5.5|1.1|0.8|1|2023|87.8|74|1|99876258|4|13|3|2
3415|761|star|WEST|2020|24|20.4|8.9|6.2|1.2|1.1|1|2026|87.6|83|0|34557654|8|3|5|3
3416|1083|star|WEST|2020|28|26|7|4.6|1.1|0.6|1|2023|87.5|78|0|64486277|17|1|4|0
3417|1068|star|WEST|2020|6|28.8|5|3.7|1.4|0.8|1|2026|87.5|76|1|89775378|5|13|4|3
3418|1251|star|WEST|2020|7|27.1|4.5|6.9|0.9|0.4|1|2024|87.4|77|1|88897058|4|10|2|2
3419|1291|star|WEST|2020|14|24.2|6.9|6.7|0.8|0.6|1|2026|87.3|80|0|35585247|8|12|4|2
3420|448|star|WEST|2020|3|25.9|4.2|5.3|1.5|0.2|1|2022|86.8|74|1|99875279|4|15|3|2
3421|244|star|WEST|2020|14|23.8|6.1|5.1|1.5|0.4|1|2023|86.6|80|1|89897488|4|14|6|1
3422|557|star|WEST|2020|3|25.4|4.4|7.1|0.9|0.4|1|2026|86.5|76|1|99887048|3|13|2|2
3423|1069|star|WEST|2020|16|15.6|14.7|1.1|0.7|2.1|1|2022|86.4|85|0|00008901|21|0|9|3
3424|752|star|WEST|2020|1|14.7|4.4|10.8|1.9|0.3|1|2022|86.2|72|0|54611362|0|9|6|2
3425|1324|star|WEST|2020|1|25|4.2|6.1|1.1|0.3|1|2023|86|75|0|65540057|4|9|2|2
3426|372|star|WEST|2020|28|25.6|8.6|1.9|0.6|0.6|1|2023|85.6|85|1|58479517|6|14|1|2
3427|1136|star|WEST|2020|14|21.6|5.3|5.1|1.6|0.7|1|2025|85.5|77|1|68774476|5|9|8|2
3428|948|star|WEST|2020|24|18.6|6.8|1|1|3|1|2023|84.7|82|1|35304718|8|11|9|2
3429|1137|star|WEST|2020|24|17.1|8.9|1.7|0.6|1.9|1|2026|83.1|85|1|25216706|9|10|5|1
3430|941|star|WEST|2020|1|16.2|3.5|6|1.4|0.2|1|2021|81.1|73|1|88815138|3|17|5|2
3431|683|star|WEST|2020|28|7.5|7.3|7|1.3|1.1|1|2022|81|78|0|13541551|9|7|8|2
3432|693|star|WEST|2020|14|17.2|4.5|2.2|1|0.7|1|2022|79|78|1|46311217|4|13|3|2
3433|1495|col|ALA|2000|24|17.8|10.1|1.6|1.3|2|0|2008|90.6|82|0|63359986|17|0|5|2
3434|1496|col|ALA|2000|4|14|8.2|1.5|0.8|2.3|0|2007|87.1|82|0|02154832|9|1|5|1
3435|1497|col|ALA|2000|3|15.6|3.7|5.1|0.8|0.3|0|2010|86.1|77|1|86887157|9|10|3|2
3436|1498|col|ALA|2000|24|13.9|6.8|1.8|0.9|1.9|0|2005|86|82|0|32238832|15|1|4|2
3437|1499|col|ALA|2000|3|16.4|4|3.9|1.2|0.2|0|2003|85.9|75|0|43581277|10|0|4|2
3438|1500|col|ALA|2000|3|14.3|3.7|4.3|1.5|0.3|0|2006|85.3|74|1|88875476|6|13|4|2
3439|1501|col|ALA|2000|24|15.2|8.8|1.2|0.8|0.7|0|2002|85.3|82|0|31128832|11|0|2|2
3440|1502|col|ALA|2000|28|14.1|7.2|1.1|0.9|1.7|0|2010|85.2|81|0|31147732|16|0|4|2
3441|1503|col|ALA|2000|12|17.9|5.4|2.6|0.3|0.3|0|2005|85.1|80|1|57688337|7|10|1|2
3442|1504|col|ALA|2000|3|14.9|5.2|1.8|1.6|0.6|0|2008|84.4|75|1|89754679|5|21|5|2
3443|1505|col|ALA|2000|6|15|7.2|1.3|0.9|0.7|0|2009|84.3|78|0|12141642|12|6|4|2
3444|1506|col|ALA|2000|3|16.3|3.4|2|1|0.1|0|2005|82.3|75|1|88664146|7|22|3|2
3445|1507|col|ALA|2000|3|12.9|2.5|2.1|1.8|0.3|0|2009|80.5|74|0|33340451|6|9|5|2
3446|1508|col|ALA|2000|3|6.3|1.6|3.2|0.5|0.1|0|2008|69.4|71|1|55512003|2|23|2|2
3447|1509|col|ALA|2010|1|18.5|4.8|5.2|1.8|0.6|0|2020|90.3|73|1|99966699|7|11|6|1
3448|1502|col|ALA|2010|28|15.5|7.5|1.4|1.4|2.1|0|2011|88|81|0|53278873|16|0|6|2
3449|1510|col|ALA|2010|3|18.5|3.5|3.1|2.2|0.1|0|2014|87.4|73|1|99984488|7|16|6|2
3450|1511|col|ALA|2010|3|19.2|3.8|3.6|0.8|0.1|0|2018|86.6|75|1|86785059|7|10|3|1
3451|1512|col|ALA|2010|4|15.2|7.1|1.3|1.6|1.1|0|2011|86.2|78|0|13253782|13|7|6|2
3452|1513|col|ALA|2010|3|17.6|3.8|2.6|1.4|0.3|0|2016|85.6|73|1|87773366|8|10|4|2
3453|1514|col|ALA|2010|3|14.5|6.6|2.5|1.1|0.7|0|2020|85.3|77|1|89866568|8|21|4|2
3454|1515|col|ALA|2010|3|15.4|5.1|2.5|1.5|0.2|0|2015|84.7|77|1|76774584|10|10|4|2
3455|1516|col|ALA|2010|24|10.5|8.8|0.5|0.5|1.6|0|2019|81.7|82|0|10006901|18|0|3|0
3456|1517|col|ALA|2010|4|12|5.7|2.5|0.6|0.6|0|2017|81.4|79|0|12342422|9|10|3|0
3457|1518|col|ALA|2010|3|11.3|3.8|3.2|1.4|0.4|0|2013|81.4|75|1|77744357|6|15|4|2
3458|1519|col|ALA|2010|3|10.6|4.5|3.3|0.9|0.2|0|2017|80|77|0|22341132|10|6|3|2
3459|1520|col|ALA|2010|14|7.9|6.4|2.3|1.3|0.7|0|2020|79.5|79|0|01331650|15|2|5|2
3460|1521|col|ALA|2010|3|11.1|3.7|1.6|0.6|0.2|0|2015|75.7|78|1|45322013|7|16|2|2
3461|1522|col|ALA|2010|12|10.8|2.9|0.5|0.5|0.3|0|2016|71.8|80|0|00010100|4|17|1|2
3462|1523|col|ALA|2010|3|7.5|5.3|0.7|0.8|0.2|0|2016|71.5|79|1|24201213|5|19|3|2
3463|1524|col|ALA|2020|1|22|3.5|5|1.2|0.2|0|2026|90.1|76|1|99988289|8|14|4|2
3464|1525|col|ALA|2020|1|21.5|4.2|4|1.6|0.1|0|2024|89.7|72|1|99966499|8|14|4|2
3465|1526|col|ALA|2020|14|18.8|8.2|2.1|0.9|0.9|0|2023|88.7|79|1|79788878|3|17|4|1
3466|1527|col|ALA|2020|3|13.4|5.4|4.6|1.6|0.2|0|2024|86.2|75|0|54672584|6|12|5|2
3467|1520|col|ALA|2020|14|11.2|6.6|3.3|1.7|1.1|0|2021|85.6|79|0|13563782|13|6|6|2
3468|1528|col|ALA|2020|3|16.8|2.8|3.8|0.6|0|0|2026|83.9|75|1|88876037|6|17|2|2
3469|1529|col|ALA|2020|24|11.4|6.9|3.1|1|0.7|0|2026|83.8|82|1|26737645|7|16|3|2
3470|1530|col|ALA|2020|3|16.6|5.4|1.5|0.9|0.2|0|2022|83.5|75|1|89643236|5|20|3|2
3471|1531|col|ALA|2020|7|12.1|6.1|1.8|1.9|0.6|0|2022|83.3|76|1|67633778|3|21|6|2
3472|1532|col|ALA|2020|3|13.8|3|4.2|0.6|0.2|0|2022|82.5|73|0|33451013|6|14|2|2
3473|1533|col|ALA|2020|12|11.5|7.6|1.6|0.5|1.2|0|2025|82.3|84|0|01145801|11|10|2|2
3474|1534|col|ALA|2020|3|13.2|3.1|1.9|1.1|0|0|2026|78.7|75|1|78633138|4|23|3|2
3475|1535|col|ALA|2020|3|11.2|3.4|1.9|0.5|0.3|0|2024|76.1|75|1|56412005|6|21|2|2
3476|1536|col|ALA|2020|16|6.4|6|0.6|0.6|1.8|0|2023|75.3|83|0|00004701|18|1|3|2
3477|1537|col|ALA|2020|12|5.4|3.4|0.8|0.5|0.6|0|2025|66.1|80|0|00000200|8|21|2|2
3478|1538|col|ALA|LEG|3|20.6|4.5|2.3|1.6|0.7|0|1993|88.6|74|1|89884588|7|10|5|2
3479|1539|col|ALA|LEG|6|18.6|6.9|1|1.7|0.7|0|1996|87.5|76|1|56463784|5|7|5|2
3480|1540|col|ALA|LEG|3|17|6.1|2.1|1.1|1.1|0|2001|86.9|75|0|33360665|13|0|5|2
3481|1541|col|ARIZ|2000|12|15.7|6.9|6.3|1.6|0.6|0|2002|90.6|80|0|24797799|12|0|4|1
3482|1542|col|ARIZ|2000|24|18.3|11|1.5|0.9|1.7|0|2009|90.4|82|0|63259956|11|0|4|1
3483|1543|col|ARIZ|2000|3|20.4|2.8|4.6|1.6|0|0|2002|88.7|75|1|97995399|7|6|4|2
3484|1544|col|ARIZ|2000|2|17.5|5|2.9|2.6|0.5|0|2006|88.6|76|0|44592797|10|4|7|1
3485|1545|col|ARIZ|2000|14|18|6.2|3.4|1.4|0.5|0|2009|88.5|79|1|79998699|7|12|4|1
3486|1546|col|ARIZ|2000|24|15.8|7.6|1.9|0.9|2.3|0|2005|88.4|84|0|43259844|5|1|5|2
3487|1547|col|ARIZ|2000|6|12.9|7.5|4.9|1.6|0.4|0|2004|87.9|78|0|23683795|15|0|5|4
3488|1548|col|ARIZ|2000|7|19.7|2.7|4|1|0.1|0|2008|87|75|1|88896069|8|12|3|1
3489|1549|col|ARIZ|2000|1|11.9|4|6.9|1.5|0.2|0|2007|86.8|75|0|53632473|9|10|4|1
3490|1550|col|ARIZ|2000|12|16.6|6.7|2.2|1.1|0.8|0|2007|86.7|79|0|14386675|7|6|3|1
3491|1551|col|ARIZ|2000|3|15.7|2.5|4.6|1.5|0.1|0|2009|85.5|70|1|98985276|6|13|4|2
3492|1552|col|ARIZ|2000|24|15.1|7.6|2.1|0.9|0.6|0|2007|85.5|82|0|43348744|11|5|2|2
3493|1553|col|ARIZ|2000|3|18.4|2.3|2.2|0.8|0.1|0|2005|83.1|73|1|99764025|2|18|3|1
3494|1554|col|ARIZ|2000|24|9.4|5.6|1.2|0.7|1|0|2010|77.6|79|1|25303517|5|16|3|2
3495|1555|col|ARIZ|2000|3|8.4|3.6|2.7|0.6|0.6|0|2008|75.7|75|0|11220200|9|12|3|2
3496|1556|col|ARIZ|2000|3|8.9|2.3|1.6|2.2|0|0|2006|75.1|75|1|55511448|4|18|6|2
3497|1557|col|ARIZ|2010|16|20.1|11.6|1.6|0.6|1.9|0|2018|91.4|84|0|63269937|13|2|3|2
3498|1558|col|ARIZ|2010|28|19.5|8.3|1.1|1|0.7|0|2011|88|80|1|46479865|11|6|3|3
3499|1559|col|ARIZ|2010|3|10.4|3.8|6.3|2.2|0.1|0|2015|85.8|73|0|43651572|6|8|6|3
3500|1560|col|ARIZ|2010|24|16.1|8.6|0.8|0.7|0.9|0|2020|85.5|82|0|41029823|19|1|2|1
3501|1561|col|ARIZ|2010|24|15.3|10.1|0.8|0.7|0.6|0|2016|85.5|81|0|31018822|20|0|2|2
3502|1562|col|ARIZ|2010|2|16.3|4.1|2.8|1.1|0.7|0|2014|85.3|75|1|78774355|9|11|4|2
3503|1563|col|ARIZ|2010|7|18.1|3|3.2|0.6|0.3|0|2018|84.8|76|1|88786037|7|16|2|1
3504|1564|col|ARIZ|2010|14|13|7.7|2.6|1|0.5|0|2012|84.6|78|1|45655763|10|10|4|2
3505|1565|col|ARIZ|2010|1|14|2.5|5.3|1.2|0|0|2020|84.5|74|0|64632154|6|14|3|1
3506|1566|col|ARIZ|2010|12|12.4|8|2|0.9|1|0|2014|84.3|80|0|02244842|14|3|3|2
3507|1567|col|ARIZ|2010|14|11.2|6.8|1.6|1.2|0.8|0|2015|81.9|78|0|01231650|12|3|4|1
3508|1568|col|ARIZ|2010|2|15|3.2|2.2|0.9|0.3|0|2016|81.4|75|1|89654137|4|18|3|0
3509|1569|col|ARIZ|2010|3|13.5|3.7|2.3|1.1|0.4|0|2012|81.3|75|1|77643245|6|16|4|2
3510|1570|col|ARIZ|2010|16|9.4|9.3|0.7|0.3|1.4|0|2016|80.5|84|0|00008901|18|0|2|2
3511|1571|col|ARIZ|2010|16|12.2|6.9|0.9|0.4|0.5|0|2018|79.4|84|0|10017600|12|1|1|2
3512|1572|col|ARIZ|2010|12|11.5|5.8|1|0.6|0.7|0|2014|78.7|80|0|00022510|13|5|2|2
3513|1573|col|ARIZ|2020|24|19.8|9.1|2|1.1|0.7|0|2023|89.6|83|0|74379878|15|2|3|2
3514|1574|col|ARIZ|2020|2|18|4.8|3.4|1.2|0.3|0|2024|87.1|75|1|99987378|4|17|4|2
3515|1575|col|ARIZ|2020|16|12.6|7.3|1.4|0.8|2.8|0|2022|86.3|83|0|21118821|19|0|5|1
3516|1576|col|ARIZ|2020|14|17.7|5.6|2.5|1|0.3|0|2022|86.1|77|1|78787367|6|15|3|2
3517|1577|col|ARIZ|2020|3|15.6|2.3|5.4|1.4|0|0|2021|86|73|1|98986166|6|13|4|2
3518|1578|col|ARIZ|2020|16|14.2|8.6|1.6|0.7|1.3|0|2023|85.8|83|0|22239922|20|0|3|2
3519|1579|col|ARIZ|2020|2|16.1|4.9|2.4|1.5|0.2|0|2026|85|76|1|77774586|5|13|4|2
3520|1580|col|ARIZ|2020|1|13.3|3.4|4.4|1.4|0.1|0|2026|83.9|75|0|53531263|8|6|4|2
3521|1581|col|ARIZ|2020|8|14.1|5.6|2.6|0.6|0.7|0|2026|83.5|80|0|32335433|14|1|2|2
3522|1582|col|ARIZ|2020|16|10.4|8.2|1.1|0.7|1.9|0|2026|83|83|0|10007911|17|1|4|2
3523|1583|col|ARIZ|2020|6|12.8|4.1|3.7|0.9|0.2|0|2024|82.3|77|1|55764143|10|11|3|2
3524|1584|col|ARIZ|2020|3|10.8|4.6|2.9|1.3|0.8|0|2025|81.8|75|0|23430452|12|7|5|2
3525|1585|col|ARIZ|2020|14|8|4.8|3.9|1.2|0.3|0|2022|79.6|78|0|12441351|11|11|4|2
3526|1586|col|ARIZ|2020|3|9.9|2.4|5.1|0.6|0|0|2023|79.1|75|1|77846014|4|23|2|2
3527|1587|col|ARIZ|2020|8|9.3|9.1|0.8|0.4|0.6|0|2026|78.6|80|0|00003800|20|1|1|2
3528|1588|col|ARIZ|2020|3|9.6|2.3|3.6|1.4|0.1|0|2024|78.1|75|1|76744247|2|18|4|2
3529|1589|col|ARIZ|LEG|1|22.8|4.3|7.3|1.7|0|0|1995|92.8|70|1|98986499|8|6|5|3
3530|1590|col|ARIZ|LEG|3|21.9|3.3|5.5|2.8|0.2|0|1999|91.9|74|1|98996599|5|6|6|4
3531|1591|col|ARIZ|LEG|3|24.2|4.3|2.9|1.8|0.1|0|1994|90.4|75|1|98895599|9|9|5|1
3532|1592|col|ARIZ|LEG|1|17.2|3|5.7|2.4|0.2|0|1998|89.4|73|1|98965498|3|8|6|3
3533|1593|col|ARIZ|LEG|14|20.4|7.9|1.9|1.1|0.5|0|1993|88.9|78|1|68788788|9|10|4|3
3534|1594|col|ARIZ|LEG|2|17.2|3.5|3.5|1.3|0.1|0|1998|85.5|75|1|76884277|5|8|4|1
3535|1595|col|ARIZ|LEG|6|18.9|4.5|1.5|1.1|0.1|0|1997|84.7|77|1|55473264|7|7|3|1
3536|1596|col|ARIZ|LEG|3|16.2|3.6|2.3|1.8|0.2|0|2001|84.5|76|1|76773585|8|8|5|2
3537|1597|col|ARIZ|LEG|24|15.6|7.8|0.3|0.6|0.3|0|2001|82.3|82|0|30018712|10|0|2|2
3538|1598|col|ARK|2000|1|17.9|5.2|5.7|1.4|0.2|0|2010|89.7|71|0|74761489|7|9|4|1
3539|1599|col|ARK|2000|6|18.4|4.8|3.3|2.6|0.5|0|2006|89.4|79|1|88997798|11|11|7|2
3540|1600|col|ARK|2000|24|15.5|9.8|0.9|1|1.3|0|2009|87.1|81|0|42129942|18|3|4|2
3541|1601|col|ARK|2000|24|14.9|6.7|1.4|1|1.3|0|2010|85.2|79|0|42227752|14|3|4|2
3542|1602|col|ARK|2000|3|16.6|2.2|3.3|1.8|0|0|2002|84.7|73|1|86873375|3|8|5|1
3543|1603|col|ARK|2000|3|13.9|4.5|3.1|1.7|0.4|0|2007|84.6|74|1|88864578|5|18|6|1
3544|1604|col|ARK|2000|6|15|4.5|2.6|1.3|0.2|0|2008|83.7|78|1|67775375|5|11|4|1
3545|1605|col|ARK|2000|3|16.1|4|1.7|1.1|0|0|2006|82.1|75|1|66552144|8|13|3|2
3546|1606|col|ARK|2000|3|9.9|3.6|4.8|1.1|0.1|0|2007|81.1|75|1|65844144|7|12|3|2
3547|1607|col|ARK|2000|24|12.1|5.5|0.9|0.6|1.1|0|2008|79.8|82|0|10005600|16|0|2|2
3548|1608|col|ARK|2000|3|8.8|2.7|4.3|1.7|0.1|0|2005|79.6|75|1|76844357|3|16|5|2
3549|1609|col|ARK|2000|3|15.1|2.4|1.2|1.2|0.1|0|2010|79.3|72|1|89531128|4|23|3|2
3550|1610|col|ARK|2000|3|11.5|2.9|2.1|1|0.1|0|2009|77|75|0|22220020|4|16|3|2
3551|1611|col|ARK|2000|8|6.2|4.4|0.4|1.1|2.8|0|2007|77|84|0|00002701|19|0|6|1
3552|1612|col|ARK|2000|12|10.7|5.7|1.3|0.3|0.2|0|2007|76.1|80|0|00021300|9|4|1|2
3553|1613|col|ARK|2020|1|23.5|3.1|6.4|0.8|0.3|0|2026|91.4|74|1|99977059|2|11|3|2
3554|1614|col|ARK|2020|3|18.3|4.6|3.7|2.3|0.7|0|2022|89.5|73|0|64691699|7|14|7|2
3555|1615|col|ARK|2020|3|12.8|5.1|3.9|2.1|0.6|0|2023|86.2|79|0|44682793|8|9|6|2
3556|1616|col|ARK|2020|24|10.9|9.8|2.6|1.3|1.1|0|2022|86.1|81|0|23427972|9|7|4|2
3557|1617|col|ARK|2020|8|13|7.3|1.6|1.5|1.6|0|2026|85.8|82|1|36527866|10|13|5|2
3558|1618|col|ARK|2020|6|15.1|5.8|1.9|1.6|0.7|0|2025|85.3|79|0|23372783|14|5|5|2
3559|1619|col|ARK|2020|15|16.8|5.8|1.6|1|0.7|0|2021|85.2|77|1|57564455|7|14|4|2
3560|1620|col|ARK|2020|3|13.5|3.2|5.1|1.5|0|0|2025|84.9|75|1|87976376|5|13|4|2
3561|1621|col|ARK|2020|3|16.2|4.3|1.8|1.2|0.8|0|2024|84.4|75|1|66552454|12|9|4|2
3562|1622|col|ARK|2020|24|13.6|7.3|1.8|1.2|0.6|0|2021|84.2|79|0|32226662|14|2|3|2
3563|1623|col|ARK|2020|2|15.6|3.8|2.5|1.5|0.2|0|2026|83.9|77|1|88775477|5|14|4|2
3564|1624|col|ARK|2020|14|16.1|3.6|2.3|1.1|0.3|0|2023|83.3|78|0|23372264|8|9|3|2
3565|1625|col|ARK|2020|3|11.2|4.3|2|1.1|0.8|0|2026|80|75|0|12220431|11|6|4|2
3566|1626|col|ARK|2020|3|10.9|4.4|2.5|1.4|0.1|0|2023|79.7|75|1|65633355|5|13|4|2
3567|1627|col|ARK|2020|3|11.2|2.7|3.6|1|0.1|0|2025|79.3|75|0|32441032|4|12|3|2
3568|1628|col|ARK|2020|3|10.5|5.2|0.8|0.6|0.5|0|2022|75.9|75|0|00000300|16|4|3|2
3569|1629|col|ARK|LEG|12|20.4|7.7|2.2|1.1|1.1|0|1994|90|79|0|14398788|12|0|4|3
3570|1630|col|ARK|LEG|12|17.4|4.4|2.2|1.6|0.3|0|1993|85.6|80|1|68797586|6|12|4|2
3571|1631|col|AUB|2000|7|18.4|6.2|3.3|2.3|0.2|0|2003|89.3|78|0|44593799|12|0|6|1
3572|1632|col|AUB|2000|3|16.2|2.6|4.3|1.3|0.2|0|2010|85.5|73|0|54581266|6|11|4|2
3573|1633|col|AUB|2000|3|16.9|5.3|1.8|1.4|0.1|0|2005|84.7|74|1|77662466|6|13|4|1
3574|1634|col|AUB|2000|12|12|6.7|1.8|2.2|0.7|0|2004|84.5|80|0|12353881|10|0|6|2
3575|1635|col|AUB|2000|24|12.8|9.6|0.9|0.7|1.2|0|2009|84.4|79|0|20007921|17|0|3|2
3576|1636|col|AUB|2000|24|12.8|7|2.7|1.3|0.4|0|2010|84.4|78|0|23425673|12|10|3|2
3577|1637|col|AUB|2000|12|15|6.3|1.5|1.3|0.4|0|2008|84|80|1|46566565|11|12|3|2
3578|1638|col|AUB|2000|3|13.3|4.1|4|1.3|0.2|0|2005|83.9|75|1|88966367|5|18|4|2
3579|1639|col|AUB|2000|3|13.4|5.2|2.2|1.5|0.5|0|2008|83.3|75|0|33340562|10|10|5|2
3580|1640|col|AUB|2000|24|12.5|7|1.7|1.2|0.6|0|2007|82.9|82|0|22226651|9|7|3|2
3581|1641|col|AUB|2000|12|13.7|6.9|1|0.8|0.6|0|2004|82.1|80|0|01133621|11|0|2|2
3582|1642|col|AUB|2000|3|11.3|5.7|2|1.7|0.5|0|2005|82|75|1|66632667|8|16|5|2
3583|1643|col|AUB|2000|3|8.2|3.9|5.1|1.7|0.2|0|2007|81.7|75|0|43641462|7|15|5|2
3584|1644|col|AUB|2000|3|15.3|3.8|1.2|1.3|0.2|0|2010|81.3|74|1|89532249|6|23|4|2
3585|1645|col|AUB|2000|24|6.3|5.9|0.8|0.9|3.6|0|2003|80.9|82|0|00003812|9|0|6|2
3586|1646|col|AUB|2000|3|13.6|4|2.2|0.8|0.1|0|2008|80.2|77|1|65543133|5|12|3|2
3587|1647|col|AUB|2010|3|18.3|3|5.3|0.8|0|0|2016|87.3|73|1|99987049|5|20|2|2
3588|1648|col|AUB|2010|1|15.3|2.5|5.8|1.1|0.1|0|2019|86.1|70|1|99947156|5|19|3|0
3589|1649|col|AUB|2010|3|19.1|4.3|2.4|1|0.1|0|2014|85.8|74|0|43370157|10|6|3|2
3590|1650|col|AUB|2010|24|12.2|7.4|1|1.1|2.3|0|2012|85.2|68|0|33103722|10|13|5|2
3591|1651|col|AUB|2010|14|12|6.8|1.9|1.8|1.2|0|2019|84.9|79|1|46654887|6|13|6|1
3592|1652|col|AUB|2010|3|18.3|4|2.1|0.8|0.2|0|2014|84.4|76|1|88674046|7|15|3|2
3593|1653|col|AUB|2010|3|16.7|3.9|2.7|1.2|0.1|0|2020|84.4|76|1|88774265|6|16|3|2
3594|1654|col|AUB|2010|24|12.1|9.6|1.3|1.1|0.6|0|2015|83.9|79|0|11106851|13|2|3|2
3595|1655|col|AUB|2010|3|13.1|6.6|2.1|1.4|0.3|0|2011|83.5|77|1|66653675|7|14|4|2
3596|1656|col|AUB|2010|24|13.9|7.7|1.3|0.7|0.5|0|2016|83|82|0|21128722|12|3|2|2
3597|1657|col|AUB|2010|3|14.5|3.9|2.8|1|0.3|0|2013|82.7|73|0|44450133|6|16|3|2
3598|1658|col|AUB|2010|3|15.9|2.1|1.9|1.1|0.1|0|2019|80.8|75|1|89654138|3|23|3|2
3599|1659|col|AUB|2010|12|11.5|4.7|1.8|1.4|0.2|0|2017|79.6|79|1|46643457|5|21|3|2
3600|1660|col|AUB|2010|24|7.4|5.3|0.5|0.7|2.7|0|2018|78.2|79|0|00002702|10|11|5|2
3601|1661|col|AUB|2010|16|8.8|6.6|0.8|0.5|1.2|0|2013|77.2|82|0|00005701|11|0|2|2
3602|1662|col|AUB|2010|12|7.6|5.4|1.7|1.2|0.2|0|2014|75.2|78|0|00220340|12|5|3|2
3603|1663|col|AUB|2020|24|18.6|10.8|2.9|0.9|2.1|0|2025|91.9|81|0|74479979|14|5|4|2
3604|1664|col|AUB|2020|16|11.4|8.1|0.9|1.1|4.6|0|2022|88.6|86|0|11118921|15|6|6|1
3605|1665|col|AUB|2020|24|19.3|7.1|2.6|0.7|0.6|0|2026|88.2|82|1|48779758|8|12|2|2
3606|1666|col|AUB|2020|24|16.9|7.4|2|1.1|1|0|2022|87.4|83|1|59769767|4|14|3|3
3607|1667|col|AUB|2020|3|15.4|3|3.8|1.1|0.6|0|2026|84.9|75|0|54571255|7|16|4|2
3608|1668|col|AUB|2020|3|12|3.7|5.1|1.5|0|0|2022|84.1|75|0|54662373|5|16|4|2
3609|1669|col|AUB|2020|3|14.3|5.5|2.9|0.9|0.2|0|2021|83.6|77|1|76765354|9|16|3|2
3610|1670|col|AUB|2020|24|10.7|6.8|1.3|1|1|0|2026|81|82|0|11115720|13|5|3|2
3611|1671|col|AUB|2020|3|12.3|3|2.7|1.2|0.6|0|2025|80.8|75|1|66643245|8|16|4|2
3612|1672|col|AUB|2020|12|11.2|4.7|2.2|1.1|0.8|0|2023|80.8|79|1|35543545|7|12|3|2
3613|1673|col|AUB|2020|3|14.1|3.3|1.3|1.1|0.2|0|2026|79.3|75|1|67432127|5|20|3|2
3614|1674|col|AUB|2020|3|12.3|2.9|1.6|1.9|0.1|0|2022|79.2|75|0|22230452|5|15|5|2
3615|1675|col|AUB|2020|4|9.1|4.9|1.3|0.7|0.9|0|2025|76.4|79|0|00010411|12|6|3|0
3616|1676|col|AUB|2020|3|10.9|2|2.6|0.6|0.2|0|2025|75.5|75|1|55523003|5|19|2|2
3617|1677|col|AUB|2020|16|5|5.1|1.6|0.8|1.4|0|2025|73.9|82|0|00103611|12|1|3|1
3618|1678|col|AUB|2020|3|8.9|3.6|0.7|0.9|0.6|0|2021|72.8|78|0|01000311|6|20|3|2
3619|1679|col|AUB|LEG|6|22.2|6.4|2.8|1|0.4|0|1994|89.7|78|1|78898589|5|10|3|3
3620|1680|col|AUB|LEG|4|20.7|8.1|1.1|0.5|0.2|0|1994|87.2|77|0|11163636|12|0|2|1
3621|1681|col|BAY|2000|24|13.9|9.8|2.7|0.8|3.7|0|2010|90.9|82|0|33349944|9|2|6|1
3622|1682|col|BAY|2000|24|15.2|10.5|1.5|1.7|1.1|0|2003|88.7|81|0|43339983|22|0|5|1
3623|1683|col|BAY|2000|3|16.3|4.5|4.9|1.5|0.3|0|2009|87.9|73|1|99986488|7|14|4|2
3624|1684|col|BAY|2000|3|19.6|4.8|1.9|1.4|0.3|0|2010|86.8|76|1|99885489|6|17|4|2
3625|1685|col|BAY|2000|3|15.9|7.3|3.2|1|0.1|0|2004|86.5|75|1|76774567|8|8|3|2
3626|1686|col|BAY|2000|3|15|2.8|5.9|1.3|0|0|2010|86.3|71|1|99976167|6|18|4|2
3627|1687|col|BAY|2000|3|18.2|2.6|3.8|1.1|0.2|0|2005|86|75|1|99896168|6|15|3|2
3628|1688|col|BAY|2000|24|15.6|5.8|1.2|1.5|1.4|0|2004|85.8|82|0|53238762|9|0|5|2
3629|1689|col|BAY|2000|3|12.6|3.2|3.7|2.2|0.5|0|2002|84.4|75|1|76864577|8|11|6|2
3630|1690|col|BAY|2000|1|13.3|2.4|4.4|1.5|0|0|2003|83.1|71|0|42520263|8|0|4|0
3631|1691|col|BAY|2000|24|12.6|7.6|1.1|0.8|0.8|0|2009|82.3|81|0|10117721|15|0|3|2
3632|1692|col|BAY|2000|24|11.9|5.8|1|1.4|0.8|0|2005|81.1|82|0|21115640|11|5|4|2
3633|1693|col|BAY|2000|12|12.7|5.4|1.8|1|0.3|0|2005|80.8|80|0|12242341|7|10|3|2
3634|1694|col|BAY|2000|3|12.2|4.1|1.6|1.4|0.3|0|2008|79.6|72|1|55521335|7|12|4|2
3635|1695|col|BAY|2000|12|10.6|5.7|0.8|1|0.5|0|2003|77.6|80|1|25322424|7|13|3|2
3636|1696|col|BAY|2000|28|9.3|5.1|0.3|0.5|0.8|0|2010|73.9|79|0|00001400|13|0|2|1
3637|1697|col|BAY|2010|16|19.8|3.8|7.1|1.5|0|0|2013|91|83|1|59998499|4|16|4|2
3638|1698|col|BAY|2010|8|17.3|9.9|2.3|0.4|1.1|0|2017|88.6|80|0|53348947|14|2|2|0
3639|1699|col|BAY|2010|14|15.9|6.1|2.3|1.3|0.7|0|2016|86.1|78|1|67777585|8|11|4|2
3640|1684|col|BAY|2010|3|19.5|3.6|2.1|1.4|0|0|2011|85.7|76|1|99885379|5|19|4|2
3641|1700|col|BAY|2010|24|14|8.6|0.8|0.5|1.9|0|2018|85.4|84|0|21018911|13|1|3|2
3642|1701|col|BAY|2010|24|11.6|11.6|0.5|1.2|1|0|2015|84.9|80|0|11107940|19|0|4|2
3643|1702|col|BAY|2010|3|16|3.2|3.1|1.6|0.1|0|2020|84.5|75|1|99885378|4|16|4|0
3644|1703|col|BAY|2010|16|13|8.3|1.1|0.3|1.7|0|2013|84.1|85|0|21019901|8|7|3|2
3645|1704|col|BAY|2010|8|13.7|8.2|1|0.4|1.3|0|2014|83.9|81|0|21017811|9|3|2|1
3646|1696|col|BAY|2010|28|12|7.4|1|0.9|1.8|0|2012|83.7|79|0|21124731|13|0|4|1
3647|1705|col|BAY|2010|3|16.2|2.2|3.7|0.7|0|0|2018|82.9|71|1|99865025|5|19|2|2
3648|1706|col|BAY|2010|3|8.9|2.3|6.5|1.6|0.1|0|2016|82.7|70|1|75844256|6|15|4|2
3649|1707|col|BAY|2010|3|7.9|3.2|4.7|2.3|0.1|0|2011|81.2|73|1|75843467|6|13|6|2
3650|1708|col|BAY|2010|3|7.2|7.2|2|1|0.9|0|2019|78.8|77|0|11220630|16|3|4|2
3651|1709|col|BAY|2010|3|9|5.3|2.1|1.1|0.3|0|2019|77.6|75|1|55522335|5|18|3|2
3652|1710|col|BAY|2010|3|11.3|3.4|1.7|0.8|0|0|2016|75.7|75|1|45411013|6|14|2|2
3653|1711|col|BAY|2020|2|18.9|5.8|2.6|0.9|1.3|0|2026|88.5|77|1|89787668|11|15|4|2
3654|1712|col|BAY|2020|24|15.7|10.8|1.5|1.2|0.9|0|2025|88.2|79|0|53238973|16|6|4|2
3655|1702|col|BAY|2020|3|16.7|3.3|4.8|2|0.4|0|2021|88.1|75|1|99997599|4|16|6|0
3656|1713|col|BAY|2020|1|13.6|3.9|6.7|1.4|0.1|0|2024|87.3|73|0|64632375|9|10|4|1
3657|1714|col|BAY|2020|3|17.8|5.9|1.6|2|0.6|0|2026|87.3|75|0|44360784|11|12|6|2
3658|1715|col|BAY|2020|3|15|5.6|3.2|2.1|0.6|0|2025|87.2|76|1|88885797|7|13|6|3
3659|1716|col|BAY|2020|3|14|2.7|5.5|1.9|0.4|0|2021|86.7|72|1|99976478|5|15|6|3
3660|1577|col|BAY|2020|3|13.5|2.8|5.8|2|0|0|2022|86.2|75|0|54682484|6|11|5|2
3661|1717|col|BAY|2020|2|15.6|2.4|4.6|1.2|0.1|0|2023|84.9|73|1|99975157|4|17|3|1
3662|1718|col|BAY|2020|1|15.3|4.2|2.8|1.1|0.2|0|2023|83.6|76|1|88835256|2|18|3|2
3663|1719|col|BAY|2020|7|14.5|4.4|1.4|1.1|0.2|0|2024|81|76|1|66432245|5|19|3|2
3664|1720|col|BAY|2020|4|12.2|5.7|1.4|1.1|0.6|0|2024|80.9|79|1|46433447|7|19|4|2
3665|1721|col|BAY|2020|1|15|2.1|2|0.5|0|0|2023|78.4|72|1|77513003|5|17|2|1
3666|1722|col|BAY|2020|12|9.8|5|1|1.2|0.8|0|2022|77.7|81|0|02121521|6|15|3|2
3667|1723|col|BAY|2020|3|10.5|2.6|2|1.3|0.4|0|2024|76.9|75|1|55522235|7|15|4|2
3668|1724|col|BAY|2020|28|7.4|6.4|0.6|0.9|0.8|0|2025|74.8|81|0|00012610|18|0|3|2
3669|1725|col|BYU|2000|3|22.1|3.1|4.7|1.2|0.1|0|2010|89.6|74|1|99997179|3|11|3|2
3670|1726|col|BYU|2000|16|18.4|10.4|1.2|1.4|0.8|0|2004|89.3|83|0|63259975|11|0|4|1
3671|1727|col|BYU|2000|3|16.8|6.2|3.4|0.9|0.9|0|2009|87.7|79|1|77797578|11|7|4|2
3672|1728|col|BYU|2000|24|15.7|7.2|1.8|1.5|0.3|0|2009|85.7|78|1|59738788|5|16|4|2
3673|1729|col|BYU|2000|4|16.8|5|2.4|0.9|0.6|0|2003|85.3|78|1|56676355|7|8|3|1
3674|1730|col|BYU|2000|24|15.6|7.7|1.5|0.4|1|0|2008|85.1|82|0|31138823|16|0|2|2
3675|1731|col|BYU|2000|3|12.5|4.5|2.7|2.6|0.3|0|2010|84.3|75|1|88854679|7|21|6|2
3676|1732|col|BYU|2000|24|17.4|6.6|1.5|0.4|0.1|0|2007|84|82|0|31148424|10|0|1|2
3677|1733|col|BYU|2000|6|13.9|3.5|2|1.6|0.3|0|2005|81.8|78|1|67663467|5|14|5|1
3678|1734|col|BYU|2000|6|13.9|3.8|2.3|1|0.4|0|2003|81.6|78|1|55563243|6|10|3|2
3679|1735|col|BYU|2000|3|9.5|2.9|4.1|1.1|0|0|2005|78.6|75|1|65744134|5|16|3|2
3680|1736|col|BYU|2000|3|10.2|3.3|1.5|0.9|0.1|0|2006|74.4|75|1|35310013|7|14|3|2
3681|1737|col|BYU|2000|24|7.1|4|1.3|0.7|0.8|0|2009|72.3|83|0|00001400|16|0|2|2
3682|1738|col|BYU|2000|24|8.5|4.1|0.5|0.6|0.2|0|2005|70.1|82|0|00000100|15|0|2|2
3683|1725|col|BYU|2010|3|28.9|3.4|4.3|1.3|0|0|2011|92.5|74|1|99997289|3|13|4|2
3684|1739|col|BYU|2010|6|15.3|8.2|7.4|2|0.5|0|2016|92.1|78|0|44795899|11|2|6|1
3685|1740|col|BYU|2010|24|21.2|9.7|2.1|1|1|0|2019|90.9|80|0|74369989|14|6|3|2
3686|1741|col|BYU|2010|16|20.3|9.2|1.6|0.6|1.9|0|2017|90.5|82|0|63259947|16|0|3|0
3687|1742|col|BYU|2010|8|17.7|8|2.4|1.3|1|0|2013|88.9|82|0|74479888|13|1|4|0
3688|1743|col|BYU|2010|3|22.2|4.5|2.4|0.9|0.3|0|2015|88.1|77|1|87684168|10|9|3|2
3689|1744|col|BYU|2010|3|17.8|3.5|5.1|1.2|0.3|0|2019|88|76|1|98997289|8|14|4|2
3690|1745|col|BYU|2010|2|18.2|6.3|2.3|1.3|0.5|0|2018|87.4|77|1|89886587|10|16|4|0
3691|1746|col|BYU|2010|24|16.8|5|1.5|0.9|1.6|0|2012|85.9|80|0|53238643|17|2|4|2
3692|1747|col|BYU|2010|3|15.2|4.8|3.9|1.1|0.4|0|2020|85.8|77|1|99987377|5|16|4|2
3693|1748|col|BYU|2010|3|13.7|3.4|4.3|1.7|0.1|0|2014|84.6|74|1|87975377|5|13|5|2
3694|1749|col|BYU|2010|3|16.3|3.5|2.5|1.4|0.1|0|2016|83.8|74|1|99864268|4|17|4|2
3695|1750|col|BYU|2010|3|18.2|2.8|2.1|1.1|0.1|0|2016|83.7|75|1|99774157|5|19|3|2
3696|1751|col|BYU|2010|3|12.7|3.4|1.8|1.3|0.2|0|2015|79.3|75|1|65532245|8|14|4|2
3697|1752|col|BYU|2010|3|8.3|4.3|1.9|1.2|0.2|0|2012|75.2|78|1|55523345|7|20|4|2
3698|1753|col|BYU|2010|24|3.8|7.9|0.9|0.7|0.9|0|2014|72.3|83|0|00004800|15|1|2|2
3699|1754|col|BYU|2020|4|25.5|6.8|3.7|1.1|0.3|0|2026|92.1|81|1|78899689|7|8|3|2
3700|1755|col|BYU|2020|3|18.1|3.5|4.6|1.2|0|0|2026|87.2|75|1|98996179|7|9|3|2
3701|1756|col|BYU|2020|3|18|5.8|2.1|1.7|0.3|0|2026|87|75|1|99874688|10|18|5|2
3702|1757|col|BYU|2020|3|16.1|4.7|4.3|1|0|0|2021|86|74|1|88876167|8|12|3|2
3703|1758|col|BYU|2020|3|10.6|3.9|5.5|1.2|0.4|0|2025|83.9|80|0|44573362|6|16|4|2
3704|1759|col|BYU|2020|24|12.9|7.8|1.5|0.7|0.7|0|2023|82.9|82|0|11117722|18|0|2|2
3705|1760|col|BYU|2020|3|10.3|6.3|3.3|1|0.1|0|2024|81.3|77|0|32441452|6|16|3|2
3706|1761|col|BYU|2020|3|9|3.5|5.1|1|0|0|2024|80.2|75|1|75845034|5|19|3|2
3707|1762|col|BYU|2020|24|11.3|5|1.1|0.2|2|0|2021|80.2|87|0|10016701|11|4|3|2
3708|1763|col|BYU|2020|3|10.4|2.2|4.7|0.9|0.1|0|2022|79.7|75|0|32441022|5|9|3|2
3709|1764|col|BYU|2020|12|10.4|5.8|1.2|1.1|0.6|0|2023|78.8|78|0|01111430|9|13|3|2
3710|1765|col|BYU|2020|3|14.2|2.5|1.3|0.7|0.4|0|2024|78.2|75|1|67421106|5|19|3|2
3711|1766|col|BYU|2020|24|7.4|7.9|0.7|0.7|1.2|0|2025|77.4|82|0|00004801|19|0|3|2
3712|1767|col|BYU|2020|24|7|7.1|1.2|0.7|0.1|0|2021|73.7|80|0|00101510|9|13|2|2
3713|1768|col|BYU|2020|3|10.6|3.4|1.3|0.6|0.1|0|2024|73.7|77|1|45311003|6|22|2|2
3714|1769|col|BYU|LEG|24|19.9|9.1|1.4|1.4|1.2|0|1994|90.2|82|0|73269986|11|0|4|2
3715|1770|col|BYU|LEG|16|19.2|7.1|2.4|1|0.9|0|1996|88.9|83|0|63379768|11|0|3|2
3716|1771|col|BYU|LEG|12|16.8|5.8|1.6|1|0.8|0|2000|85.4|80|0|12275554|10|0|3|2
3717|1772|col|BYU|LEG|3|17.1|4|1.8|1.9|0.4|0|2000|85.3|75|1|76662575|7|8|6|2
3718|1773|col|CIN|2000|3|22|3.1|5.2|0.9|0|0|2002|89.5|75|1|87896069|7|6|3|2
3719|1774|col|CIN|2000|24|15|9.7|0.9|0.6|3.3|0|2006|89.1|82|0|32119922|12|2|5|2
3720|1775|col|CIN|2000|24|15.3|7.7|0.8|1|2.7|0|2005|87.7|79|0|42118842|14|0|5|2
3721|1776|col|CIN|2000|3|15.3|4|4.7|1.3|0|0|2009|85.9|73|1|99976277|6|20|4|2
3722|1777|col|CIN|2000|3|15.4|5.1|3.3|1.3|0.2|0|2003|85.4|75|0|43471376|10|0|4|2
3723|1778|col|CIN|2000|6|16.3|5.1|2|1.1|0.8|0|2006|85.2|79|1|67676564|10|12|4|0
3724|1779|col|CIN|2000|3|11.9|2.7|4.3|1.9|0.2|0|2006|83.2|75|0|43561472|7|6|5|2
3725|1780|col|CIN|2000|24|13.5|7.3|1|0.8|0.1|0|2007|81.2|82|0|10116621|9|3|2|2
3726|1781|col|CIN|2000|6|12.3|5.4|2.5|0.9|0.2|0|2010|81.1|78|0|11341342|10|6|3|2
3727|1782|col|CIN|2000|2|13.4|3.4|1.9|1.5|0.1|0|2004|80.4|76|1|55542355|5|10|4|1
3728|1783|col|CIN|2000|3|8|3.7|3.2|1.8|0.1|0|2007|78.1|75|0|21430451|6|8|5|2
3729|1784|col|CIN|2000|12|10.4|5.9|0.9|0.6|0.9|0|2010|77.9|81|0|00012500|11|0|2|2
3730|1785|col|CIN|2000|6|10.3|4.3|2.5|0.4|0.5|0|2005|77.6|78|1|35533214|7|13|2|2
3731|1786|col|CIN|2000|3|10.8|2.8|2.2|1.1|0.3|0|2006|77.1|75|1|66523126|3|19|3|2
3732|1787|col|CIN|2000|3|11.9|2.4|2.2|0.8|0|0|2004|76.3|75|1|55422013|5|11|2|2
3733|1788|col|CIN|2000|24|8.5|7.2|0.9|0.9|0.3|0|2006|76.3|82|0|00003610|8|5|2|2
3734|1789|col|CIN|2010|2|18.8|4.4|3.6|1.1|0.4|0|2019|87.6|77|1|89897289|6|13|4|2
3735|1790|col|CIN|2010|7|20.6|4.3|2.5|1.4|0|0|2014|87.3|76|1|99896388|5|17|4|0
3736|1791|col|CIN|2010|3|11.1|7.3|1.7|1.6|2.9|0|2014|86.9|80|0|12240961|9|0|8|2
3737|1792|col|CIN|2010|28|12.9|8.7|2.1|1.4|1.2|0|2018|86.5|78|0|33356882|5|6|4|1
3738|1793|col|CIN|2010|12|11.4|10.5|2.2|1.5|0.8|0|2020|86.2|80|0|13454972|13|7|4|0
3739|1794|col|CIN|2010|1|13|3.8|4.8|1.1|0.4|0|2016|84.6|76|0|54532253|6|15|4|1
3740|1795|col|CIN|2010|6|13|4.7|3.1|1.3|1|0|2018|84.5|76|1|67864567|7|14|5|1
3741|1796|col|CIN|2010|16|10.9|3.8|4.6|2|0.1|0|2012|83.6|72|1|37920478|4|15|5|2
3742|1784|col|CIN|2010|24|12.2|8.9|0.7|0.7|0.9|0|2012|82.5|81|0|10007810|10|0|2|2
3743|1797|col|CIN|2010|24|9.9|7.2|1.3|0.8|2|0|2015|82.4|81|0|10105711|17|0|4|2
3744|1798|col|CIN|2010|3|13|3.4|2.1|1.6|0.5|0|2012|81.5|75|0|33340452|9|14|5|2
3745|1799|col|CIN|2010|3|8.6|1.7|2.9|0.6|0|0|2019|72.2|70|1|55512003|3|20|2|2
3746|1800|col|CIN|2010|3|7.9|2.1|1.3|1.2|0.1|0|2017|70|74|0|11100111|3|20|3|2
3747|1801|col|CIN|2010|12|6.1|3.8|1.4|0.7|0.5|0|2016|69.8|79|0|00010200|8|8|2|2
3748|1802|col|CIN|2020|4|13|10.3|3.7|0.7|1.2|0|2026|88.3|83|0|13487944|12|6|4|2
3749|1803|col|CIN|2020|3|16.8|5.8|2.6|1|0.5|0|2023|86.1|75|1|89875367|6|16|4|2
3750|1804|col|CIN|2020|3|14.8|2.3|5.3|1.1|0|0|2023|84.8|72|1|87875055|5|12|3|2
3751|1805|col|CIN|2020|3|14.3|4.1|2.5|1.2|0.7|0|2021|83.5|77|0|34361463|9|9|4|2
3752|1806|col|CIN|2020|16|12.8|7.1|0.5|0.8|1.6|0|2026|82.8|83|0|21018711|14|5|4|2
3753|1807|col|CIN|2020|3|12.9|6.4|1.6|0.9|0.7|0|2024|82.3|75|0|12220531|10|11|4|2
3754|1808|col|CIN|2020|24|11.6|7.1|0.5|1.2|1.4|0|2023|82.1|82|0|21006831|19|0|4|2
3755|1809|col|CIN|2020|3|12.7|3|3.5|0.9|0.4|0|2025|81.4|75|0|33451132|5|12|3|2
3756|1810|col|CIN|2020|4|9.9|6.9|1.7|1.4|0.6|0|2025|80.9|80|0|01231650|15|4|5|2
3757|1811|col|CIN|2020|3|11.5|3.1|3.5|1|0.5|0|2026|80.8|75|1|78745237|6|19|4|2
3758|1812|col|CIN|2020|3|13.4|5.5|0.8|0.6|0.3|0|2022|79|79|1|57322316|4|21|2|2
3759|1813|col|CIN|2020|3|11.8|3.1|2.9|0.5|0.2|0|2024|78.2|75|1|77634015|3|22|2|2
3760|1814|col|CIN|2020|12|9.2|5.4|1.8|1.2|0.2|0|2024|77.3|80|0|01231440|9|12|3|2
3761|1815|col|CIN|2020|24|6.6|7.4|0.6|0.6|1.7|0|2024|76.8|82|0|00004801|19|0|3|2
3762|1816|col|CIN|2020|3|9.1|2.4|3.2|1.1|0.2|0|2023|76.4|75|1|65633124|5|16|3|2
3763|1817|col|CIN|2020|12|5.5|5.4|0.5|0.4|0.3|0|2023|67|80|0|00000300|15|0|1|2
3764|1818|col|CIN|LEG|24|18.9|9.7|1.4|1.4|3.5|0|2000|92.2|81|0|73259986|10|0|7|2
3765|1819|col|CIN|LEG|24|20.1|9.6|1.4|1.2|0.4|0|1996|89.2|79|0|63249887|15|0|3|0
3766|1820|col|CIN|LEG|3|18.3|2.4|4.5|1.8|0.1|0|1993|87.5|73|1|99995388|5|12|5|2
3767|1773|col|CIN|LEG|3|17.6|2.4|2.3|0.9|0.1|0|2001|82.7|75|1|75573035|5|8|3|2
3768|1821|col|CIN|LEG|3|17.9|2.7|1.8|0.7|0.1|0|1995|82.1|75|1|65462024|6|7|2|2
3769|1822|col|CONN|2000|24|17.6|11.2|1|1|4.1|0|2004|92.4|82|0|63149954|12|0|6|2
3770|1823|col|CONN|2000|14|20.3|7.2|3|2.1|0.4|0|2002|90.6|79|0|34597899|11|0|6|2
3771|1824|col|CONN|2000|16|13.6|10.8|0.5|0.6|4.2|0|2009|89.7|87|0|21019911|22|0|5|1
3772|1825|col|CONN|2000|7|19.5|3.9|4.7|1.2|0.2|0|2003|88.7|75|1|87896289|5|7|4|3
3773|1826|col|CONN|2000|3|12.3|3.9|8.6|0.9|0.2|0|2006|88|75|1|76866143|6|9|3|1
3774|1827|col|CONN|2000|1|14.6|4.3|5.1|2.1|0.4|0|2010|87.9|72|1|97945686|6|9|6|2
3775|1828|col|CONN|2000|1|17.2|4.3|4.2|1.3|0.6|0|2010|87.8|75|0|64661488|9|9|4|0
3776|1829|col|CONN|2000|12|15.2|6.4|2.1|1.8|1.6|0|2006|87.7|80|0|14486884|8|7|6|2
3777|1830|col|CONN|2000|1|14.5|3.5|5.8|1.3|0.1|0|2008|86.5|74|1|97946276|3|12|4|1
3778|1831|col|CONN|2000|24|12.4|8.4|1.2|0.6|2.9|0|2005|86.5|82|0|21118911|23|0|5|2
3779|1832|col|CONN|2000|24|13.6|9.9|1.7|0.5|1.2|0|2009|85.9|79|0|21118932|13|0|2|0
3780|1833|col|CONN|2000|24|14.5|7.6|1|0.9|1.2|0|2010|84.7|81|0|32118832|11|6|3|2
3781|1834|col|CONN|2000|12|10.7|4.4|1.4|0.8|0.4|0|2006|76.7|80|0|01121210|7|10|2|2
3782|1835|col|CONN|2000|6|11.9|3.4|1.1|0.7|0.3|0|2005|75.8|78|0|12010100|4|19|3|2
3783|1836|col|CONN|2000|3|7.2|1.8|2.3|0.7|0.3|0|2009|70.1|75|0|11210000|4|16|3|2
3784|1827|col|CONN|2010|1|23.5|5.4|4.5|1.9|0.2|0|2011|91.9|72|1|99975699|6|10|5|3
3785|1837|col|CONN|2010|1|18|5.9|4.9|1.8|0.3|0|2014|90|72|1|99966699|5|14|5|1
3786|1838|col|CONN|2010|3|18.1|4.2|4.7|1.5|0.3|0|2018|88.6|75|0|64692499|6|10|4|2
3787|1839|col|CONN|2010|3|16.4|6.3|2.6|2.5|0.2|0|2020|87.8|74|1|88874798|7|16|6|2
3788|1840|col|CONN|2010|6|12.5|8.9|4.7|1.1|0.4|0|2016|87.5|79|1|66877784|7|11|4|1
3789|1841|col|CONN|2010|3|17.4|4.1|3.8|1.4|0.2|0|2015|86.9|72|1|99986378|6|16|4|2
3790|1842|col|CONN|2010|6|17.7|4.9|1.7|1.2|0.6|0|2012|85.5|77|1|78675465|5|15|4|2
3791|1843|col|CONN|2010|16|10|7.6|0.4|0.8|2.7|0|2012|83|83|0|10007811|21|0|5|3
3792|1844|col|CONN|2010|2|13.8|4.2|2.5|1|0.2|0|2017|81.7|76|1|78754145|4|18|3|0
3793|1845|col|CONN|2010|3|12.6|2.9|3.6|1.3|0.1|0|2019|81.5|72|1|76843246|5|15|4|2
3794|1846|col|CONN|2010|24|13.1|6|0.4|0.7|1.4|0|2014|81.4|80|1|25206616|8|10|3|2
3795|1847|col|CONN|2010|24|9.6|8.7|0.4|0.4|1.6|0|2011|80.3|81|0|00005901|14|0|3|2
3796|1848|col|CONN|2010|16|9.1|4.4|0.2|0.2|3.5|0|2015|79.5|82|0|00003601|17|0|5|2
3797|1849|col|CONN|2010|16|9|6.2|0.4|0.4|1.8|0|2019|77.7|81|0|00004601|19|0|3|2
3798|1850|col|CONN|2010|3|11.1|3.9|1.3|1|0.4|0|2013|76.9|77|0|12110220|7|18|3|2
3799|1851|col|CONN|2010|24|8.5|7.1|0.6|0.2|1.2|0|2017|76.3|81|0|00003701|13|0|2|2
3800|1852|col|CONN|2020|2|15.1|6.6|6.2|0.9|0.3|0|2024|88.9|77|0|44684478|8|16|3|0
3801|1853|col|CONN|2020|16|14.7|9|2.3|0.9|2|0|2026|88.5|83|0|33359954|18|0|4|2
3802|1854|col|CONN|2020|24|14.8|8.8|1|0.9|1.9|0|2022|87|81|0|32128932|12|0|4|1
3803|1855|col|CONN|2020|2|18.7|5.7|1.8|1.1|0.3|0|2021|86.2|76|0|34371366|7|11|3|0
3804|1856|col|CONN|2020|16|13|7.4|1.5|0.5|2.5|0|2024|85.8|86|0|21129802|20|0|4|3
3805|1857|col|CONN|2020|3|14.3|4.9|3.6|1.5|0.3|0|2024|85.3|75|1|99976588|2|18|4|2
3806|1858|col|CONN|2020|4|14.3|5.3|2.8|0.6|1.5|0|2025|85.3|80|1|58777638|8|17|4|2
3807|1859|col|CONN|2020|3|15.8|3.4|4.1|1.1|0.1|0|2022|85|73|1|87874156|6|13|3|2
3808|1860|col|CONN|2020|3|10.1|4.5|5.9|1.6|0.3|0|2026|85|75|0|43652572|8|10|5|2
3809|1861|col|CONN|2020|7|13.6|7.5|1.9|0.8|0.5|0|2022|83.6|78|1|55544644|7|10|3|1
3810|1862|col|CONN|2020|3|7.7|3.7|5.7|1.6|0.3|0|2025|82.1|75|0|33641462|8|12|5|2
3811|1863|col|CONN|2020|24|8|6.2|1.5|1|2.6|0|2021|81.8|80|0|11103822|10|4|5|2
3812|1864|col|CONN|2020|7|16.2|3.8|1.3|0.7|0.5|0|2023|81.7|77|1|78443227|2|21|3|2
3813|1865|col|CONN|2020|14|6.7|6.2|4.7|1.1|0.5|0|2023|81.2|78|0|12542562|9|14|4|2
3814|1866|col|CONN|2020|3|14.4|3.6|1.6|0.7|0.4|0|2025|80|75|1|78533117|5|20|3|2
3815|1867|col|CONN|LEG|12|25.1|8.9|1.6|1.3|3.3|0|1994|94.1|81|0|24398988|12|0|7|2
3816|1868|col|CONN|LEG|6|23.4|6.5|3.3|1.7|0.5|0|1996|91.6|77|1|78897799|7|6|5|4
3817|1869|col|CONN|LEG|3|16|4.8|6.1|1.9|0.4|0|1996|89.6|75|1|98996698|8|8|6|2
3818|1870|col|CONN|LEG|6|21.5|4.8|2.7|1.2|0.3|0|1999|88.5|79|1|77797389|3|6|4|2
3819|1871|col|CONN|LEG|1|16|3.1|5.2|1.7|0.1|0|2000|87.2|70|1|97955387|7|8|5|1
3820|1872|col|CUSE|2000|12|22.2|9.5|2.2|1.6|0.9|0|2003|91.8|79|1|68799899|11|6|5|3
3821|1873|col|CUSE|2000|28|19.8|8.6|2.6|0.9|1.1|0|2004|90.2|81|0|74499879|13|0|3|3
3822|1874|col|CUSE|2000|14|16.5|8.5|2.2|1.7|1.8|0|2010|89.9|79|1|68788896|4|9|7|2
3823|1875|col|CUSE|2000|12|20.7|5.9|2.3|1.9|0.4|0|2002|89.3|80|1|67798798|8|6|5|2
3824|1876|col|CUSE|2000|1|17.4|2.7|6.7|1.4|0.2|0|2009|89|72|0|74662278|5|9|4|2
3825|1877|col|CUSE|2000|12|17.7|7.2|2|1.3|1.6|0|2008|88.9|83|1|79799878|5|16|5|2
3826|1878|col|CUSE|2000|24|14.5|8.2|3.3|1.7|0.8|0|2008|88.3|77|0|44547895|13|3|5|2
3827|1879|col|CUSE|2000|3|16|2.7|5.9|1.9|0.1|0|2006|87.9|75|1|99997489|4|20|5|2
3828|1880|col|CUSE|2000|4|18.9|5.4|1.5|1.4|1.1|0|2007|87.5|80|1|89688678|6|15|5|1
3829|1881|col|CUSE|2000|3|15.9|3.4|4.1|2.1|0.3|0|2002|87|75|0|54581586|9|0|6|2
3830|1882|col|CUSE|2000|2|12.1|3.4|4.9|2|0.2|0|2010|84.9|76|1|99976589|5|23|5|1
3831|1883|col|CUSE|2000|3|14.8|2.7|4.1|1.2|0.3|0|2007|84.2|76|1|87875264|7|12|4|2
3832|1884|col|CUSE|2000|16|8.1|7.5|0.8|1.2|3.4|0|2007|84|83|0|00106921|15|0|7|0
3833|1885|col|CUSE|2000|24|12.7|8.1|0.7|1|1.3|0|2008|83.6|81|0|21007830|18|0|4|1
3834|1886|col|CUSE|2000|24|10.7|7.6|1.6|1.4|1.3|0|2006|83.6|82|0|12216851|15|0|5|2
3835|1887|col|CUSE|2000|6|10.8|5|3.8|1.5|0.4|0|2005|83.1|78|0|22562572|14|0|5|2
3836|1888|col|CUSE|2010|8|17.5|9.1|1.5|0.9|2.5|0|2015|90|81|0|63248955|14|0|5|1
3837|1889|col|CUSE|2010|3|11.9|4.9|7.3|2.8|0.5|0|2013|89.8|78|0|54783794|8|10|7|1
3838|1890|col|CUSE|2010|24|13.1|10.3|2.2|1.3|2.5|0|2011|89.4|81|0|33338973|17|0|6|2
3839|1891|col|CUSE|2010|6|19|4.9|3.4|1.2|0.8|0|2020|88.5|77|1|89998589|7|16|4|1
3840|1892|col|CUSE|2010|2|17.5|4.1|4.3|1.9|0.4|0|2016|88.4|79|1|99998698|6|15|6|1
3841|1893|col|CUSE|2010|3|12.9|3.4|5.5|2.1|0.2|0|2014|86.4|75|0|54672583|10|7|6|1
3842|1894|col|CUSE|2010|8|13.2|8.6|2.1|1|1.4|0|2017|86.3|82|1|36638856|8|12|4|1
3843|1895|col|CUSE|2010|3|14.4|3.5|4.7|1.8|0.3|0|2018|86.2|77|0|54682585|6|13|5|2
3844|1896|col|CUSE|2010|12|16.5|6.4|1.3|1.3|0.8|0|2014|85.7|80|0|13275663|9|5|4|2
3845|1897|col|CUSE|2010|12|14.9|8.8|0.9|1.2|0.8|0|2018|85.5|79|1|46447865|11|12|3|0
3846|1898|col|CUSE|2010|3|19.2|2.9|2.1|1.5|0.2|0|2018|85.5|78|0|54491386|6|13|4|2
3847|1899|col|CUSE|2010|4|14.3|5.2|2.2|1.5|0.6|0|2011|84.3|79|1|56675675|9|11|5|1
3848|1900|col|CUSE|2010|3|13.6|3.4|3.6|1.3|0.1|0|2013|82.9|76|0|43561263|6|12|4|2
3849|1901|col|CUSE|2010|12|10.4|6.4|2.8|1.1|0.8|0|2020|82.5|81|0|02353652|14|0|3|2
3850|1902|col|CUSE|2010|3|13.4|2.8|2.2|1.8|0|0|2015|80.8|76|0|44450362|4|20|5|2
3851|1903|col|CUSE|2010|24|8.8|8.5|1.4|0.8|0.6|0|2016|79.5|80|0|00104820|15|0|2|2
3852|1904|col|CUSE|2020|16|14.5|10.3|1.6|1.4|2.7|0|2023|90|84|0|43349963|17|0|6|2
3853|1905|col|CUSE|2020|3|18.8|3.2|4.4|2.1|0.1|0|2024|88.6|75|0|64692499|8|6|6|2
3854|1906|col|CUSE|2020|4|19.2|3.4|3.1|1.5|0.1|0|2022|86.8|77|1|89996388|3|16|4|1
3855|1907|col|CUSE|2020|24|16.5|7.2|1.3|0.8|0.9|0|2026|85.6|82|0|53139733|10|10|3|2
3856|1908|col|CUSE|2020|3|17.8|3.8|2.8|0.9|0.3|0|2025|85.1|75|0|44471157|7|11|3|2
3857|1909|col|CUSE|2020|24|13.3|5.8|1.8|1.2|1.6|0|2021|84.8|77|1|37616758|7|16|4|2
3858|1910|col|CUSE|2020|24|13.7|8.4|0.8|0.8|1.1|0|2021|84.1|79|0|32107831|13|8|3|2
3859|1911|col|CUSE|2020|3|13.8|2.8|4.2|1.6|0|0|2022|83.8|73|1|99965269|5|20|4|2
3860|1912|col|CUSE|2020|3|10.9|3|5.4|1.5|0.3|0|2026|83.6|75|0|44651362|7|14|4|2
3861|1913|col|CUSE|2020|8|9.5|7.2|1.8|2.2|0.9|0|2024|83.2|81|0|22313871|15|3|6|2
3862|1914|col|CUSE|2020|16|11.5|9.6|2.1|0.4|0.5|0|2025|83.1|83|0|01228812|17|0|1|2
3863|1915|col|CUSE|2020|4|13.9|6.8|1.4|1|0.4|0|2022|82.8|80|1|58556646|6|18|3|0
3864|1916|col|CUSE|2020|12|13.7|6.2|1.6|0.9|0.1|0|2022|81.5|80|1|35454433|7|8|2|2
3865|1917|col|CUSE|2020|3|12.2|3.6|1.3|0.9|0.6|0|2026|78.2|75|1|56311216|8|20|3|2
3866|1918|col|CUSE|2020|12|12|2.3|0.7|0.6|0.7|0|2024|74.7|80|1|37221208|2|21|2|2
3867|1919|col|CUSE|2020|3|5|4|1|0.7|0.3|0|2024|66.5|75|0|00000100|4|16|3|2
3868|1920|col|CUSE|LEG|12|22.2|8.7|2.4|1.2|1.7|0|1996|92|80|0|24498899|11|0|5|2
3869|1921|col|CUSE|LEG|2|21.5|4.5|2.2|2|0.6|0|1994|89.3|77|0|44491698|14|0|6|1
3870|1922|col|CUSE|LEG|24|17.6|7.1|3.3|2.1|0.2|0|1998|89|82|1|47989898|7|8|5|2
3871|1923|col|CUSE|LEG|12|16.4|8.8|1.6|1.7|1.4|0|2001|89|81|0|13387884|11|0|5|0
3872|1875|col|CUSE|LEG|12|19.5|5.9|1.6|1.9|0.6|0|2001|88.2|80|1|57698796|8|7|5|2
3873|1924|col|DAV|2000|3|28.6|4.4|5.6|2.5|0.2|0|2009|94.4|74|1|99998699|3|16|6|2
3874|1925|col|DAV|2000|3|13.5|3.8|7.3|1.5|0.1|0|2007|88|75|1|87976386|6|13|4|2
3875|1926|col|DAV|2000|3|14.8|3|5.5|1.8|0.1|0|2003|86.8|75|1|87985485|6|9|5|2
3876|1927|col|DAV|2000|6|17.8|4.8|2.3|0.9|0.1|0|2004|84.8|78|1|55685266|6|7|3|2
3877|1928|col|DAV|2000|24|12.5|8.7|0.7|0.9|1.5|0|2009|84.1|80|0|21007830|12|0|4|2
3878|1929|col|DAV|2000|12|13.6|6.6|1.7|1.7|0.3|0|2002|83.9|80|0|12363772|8|0|4|2
3879|1930|col|DAV|2000|24|11.7|8.4|0.6|0.6|1.4|0|2002|82.3|82|0|10007810|11|0|3|2
3880|1931|col|DAV|2000|24|11|8.2|0.8|1|1|0|2007|81.7|82|0|11106821|9|5|3|2
3881|1932|col|DAV|2000|12|16|6.4|0.9|0.3|0.2|0|2006|81.7|80|1|35246412|9|7|1|2
3882|1933|col|DAV|2000|12|13.2|6.4|1.2|1.1|0.2|0|2007|81.2|80|0|01142541|11|8|3|2
3883|1934|col|DAV|2000|24|11.2|8.5|1.5|0.7|0.2|0|2005|80.9|82|0|00115710|8|9|2|2
3884|1935|col|DAV|2000|24|9.4|7.7|1.8|0.6|0.2|0|2003|78.5|82|0|00103610|9|0|2|2
3885|1936|col|DAV|2000|6|10.7|4.8|1.9|0.4|0.3|0|2010|76.9|78|1|35422214|7|16|2|2
3886|1937|col|DAV|2000|12|6.7|5.9|1.6|0.9|0.7|0|2010|75.2|79|0|00111520|15|3|3|2
3887|1938|col|DAV|2000|3|10.7|2.2|1.7|0.7|0.1|0|2004|73.5|75|1|45311002|4|13|2|2
3888|1939|col|DAV|2000|3|4.5|4|1.9|1.6|0.3|0|2009|71.2|78|0|11220551|7|11|5|2
3889|1940|col|DAV|2020|12|18.8|6.1|3.8|0.7|0.8|0|2025|88.8|80|0|24498569|10|2|2|2
3890|1941|col|DAV|2020|3|16.3|4.3|4.5|1.7|0|0|2023|87.2|75|1|99997498|6|17|5|2
3891|1942|col|DAV|2020|3|12.8|5.1|5.3|1.4|0.3|0|2024|86.3|75|0|43672474|8|6|4|2
3892|1943|col|DAV|2020|24|14.4|7.1|2.5|0.3|1.1|0|2022|85|82|1|25548725|11|8|2|2
3893|1944|col|DAV|2020|3|17.1|4.6|2.4|0.8|0.2|0|2021|84.3|77|1|88775146|7|17|3|2
3894|1945|col|DAV|2020|3|15.8|6|1.9|0.7|0.3|0|2022|83.7|79|1|78665445|9|18|3|2
3895|1946|col|DAV|2020|12|13.5|5.9|2.4|1.3|0.1|0|2025|83.1|80|1|68876578|4|23|3|2
3896|1947|col|DAV|2020|3|14.7|4.2|2.8|0.9|0|0|2025|82.3|75|0|32350143|9|10|3|2
3897|1948|col|DAV|2020|24|15.2|6.7|1.3|0.4|0.2|0|2023|82.1|81|0|21127512|11|7|1|2
3898|1949|col|DAV|2020|3|11.1|4.3|1.9|0.9|0.5|0|2026|78.5|75|0|11220220|16|3|3|2
3899|1950|col|DAV|2020|3|11.8|3.6|1.9|1|0.3|0|2022|78.3|77|1|66533125|7|19|3|2
3900|1951|col|DAV|2020|12|13.3|4.9|0.8|0.3|0.1|0|2024|77|80|1|35223203|8|15|1|2
3901|1952|col|DAV|2020|3|12.4|3.4|1.1|0.6|0|0|2026|75.3|75|1|55311004|5|21|2|2
3902|1953|col|DAV|2020|3|9.4|3.8|1.1|0.7|0.2|0|2023|72.8|75|0|00000000|7|10|2|2
3903|1954|col|DAV|2020|3|5.7|2.4|0.8|0.4|0.2|0|2026|62.8|75|1|24100003|5|22|2|2
3904|1955|col|DUKE|2000|24|18.8|10.7|1.1|1.7|3.8|0|2006|93|81|0|74259985|14|0|8|2
3905|1956|col|DUKE|2000|1|21.3|3.2|5.3|2.2|0.1|0|2002|90.8|74|1|98986499|9|6|6|2
3906|1957|col|DUKE|2000|3|26.8|2|2.6|1.4|0.1|0|2006|89.9|75|1|99896278|3|17|4|2
3907|1958|col|DUKE|2000|24|13|7.9|3.5|1.2|2.5|0|2007|89.2|82|0|33558974|15|2|6|1
3908|1959|col|DUKE|2000|3|18.2|3.6|4.9|1.6|0.3|0|2010|88.6|77|1|99998499|6|18|5|2
3909|1960|col|DUKE|2000|14|17.3|6.5|2.1|2.3|0.7|0|2002|88.4|81|1|67798896|8|8|7|3
3910|1961|col|DUKE|2000|14|16.5|7.7|2.4|1.5|1|0|2009|88.3|80|1|68898796|7|12|5|4
3911|1962|col|DUKE|2000|24|18.2|7.8|1.1|0.9|0.6|0|2002|86.6|81|0|52149754|13|0|2|1
3912|1963|col|DUKE|2000|3|15.3|3.2|4|2|0.4|0|2005|86.3|75|1|99986588|4|15|6|2
3913|1964|col|DUKE|2000|12|15.1|6.7|1.8|1.3|1.1|0|2004|86|81|1|46577764|8|9|5|2
3914|1965|col|DUKE|2000|6|16.5|4.9|2.5|1.2|0.8|0|2009|85.9|77|1|67785575|11|8|4|2
3915|1966|col|DUKE|2000|3|10|3.9|6.1|2.2|0.2|0|2004|85.5|73|0|42651572|16|0|6|3
3916|1967|col|DUKE|2000|1|14.5|5.8|2.9|1.6|0.3|0|2008|85.4|76|1|86834685|11|9|5|0
3917|1968|col|DUKE|2000|1|17.4|2.8|3|1.2|0.2|0|2010|84.7|74|1|87744166|6|9|4|1
3918|1969|col|DUKE|2000|6|17.7|5.1|0.9|1.2|0.5|0|2003|84.4|78|1|45363463|8|7|4|1
3919|1970|col|DUKE|2000|3|11.8|2.2|3.8|1.2|0.1|0|2007|80.2|73|1|87844137|5|17|3|2
3920|1971|col|DUKE|2010|28|22.6|8.9|2.1|2.1|1.8|0|2019|92.9|78|0|94499999|16|5|7|0
3921|1972|col|DUKE|2010|14|22.6|7.6|4.3|0.9|0.4|0|2019|91.6|78|0|34697689|9|11|3|2
3922|1973|col|DUKE|2010|24|21|11.1|1.5|0.8|0.9|0|2018|90.7|82|0|73259957|10|4|3|0
3923|1968|col|DUKE|2010|1|20.6|4.5|5.1|1.2|0.1|0|2011|89.9|74|1|98976289|6|9|3|1
3924|1974|col|DUKE|2010|1|16.2|4.2|6.4|1.8|0.3|0|2020|89.5|73|1|98956598|8|9|5|2
3925|1975|col|DUKE|2010|24|17.1|10|1.9|1|1.4|0|2013|89.3|84|0|53369956|20|0|4|3
3926|1976|col|DUKE|2010|7|21.6|4.6|3.5|1.3|0.1|0|2016|89.1|75|1|99997389|6|13|4|1
3927|1977|col|DUKE|2010|12|19.1|8.7|1.2|1.1|1.2|0|2014|89|79|1|46478875|11|6|4|0
3928|1978|col|DUKE|2010|16|17.8|8.8|1|0.7|1.6|0|2020|88.1|82|0|52139934|17|2|3|1
3929|1979|col|DUKE|2010|14|17.3|6.8|2|1.1|1.4|0|2016|87.9|80|1|69788777|6|13|5|2
3930|1980|col|DUKE|2010|7|19.5|5.1|2.5|0.8|0.4|0|2017|86.9|77|1|89786258|3|13|3|2
3931|1981|col|DUKE|2010|1|11.7|3.8|5.3|1.4|0.1|0|2013|84.2|73|1|86926366|5|12|4|0
3932|1982|col|DUKE|2010|8|10.9|8.4|1.5|0.7|1.9|0|2017|84.1|81|0|11105821|18|0|4|1
3933|1983|col|DUKE|2010|28|12.9|5.3|1.7|0.7|1.6|0|2013|83|83|1|25457617|5|13|3|0
3934|1984|col|DUKE|2010|7|17.5|2.5|1.5|0.9|0.2|0|2013|81.8|73|1|78542025|3|17|3|0
3935|1985|col|DUKE|2010|3|11.6|3.4|1.9|0.8|0.1|0|2013|76.8|76|1|55422013|6|13|3|2
3936|1986|col|DUKE|2020|8|22.5|10.2|4.1|1.4|0.6|0|2026|93|82|1|68999999|12|8|4|2
3937|1987|col|DUKE|2020|12|19.2|7.5|4.2|1.4|1.4|0|2025|91.5|81|1|68999899|5|8|5|2
3938|1988|col|DUKE|2020|24|16.4|8.3|2.8|1.1|1.5|0|2024|89.2|83|1|37779877|8|8|4|3
3939|1989|col|DUKE|2020|28|17.2|7.8|3.2|1.1|0.9|0|2022|88.9|82|1|47899888|6|8|3|2
3940|1990|col|DUKE|2020|8|18.3|6.2|1.4|0.8|0.7|0|2021|86|81|1|58548546|9|14|2|0
3941|1991|col|DUKE|2020|6|13.4|5.3|4.4|1.4|0.2|0|2022|85.6|77|1|66875485|8|11|4|0
3942|1992|col|DUKE|2020|16|11.2|7.4|0.9|0.5|2.8|0|2022|84.2|85|0|10018801|18|0|4|0
3943|1993|col|DUKE|2020|6|14.4|4|2.7|1|0.2|0|2025|82.4|78|1|68765155|4|18|3|3
3944|1994|col|DUKE|2020|7|14.3|5|1.9|1.1|0.1|0|2024|81.9|75|1|77643246|4|18|3|0
3945|1995|col|DUKE|2020|3|13|3.9|2.4|1.1|0.6|0|2021|81.6|74|1|77633336|7|16|4|2
3946|1996|col|DUKE|2020|3|14|2.5|3.3|1.1|0.1|0|2024|81.6|73|1|76753134|6|11|3|2
3947|1997|col|DUKE|2020|2|15|3.2|1.3|0.7|0.7|0|2026|80.5|78|1|68443218|6|21|3|2
3948|1998|col|DUKE|2020|12|11.6|6|1.1|0.8|0.7|0|2024|79.6|80|0|00022510|15|5|2|2
3949|1999|col|DUKE|2020|1|10.5|3|3.7|0.7|0.1|0|2024|78.3|76|1|75716013|4|19|2|2
3950|1913|col|DUKE|2020|8|4.9|5.2|1.6|1.8|0.6|0|2026|74.2|81|0|11201751|10|7|5|2
3951|2000|col|DUKE|2020|3|8.3|3.5|2.8|0.3|0.1|0|2026|73.3|75|1|45513002|5|14|2|2
3952|2001|col|DUKE|LEG|14|19.9|7.3|1.8|2.1|2.3|0|2001|91.6|80|1|68798997|8|7|8|3
3953|1956|col|DUKE|LEG|1|21.6|3.3|6.1|2|0.1|0|2001|91.4|74|1|98986499|9|6|5|2
3954|2002|col|DUKE|LEG|14|17.4|6.9|5.2|1.9|1.2|0|1994|91.4|80|1|89999899|6|12|7|2
3955|2003|col|DUKE|LEG|24|21.5|7.9|2|2.1|0.9|0|1992|91.2|83|1|69889998|8|10|6|3
3956|2004|col|DUKE|LEG|24|17.7|9.8|1.1|1.3|2.2|0|1999|90.1|81|0|63249974|9|0|6|2
3957|2005|col|DUKE|LEG|1|17|2.6|8.2|1.5|0|0|1993|90.1|72|1|98967288|4|13|4|0
3958|2006|col|DUKE|LEG|24|19|9.3|1.5|0.8|1.8|0|1995|89.9|83|1|36459946|9|7|4|2
3959|2007|col|DUKE|LEG|24|16.9|6.1|3.2|1|1.1|0|2000|87.9|82|0|54479668|8|0|3|2
3960|2008|col|DUKE|LEG|1|14.9|3.5|5|1.5|0|0|1999|86|74|1|96945376|7|9|4|1
3961|2009|col|DUKE|LEG|4|15.2|5.6|1.4|1.2|0.7|0|1998|83.8|80|1|45465554|3|9|4|0
3962|2010|col|DUKE|LEG|3|17.3|3.4|1.9|1.4|0.1|0|1999|83.8|75|1|76562264|4|8|4|0
3963|2011|col|FLA|2000|7|17.2|5.3|6.4|1.9|0.2|0|2009|90.5|78|1|99998699|6|14|5|2
3964|2012|col|FLA|2000|24|14.2|7.1|2.1|1.1|2.4|0|2006|87.8|83|0|43348853|21|0|6|2
3965|2013|col|FLA|2000|24|13.2|9.5|2.2|0.7|1.8|0|2007|87.2|80|0|22228943|10|0|5|2
3966|2014|col|FLA|2000|28|16|7.9|1.6|0.9|1.3|0|2002|86.9|80|0|52268853|11|0|3|3
3967|2015|col|FLA|2000|24|13.6|9|2.2|1.1|0.8|0|2005|86.2|81|0|32338863|19|0|3|2
3968|2016|col|FLA|2000|1|17.9|2.9|3.6|1.1|0.1|0|2004|85.5|74|1|86754157|6|7|3|0
3969|2017|col|FLA|2000|6|15.8|4.7|2.8|1.5|0.3|0|2004|85.3|78|1|66785585|7|8|4|1
3970|2018|col|FLA|2000|24|14.5|8.1|0.9|0.4|1.4|0|2008|84.5|82|0|31018812|11|0|2|2
3971|2019|col|FLA|2000|24|15.6|6.9|1.5|0.7|0.7|0|2002|84.5|82|1|25438624|5|9|2|3
3972|2020|col|FLA|2000|6|13.2|4.7|2.9|1.9|0.4|0|2007|84.3|81|1|66786786|7|11|6|2
3973|2021|col|FLA|2000|3|13.3|2.9|4.7|1.3|0.1|0|2006|83.8|72|1|98965257|5|21|4|1
3974|2022|col|FLA|2000|12|12.4|6.9|2.6|1.1|0.1|0|2010|82.9|81|1|35665653|10|12|3|2
3975|2023|col|FLA|2000|12|9.1|6.4|2.5|1.1|0.4|0|2008|79.8|79|0|02342551|8|17|3|2
3976|2024|col|FLA|2000|12|12.5|6.2|0.7|0.5|0.8|0|2009|79.6|80|0|00022500|16|0|2|2
3977|2025|col|FLA|2000|3|10.4|2.1|2.9|1.4|0|0|2008|77.2|72|1|65732136|5|16|4|2
3978|2026|col|FLA|2000|3|10.9|1.9|1.9|0.7|0|0|2006|73.5|75|1|67513006|1|23|2|2
3979|2027|col|FLA|2010|12|14.7|8.3|2.1|0.9|0.8|0|2016|86|79|1|57668856|9|16|3|2
3980|2028|col|FLA|2010|1|11.1|4.3|6.1|1.9|0.1|0|2018|85.9|71|1|86926577|8|11|5|0
3981|2029|col|FLA|2010|7|14.8|6.7|2.2|1.4|0.8|0|2012|85.9|76|1|67764676|3|15|5|2
3982|2022|col|FLA|2010|12|11.3|7.8|3.8|0.9|0.4|0|2011|84.6|81|1|35767753|10|12|2|2
3983|2030|col|FLA|2010|4|14|7.1|1.6|1.2|0.3|0|2020|83.5|76|1|45543654|13|8|4|2
3984|2031|col|FLA|2010|3|11.2|3|5.6|1.1|0.1|0|2020|83|76|0|43562142|4|11|3|2
3985|2032|col|FLA|2010|3|14.6|2.9|3.4|1.1|0|0|2011|82.4|68|1|87864145|5|18|3|2
3986|2033|col|FLA|2010|24|12.8|7.5|1.6|0.6|0.6|0|2020|82.3|82|0|21117712|9|10|2|2
3987|2034|col|FLA|2010|3|13.1|2.4|3.6|1.6|0|0|2014|81.9|74|1|87864268|6|16|4|2
3988|2035|col|FLA|2010|3|15.9|2.6|2.7|0.8|0|0|2012|81.7|74|1|89765025|5|21|2|2
3989|2036|col|FLA|2010|3|9.7|2.9|4.5|1.7|0.1|0|2017|81.1|73|0|32540352|8|4|5|2
3990|2037|col|FLA|2010|16|10.1|6.3|0.9|0.9|1.6|0|2013|80.5|81|0|10005711|16|0|4|2
3991|2038|col|FLA|2010|3|14|2.4|1.5|1.3|0.3|0|2017|79.4|74|1|67531237|6|18|4|2
3992|2039|col|FLA|2010|16|8.3|6.3|0.7|1|1.9|0|2019|79.2|81|0|00004711|18|0|4|2
3993|2040|col|FLA|2010|4|11.1|6.1|0.6|0.9|0.8|0|2017|78.8|80|1|25212515|10|12|4|0
3994|2041|col|FLA|2010|2|12.1|4.1|1.4|1.2|0.1|0|2015|78.2|75|1|56421237|5|21|3|1
3995|2042|col|FLA|2020|16|16|7.7|2.7|0.9|3|0|2023|90.2|82|0|43369856|12|1|6|0
3996|2043|col|FLA|2020|24|15.1|7.5|3.6|0.7|1.4|0|2026|88.1|82|0|43468847|14|5|3|2
3997|2044|col|FLA|2020|3|18.3|3.7|4.2|1.2|0.5|0|2025|87.8|76|1|99998389|3|19|4|2
3998|2045|col|FLA|2020|24|17.1|6.1|2.1|1.1|1|0|2026|86.9|82|0|64369666|8|14|3|2
3999|2046|col|FLA|2020|1|16|5.6|3.5|1.4|0.1|0|2021|86.4|76|1|98856487|4|12|4|0
4000|2047|col|FLA|2020|2|15.5|3.9|4.9|0.9|0.1|0|2024|85.8|76|1|76885057|8|7|3|1
4001|2048|col|FLA|2020|24|13.9|7.4|1.9|1.1|1.1|0|2024|85.4|82|0|32338753|15|2|4|2
4002|2049|col|FLA|2020|16|10.9|11.2|0.7|0.8|1|0|2026|83.6|83|0|10008910|20|0|3|2
4003|2050|col|FLA|2020|2|14.4|4.5|2.2|1.5|0.2|0|2025|83|74|1|78753467|8|17|4|2
4004|2051|col|FLA|2020|7|13.3|4.6|1.9|1.7|0.3|0|2025|82.3|75|1|67642568|6|19|5|2
4005|2052|col|FLA|2020|3|11.3|3.1|3.3|1.5|0.1|0|2021|80.4|73|1|65743255|5|13|4|2
4006|2053|col|FLA|2020|3|9.2|3.5|1.5|1.1|0.2|0|2024|74.2|75|0|11110110|5|12|3|2
4007|2054|col|FLA|2020|12|8.6|4.1|1.1|0.9|0.5|0|2022|73.7|79|0|00010310|10|12|2|2
4008|2055|col|FLA|2020|3|8.5|2.8|1.6|1.3|0.2|0|2022|73.2|75|0|22210221|3|23|4|2
4009|2056|col|FLA|2020|16|5.3|6.9|0.8|0.6|0.9|0|2024|72.6|83|0|00004701|14|2|2|2
4010|2057|col|FLA|LEG|3|18|3.6|3.5|1.7|0.1|0|1995|86.9|75|1|87894488|6|7|5|2
4011|2058|col|FLA|LEG|3|14.8|4.9|3.2|1.5|0.1|0|1994|84.9|75|1|87875487|5|15|4|2
4012|2059|col|GONZ|2000|12|28.1|5.5|1.8|1.1|0.3|0|2006|91.3|80|1|68698477|3|9|3|2
4013|2060|col|GONZ|2000|3|18|3.6|6|1.6|0.1|0|2003|89.3|75|1|97996399|7|7|4|2
4014|2061|col|GONZ|2000|24|19.3|9.4|1.4|0.9|0.8|0|2006|88.9|82|0|63259956|17|0|3|2
4015|2062|col|GONZ|2000|1|21|2.9|4.7|0.8|0.1|0|2002|88.4|72|1|97865049|6|6|3|1
4016|2063|col|GONZ|2000|24|15.9|9.5|1.5|0.4|1.9|0|2005|87.9|82|0|42139923|12|0|3|1
4017|2064|col|GONZ|2000|3|15.6|4.7|4|1.4|0.2|0|2010|86.3|77|1|88986487|7|14|4|2
4018|2065|col|GONZ|2000|3|12.1|3.7|6|1.4|0.3|0|2008|85.7|74|0|43661363|10|9|4|0
4019|2066|col|GONZ|2000|3|18|3.1|2.6|1.5|0|0|2007|85|75|1|99884278|5|16|4|2
4020|2067|col|GONZ|2000|24|15.5|7.7|0.4|0.4|1.7|0|2007|84.9|83|0|42029812|13|6|3|2
4021|2068|col|GONZ|2000|24|13.9|7.9|1.5|1|0.8|0|2004|84.6|82|0|32228842|11|0|3|2
4022|2069|col|GONZ|2000|3|13.6|4|2.9|1.1|0.4|0|2010|82.6|77|0|34461253|8|15|4|2
4023|2070|col|GONZ|2000|3|9.6|4.6|1.1|0.9|0.5|0|2009|75.6|80|1|35312314|7|16|3|2
4024|2071|col|GONZ|2000|3|8.7|4.4|0.8|0.9|0.2|0|2008|72.5|75|1|24200103|8|15|3|2
4025|2072|col|GONZ|2000|12|7.6|4.2|1.2|0.4|0.4|0|2005|70.8|80|0|00010200|15|3|1|2
4026|2073|col|GONZ|2010|28|16.9|8.6|1.9|1.2|3.2|0|2019|90.9|80|0|63388985|14|1|7|1
4027|2074|col|GONZ|2010|24|17.6|11.8|1.8|0.6|0.9|0|2016|89.3|82|0|52259946|13|1|2|3
4028|2075|col|GONZ|2010|1|16.8|6|4.7|1.7|0.1|0|2017|88.8|74|1|97965599|11|8|5|1
4029|2076|col|GONZ|2010|28|19.7|6.5|1.5|0.9|0.7|0|2019|87.4|80|0|73288656|8|2|3|2
4030|2077|col|GONZ|2010|24|17.8|7.3|1.7|0.7|1.1|0|2013|87.2|84|0|53269835|14|2|3|2
4031|2078|col|GONZ|2010|8|20.4|6.3|1.5|0.4|0.8|0|2016|87.2|82|1|58559627|7|12|2|1
4032|2079|col|GONZ|2010|24|17.5|7.9|1.5|0.6|0.8|0|2020|86.5|83|0|52149835|16|0|2|1
4033|2080|col|GONZ|2010|4|14.6|7.4|1.6|1.2|0.6|0|2013|84.8|80|0|12263763|15|4|4|1
4034|2081|col|GONZ|2010|24|13.4|8.5|1.6|0.7|1.1|0|2018|84.8|81|0|21118822|16|3|3|0
4035|2069|col|GONZ|2010|3|13.9|3.9|4|1.7|0.1|0|2011|84.8|77|1|88986488|5|16|5|2
4036|2082|col|GONZ|2010|3|11|2.7|6.3|1.5|0.1|0|2019|84.3|75|1|86965266|6|15|4|2
4037|2083|col|GONZ|2010|2|14.9|4.3|3.1|1.3|0.1|0|2019|84|77|1|89876378|5|20|4|1
4038|2084|col|GONZ|2010|1|14.4|3.3|3.6|1|0|0|2014|82.7|73|1|98825035|5|18|3|2
4039|2085|col|GONZ|2010|16|13.6|5|1.9|1|0.8|0|2020|82.6|81|1|26527545|9|13|3|1
4040|2086|col|GONZ|2010|16|14.4|7.2|1.1|0.4|0.7|0|2014|82.6|81|0|21018712|15|2|2|2
4041|2087|col|GONZ|2010|14|13.9|4|2.1|0.9|0.4|0|2020|81.2|78|1|58654246|6|18|3|3
4042|2088|col|GONZ|2020|8|21.2|7.5|3.2|0.6|1|0|2023|90.4|81|0|74489769|17|1|2|0
4043|2089|col|GONZ|2020|24|14.1|9.9|1.9|0.8|3.7|0|2022|90.4|85|1|26549937|8|12|6|0
4044|2090|col|GONZ|2020|16|19.9|8|2.4|0.7|0.8|0|2026|89.1|81|0|64369859|13|5|2|2
4045|2091|col|GONZ|2020|1|10.5|3|9.8|1.7|0.1|0|2025|88.5|71|1|86926366|2|10|5|2
4046|2092|col|GONZ|2020|3|14.4|5.3|4.5|1.9|0.3|0|2021|87.3|77|1|87986696|7|11|5|1
4047|2093|col|GONZ|2020|4|14.5|7.1|2.6|1.5|0.7|0|2024|86.4|80|0|24484784|16|5|5|2
4048|2087|col|GONZ|2020|14|18.6|5|1.8|0.9|0.4|0|2021|85.5|78|1|79677256|6|17|3|2
4049|2031|col|GONZ|2020|3|11.8|3.4|5.8|1.6|0.1|0|2022|85|76|1|87976377|4|14|4|2
4050|2094|col|GONZ|2020|12|17.8|5.6|1.5|0.4|0.5|0|2026|84.3|80|0|12176424|13|3|1|2
4051|2095|col|GONZ|2020|2|12|6.9|2.7|1.1|0.2|0|2021|82.9|76|1|55743553|11|12|3|2
4052|2096|col|GONZ|2020|14|15.2|6.2|1.3|0.8|0.4|0|2023|82.9|78|1|57445435|4|16|3|2
4053|2097|col|GONZ|2020|3|14|2.3|2.7|1|0.3|0|2024|80.7|75|1|88754135|5|16|3|2
4054|2098|col|GONZ|2020|12|9|5.7|1.2|1.2|0.7|0|2024|77.7|82|1|25323525|9|17|3|2
4055|2099|col|GONZ|2020|3|11.2|2.4|2.3|0.6|0|0|2022|75.2|75|1|55523003|4|18|2|2
4056|2100|col|GONZ|2020|12|6|3.8|1.7|1|0.3|0|2026|70.7|80|0|00120210|7|15|3|2
4057|2101|col|GONZ|2020|3|4.8|3.3|1.1|0.6|0.5|0|2024|65.7|75|1|24200104|5|22|3|2
4058|2102|col|GONZ|LEG|24|19|6.7|1.7|0.5|1.5|0|2001|87.9|82|0|63259736|10|0|3|2
4059|2103|col|GONZ|LEG|24|19.9|7.3|1.5|0.6|0.7|0|1998|87.6|82|0|62159736|9|0|2|2
4060|2104|col|GONZ|LEG|16|21|6.2|1.6|0.5|0.3|0|1994|87|83|0|52169527|9|0|1|2
4061|2105|col|GONZ|LEG|3|16.2|3.1|4.1|0.8|0.2|0|1998|84.7|75|1|76775046|6|8|3|2
4062|2106|col|GONZ|LEG|6|16.9|4.4|2.5|0.9|0.2|0|2000|84.3|77|1|56674156|6|8|3|0
4063|2107|col|GT|2000|3|17|3.6|5.7|1.9|0|0|2002|88.7|75|1|97996498|7|8|5|2
4064|2108|col|GT|2000|24|15.7|8.7|1.2|1|2.1|0|2003|88.1|83|0|42139943|9|0|5|2
4065|2109|col|GT|2000|7|14.4|3.7|5.8|2|0.1|0|2007|87.6|77|1|87996596|12|9|5|1
4066|2110|col|GT|2000|3|15.5|4.8|4.5|1.8|0.1|0|2005|87.3|75|1|87985597|6|11|5|4
4067|2111|col|GT|2000|8|15.1|9.5|0.6|1|1.5|0|2009|86.7|81|0|41118942|18|0|4|1
4068|2112|col|GT|2000|24|12.4|8.4|1|0.9|2.1|0|2010|85.3|81|0|21107821|15|0|4|3
4069|2113|col|GT|2000|7|10.6|3.9|5|2.1|0.2|0|2009|84.4|77|0|33662582|7|12|6|1
4070|2114|col|GT|2000|24|11.8|8|0.7|1.2|1.8|0|2009|84.1|82|0|21107831|14|0|5|2
4071|2115|col|GT|2000|16|13.2|6.8|0.6|1.1|1.5|0|2006|83.4|83|0|21018830|18|0|4|2
4072|2116|col|GT|2000|28|14.4|4.9|2|1.3|0.4|0|2007|83.1|80|1|36676564|11|8|3|3
4073|2117|col|GT|2000|3|15.5|3.5|3|0.7|0.2|0|2009|82.8|75|1|89766036|4|20|2|2
4074|2118|col|GT|2000|6|16|4.5|1.6|1.1|0.2|0|2006|82.7|77|1|78654257|2|17|3|2
4075|2119|col|GT|2000|24|11|8.2|1.7|1.3|0.3|0|2006|82.2|82|0|11215851|14|1|3|2
4076|2120|col|GT|2000|16|10.1|7.3|1.3|0.7|1.8|0|2005|82.1|85|0|00117801|14|0|4|0
4077|2121|col|GT|2000|3|14.9|2.5|2.4|1.1|0.1|0|2003|81|75|1|65652143|5|9|3|2
4078|2122|col|GT|2000|6|12.1|3.3|2.2|0.9|0.2|0|2003|78.4|78|1|45542023|5|11|3|2
4079|2123|col|GT|2010|16|14.2|9.2|2.1|1.2|3.4|0|2017|90.3|82|0|33349963|11|0|7|2
4080|2113|col|GT|2010|7|17.3|5.9|3.5|2.7|0.2|0|2011|89.3|77|0|54693798|8|11|6|1
4081|2124|col|GT|2010|7|18.2|6.3|2.5|1.8|1|0|2018|89|76|1|88885798|12|10|6|2
4082|2125|col|GT|2010|1|14.4|3.4|4|2.2|0.1|0|2020|85.6|72|1|98935488|5|15|6|1
4083|2126|col|GT|2010|16|10.9|7.8|1.5|1.2|2.4|0|2014|85.5|83|0|11218941|15|0|6|2
4084|2127|col|GT|2010|2|16.7|3.4|3.3|0.9|0.4|0|2016|84.8|77|1|66785156|9|10|3|1
4085|2128|col|GT|2010|3|16|3.9|3.4|1.2|0.1|0|2020|84.8|76|1|88885276|6|12|3|2
4086|2129|col|GT|2010|2|13|6.7|2.3|1.3|0.9|0|2012|84.7|78|1|56654675|10|13|5|1
4087|2130|col|GT|2010|24|10.5|7.7|1.4|0.5|2.5|0|2019|83.9|80|0|10105811|17|0|4|2
4088|2131|col|GT|2010|24|10.4|7.6|2.2|1.2|0.7|0|2017|82.6|81|0|23325751|6|18|3|2
4089|2132|col|GT|2010|8|13|7|0.9|0.6|1.1|0|2020|82.1|80|0|21004710|14|2|2|2
4090|2133|col|GT|2010|3|12.7|3.7|2.2|0.9|0.2|0|2018|79.4|74|0|22230022|7|9|3|2
4091|2134|col|GT|2010|3|9.9|3.4|2.8|0.5|0.1|0|2012|75.8|74|0|21220001|6|13|2|2
4092|2135|col|GT|2010|3|5.3|2.6|4.4|1.2|0.2|0|2017|74.7|74|0|21430130|6|8|4|2
4093|2136|col|GT|2010|12|9.4|4.9|0.9|0.6|0.4|0|2012|74.1|80|0|00010300|16|0|2|2
4094|2137|col|GT|2010|3|7.3|2.1|1.3|0.8|0.1|0|2013|67.7|75|0|00000000|3|16|3|2
4095|2132|col|GT|2020|8|17.4|8|2.3|1.5|1.6|0|2021|89.7|80|0|74468897|15|3|5|2
4096|2128|col|GT|2020|3|17.9|4.9|3.1|1.4|0.4|0|2022|87.2|76|1|99896588|8|14|4|2
4097|2125|col|GT|2020|1|15.2|3.5|4.1|2.8|0|0|2021|87.1|72|1|98945488|6|13|6|2
4098|1912|col|GT|2020|3|12.3|4.2|6.5|1.1|0.4|0|2025|86.5|75|1|87967255|5|15|4|2
4099|2138|col|GT|2020|3|14.8|6.5|2.9|1.5|0.2|0|2022|85.8|79|1|76886685|9|10|4|2
4100|2139|col|GT|2020|24|13.4|8.9|1.6|1|1.1|0|2025|85.6|82|0|22228942|14|2|3|2
4101|2140|col|GT|2020|24|9.7|8.1|2.2|1.4|1.6|0|2023|84.5|82|0|12326861|16|0|5|2
4102|2141|col|GT|2020|3|9.6|4.7|5.1|1.5|0.3|0|2026|83.5|75|0|33651572|8|9|4|2
4103|2142|col|GT|2020|1|13.9|5.5|1.8|0.8|0.3|0|2024|81.6|76|0|33210332|6|17|3|2
4104|2143|col|GT|2020|12|15.1|3.8|1.2|0.9|0.7|0|2026|81.4|80|1|47454326|6|14|3|2
4105|2144|col|GT|2020|3|14.5|3.2|1.6|1.2|0.2|0|2025|80.4|75|1|77542236|5|16|4|2
4106|2145|col|GT|2020|3|8|5.6|3.7|0.9|0.7|0|2023|80.3|75|0|22431431|7|7|4|2
4107|2146|col|GT|2020|3|10.4|4.3|2.4|0.6|0.2|0|2026|77.2|75|0|11220111|8|7|2|2
4108|2147|col|GT|2020|3|8.6|2.3|3.3|0.7|0.1|0|2023|74.5|74|0|21320000|4|14|2|2
4109|2148|col|GT|2020|3|9.5|2.9|1.3|0.8|0.3|0|2023|72.8|75|0|11100000|4|21|3|2
4110|2149|col|GT|2020|16|6.5|5.1|1.5|0.4|0.7|0|2022|72.2|82|0|00002400|12|0|2|2
4111|2150|col|GT|LEG|6|21.6|9.4|2.6|1.4|0.2|0|1998|90.9|79|0|33595899|10|0|4|2
4112|2151|col|GT|LEG|1|20.2|3.2|5|2|0.2|0|1995|90|71|1|98975499|6|6|5|3
4113|2152|col|GT|LEG|24|19.5|7.5|1.4|1|0.9|0|1993|88.3|82|0|63259756|11|0|3|2
4114|2153|col|GT|LEG|3|18.9|3.1|4.5|1.8|0.1|0|1996|88.3|74|1|97995399|11|7|5|2
4115|2154|col|GT|LEG|6|18.4|5|2.6|2.1|0.2|0|1998|87.9|77|0|33492698|13|0|6|1
4116|2155|col|GTWN|2000|24|22.8|9.5|1.9|1.5|3.2|0|2003|93.8|80|0|84379998|15|0|7|2
4117|2156|col|GTWN|2000|24|16.1|9.6|3.8|1.2|1.5|0|2010|90.6|83|0|54589988|16|2|4|3
4118|2157|col|GTWN|2000|24|15.9|7.9|1.9|2|1.3|0|2004|88.6|82|0|53359984|10|0|6|2
4119|2158|col|GTWN|2000|3|14.4|2.8|5.8|2.7|0.2|0|2002|88.1|75|1|87985586|6|9|6|2
4120|2159|col|GTWN|2000|28|14.3|6.4|3.2|0.8|1.2|0|2007|86.3|80|1|36778655|8|8|3|2
4121|2160|col|GTWN|2000|16|13.4|6.4|1.9|0.5|2.2|0|2008|85.3|86|0|22238712|10|0|5|4
4122|2161|col|GTWN|2000|2|15.2|3|4.1|1.5|0.3|0|2010|85.3|73|1|77873365|7|11|4|0
4123|2162|col|GTWN|2000|6|17|3.4|1.6|1.8|0.3|0|2004|84.2|78|1|56573575|6|8|5|2
4124|2163|col|GTWN|2000|3|16.5|3.5|2.4|0.9|0.2|0|2010|83.1|76|1|77674044|8|11|3|2
4125|2164|col|GTWN|2000|24|12.2|5.7|0.6|0.3|2.3|0|2002|81.8|82|0|10005701|10|0|4|2
4126|2165|col|GTWN|2000|12|13.6|4.1|1.3|1.1|0.7|0|2009|80.8|80|1|46444435|8|15|3|0
4127|2166|col|GTWN|2000|3|9.7|4.1|3.2|1.2|0.4|0|2008|79.6|75|1|76734346|5|19|4|2
4128|2167|col|GTWN|2000|3|11.4|2.7|3.1|0.8|0.1|0|2007|78.1|75|1|76634014|5|17|3|2
4129|2168|col|GTWN|2000|3|10.8|2.8|2.5|1.1|0.2|0|2005|77.4|75|1|66633125|4|17|3|2
4130|2169|col|GTWN|2000|6|8.1|3.7|2.1|2|0.2|0|2004|76.8|78|1|45631567|4|16|5|2
4131|2170|col|GTWN|2010|16|17.9|10|2|0.6|1.1|0|2018|89|82|0|53359947|13|3|2|2
4132|2171|col|GTWN|2010|12|16.2|7.5|2.7|1.8|0.9|0|2013|88.6|80|1|58898897|6|9|5|2
4133|2172|col|GTWN|2010|16|15.5|9.8|1.2|0.5|1.5|0|2020|87.1|83|0|31129923|11|1|3|1
4134|2173|col|GTWN|2010|3|16.2|3.6|4.5|1.5|0.3|0|2016|86.8|75|1|99987487|7|17|4|2
4135|2174|col|GTWN|2010|8|15.9|8.1|1.6|0.7|0.7|0|2018|85.7|79|1|36428744|10|11|2|1
4136|2175|col|GTWN|2010|3|16.3|3.8|3.5|1.1|0.4|0|2017|85.4|77|0|44482266|11|9|4|2
4137|2176|col|GTWN|2010|3|17.3|2.3|4.1|0.9|0.1|0|2014|85|74|0|54581047|6|12|3|2
4138|2177|col|GTWN|2010|3|18|5|1.3|0.8|0.7|0|2017|84.8|77|1|78563437|8|15|3|2
4139|2161|col|GTWN|2010|2|12.9|2.9|5.3|1.4|0.1|0|2011|84.5|73|1|76863255|6|14|4|0
4140|2178|col|GTWN|2010|16|11.6|6|3.5|0.6|1.4|0|2012|84.4|82|0|12337623|10|0|3|0
4141|2179|col|GTWN|2010|3|14|4.1|1.8|1.6|0.3|0|2012|82.1|74|0|33340452|9|14|5|2
4142|2180|col|GTWN|2010|3|8.2|4.5|3.7|1.3|0.3|0|2020|79.3|75|0|32431351|8|14|4|2
4143|2181|col|GTWN|2010|8|10.2|6.3|1.1|0.7|0.9|0|2020|78.7|81|1|25304616|6|12|2|1
4144|2182|col|GTWN|2010|12|7.1|5.4|2.8|0.7|0.8|0|2013|77.3|81|0|01342510|16|1|2|2
4145|2183|col|GTWN|2010|3|9.1|3.6|2.4|1|0.4|0|2015|76.5|77|1|55523224|9|13|3|2
4146|2184|col|GTWN|2010|24|5.1|5.8|1.3|1|1.6|0|2015|75.4|81|0|00102711|15|0|4|2
4147|2185|col|GTWN|2020|2|17.2|5.8|3.6|2.3|0.5|0|2025|89.2|79|1|88997898|10|9|7|2
4148|2186|col|GTWN|2020|24|14.5|8.5|2.4|1.5|2|0|2025|89|82|0|44458984|13|4|6|2
4149|2187|col|GTWN|2020|3|18.5|2.6|4.2|1.2|0.4|0|2024|87.1|75|0|64592278|7|15|4|2
4150|2188|col|GTWN|2020|3|16|3|5.3|1.1|0|0|2023|86.2|75|0|53582167|6|6|3|2
4151|1584|col|GTWN|2020|3|14.9|5.1|2.5|2.1|0.6|0|2026|86|75|0|44460784|10|10|6|2
4152|2189|col|GTWN|2020|3|13.7|8.2|1.8|1.6|0.6|0|2022|85.6|75|0|23340772|11|5|5|2
4153|2190|col|GTWN|2020|3|12.9|3.6|4.3|1.3|0.3|0|2025|83.8|75|1|87865366|4|14|4|2
4154|2191|col|GTWN|2020|3|13.7|3.9|3.2|1.4|0.5|0|2023|83.8|75|0|44461463|8|10|4|2
4155|2192|col|GTWN|2020|3|15.4|3.6|3.6|0.7|0|0|2021|83.2|75|1|88866035|4|19|2|2
4156|2193|col|GTWN|2020|3|13.5|4.4|2.9|1.5|0.2|0|2022|83.2|77|1|88865478|5|19|4|2
4157|2194|col|GTWN|2020|3|11.9|3.6|4.1|1.5|0.1|0|2022|82.7|72|0|43550352|6|9|4|2
4158|2195|col|GTWN|2020|16|12.7|8.2|0.2|0.4|1.6|0|2021|82.5|83|0|10008800|19|0|3|2
4159|2196|col|GTWN|2020|3|12.8|5.8|0.8|0.6|0.7|0|2024|79.7|75|1|35210405|9|13|3|2
4160|2197|col|GTWN|2020|3|12.3|3.9|1.6|1.1|0|0|2023|78|75|1|55421124|5|14|3|2
4161|2198|col|GTWN|2020|12|8.8|5.1|1.5|0.5|0.2|0|2026|74|80|1|24312203|6|16|1|2
4162|2199|col|GTWN|2020|16|7.1|5.4|1|0.4|0.4|0|2025|71.2|83|0|00002400|7|13|1|2
4163|2200|col|GTWN|LEG|3|25|3.8|4.7|3.4|0.4|0|1996|93.4|72|1|98995699|10|5|7|2
4164|2201|col|GTWN|LEG|4|17.7|10.2|0.8|1.5|3.3|0|1983|91.5|80|0|13275983|15|0|7|2
4165|2202|col|GTWN|LEG|3|22.7|4.1|2.2|2.3|0.4|0|1997|89.9|75|1|87793698|7|6|6|2
4166|2203|col|GTWN|LEG|24|16.8|8.8|1|0.8|1.5|0|1993|87.5|81|0|52139943|10|0|3|2
4167|2204|col|ILL|2000|3|15.1|3.6|7.1|1.5|0.1|0|2010|88.6|75|1|98987387|7|13|4|2
4168|2205|col|ILL|2000|3|16.2|4.6|4.4|2|0.3|0|2002|88.1|75|1|87995697|10|8|6|1
4169|2206|col|ILL|2000|28|20|7.6|2|0.7|0.4|0|2003|88|81|0|63398758|8|0|2|2
4170|2207|col|ILL|2000|3|14|3.4|6.2|1|0.3|0|2004|86.4|75|1|86876155|8|10|3|3
4171|2208|col|ILL|2000|1|14.2|3.1|5.8|1.6|0|0|2006|86.3|72|0|74742375|5|18|4|0
4172|2209|col|ILL|2000|7|15.9|4|3.8|1.7|0.2|0|2005|86.2|75|1|99986489|5|20|5|2
4173|2210|col|ILL|2000|8|13.6|9.1|1.8|1.4|0.7|0|2006|86|82|0|32337872|18|0|4|1
4174|2211|col|ILL|2000|12|13.7|6.1|2|0.7|0.9|0|2007|83.3|80|0|02254532|11|7|2|2
4175|2212|col|ILL|2000|24|11.3|8.1|2|0.7|0.6|0|2009|82.3|81|0|11216722|10|0|2|2
4176|2213|col|ILL|2000|16|11.9|6|0.8|0.3|1.6|0|2010|80.5|85|0|10018701|17|0|3|2
4177|2214|col|ILL|2000|16|12.6|7.3|0.8|0.5|0.6|0|2008|80.5|83|0|10008700|17|0|2|2
4178|2215|col|ILL|2000|3|5.7|4.8|5.3|1.4|0.3|0|2009|80.1|74|0|33531452|7|17|4|2
4179|2216|col|ILL|2000|4|11.6|5.2|0.7|0.7|0.4|0|2004|77.1|78|0|00010310|11|0|3|1
4180|2217|col|ILL|2000|12|9.4|5.5|1.4|0.6|0.5|0|2008|76.2|80|0|00111400|11|5|2|2
4181|2218|col|ILL|2000|3|10.2|2.5|2.7|0.9|0.1|0|2009|76|75|1|66623014|3|20|3|2
4182|2219|col|ILL|2000|3|9.6|2|2.3|0.6|0.1|0|2007|72.9|75|1|66513004|1|23|2|2
4183|2220|col|ILL|2010|6|18.1|6.6|3.3|1.2|0.4|0|2016|88.3|78|0|34594599|9|9|4|1
4184|2204|col|ILL|2010|3|14.6|3.4|6.1|1|0.2|0|2011|86.6|75|1|98977156|6|14|3|2
4185|2221|col|ILL|2010|3|16.5|6.5|1.8|1.8|0.3|0|2015|86.3|76|1|77763687|9|12|5|2
4186|2222|col|ILL|2010|2|16.6|4.4|2.7|1.2|0.6|0|2013|85.6|76|0|44472376|7|17|4|2
4187|2223|col|ILL|2010|24|13.6|8.2|1.3|0.5|1.9|0|2012|85.5|84|0|21128912|11|1|3|1
4188|2224|col|ILL|2010|7|16.6|4.3|3.3|0.8|0.2|0|2020|84.9|76|0|33472157|12|8|3|2
4189|2225|col|ILL|2010|16|13.3|8.8|0.6|0.5|1.4|0|2020|83.8|84|0|20019901|16|0|3|2
4190|2226|col|ILL|2010|3|15.5|5|1.7|1.5|0.2|0|2016|83.6|75|1|89753468|4|17|4|2
4191|2212|col|ILL|2010|24|12.5|7.1|1.7|0.9|0.8|0|2011|82.9|81|0|21216731|11|0|3|2
4192|2227|col|ILL|2010|3|13.7|2.3|2.6|1.4|0|0|2019|80.4|73|1|88743148|4|18|4|2
4193|2228|col|ILL|2010|3|10.6|3.5|3.4|1.4|0.1|0|2013|80|73|0|32430242|6|11|4|2
4194|2229|col|ILL|2010|12|15.3|5.2|0.8|0.3|0.3|0|2018|80|79|0|01033312|12|4|1|2
4195|2230|col|ILL|2010|3|12.3|3.9|1.6|1.3|0.2|0|2013|79|75|0|23220341|4|22|4|2
4196|2231|col|ILL|2010|24|6.5|5.9|1|0.8|1.8|0|2015|76.6|82|0|00003701|7|5|4|2
4197|2232|col|ILL|2010|12|9.8|4.6|1.1|0.3|0.3|0|2018|73.5|82|0|00021200|7|14|1|2
4198|2233|col|ILL|2010|3|8.5|3.8|0.8|0.7|0|0|2014|70.1|77|0|00000000|8|7|2|2
4199|2224|col|ILL|2020|7|20.1|6.3|5.3|1.1|0.2|0|2021|90.6|76|1|87997499|13|6|3|2
4200|2225|col|ILL|2020|16|20.9|10.6|0.8|0.8|1|0|2022|89.9|84|0|62159945|19|0|3|2
4201|2234|col|ILL|2020|2|23|4|2.3|1|0.9|0|2024|89.1|78|1|89797468|9|15|4|1
4202|2235|col|ILL|2020|2|17.9|5.1|4.2|0.9|0.4|0|2026|87.8|78|1|89998379|7|15|3|2
4203|2236|col|ILL|2020|3|15|5.7|4.7|0.9|0.3|0|2025|86.7|77|0|44583367|7|16|3|2
4204|2237|col|ILL|2020|12|15.9|5|3.9|0.4|0.3|0|2024|85.2|80|0|13486337|9|9|1|2
4205|2238|col|ILL|2020|16|13|7.7|2.3|0.6|1.2|0|2025|84.8|83|1|26638827|9|16|3|2
4206|2239|col|ILL|2020|24|12.1|6.1|2.7|1.5|1.1|0|2024|84.8|82|1|37747767|6|16|5|2
4207|2240|col|ILL|2020|24|13.3|8|2.6|0.4|0.4|0|2026|83.8|82|1|25638724|9|13|1|2
4208|1588|col|ILL|2020|3|12.3|4.8|3.4|1.1|0.3|0|2025|82.6|75|0|33451253|8|14|3|2
4209|2227|col|ILL|2020|3|11.6|2.8|4.1|1.3|0.1|0|2022|81.3|73|0|44541142|4|21|4|2
4210|2241|col|ILL|2020|3|9.6|3.8|2.3|0.3|0.2|0|2022|74.6|78|1|55424004|5|20|2|2
4211|2242|col|ILL|2020|12|6.2|5.3|2|0.4|0.4|0|2024|72.2|80|0|00121300|13|0|1|2
4212|2243|col|ILL|2020|3|5.5|5.3|1.7|0.8|0.3|0|2021|71.4|75|1|35401213|7|21|3|2
4213|2244|col|ILL|2020|12|7.6|3.8|0.9|0.5|0.7|0|2025|70.8|80|1|25211307|3|23|2|2
4214|2245|col|ILL|LEG|3|19.4|3.5|5.6|1.6|0.1|0|1997|89.7|75|1|97996399|6|7|4|2
4215|2246|col|ILL|LEG|24|19.6|6.9|1.5|0.8|1.3|0|1994|88.4|82|0|63259746|10|0|3|2
4216|2247|col|ILL|LEG|3|17.7|3.2|2.8|1.3|0.1|0|1998|84.8|75|1|86783276|5|7|4|2
4217|2248|col|ILL|LEG|12|17.3|4.1|2.4|0.5|0|0|1993|83.3|80|1|56686136|5|12|1|2
4218|2249|col|ISU|2000|3|19.4|5.2|5.5|2.4|0|0|2006|91.1|75|1|98997699|8|8|6|2
4219|2250|col|ISU|2000|8|20.2|9.5|1.3|0.5|0.9|0|2009|89|82|0|63149936|10|4|2|0
4220|2251|col|ISU|2000|1|15.4|3.3|6.1|2.2|0.1|0|2006|88.5|72|1|98956487|6|9|6|1
4221|2252|col|ISU|2000|24|18.7|8.1|0.7|0.8|1.1|0|2002|87.3|82|0|62139834|11|0|3|2
4222|2253|col|ISU|2000|24|13.9|9.1|2.3|1.4|0.7|0|2004|86.9|82|0|33448873|17|0|4|1
4223|2254|col|ISU|2000|16|13.6|8.7|1.1|0.8|2.1|0|2005|86.4|83|0|21129922|11|0|4|2
4224|2255|col|ISU|2000|24|14.9|9.3|1.4|0.9|0.9|0|2010|86.2|79|1|25428854|10|10|3|2
4225|2256|col|ISU|2000|1|16|4.1|4.5|1.1|0.1|0|2007|86.1|74|1|99947167|6|16|3|1
4226|2257|col|ISU|2000|3|11.3|3.6|5|1.3|0.1|0|2003|83.1|75|1|75855264|6|12|4|2
4227|2258|col|ISU|2000|24|13.1|5.5|1.4|1.4|1|0|2006|83|82|1|36427656|7|14|4|2
4228|1874|col|ISU|2000|14|12.3|7.9|1.1|0.8|1.1|0|2007|82.9|79|0|02122721|4|11|4|3
4229|2259|col|ISU|2000|3|17|3|2.4|0.6|0.2|0|2003|82.6|75|1|65563024|6|8|2|2
4230|2260|col|ISU|2000|1|9.8|3.3|5|0.9|0.1|0|2009|80.7|76|0|31412032|5|6|3|2
4231|2261|col|ISU|2000|16|12.4|7.3|1|0.6|0.5|0|2008|80.6|83|0|10017710|10|4|2|2
4232|2262|col|ISU|2000|6|7.3|4.3|1.4|1|0.5|0|2002|73.2|78|0|00110320|12|0|4|2
4233|2263|col|ISU|2000|3|6.6|3.7|2.7|0.7|0.1|0|2009|72.2|73|1|55512003|6|23|2|2
4234|2264|col|ISU|2010|3|15.2|5.9|6.5|2.5|0.7|0|2020|91.1|77|1|99998899|4|16|7|2
4235|2265|col|ISU|2010|3|17.1|6.8|5.9|1.2|0.3|0|2014|90.1|76|1|87997599|10|8|4|2
4236|2266|col|ISU|2010|8|13.4|9.3|5|1.2|0.9|0|2012|89.4|80|0|43657886|13|1|4|1
4237|2267|col|ISU|2010|3|16.4|4.8|6.2|1.5|0.3|0|2017|89.4|74|1|98996498|5|10|4|2
4238|2268|col|ISU|2010|12|20.5|6.2|3.3|0.9|0.6|0|2016|89.3|78|1|68898589|6|9|2|2
4239|2260|col|ISU|2010|1|17.3|3.7|6.1|1.7|0.2|0|2011|89.3|76|0|74773499|4|11|5|2
4240|2269|col|ISU|2010|3|11.3|7|6.8|1.3|0.4|0|2018|88.2|77|0|44673684|9|10|4|2
4241|2270|col|ISU|2010|24|17.8|8.4|1.8|1.2|0.7|0|2014|88.1|78|1|47649786|13|9|3|2
4242|2271|col|ISU|2010|14|15.1|6.2|1.8|1.7|1.4|0|2017|86.8|76|1|56654785|9|8|6|1
4243|2272|col|ISU|2010|2|18.7|4.9|2|0.9|0.2|0|2019|85.4|77|1|78675256|9|13|3|1
4244|2273|col|ISU|2010|1|16.7|3.7|2.8|0.9|0.4|0|2018|84.4|73|1|88734135|7|13|3|0
4245|2274|col|ISU|2010|2|15.1|4.6|2.7|1.2|0|0|2017|83.4|75|1|89865268|7|21|3|0
4246|2275|col|ISU|2010|24|11.6|8.4|1|0.8|0.6|0|2014|81.5|78|0|11104720|14|8|2|2
4247|2276|col|ISU|2010|3|13.7|3.1|2.5|0.7|0|0|2011|79.4|75|1|88644015|3|18|2|2
4248|2277|col|ISU|2010|12|11.1|5.9|0.8|0.9|0.5|0|2019|78.2|81|0|00022510|13|5|2|2
4249|2278|col|ISU|2010|2|12.3|3.9|1.7|0.9|0.1|0|2017|78|75|1|67522016|6|21|3|1
4250|2279|col|ISU|2020|24|16.4|7.4|4.8|1.6|0.8|0|2026|90.2|81|1|48989799|10|8|4|2
4251|2280|col|ISU|2020|3|12.4|4.6|4.9|2.7|0.1|0|2024|86.8|75|1|86975687|7|10|6|2
4252|2099|col|ISU|2020|3|15.5|4.8|3.9|1.3|0.1|0|2021|85.8|75|0|44581376|8|9|4|2
4253|2281|col|ISU|2020|17|16.9|6.8|1.6|1.3|0.3|0|2022|85.7|76|1|56535574|8|6|4|1
4254|2282|col|ISU|2020|3|13.7|4.4|4.2|2|0.1|0|2024|85.7|76|1|86875586|8|9|5|0
4255|2283|col|ISU|2020|2|17.4|4.2|2.3|1.1|0.2|0|2025|84.6|75|1|89774256|5|17|3|2
4256|2284|col|ISU|2020|3|11|3.5|4.9|2|0.3|0|2022|84.3|75|0|44661572|6|12|6|2
4257|2285|col|ISU|2020|12|16.9|3.1|1|0.8|0.2|0|2026|80.8|80|1|69465026|4|22|2|2
4258|2286|col|ISU|2020|3|14.3|3.9|1.2|0.8|0.1|0|2021|79|76|1|67432014|3|17|3|2
4259|2287|col|ISU|2020|12|9.7|4.3|2.7|0.5|0.9|0|2021|78.6|78|0|02231411|4|15|2|2
4260|2288|col|ISU|2020|3|12.9|2.4|1.5|1.5|0.2|0|2023|78.4|75|1|67531348|4|18|4|2
4261|2289|col|ISU|2020|3|9.5|4|1.4|1.2|0|0|2023|74.7|75|1|55411227|6|23|3|2
4262|2290|col|ISU|2020|12|9|5.3|0.7|1.1|0.2|0|2024|74.4|80|0|00010320|10|6|3|2
4263|2291|col|ISU|2020|12|7.1|4.1|1.3|1|0.3|0|2023|71.7|80|0|01110210|7|22|3|2
4264|2292|col|ISU|2020|12|4.9|3.5|1.9|0.5|0.9|0|2022|69.6|82|0|00120300|18|0|2|2
4265|2293|col|ISU|2020|3|5.7|4|1.6|0.8|0.1|0|2026|68.9|75|0|10100000|7|17|3|2
4266|2294|col|ISU|LEG|7|20.2|6.7|3.6|1.7|0.1|0|1994|90.1|76|1|98997699|8|11|5|1
4267|2295|col|ISU|LEG|24|22.8|7.7|1.1|0.8|1.1|0|2000|89.8|81|0|73149846|11|0|3|1
4268|2296|col|ISU|LEG|12|20|5.7|1.9|1|0.6|0|1994|87.4|80|0|13397467|10|0|3|2
4269|2297|col|ISU|LEG|3|17.6|3.8|2.9|2.3|0.2|0|1993|87.1|75|1|98884597|6|12|6|2
4270|2298|col|ISU|LEG|1|20.5|4.2|2.5|1.3|0.1|0|1996|87.1|75|1|86753378|5|6|4|0
4271|2299|col|IU|2000|24|17.4|10.3|0.8|0.8|1.6|0|2008|88.7|81|0|52139943|7|0|4|0
4272|2300|col|IU|2000|28|15|8|2.1|1.5|1.3|0|2002|87.7|83|0|53388874|14|0|5|2
4273|2301|col|IU|2000|7|20.9|3.3|2.4|1.3|0.6|0|2008|87.6|75|1|89785377|7|16|4|0
4274|2302|col|IU|2000|24|14.9|8.6|2|0.7|1.5|0|2003|87.1|82|0|32238933|10|0|3|2
4275|2303|col|IU|2000|2|18.3|4.8|2.7|1.1|0.6|0|2005|86.9|75|0|44482368|8|13|4|0
4276|2304|col|IU|2000|24|17.1|7.8|1.9|0.7|0.7|0|2006|86.7|82|0|52259746|14|1|2|2
4277|2305|col|IU|2000|6|13.5|5.5|3.5|1.2|0.2|0|2006|84.3|78|1|79876478|4|18|4|2
4278|2306|col|IU|2000|3|14.9|3.9|3.4|0.9|0.4|0|2010|83.9|76|0|33471144|10|6|3|2
4279|2307|col|IU|2000|3|11.9|3.4|4.8|1.5|0.1|0|2002|83.5|75|1|76865365|6|11|4|2
4280|2308|col|IU|2000|6|6.8|7|3.4|1.5|0.6|0|2008|81|78|0|12442671|9|10|5|2
4281|2309|col|IU|2000|3|12.6|5.8|1.1|1.1|0.4|0|2007|80.4|75|1|57411337|6|19|4|2
4282|2310|col|IU|2000|3|12.6|3.5|2.4|1.1|0.2|0|2006|79.9|75|1|77643136|6|19|3|2
4283|2311|col|IU|2000|3|11.4|2.6|3.3|0.9|0|0|2008|78.4|75|1|77744025|4|21|3|2
4284|2312|col|IU|2000|12|9.7|6.4|1.1|0.7|0.8|0|2009|78|81|0|00022610|14|0|2|2
4285|2313|col|IU|2000|12|10|6.7|1.5|0.7|0.1|0|2004|77.6|80|0|00121410|8|0|2|2
4286|2314|col|IU|2000|3|9.3|2.3|1.4|0.8|0.4|0|2007|72.3|75|1|45301106|5|21|3|2
4287|2315|col|IU|2010|7|17.3|3.8|5.6|1.1|0|0|2016|87.8|72|1|99986169|5|14|3|1
4288|2316|col|IU|2010|8|15.5|8.2|1.9|1.2|1.5|0|2019|87.8|79|0|54338874|16|7|4|0
4289|2317|col|IU|2010|24|16.5|8.1|1.3|1|1.3|0|2013|87.2|83|0|52249843|15|0|4|1
4290|2318|col|IU|2010|7|13.6|6.3|2.1|2.2|0.8|0|2013|85.9|75|0|24450782|10|7|7|2
4291|2319|col|IU|2010|24|13.5|8.4|1.2|0.7|1.8|0|2020|85.5|81|0|21118822|16|0|4|2
4292|2320|col|IU|2010|6|16.5|5.4|2.3|0.8|0.8|0|2019|85.4|77|0|24372455|7|10|3|0
4293|2321|col|IU|2010|4|13|7.4|2|1|0.5|0|2015|83.6|79|0|12253652|18|1|4|0
4294|2322|col|IU|2010|16|12.6|6.6|1.5|0.8|1.5|0|2017|83.5|81|0|22117721|12|7|3|0
4295|2323|col|IU|2010|3|17|4.8|1.9|0.7|0|0|2017|83.1|76|1|88664134|7|19|2|2
4296|2324|col|IU|2010|24|11.3|9|0.6|0.9|1.4|0|2014|83|82|0|11007921|12|5|4|2
4297|2325|col|IU|2010|12|16|5.4|1.1|0.8|0.4|0|2011|82.6|81|1|35366423|7|9|2|2
4298|2326|col|IU|2010|3|14|4.5|2.7|0.8|0.2|0|2018|82|75|1|77754134|5|16|3|2
4299|2327|col|IU|2010|3|11.7|2.5|3.3|1.1|0.1|0|2012|79.3|72|1|77733136|4|17|3|2
4300|2328|col|IU|2010|3|9.4|3.4|3|1.4|0.5|0|2019|79|75|1|66733347|6|17|4|2
4301|2329|col|IU|2010|12|11.4|4|1.8|0.9|0.3|0|2014|77.8|78|1|25432123|8|11|2|2
4302|1622|col|IU|2010|12|10.4|5.2|0.9|1|0.3|0|2020|76.5|78|0|00010320|13|4|3|2
4303|2319|col|IU|2020|24|20.9|10.8|4|0.8|2.9|0|2023|94|81|0|74589989|16|0|5|2
4304|2330|col|IU|2020|16|15.9|9.9|1.5|0.6|1.9|0|2024|88.4|84|0|43249923|15|4|3|2
4305|2331|col|IU|2020|3|20.9|3.5|2.4|1|0.2|0|2026|86.6|75|1|99885157|6|18|3|2
4306|1578|col|IU|2020|16|13|9.1|2.1|0.7|1.3|0|2025|85.9|83|0|22238922|20|0|3|2
4307|2332|col|IU|2020|12|15.4|6|2.7|0.5|0.6|0|2024|84.7|80|0|13376535|15|4|2|2
4308|2333|col|IU|2020|12|13.7|5.3|3.3|1.1|0.6|0|2026|84.6|80|1|69887468|6|22|3|2
4309|2334|col|IU|2020|3|12.1|3.8|5.1|1.2|0.1|0|2022|83.9|75|1|75865254|8|9|3|2
4310|2335|col|IU|2020|2|13.5|4.1|3.7|0.8|0.3|0|2023|83|77|1|65765143|6|9|3|0
4311|2336|col|IU|2020|24|11.1|7.5|1.4|1.1|0.7|0|2022|81.7|80|0|11205740|13|6|3|2
4312|2337|col|IU|2020|3|10.6|2.9|4.6|1.2|0.2|0|2024|81.3|76|0|33551252|6|11|4|2
4313|2338|col|IU|2020|12|12.2|4.6|1.1|0.3|0.5|0|2025|77.1|80|0|01021200|6|15|1|2
4314|2339|col|IU|2020|3|7.1|2.3|2.9|0.8|0.4|0|2021|72.8|73|0|21310100|6|16|3|2
4315|2340|col|IU|2020|12|8.1|2.5|1.2|0.7|0.1|0|2023|68.9|80|1|25310003|1|23|2|2
4316|2341|col|IU|2020|3|6.1|1.6|1.1|0.5|0.1|0|2023|63|75|1|24200002|2|16|2|2
4317|2342|col|IU|LEG|28|23.5|9.7|1.7|1.4|2.1|0|1995|93|81|0|84399998|14|0|6|2
4318|2343|col|IU|LEG|4|21.2|7.1|4.1|1.4|0.6|0|1996|91.3|80|1|78999799|4|6|5|1
4319|2344|col|IU|LEG|6|22.4|6.4|2.4|0.9|0.3|0|1993|89.3|79|1|78797579|7|9|3|2
4320|2345|col|IU|LEG|3|19.6|4.3|4.3|1.5|0.2|0|1994|89|75|1|99996499|6|11|4|2
4321|2346|col|IU|LEG|12|19|8.7|1.2|1.1|1.2|0|2001|88.9|81|0|13288865|12|0|4|1
4322|2347|col|IU|LEG|1|16|3.1|5.8|2.2|0.1|0|1981|88.5|73|1|98956488|6|13|6|3
4323|2348|col|IU|LEG|1|19.7|3.1|2.3|1|0.4|0|2000|85.9|73|1|86632147|3|7|3|0
4324|2349|col|IU|LEG|3|16.1|4|2.6|1.7|0.3|0|1999|85.1|75|1|76773585|7|8|5|2
4325|2350|col|IU|LEG|2|16.5|3.2|2.9|1.3|0.2|0|1993|84.5|76|1|88884275|6|13|4|0
4326|2351|col|KU|2000|28|19.8|10.1|2|1.7|1.4|0|2002|91.5|82|0|84499998|9|0|5|3
4327|2352|col|KU|2000|24|18.5|9.2|2.2|1.2|1.9|0|2003|90.8|82|0|74479988|16|0|5|3
4328|2353|col|KU|2000|8|20.3|11|1.4|0.6|0.6|0|2005|89.6|81|0|62249947|18|1|2|0
4329|2354|col|KU|2000|24|14.9|11.1|1|0.6|2.7|0|2009|89.1|83|0|31129922|14|0|4|1
4330|2355|col|KU|2000|1|18.9|2.9|5|1.1|0|0|2009|87.7|71|1|99967169|7|13|3|1
4331|2356|col|KU|2000|3|14.8|4.2|5|1.6|0.4|0|2002|87.1|76|1|87986586|6|9|5|3
4332|2357|col|KU|2000|3|12.8|3.1|4.3|2.5|0.6|0|2008|86|74|1|88965578|5|16|7|3
4333|2358|col|KU|2000|2|15.5|4.8|3.5|1.1|0.6|0|2004|85.8|76|1|77775366|8|9|4|1
4334|2359|col|KU|2000|14|12|7.8|2.2|1.4|1.3|0|2007|85.5|80|0|12353872|14|1|5|1
4335|2360|col|KU|2000|1|9.1|3.6|7.3|1.9|0.1|0|2004|85.5|73|0|42611462|9|0|5|1
4336|2361|col|KU|2000|3|9.3|3.1|4.6|2.3|0.5|0|2006|83.1|75|0|43551572|9|11|7|2
4337|2362|col|KU|2000|6|13.5|5.9|2|0.9|0.7|0|2006|83|78|1|46554445|6|9|4|2
4338|2363|col|KU|2000|8|11.2|6.7|1.1|0.8|0.5|0|2008|79.4|81|0|10003610|18|0|2|1
4339|2364|col|KU|2000|1|9.7|2.2|3|1.1|0.2|0|2009|76.5|75|0|32300120|10|9|3|1
4340|2365|col|KU|2000|16|8.2|5.3|0.4|0.5|1.1|0|2006|73.8|83|0|00004501|16|0|2|2
4341|2366|col|KU|2010|24|19.4|10.3|1.7|1.3|1.1|0|2019|90.5|81|1|47669987|11|5|4|2
4342|2367|col|KU|2010|3|17.3|4|7.2|1.6|0.1|0|2018|90.2|73|1|99997389|4|17|4|2
4343|2368|col|KU|2010|3|20.9|4.2|5.2|1.3|0.1|0|2017|90.1|71|1|99997289|6|11|4|0
4344|2369|col|KU|2010|24|17.7|11.9|1.8|1.1|0.9|0|2012|90|82|0|63369976|15|1|3|2
4345|2370|col|KU|2010|14|16.3|7.4|3|1.7|1.1|0|2017|89|80|1|67898897|9|7|6|2
4346|2371|col|KU|2010|24|13.7|8.5|0.9|0.8|3.9|0|2013|88.8|84|0|31128921|17|0|6|1
4347|2372|col|KU|2010|1|18.1|4.1|4|2.1|0.1|0|2020|88.3|73|0|74661598|9|10|6|1
4348|2373|col|KU|2010|16|13.7|10.5|0.9|0.5|2.6|0|2020|87.7|83|0|21019911|19|0|4|0
4349|2374|col|KU|2010|12|17.2|7.6|1.6|0.8|0.6|0|2011|86.2|80|0|13277754|7|6|2|3
4350|2375|col|KU|2010|14|17.1|5.9|1.5|1.2|1|0|2014|86.2|78|1|56566674|7|9|5|4
4351|2364|col|KU|2010|1|16.6|2.3|4.8|1.3|0.2|0|2012|86.2|75|1|98866277|9|10|4|1
4352|2376|col|KU|2010|12|16.9|5.8|1.3|0.5|0.5|0|2016|83.6|80|0|02165423|14|4|1|2
4353|2377|col|KU|2010|14|14.6|3.9|2.7|1.2|0.3|0|2018|83|79|1|79876368|7|18|4|1
4354|2378|col|KU|2010|2|9.2|4.5|4.6|1.8|0.3|0|2020|82.8|77|0|33551682|8|7|5|0
4355|2379|col|KU|2010|3|14.1|4|1.9|1.2|0.2|0|2019|81.2|77|1|89654258|4|19|4|2
4356|2380|col|KU|2010|14|13.8|3.4|2.6|0.7|0.3|0|2016|80.7|76|1|56653124|5|15|3|0
4357|2381|col|KU|2020|16|17.9|10.9|2.3|0.9|1.4|0|2024|90.4|85|0|64379958|12|4|4|2
4358|2382|col|KU|2020|4|18.3|6|4.1|1.5|0.4|0|2024|89.2|78|1|78998699|9|11|5|1
4359|2383|col|KU|2020|28|20.1|8.3|2.2|0.9|0.5|0|2023|89.1|78|1|58789778|6|12|2|2
4360|2384|col|KU|2020|24|13.3|9|1.5|0.7|2.6|0|2026|87.5|82|0|21128922|17|0|5|2
4361|2385|col|KU|2020|2|20.2|4.2|1.6|1.4|0.6|0|2026|86.9|78|1|89685587|1|15|5|2
4362|2386|col|KU|2020|7|18.8|5.1|1.6|0.9|0.6|0|2022|85.8|77|1|79575357|8|15|3|2
4363|2387|col|KU|2020|6|14.1|6.5|2.8|1|0.8|0|2022|85.4|78|1|56766664|10|10|4|2
4364|2388|col|KU|2020|3|12.7|5|5.1|1|0.3|0|2026|85.3|75|0|43562254|7|8|3|2
4365|2389|col|KU|2020|3|8.9|2.5|6.2|2.2|0.4|0|2023|84.2|73|0|43641562|7|9|6|2
4366|2390|col|KU|2020|12|12.6|4.6|3.1|1.1|0.6|0|2024|82.9|80|0|12473453|17|0|3|2
4367|2391|col|KU|2020|14|14.1|5.1|1.7|1.4|0.3|0|2023|82.5|79|1|68654568|5|17|4|2
4368|2392|col|KU|2020|3|13.5|6.7|1.8|0.6|0.4|0|2026|82.1|75|1|55432524|9|14|2|2
4369|2393|col|KU|2020|24|13.4|6.1|1.1|0.7|1|0|2021|82|82|0|21017611|12|0|3|2
4370|2394|col|KU|2020|3|4.8|1.8|1.4|0.7|0.2|0|2026|63.1|75|0|00000000|5|11|2|2
4371|2395|col|KU|LEG|24|19.8|11.4|1|0.9|1.5|0|1998|90.6|83|0|63159955|13|0|4|1
4372|2396|col|KU|LEG|6|20.4|6.7|2.6|1.1|1.1|0|1998|89.8|79|1|67798689|8|6|5|3
4373|2397|col|KU|LEG|3|15.5|4.3|3.9|1.8|0.5|0|1994|86.8|75|1|99986687|6|14|5|2
4374|2398|col|KU|LEG|3|15.3|2.7|4.3|1.1|0.2|0|1993|84.5|76|1|88886155|6|14|3|1
4375|2399|col|LOU|2000|14|12.5|8.6|5|2.3|0.8|0|2009|89.7|78|1|68987997|5|12|7|0
4376|2400|col|LOU|2000|6|16.4|4.4|4.7|1.9|1.4|0|2004|89.7|79|0|34694798|12|0|7|2
4377|2401|col|LOU|2000|1|21|3.6|3.6|1.4|0.3|0|2002|88.7|78|1|97886499|6|6|4|1
4378|2402|col|LOU|2000|28|14.2|8.7|3.2|1|1.4|0|2009|88.2|82|0|44488965|7|7|4|1
4379|2403|col|LOU|2000|3|17.1|5.6|3.5|1|0.1|0|2006|86.5|75|1|99987368|5|21|3|2
4380|2404|col|LOU|2000|24|10.4|9.2|3.4|1.4|0.8|0|2005|85.9|82|0|12537972|13|0|4|2
4381|2405|col|LOU|2000|24|15.3|7|1.2|0.6|1.1|0|2010|84.5|81|0|31128722|14|0|2|0
4382|2406|col|LOU|2000|16|11.8|6.1|2|0.5|1.5|0|2006|82.6|83|0|11227611|15|0|3|2
4383|2407|col|LOU|2000|3|13.1|2.1|4.5|0.9|0.1|0|2010|81.9|74|1|87855034|6|17|3|2
4384|2408|col|LOU|2000|12|11.1|7.5|1.4|1.1|0.6|0|2004|81.4|80|0|01132740|11|0|3|2
4385|2409|col|LOU|2000|6|15.2|3.5|2|0.9|0.2|0|2005|81.4|78|1|67564144|7|18|3|2
4386|2410|col|LOU|2000|3|11.2|3.4|2.9|1.6|0.2|0|2006|80.4|75|1|76743456|6|14|5|2
4387|2411|col|LOU|2000|12|10.2|6.3|1.9|0.6|0.4|0|2006|78.7|80|1|25433514|8|11|2|2
4388|2412|col|LOU|2000|1|10.7|3.6|1.9|1.7|0.2|0|2008|78.5|74|1|76602448|7|20|5|1
4389|2413|col|LOU|2000|3|6.5|1.6|1.9|1.2|0|0|2008|68.3|71|1|45411115|5|23|3|2
4390|2414|col|LOU|2010|1|18.2|3.3|4.6|2|0.1|0|2014|88.4|72|1|99966499|7|12|5|1
4391|2415|col|LOU|2010|3|17.1|5.6|3|2|0.2|0|2015|87.6|73|0|54580697|7|10|5|3
4392|2416|col|LOU|2010|24|15.7|9.2|1.4|0.9|1.2|0|2015|87.1|79|0|42228853|17|3|3|2
4393|2417|col|LOU|2010|24|9.8|9.4|2|1.3|2.5|0|2013|86.7|82|0|12317951|12|0|6|3
4394|2418|col|LOU|2010|3|15.6|4.9|2.7|2.1|0.5|0|2017|86.4|74|1|99874689|4|16|6|2
4395|2419|col|LOU|2010|24|12.3|8.7|1.3|1.5|1.7|0|2018|86.1|82|0|22227961|14|1|5|1
4396|2420|col|LOU|2010|12|18|7.7|1.3|0.7|0.3|0|2020|85.8|80|1|58578644|6|14|2|2
4397|2421|col|LOU|2010|3|14.6|3.9|3.1|1.9|0.2|0|2011|84.7|73|1|99965579|4|19|5|2
4398|2422|col|LOU|2010|3|13.7|4|3.6|2|0|0|2015|84.5|70|1|86864477|7|12|5|2
4399|2423|col|LOU|2010|2|10|2.4|5.7|2.3|0.2|0|2013|84.1|72|0|33650462|6|12|6|2
4400|2424|col|LOU|2010|4|15|5.2|2.8|0.6|0.3|0|2018|83.5|79|1|46676334|7|11|2|1
4401|2425|col|LOU|2010|24|9.1|8.2|1.7|0.8|0.7|0|2020|80.3|77|0|01203720|12|14|2|2
4402|2426|col|LOU|2010|3|12.4|2.7|4.1|0.6|0|0|2017|80.3|74|1|76744013|5|16|2|2
4403|2427|col|LOU|2010|6|12.6|4.2|1.2|1.2|0.5|0|2012|79.5|76|0|13120331|6|19|4|2
4404|2428|col|LOU|2010|24|9.8|6.5|1.1|1.4|0.4|0|2013|78.9|78|0|10102650|15|1|3|2
4405|2429|col|LOU|2010|3|11.6|4.3|1.2|1|0.6|0|2015|78.3|77|1|45321326|8|17|4|2
4406|2430|col|LOU|2020|1|16.4|3.5|5.8|2.4|0.1|0|2025|89.2|72|0|74762598|7|16|6|2
4407|2431|col|LOU|2020|1|16.8|4.9|4.5|1.4|0.1|0|2021|87.6|72|0|64651388|7|6|4|1
4408|2432|col|LOU|2020|1|18.2|3.3|4.7|1.2|0.1|0|2026|87.4|77|1|99978289|5|19|3|2
4409|2433|col|LOU|2020|2|18.8|4.8|2.7|1.1|0.2|0|2026|86.6|76|1|99887278|6|22|3|2
4410|2434|col|LOU|2020|3|17.7|2.6|4.4|1|0.1|0|2023|86|75|0|54592058|5|13|3|2
4411|2435|col|LOU|2020|3|16.7|4.1|2.7|0.7|0.2|0|2025|83.8|75|1|77664035|7|14|2|2
4412|2436|col|LOU|2020|2|12.6|5.8|3.2|1.1|0.3|0|2021|83.4|76|1|66754354|7|12|3|2
4413|2437|col|LOU|2020|24|12.9|8.4|1|0.6|0.8|0|2024|82.7|82|0|21017811|14|2|2|2
4414|2438|col|LOU|2020|3|12.2|7.3|1.8|0.7|0.2|0|2025|81.2|75|0|11220521|12|9|2|2
4415|2439|col|LOU|2020|3|13.2|3.1|3|1|0.1|0|2024|80.7|75|1|76754034|5|14|3|2
4416|2440|col|LOU|2020|3|12.6|5|1.5|0.6|0.2|0|2024|78.7|75|1|45311112|7|11|2|2
4417|2441|col|LOU|2020|24|10.1|7.7|0.5|0.9|0.4|0|2021|78.2|80|0|00003720|14|5|2|2
4418|2442|col|LOU|2020|24|9.6|8.1|1.2|0.3|0.1|0|2021|77.1|79|0|00002610|10|8|1|2
4419|2443|col|LOU|2020|3|10.9|3|1.4|0.5|0.1|0|2026|73.6|75|1|56311004|3|23|2|2
4420|2444|col|LOU|2020|3|7.4|3.2|1.1|0.6|0.3|0|2021|69|77|0|00000000|7|12|2|2
4421|2445|col|LOU|2020|12|5.3|4.3|1|0.6|0.5|0|2026|67.9|80|0|00000200|9|15|2|2
4422|2446|col|LOU|LEG|24|18.1|11.1|1.6|0.9|2.2|0|1994|90.9|83|0|63259956|19|0|5|1
4423|2447|col|LOU|LEG|1|17.7|3.4|3.9|1.5|0.2|0|1996|87|72|1|97854378|6|7|4|2
4424|2448|col|LOU|LEG|3|17.7|3|1.9|0.9|0.3|0|2001|83.2|75|1|66562134|6|7|3|2
4425|2449|col|LSU|2000|24|17.7|10.4|2.3|1.1|1|0|2007|89.8|81|0|64469988|12|4|3|2
4426|2450|col|LSU|2000|24|16.9|12.2|1.4|0.5|1.3|0|2004|89.2|82|0|42139934|13|0|2|2
4427|2451|col|LSU|2000|7|21.1|5.5|2.1|1.6|0.4|0|2009|88.8|76|1|89885698|7|12|5|2
4428|2452|col|LSU|2000|24|15.6|8.5|1.2|1.1|2.3|0|2008|88.4|82|0|42239953|10|1|5|0
4429|2453|col|LSU|2000|24|16.8|9.4|1.9|1.3|0.5|0|2010|88|79|1|36649885|10|6|3|2
4430|2454|col|LSU|2000|28|17.3|9.1|0.8|0.8|1.6|0|2005|87.9|80|0|52158943|9|2|4|2
4431|2455|col|LSU|2000|28|12.3|9.2|1.3|1|3.1|0|2006|87.9|81|0|21136941|14|0|6|1
4432|2456|col|LSU|2000|3|16.8|3.7|4.4|1.9|0.3|0|2006|87.7|75|1|99997598|6|15|5|2
4433|2457|col|LSU|2000|14|16.2|8.8|2.1|1|0.6|0|2002|87.2|79|0|13375875|10|0|4|0
4434|2458|col|LSU|2000|3|13.4|3.9|3.8|1.8|0.2|0|2002|84.5|75|1|76864586|6|10|5|2
4435|2459|col|LSU|2000|16|11.6|6.6|0.8|0.6|2.6|0|2008|83.5|83|0|11007701|12|7|4|0
4436|2460|col|LSU|2000|7|8.6|3.7|4.3|1.6|1.1|0|2007|82.5|77|0|34551561|4|18|6|1
4437|2461|col|LSU|2000|3|14.5|2.5|2.7|1.1|0.2|0|2010|81.3|74|0|44350133|5|17|3|2
4438|2462|col|LSU|2000|3|13.1|3.2|1.9|1|0.3|0|2005|79.3|75|1|67532125|6|17|3|2
4439|2463|col|LSU|2000|3|10.5|2.8|1.5|0.5|0.3|0|2007|73.6|78|1|45312005|3|19|2|2
4440|2464|col|LSU|2020|24|16.3|7.4|2.9|1.1|0.6|0|2021|87.4|80|0|54468787|10|5|3|1
4441|2465|col|LSU|2020|12|16.9|6.6|1|1.9|1.1|0|2022|87.1|80|0|14276883|11|7|6|1
4442|2466|col|LSU|2020|3|15.3|2.7|6.5|0.9|0.3|0|2026|87.1|75|0|54582047|10|7|3|2
4443|2467|col|LSU|2020|24|17.7|7.7|0.9|1.2|0.8|0|2023|86.7|82|1|47449865|9|10|3|2
4444|2468|col|LSU|2020|7|23|3.4|1.4|0.9|0.2|0|2021|86.7|75|0|34260035|3|13|3|1
4445|2469|col|LSU|2020|1|16|3.7|4|1.3|0.1|0|2021|85.5|76|1|99957277|5|16|4|1
4446|2470|col|LSU|2020|3|15.1|5.2|2.5|1.7|0.3|0|2024|85.1|75|1|87763586|7|13|5|2
4447|2471|col|LSU|2020|3|16.4|4.1|2.5|1.2|0.4|0|2025|84.6|75|1|89775367|6|16|4|2
4448|2472|col|LSU|2020|4|13.7|7.8|0.9|1.5|0.3|0|2022|83.4|79|1|57444767|8|17|4|1
4449|2473|col|LSU|2020|3|9.8|2.4|4.8|1.9|0|0|2022|81.4|75|0|43551362|6|13|5|2
4450|2474|col|LSU|2020|3|9|3.3|2.9|2.1|0.5|0|2022|79.9|74|0|33430552|10|11|6|2
4451|2475|col|LSU|2020|3|8.2|4.3|2.3|1.3|0.1|0|2025|75.9|75|0|21320340|9|11|4|2
4452|2191|col|LSU|2020|3|10|3|1.9|1.1|0.2|0|2022|75.5|75|1|45421124|5|13|3|2
4453|2476|col|LSU|2020|3|11.5|2.3|1.7|0.8|0.2|0|2023|75.3|75|0|22110000|3|22|3|2
4454|2477|col|LSU|2020|3|7|4.3|3|1|0.1|0|2024|75.1|75|0|20320120|13|1|3|2
4455|2478|col|LSU|2020|12|8|5.5|0.8|1.1|0.5|0|2023|74.6|80|0|00010420|14|4|3|2
4456|2479|col|LSU|LEG|2|44.5|5.3|6.2|1.5|0.2|0|1970|97.5|77|1|99998599|8|6|4|2
4457|2480|col|LSU|LEG|3|23.3|5.3|2.2|1.3|0.6|0|1995|89.8|75|0|44380488|12|0|4|2
4458|2481|col|LSU|LEG|24|16.2|8.2|0.9|1.5|2.8|0|2000|89.4|81|0|53239973|14|0|7|2
4459|2482|col|MARQ|2000|3|21.6|6.4|4.6|2.1|1.3|0|2003|92.8|76|0|64792899|13|0|7|1
4460|2483|col|MARQ|2000|1|19.7|3.9|7|1.3|0|0|2005|90.7|73|1|99978289|2|17|4|0
4461|2484|col|MARQ|2000|1|19.8|4.5|3.9|2|0.6|0|2009|89.9|75|1|99977699|7|13|6|2
4462|2485|col|MARQ|2000|3|15.3|4.5|5.4|1.6|0.4|0|2006|88.1|71|0|54782587|8|11|5|2
4463|2486|col|MARQ|2000|4|18.1|7.5|1.5|1.9|0.5|0|2010|88.1|78|1|68687897|8|12|6|1
4464|2487|col|MARQ|2000|6|18.3|5.7|2.5|1.2|0.5|0|2009|87.2|77|1|67786488|10|9|4|3
4465|2488|col|MARQ|2000|14|14.7|6.4|2|1.3|0.6|0|2010|84.9|78|0|13363573|11|3|6|2
4466|2489|col|MARQ|2000|12|17.5|5.9|1.3|0.6|0.1|0|2006|83.6|82|1|69578324|0|23|2|1
4467|2490|col|MARQ|2000|24|15.2|7.7|0.9|0.4|0.2|0|2003|82.3|82|0|20018612|10|0|1|2
4468|2491|col|MARQ|2000|3|15.2|2.5|3.2|1|0|0|2002|82.1|75|1|75763044|6|9|3|2
4469|2492|col|MARQ|2000|12|11.2|7.2|1|0.8|0.7|0|2004|80.2|80|0|00022720|11|0|2|2
4470|2493|col|MARQ|2000|3|8.7|1.8|3.7|1.2|0|0|2010|75.9|68|1|65733125|4|14|3|2
4471|2494|col|MARQ|2000|24|8.1|6.9|0.4|0.7|1|0|2007|75.9|82|0|00003700|16|0|3|2
4472|2495|col|MARQ|2000|3|6.8|1.9|2.7|0.8|0|0|2010|70|72|1|55512003|2|22|2|2
4473|2496|col|MARQ|2000|6|8.1|2|1.2|0.5|0.1|0|2005|67.5|78|0|00000000|2|18|2|2
4474|2497|col|MARQ|2010|2|27.8|3.5|3.3|0.9|0|0|2020|91|70|1|99886059|5|17|3|2
4475|2498|col|MARQ|2010|12|17.5|8.4|2.1|2.5|1|0|2012|90.1|78|1|68888997|7|13|6|3
4476|2499|col|MARQ|2010|24|17|9.7|1.8|0.8|1.5|0|2016|88.9|82|0|53259955|9|8|3|0
4477|2500|col|MARQ|2010|3|20.5|3|4.8|0.9|0.2|0|2018|88.5|70|1|99997059|5|20|3|2
4478|2488|col|MARQ|2010|14|15.7|6.1|2.3|1.4|0.4|0|2011|85.6|78|0|23473584|11|5|6|2
4479|2501|col|MARQ|2010|2|18.3|3.5|2.7|0.9|0.1|0|2012|84.8|74|1|88774047|6|14|3|1
4480|2502|col|MARQ|2010|14|14.9|7.2|2.4|0.6|0.5|0|2019|84.8|79|1|68767647|2|19|3|3
4481|1748|col|MARQ|2010|3|15|3.7|3.1|1.4|0.1|0|2015|83.8|74|1|99865369|5|20|4|2
4482|2503|col|MARQ|2010|3|12|4.1|2.7|1.9|0.5|0|2017|82.7|77|1|66754676|10|9|6|2
4483|2504|col|MARQ|2010|12|14.9|5.7|1.3|0.3|0.5|0|2014|81.4|80|0|01043412|16|1|1|2
4484|2505|col|MARQ|2010|4|11.7|5.9|2.6|0.6|0.5|0|2014|81.2|79|0|12342422|9|10|3|0
4485|2506|col|MARQ|2010|16|12.1|6.2|1|0.5|1.4|0|2016|81.2|83|0|10007600|17|0|3|2
4486|2507|col|MARQ|2010|2|14.8|3.2|1.8|1|0|0|2013|80.1|76|0|22240032|6|10|3|0
4487|2508|col|MARQ|2010|3|13.1|4.1|1.4|1|0.3|0|2020|79.3|77|1|55432134|7|12|3|2
4488|2509|col|MARQ|2010|3|11.6|2.6|2.5|1.3|0.2|0|2016|78.6|74|1|66632236|6|16|4|2
4489|2510|col|MARQ|2010|3|5.6|3.9|4.7|1.2|0.3|0|2015|77.5|73|0|32430231|9|7|4|2
4490|2511|col|MARQ|2020|2|19.2|4.5|5.9|1.4|0.3|0|2025|90.3|76|0|64794499|4|12|4|1
4491|2512|col|MARQ|2020|1|15.3|4.9|7.7|1.6|0.2|0|2024|90.2|74|1|98957598|5|11|5|2
4492|2513|col|MARQ|2020|3|16.4|3.4|4.9|1.9|0.3|0|2026|87.8|75|1|88996597|9|9|5|2
4493|2514|col|MARQ|2020|24|16.8|7.9|1.7|1.1|0.6|0|2022|86.7|79|1|47649774|9|12|3|2
4494|2515|col|MARQ|2020|24|13.4|6.9|2.9|1.1|1.3|0|2024|86.3|83|0|33458753|12|0|4|3
4495|2516|col|MARQ|2020|3|14.3|4.2|3.4|2.3|0.2|0|2026|85.7|75|0|54571684|7|11|6|2
4496|2517|col|MARQ|2020|2|13|4.1|3.6|1.1|0.4|0|2021|83.2|74|0|33451243|8|14|4|1
4497|2518|col|MARQ|2020|12|14.2|5.4|1.3|1.1|0.9|0|2025|82.9|80|0|14254642|7|18|3|2
4498|2519|col|MARQ|2020|3|13.4|3.6|2.5|1.2|0.4|0|2022|81.6|75|1|66653244|8|12|4|2
4499|2520|col|MARQ|2020|3|10.7|4.1|1.6|2.3|0.1|0|2025|79.6|75|0|21220552|8|10|6|2
4500|2521|col|MARQ|2020|12|12.5|4.9|0.9|0.7|0.8|0|2026|79.1|80|1|25223414|10|12|2|2
4501|2522|col|MARQ|2020|28|12.5|4.7|0.7|0.9|0.1|0|2023|77.2|79|1|24222223|9|13|2|2
4502|2523|col|MARQ|2020|12|8|5.8|0.9|0.7|0.5|0|2026|74|80|0|00011400|7|21|2|2
4503|2524|col|MARQ|2020|3|7|2|1.3|0.8|0.1|0|2022|67|75|1|34200003|4|19|3|2
4504|2525|col|MEMP|2000|7|17.1|5.4|3.9|2.1|0.8|0|2009|89.3|78|0|54693798|10|8|7|2
4505|2526|col|MEMP|2000|3|21.2|2.3|3.6|1.2|0.6|0|2002|88.3|74|0|54491269|10|0|4|0
4506|2527|col|MEMP|2000|24|16.8|10.6|1.5|0.6|0.5|0|2003|87.3|82|0|41149934|12|0|2|2
4507|2528|col|MEMP|2000|3|17.9|4|3.8|1.3|0.1|0|2010|86.8|77|1|98896388|10|14|4|1
4508|2529|col|MEMP|2000|3|14.9|4.5|4.7|1.2|0.4|0|2008|86.5|75|0|44582376|8|7|4|1
4509|2530|col|MEMP|2000|2|15.4|3.6|3.8|1.7|0.1|0|2005|85.4|74|1|76874485|8|9|5|1
4510|2531|col|MEMP|2000|24|12.9|7.5|1.4|1.3|1.6|0|2009|85.3|81|0|32227851|14|5|5|2
4511|2532|col|MEMP|2000|12|17.4|6.4|1.1|0.7|0.9|0|2004|85.3|80|1|35367634|8|8|2|2
4512|2533|col|MEMP|2000|6|18.1|4.1|1.8|1.2|0.5|0|2008|85.2|79|1|56585365|10|7|4|0
4513|2534|col|MEMP|2000|14|13.2|6.2|1.9|1.4|1.4|0|2006|85.1|81|0|14363762|7|13|6|0
4514|2535|col|MEMP|2000|14|17.2|4.3|1.3|1.3|0.7|0|2006|84.5|79|1|79576468|5|17|4|1
4515|2536|col|MEMP|2000|4|10.2|4.8|4.5|1.4|0.5|0|2009|83.4|78|0|13562572|9|8|4|0
4516|2537|col|MEMP|2000|24|8.5|9.4|0.4|1.4|2.2|0|2007|83.3|80|0|10104941|23|0|6|0
4517|2538|col|MEMP|2000|3|14.1|2.9|1.4|1.4|0.4|0|2007|80.3|75|1|78532348|7|20|4|2
4518|2539|col|MEMP|2000|24|10.4|7.6|0.4|0.6|1.4|0|2009|80|82|0|10005801|15|2|3|2
4519|2540|col|MEMP|2000|3|10.5|4|1.9|1.7|0.6|0|2010|79.7|77|1|67633558|7|21|5|2
4520|2366|col|MEMP|2010|24|19.2|9.9|3.3|1.3|2.1|0|2017|92.4|81|0|84689999|12|7|5|2
4521|2541|col|MEMP|2010|1|19.7|4.3|4.4|2.2|0.6|0|2019|90.4|74|1|99976699|10|12|6|0
4522|2542|col|MEMP|2010|6|18|8|2.9|1.4|0.7|0|2012|89.3|77|1|77897798|10|8|5|2
4523|2543|col|MEMP|2010|24|15.8|10.8|1|1.1|1.9|0|2020|89|80|0|53129963|14|3|5|2
4524|2544|col|MEMP|2010|24|13.3|6.1|1|0.8|3.4|0|2015|86.5|80|0|21006721|11|0|6|2
4525|2545|col|MEMP|2010|24|14.2|7.3|1.4|1|1.8|0|2016|86|81|0|32228842|15|1|4|2
4526|2546|col|MEMP|2010|3|13.6|3.3|4.8|1.7|0.2|0|2013|85.3|72|1|86864375|10|8|5|2
4527|2547|col|MEMP|2010|3|12.3|8.1|2.8|0.5|0.4|0|2017|83.5|79|0|22351733|10|6|2|2
4528|2548|col|MEMP|2010|3|10.4|4.6|3.5|1.8|0.4|0|2013|82.5|75|1|76844677|7|13|5|2
4529|2549|col|MEMP|2010|24|13.1|6.9|1|0.7|0.8|0|2019|81.8|80|1|25307624|12|10|2|2
4530|2550|col|MEMP|2010|3|9.1|3.1|3.8|1.8|0.8|0|2012|81.4|76|1|77844567|5|15|6|2
4531|2551|col|MEMP|2010|3|12.8|4.4|1.9|1.4|0.1|0|2017|80.5|76|1|55542355|7|13|4|2
4532|2552|col|MEMP|2010|24|10.7|4.9|0.2|0.6|1.5|0|2012|77.5|81|0|10003601|20|0|3|1
4533|2553|col|MEMP|2010|3|7.1|6.1|1|1|0.6|0|2019|74.6|78|0|00000520|13|8|4|2
4534|2554|col|MEMP|2010|3|9.6|2.6|1.4|0.8|0.3|0|2016|72.8|74|1|56301006|3|23|3|2
4535|2555|col|MEMP|2010|3|8.2|2.5|1.7|0.7|0.2|0|2011|70.8|74|1|35300003|6|15|2|2
4536|2556|col|MEMP|LEG|7|22.8|8.5|6.4|2.4|1.2|0|1993|94.9|79|1|99999999|9|9|8|1
4537|2557|col|MEMP|LEG|24|20.9|9.2|2.2|1.6|0.4|0|1998|90.6|82|0|74489999|10|0|4|2
4538|2558|col|MEMP|LEG|24|15.3|10.1|1.9|1.1|1.6|0|2001|88.7|82|0|43349964|12|0|4|2
4539|2559|col|MICH|2000|3|18.1|6|4.1|1.8|0.4|0|2010|89.5|77|0|64693799|8|11|5|0
4540|2560|col|MICH|2000|3|17.6|2.5|5.3|1.9|0.3|0|2006|88.5|75|1|99997498|6|14|5|2
4541|2561|col|MICH|2000|24|16.8|7.6|0.9|1.1|0.7|0|2010|85.7|80|0|53128753|10|5|3|2
4542|2562|col|MICH|2000|14|12.1|5.8|3.8|1.9|0.3|0|2004|85.2|78|0|23572793|16|0|5|1
4543|2563|col|MICH|2000|12|16.2|7|1|0.6|0.3|0|2003|83.3|80|1|35357623|8|8|2|2
4544|2564|col|MICH|2000|3|14.3|2.8|3.5|1.1|0.2|0|2005|82.6|75|1|88865146|4|16|3|2
4545|2565|col|MICH|2000|24|11.4|5.9|1.2|0.7|1.4|0|2002|81|82|0|10005611|10|0|3|2
4546|2566|col|MICH|2000|16|11.5|6.2|0.5|0.5|1.3|0|2007|79.5|82|0|10007600|17|0|2|0
4547|2567|col|MICH|2000|6|13.1|4.3|1.3|1|0.3|0|2004|79.3|78|1|35332233|7|10|3|2
4548|1681|col|MICH|2000|24|6|5|0.9|0.8|2.9|0|2008|77.9|82|0|00002702|9|3|5|2
4549|2568|col|MICH|2000|24|7.1|5.4|0.9|0.9|1.6|0|2005|76.3|82|0|00002711|15|1|4|2
4550|2569|col|MICH|2000|6|7.4|4.3|1.6|1|0.3|0|2010|73.1|76|0|01110110|5|22|3|2
4551|2570|col|MICH|2000|16|8.1|3.8|0.4|0.6|1|0|2006|71.7|83|0|00002401|9|11|2|2
4552|2571|col|MICH|2000|3|6.8|2.2|2.5|1.1|0|0|2010|70.9|75|0|21320120|2|23|3|2
4553|2572|col|MICH|2000|12|7.5|2.5|1.1|0.4|0.1|0|2005|66.6|80|0|00010000|2|20|1|2
4554|2573|col|MICH|2010|1|18.6|3.2|6.7|1.6|0.5|0|2013|90.5|72|1|99977489|4|11|5|1
4555|2574|col|MICH|2010|1|12.9|4.5|7.9|1|0.1|0|2020|88|72|1|86826154|8|9|3|0
4556|2575|col|MICH|2010|6|16.5|5.3|4.9|1|0.2|0|2016|87.7|79|1|78998388|8|13|3|1
4557|2576|col|MICH|2010|1|15|4|6.7|1|0|0|2011|87.6|76|0|53552167|14|5|3|0
4558|2577|col|MICH|2010|1|15.5|4.8|5|1.1|0|0|2017|86.6|72|1|99947267|6|19|3|0
4559|2578|col|MICH|2010|6|17.5|2.9|3.3|0.6|0.3|0|2014|84.4|78|1|89787037|6|17|2|2
4560|2579|col|MICH|2010|16|11.6|6.7|1.1|1|1.8|0|2020|83.1|85|0|11118811|10|7|4|2
4561|2580|col|MICH|2010|24|14.6|7.1|0.8|1|0.5|0|2018|82.9|83|1|35328734|10|13|3|1
4562|2581|col|MICH|2010|6|14.5|4.7|2.4|0.7|0.4|0|2013|82.4|77|1|57654234|6|14|3|2
4563|2582|col|MICH|2010|3|13|5.5|2.4|0.7|0.6|0|2018|82.2|78|0|22341432|13|8|3|2
4564|2583|col|MICH|2010|3|13|4.5|3|0.9|0.1|0|2017|81.6|78|1|65665143|6|12|3|2
4565|2584|col|MICH|2010|3|12.9|3.9|3.2|0.9|0.2|0|2018|81.5|76|1|76755134|6|15|3|2
4566|2585|col|MICH|2010|14|13.1|4.4|1.2|0.9|0.3|0|2014|79|78|0|01130120|5|9|3|1
4567|2586|col|MICH|2010|14|11.2|3.5|1.8|0.6|0.2|0|2016|76|79|1|47432015|1|23|2|3
4568|2569|col|MICH|2010|6|8.9|5.8|1.6|0.6|0.1|0|2011|75.2|76|1|35411203|6|23|2|2
4569|2587|col|MICH|2010|12|9.2|5.4|0.5|0.6|0.5|0|2011|73.9|80|0|00010400|17|0|2|2
4570|2381|col|MICH|2020|16|18.6|8.6|2.3|0.5|1.5|0|2022|89.3|85|0|54379938|13|5|3|2
4571|2588|col|MICH|2020|24|13.2|9.7|3.6|0.7|1.4|0|2025|88.2|83|1|26759946|9|10|3|2
4572|2589|col|MICH|2020|4|15.1|6.8|3.2|1.1|1.2|0|2026|87.5|81|1|68888776|5|15|5|2
4573|2590|col|MICH|2020|3|16.3|3.7|4.7|1.1|0|0|2024|86.1|75|1|98987167|5|13|3|2
4574|2591|col|MICH|2020|16|12.1|6.8|2.4|0.4|2.6|0|2026|85.8|86|0|12238812|18|1|4|2
4575|2592|col|MICH|2020|24|16.6|7|1.1|0.5|1.4|0|2025|85.7|84|0|42139713|16|3|3|2
4576|2593|col|MICH|2020|24|14.8|7.1|2.7|0.6|0.8|0|2024|85.5|82|1|26648734|9|8|2|2
4577|2594|col|MICH|2020|14|12.5|6.5|3|1.3|1|0|2021|85.3|82|1|56777765|7|12|5|2
4578|2595|col|MICH|2020|2|14|4.5|2.9|1.3|0.7|0|2023|84.3|76|1|66764464|8|11|4|0
4579|2596|col|MICH|2020|16|13.1|7.3|1.2|0.7|1.1|0|2026|83.1|81|0|21118721|17|3|3|2
4580|2597|col|MICH|2020|3|10.5|2.7|5.9|0.9|0.2|0|2026|82.4|75|1|76856033|6|17|3|2
4581|2598|col|MICH|2020|3|12.8|3.7|2.9|1.2|0.1|0|2022|81.1|72|1|76743145|5|13|3|2
4582|2599|col|MICH|2020|1|11.3|3.5|4.1|1|0.1|0|2025|81|75|1|86716134|4|16|3|2
4583|2600|col|MICH|2020|12|12.4|4.5|1.5|0.6|0.4|0|2024|78.4|79|1|35333214|6|15|2|2
4584|1853|col|MICH|2020|16|9|7.2|0.6|0.5|1.4|0|2024|78.3|83|0|00006701|16|0|3|2
4585|2601|col|MICH|2020|3|9.6|4.1|2.4|0.9|0.4|0|2024|77.3|75|1|55523224|5|19|3|2
4586|2602|col|MICH|LEG|24|19.2|10.1|2.5|1.4|2.5|0|1993|92.4|82|0|74489999|11|0|6|1
4587|2603|col|MICH|LEG|28|20.8|8.9|2.4|1.5|0.7|0|1994|90.7|81|0|84499899|8|0|4|2
4588|2604|col|MICH|LEG|24|16.2|10.1|2.6|1.3|1.4|0|1998|89.8|80|0|54459997|16|0|4|2
4589|2605|col|MICH|LEG|7|19.9|5.7|3.9|1.2|0.2|0|1994|89.1|80|1|88998499|7|11|4|3
4590|2606|col|MICH|LEG|3|20.7|4.1|2.3|1.2|0.2|0|1999|87|75|1|76683278|6|6|4|2
4591|2607|col|MSU|2000|24|17.5|9.1|1.6|1|0.9|0|2006|88.1|83|0|53259955|15|1|3|0
4592|2608|col|MSU|2000|3|16.8|3.1|5.3|1.1|0.1|0|2002|86.9|75|1|86896168|6|8|3|2
4593|2609|col|MSU|2000|3|18.1|2.8|4.3|0.8|0.3|0|2007|86.3|75|1|99987048|5|19|3|2
4594|2610|col|MSU|2000|2|19.3|4.1|2.5|0.7|0.3|0|2006|85.8|77|1|89786147|7|14|3|0
4595|2611|col|MSU|2000|3|17.2|4.4|2.7|1.5|0.1|0|2006|85.6|76|1|88885486|6|12|4|2
4596|2612|col|MSU|2000|1|14.7|2.1|4.6|1|0.2|0|2009|83.8|73|1|86835044|8|8|3|1
4597|2613|col|MSU|2000|28|9.9|7.7|3|1.2|0.9|0|2010|83.8|78|0|12443762|12|1|6|3
4598|2614|col|MSU|2000|3|13.7|3.6|3.7|1.5|0.2|0|2003|83.8|75|1|76864375|6|10|4|2
4599|2615|col|MSU|2000|12|14|6.1|1.6|0.9|0.5|0|2008|82.6|80|0|02253532|17|3|2|2
4600|2616|col|MSU|2000|16|9.1|8.2|1.8|1.1|0.9|0|2008|81.5|82|0|01216830|14|1|3|2
4601|2617|col|MSU|2000|14|13.2|5.6|1.7|1|0.2|0|2005|81.1|78|0|11241342|8|8|3|0
4602|2618|col|MSU|2000|3|6.4|2.6|5.5|1.2|0|0|2007|77.7|74|0|31531131|9|7|3|2
4603|2619|col|MSU|2000|6|10.7|3.7|2|0.8|0.2|0|2004|76.6|78|1|35432023|5|13|3|2
4604|2620|col|MSU|2000|3|11.3|4.7|0.8|0.7|0.1|0|2010|75.4|77|1|34210112|7|11|2|2
4605|2621|col|MSU|2000|3|8.2|2.8|2|0.4|0.1|0|2010|70.6|75|1|45311003|4|18|2|2
4606|2622|col|MSU|2010|6|19.2|7.5|7.8|1|0.2|0|2016|92.5|76|1|99998699|3|17|3|2
4607|2613|col|MSU|2010|28|16.2|10.6|3.8|1.5|1|0|2012|90.9|78|1|58999998|9|9|6|3
4608|2623|col|MSU|2010|1|18.8|3|7.5|1|0.1|0|2019|90.1|73|1|99967069|7|13|3|1
4609|2624|col|MSU|2010|28|13.7|10.3|3|1.2|2.1|0|2020|89.8|80|0|44478984|11|5|5|2
4610|2625|col|MSU|2010|12|16.9|8.3|2.1|0.7|1.5|0|2017|88.3|79|1|58678857|10|13|3|3
4611|2626|col|MSU|2010|8|11.9|9.1|1.7|1.2|1.7|0|2015|86.1|78|0|22215861|16|0|5|1
4612|2627|col|MSU|2010|7|16.7|4|2.7|1.8|0.4|0|2014|86|76|1|89885588|7|16|5|2
4613|2628|col|MSU|2010|3|15.3|3.2|5.1|1|0.2|0|2015|85.7|72|1|99976146|5|16|3|2
4614|2629|col|MSU|2010|24|16.4|7.3|1.3|0.5|0.9|0|2014|85.1|82|1|35339724|5|9|2|0
4615|2612|col|MSU|2010|1|17|2.1|3.4|1|0.1|0|2011|83.8|73|1|87744046|6|10|3|1
4616|2630|col|MSU|2010|1|13.4|3.4|3.3|1.3|0.6|0|2013|83.3|73|0|44420353|9|11|4|1
4617|2631|col|MSU|2010|16|10.7|8.2|1.3|0.7|1.2|0|2016|82.1|82|0|10107810|15|0|3|1
4618|2632|col|MSU|2010|24|13.9|6.5|0.4|0.3|1.5|0|2017|82|80|0|20007601|19|0|3|2
4619|2633|col|MSU|2010|24|7.9|8.9|2.3|0.7|1.3|0|2019|81.9|78|1|15504837|8|20|3|2
4620|2634|col|MSU|2010|3|9.8|3|2.1|0.6|0.1|0|2019|74|77|1|55423003|3|21|2|2
4621|2635|col|MSU|2010|3|3.5|2.5|3.6|0.4|0.1|0|2017|67|70|0|10310000|5|11|2|2
4622|2636|col|MSU|2020|3|15.2|2.4|9.4|1.3|0|0|2026|89.8|75|0|54682176|7|9|4|2
4623|2637|col|MSU|2020|4|15.4|5.6|3.6|1.3|1.3|0|2021|87.8|77|0|24584686|10|7|5|2
4624|2638|col|MSU|2020|3|18.4|2.9|2.8|1.9|0.1|0|2024|86.2|75|1|98884487|5|10|5|2
4625|2639|col|MSU|2020|3|12.9|3.7|5.9|0.9|0.3|0|2023|85.3|75|0|43562144|8|6|3|2
4626|2640|col|MSU|2020|24|12.5|8.9|1.3|0.6|0.7|0|2026|83|82|1|25318816|8|15|2|2
4627|2641|col|MSU|2020|24|14.4|7|1.8|0.4|0.2|0|2023|82.4|81|1|37527524|7|16|1|2
4628|2642|col|MSU|2020|8|11.1|7.1|1.5|0.6|1|0|2026|81.1|83|0|10115710|16|0|2|2
4629|2643|col|MSU|2020|12|12.7|5.7|1.9|0.5|0.3|0|2024|80.2|79|0|01242312|12|6|1|2
4630|2644|col|MSU|2020|24|9.3|6.3|0.3|0.9|2.2|0|2022|80.1|83|0|10004812|11|5|5|2
4631|2645|col|MSU|2020|12|12|5.4|1.2|0.5|0.8|0|2026|79.2|80|0|01022400|13|8|2|2
4632|2646|col|MSU|2020|2|12.8|3.5|1.5|0.8|0.3|0|2025|78.1|76|0|12120110|6|15|3|2
4633|2647|col|MSU|2020|3|9.1|1.9|3.7|0.8|0.2|0|2025|76|75|0|22330011|4|15|3|2
4634|2648|col|MSU|2020|12|11.6|3.8|1.1|0.7|0.3|0|2022|75.9|79|1|35322115|5|18|2|2
4635|2649|col|MSU|2020|7|9.3|3.5|1.5|0.5|0.5|0|2022|73.6|77|0|01010100|5|13|2|3
4636|2650|col|MSU|2020|16|5.1|6.1|0.5|0.3|0.8|0|2023|69.1|81|0|00003500|19|0|2|2
4637|2651|col|MSU|LEG|7|17|7.9|7.4|1.7|0.2|0|1978|92.1|81|1|99998899|7|13|5|2
4638|2652|col|MSU|LEG|3|25.6|4|3|1.4|0|0|1995|90.4|73|1|87893289|6|5|4|1
4639|2653|col|MSU|LEG|6|16.8|6|1.3|1.2|0.3|0|2000|84.5|79|1|55464563|8|8|4|3
4640|2654|col|ND|2000|12|18.9|10.5|2.6|1.1|2.8|0|2002|92.5|80|0|14498989|12|0|6|1
4641|2655|col|ND|2000|8|23.3|11.8|2.1|0.9|0.9|0|2009|92.5|80|0|84369979|9|1|3|1
4642|2656|col|ND|2000|3|18.7|3.8|6.9|1.8|0.2|0|2003|90.8|75|1|98997599|6|7|5|2
4643|2657|col|ND|2000|3|17.7|3.8|6.4|1.6|0.1|0|2006|89.6|74|1|99997399|4|14|4|1
4644|2658|col|ND|2000|3|14.2|5|6.7|2.1|0.2|0|2005|89.3|75|1|98987698|6|13|6|2
4645|2659|col|ND|2000|24|14.2|9.2|1.2|0.4|1.8|0|2004|86.1|82|0|21118912|12|0|3|2
4646|2660|col|ND|2000|6|19.5|4.7|1.6|1.1|0.1|0|2003|85.5|78|1|55584265|5|7|3|2
4647|2661|col|ND|2000|3|17.1|4.9|1.8|1.6|0.3|0|2007|85.3|75|1|89763578|6|16|5|2
4648|2662|col|ND|2000|8|12.6|8|1.7|0.8|1.5|0|2007|84.9|81|0|22216832|13|7|3|2
4649|2663|col|ND|2000|6|14.4|4.9|2.9|1.7|0.2|0|2002|84.6|78|1|66875685|7|9|5|2
4650|2664|col|ND|2000|3|8|5.1|5.8|1.8|0.2|0|2008|83.8|71|0|43641572|8|8|5|2
4651|2665|col|ND|2000|3|15.3|2.8|2.4|1.1|0.2|0|2007|81.9|75|1|99765148|6|23|3|2
4652|2666|col|ND|2000|3|15|2.6|3.4|0.6|0.1|0|2009|81.7|73|1|99855015|3|22|2|2
4653|2667|col|ND|2000|3|11.1|3.5|1.4|0.8|0.7|0|2009|77|80|1|57423318|3|23|3|2
4654|2668|col|ND|2000|12|6.1|5.2|2.5|0.8|0.4|0|2008|74.3|81|0|00231310|13|0|2|2
4655|2669|col|ND|2000|16|4.9|2.8|0.6|0.2|0.2|0|2009|60.4|83|1|04100003|1|22|1|1
4656|2670|col|ND|2010|4|19.7|10.1|0.9|1.7|2.2|0|2018|91.5|78|0|24275995|16|6|7|0
4657|2671|col|ND|2010|24|16.2|12.7|1.7|1.3|0.7|0|2020|89.5|81|0|54349984|11|8|4|2
4658|2672|col|ND|2010|3|16.5|3|6.7|1.7|0.5|0|2015|89.5|76|0|64793498|6|12|5|2
4659|2673|col|ND|2010|1|18.4|3.9|4.3|1.2|0.1|0|2011|87.5|75|1|99967289|6|16|3|2
4660|2674|col|ND|2010|1|15.8|3.5|4.7|1.2|0.3|0|2016|86.3|73|1|97845267|8|12|4|0
4661|2675|col|ND|2010|3|16.3|2.4|5.5|1|0.1|0|2018|86.2|72|1|99987057|4|21|3|2
4662|2676|col|ND|2010|16|14|10.7|1.1|0.6|1.1|0|2016|86|82|0|21119922|17|0|2|2
4663|2677|col|ND|2010|7|13.8|7.1|3|1|0.6|0|2014|85.5|77|1|78866667|7|19|4|2
4664|2678|col|ND|2010|24|13.1|10.1|0.8|0.7|1.2|0|2013|84.9|82|0|20018911|18|0|3|0
4665|2679|col|ND|2010|24|11.2|7.4|2.1|0.8|1.9|0|2011|84.6|80|1|26517737|9|16|4|2
4666|2680|col|ND|2010|3|13.9|2.8|4.9|1.2|0.2|0|2014|84.5|74|1|88875155|5|14|4|2
4667|2681|col|ND|2010|3|15.3|2.8|3|1|0.1|0|2018|82.4|75|1|88765045|5|16|3|2
4668|2682|col|ND|2010|3|13.1|3.9|3.3|1.2|0.1|0|2017|82.2|78|1|76765265|5|14|3|2
4669|2683|col|ND|2010|24|14.5|4.1|0.9|0.9|1.1|0|2017|81.5|80|1|47316528|4|18|3|2
4670|2684|col|ND|2010|3|9.5|5.7|1.7|0.9|0.4|0|2012|77.6|80|0|11220420|7|12|3|2
4671|2685|col|ND|2010|3|8|4.3|3.2|1.1|0.2|0|2018|77.2|78|0|22441241|5|16|3|2
4672|2686|col|ND|2020|3|21.3|3.6|3|1.7|0.1|0|2025|88.4|75|1|98895498|7|9|5|2
4673|2687|col|ND|2020|3|14.6|3.2|5.8|0.7|0.3|0|2021|85.8|75|1|99877035|4|18|3|2
4674|2688|col|ND|2020|12|16.2|4|2.6|0.5|0.3|0|2026|83|80|0|12284125|14|2|1|2
4675|2689|col|ND|2020|24|13.7|7.2|1.3|0.4|0.7|0|2023|82.2|82|1|25318716|10|17|2|2
4676|2690|col|ND|2020|24|12.5|6.9|1.7|0.7|0.7|0|2022|82.1|82|0|11116621|14|0|2|2
4677|2691|col|ND|2020|7|14.4|3.7|2.4|1.3|0.1|0|2022|82|76|0|33360263|8|13|4|1
4678|2692|col|ND|2020|12|15.1|5.3|1.8|0.6|0.1|0|2025|81.7|80|0|01263223|10|4|2|2
4679|2693|col|ND|2020|24|10.7|5.5|1.3|0.7|1.9|0|2021|81.2|83|0|10005701|14|0|4|2
4680|2694|col|ND|2020|2|12.3|4|2.5|1.3|0.4|0|2023|81.2|77|1|67754357|5|18|4|0
4681|2695|col|ND|2020|3|11.3|5.1|2|0.8|0.3|0|2023|79|78|1|55533223|6|12|3|2
4682|2696|col|ND|2020|3|14|3|1.6|0.6|0.2|0|2025|78.3|75|1|68422005|3|20|2|2
4683|2697|col|ND|2020|3|7.7|4.5|0.6|0.7|0.3|0|2024|70.4|75|1|24200103|5|16|3|2
4684|2698|col|ND|2020|12|6.1|5.9|0.5|0.4|0.6|0|2025|69.9|80|0|00000500|15|4|1|2
4685|2699|col|ND|2020|3|5.4|4|0.6|0.9|0.2|0|2024|66.3|75|0|00000100|4|16|3|2
4686|2700|col|ND|2020|3|4.7|3.2|1.7|0.6|0.1|0|2026|65.5|75|0|00100000|3|17|2|2
4687|2701|col|ND|LEG|24|22.7|10.3|1.6|1.4|1|0|2000|91.8|83|0|74379988|7|0|4|1
4688|2702|col|ND|LEG|14|22.4|8.2|2.3|1.4|0.5|0|1994|90.9|80|1|79898899|11|9|4|1
4689|2703|col|ND|LEG|28|23.2|8.3|2.4|0.6|0.6|0|1998|90.7|81|1|46699859|5|6|2|3
4690|2704|col|NOVA|2000|7|20.5|5.8|3|1.4|0.6|0|2006|89.4|76|1|99997599|5|15|5|2
4691|2705|col|NOVA|2000|12|16.1|7.5|1.2|1.2|1.2|0|2009|86.5|80|0|12266763|8|0|4|3
4692|2706|col|NOVA|2000|6|17.8|4.7|2.4|1.4|0.3|0|2002|86.1|78|1|67785487|7|7|4|2
4693|2707|col|NOVA|2000|24|17.4|7.2|0.9|0.9|0.9|0|2007|85.9|82|1|36439745|7|11|3|2
4694|2708|col|NOVA|2000|3|18.2|2.7|3.3|1.5|0.1|0|2010|85.9|74|1|98885277|7|15|4|2
4695|2709|col|NOVA|2000|24|10.4|9.9|2.4|1.1|1.4|0|2002|85.7|82|0|12327952|10|0|4|2
4696|2710|col|NOVA|2000|24|13.7|8.6|1.8|1|0.9|0|2002|85.5|82|0|32238842|11|0|3|2
4697|2711|col|NOVA|2000|2|17.3|3.8|2.7|0.9|0.2|0|2004|84.5|74|1|66673046|8|8|3|1
4698|2712|col|NOVA|2000|3|11|4.3|3.7|2.3|0.2|0|2006|83.6|72|0|32540572|14|2|6|2
4699|2713|col|NOVA|2000|3|13.3|2.8|3.9|1.3|0.2|0|2010|82.7|73|1|76853254|7|10|4|2
4700|2714|col|NOVA|2000|3|10.4|2.7|3.9|1.6|0.2|0|2002|80.5|75|0|32440352|9|0|5|2
4701|2715|col|NOVA|2000|3|11.8|2.4|3.8|0.9|0.1|0|2007|79.7|75|1|77745025|3|20|3|2
4702|2716|col|NOVA|2000|24|10.5|7|1|1|0.5|0|2010|79.3|80|0|10103620|18|0|3|2
4703|2717|col|NOVA|2000|3|7.1|4.9|3.1|1.1|0.5|0|2009|77.5|77|0|22331340|10|9|4|2
4704|2718|col|NOVA|2000|24|5.5|6.3|0.6|0.8|1.4|0|2006|73.8|82|0|00003701|10|0|3|2
4705|2719|col|NOVA|2000|3|9.5|4|0.9|0.7|0.4|0|2010|73.4|77|1|35201105|5|21|3|2
4706|2720|col|NOVA|2010|14|18.7|6.4|2.9|1.6|0.3|0|2017|88.5|77|1|79998699|11|13|5|2
4707|2721|col|NOVA|2010|14|17.7|5.3|1.9|1.5|1.1|0|2018|87.3|78|1|79787688|8|16|5|4
4708|2722|col|NOVA|2010|3|18.9|3.1|4.6|0.9|0|0|2018|87.1|74|1|98896059|5|13|3|3
4709|2723|col|NOVA|2010|1|17.6|3.8|4.6|1|0|0|2012|86.8|74|0|64551168|7|12|3|1
4710|2724|col|NOVA|2010|3|18.6|3.9|3.8|0.8|0.2|0|2019|86.7|75|1|99887059|7|17|3|2
4711|2713|col|NOVA|2010|3|15.6|2.8|4.8|1.5|0.1|0|2011|85.9|73|0|54681276|6|13|4|2
4712|2725|col|NOVA|2010|3|15.1|3.7|4.5|1.2|0.1|0|2020|85.3|73|1|98976166|2|17|3|1
4713|2726|col|NOVA|2010|28|16.5|6.1|2.1|0.7|0.5|0|2019|85|78|1|47677445|6|15|2|2
4714|2727|col|NOVA|2010|12|16.1|4.7|2.4|0.8|0.4|0|2020|84|80|1|68787246|6|15|2|2
4715|2728|col|NOVA|2010|3|14.4|6.1|1.6|1.3|0.6|0|2014|83.9|77|1|78653568|8|20|4|2
4716|2729|col|NOVA|2010|2|14.3|3.6|2.6|1.3|0.5|0|2014|83|78|1|78775367|8|17|4|1
4717|2730|col|NOVA|2010|12|14.1|6.1|1.4|0.9|0.6|0|2014|82.6|79|0|01143542|16|3|2|2
4718|2731|col|NOVA|2010|3|12.5|2.9|4.2|1.4|0|0|2016|82.3|75|1|87865267|5|17|4|2
4719|2732|col|NOVA|2010|16|10|7.5|1.7|0.8|1.5|0|2016|82.3|83|0|01117811|19|0|3|2
4720|2733|col|NOVA|2010|12|13.6|3.9|2.2|0.8|0.4|0|2016|80.8|78|1|58654237|7|22|2|2
4721|2734|col|NOVA|2010|24|11.3|8.2|0.5|0.5|0.8|0|2012|80|82|0|10006800|14|0|2|2
4722|2735|col|NOVA|2020|12|23.3|5.1|1.9|0.8|0.3|0|2025|88.5|80|1|79698357|7|14|2|2
4723|2736|col|NOVA|2020|24|15.7|8.5|2.2|1|0.6|0|2021|86.8|81|0|43348865|12|8|3|1
4724|2737|col|NOVA|2020|24|12.4|10.3|2|0.8|0.5|0|2026|84.9|82|0|11227932|20|0|2|2
4725|2738|col|NOVA|2020|3|12.2|3|5.3|1.9|0.1|0|2026|84.8|75|0|43661473|8|9|5|2
4726|2739|col|NOVA|2020|3|15.3|7|1.5|1.3|0.3|0|2025|84.6|75|1|67542666|8|14|4|2
4727|2725|col|NOVA|2020|3|14|3.3|4.6|1|0|0|2021|83.8|73|1|87865045|2|17|3|2
4728|2740|col|NOVA|2020|3|14.8|4.8|2.3|1|0.4|0|2022|83.2|76|1|78754255|5|16|3|2
4729|2741|col|NOVA|2020|3|14.2|4.5|2.5|1|0.1|0|2023|82.1|76|1|77754145|4|18|3|2
4730|2742|col|NOVA|2020|3|13.7|5.4|1.6|1.2|0.3|0|2026|81.9|75|1|67532346|7|16|4|2
4731|2743|col|NOVA|2020|4|12|6.4|2.5|0.6|0.3|0|2021|81.4|78|1|35544433|10|11|2|2
4732|2744|col|NOVA|2020|3|9.3|1.9|4.7|0.8|0.2|0|2025|78.2|75|1|76735013|4|16|3|2
4733|2745|col|NOVA|2020|3|11.1|2.4|2.4|1|0.3|0|2025|77.2|75|1|55532123|7|14|3|2
4734|2746|col|NOVA|2020|12|9.7|4.7|1.4|0.9|0.4|0|2023|76.1|79|1|25322224|7|14|2|2
4735|2747|col|NOVA|2020|3|8.4|2.3|2.4|0.9|0.2|0|2024|73.1|75|0|11220010|6|10|3|2
4736|2748|col|NOVA|LEG|24|20.8|9.8|2.6|0.9|1.8|0|2001|91.9|82|0|74489979|16|0|4|1
4737|2749|col|NOVA|LEG|3|20.4|7.1|3.5|2.4|0.4|0|1996|91.2|77|1|98996899|7|6|7|1
4738|2750|col|NOVA|LEG|3|17.1|5|3.8|1.8|0.4|0|1997|87.9|77|1|87896698|6|8|5|2
4739|2751|col|NOVA|LEG|28|16.9|6|2.1|1.8|1|0|1997|87.6|82|1|47798885|9|8|5|3
4740|2752|col|ORE|2000|4|21.2|6.9|4.5|1.3|0.2|0|2004|91|79|1|77998699|8|6|4|0
4741|2753|col|ORE|2000|3|19.7|3.1|6.6|1.9|0.1|0|2003|90.8|74|1|98996499|5|7|5|2
4742|2754|col|ORE|2000|7|18.6|5.1|3.2|1.8|0.5|0|2002|88.6|76|1|88896698|8|7|5|2
4743|2755|col|ORE|2000|1|17.7|4.3|4.3|1.4|0.2|0|2007|87.7|72|1|99956388|7|14|4|2
4744|2756|col|ORE|2000|24|15.2|9.2|2.8|0.9|0.3|0|2008|87|82|1|37759866|10|14|2|2
4745|2757|col|ORE|2000|2|16.3|4.8|2.1|0.6|0.8|0|2008|84.2|78|1|67565435|11|12|3|1
4746|2758|col|ORE|2000|3|10.3|2.6|4.3|2|0.1|0|2010|81.7|72|0|43540362|6|7|5|2
4747|2759|col|ORE|2000|3|14.1|4.6|1.7|1|0.2|0|2007|81|75|1|55532133|9|12|3|2
4748|2760|col|ORE|2000|6|12.5|4.9|1.8|0.7|0.7|0|2004|80.4|78|0|01131321|12|0|3|2
4749|2761|col|ORE|2000|3|15.4|2.5|1.8|1|0.1|0|2009|80.3|66|1|88542026|4|20|3|2
4750|2762|col|ORE|2000|6|12.6|4.3|2.9|0.7|0|0|2004|80.2|78|1|45653132|5|11|2|2
4751|2763|col|ORE|2000|24|7.2|6.6|2.3|1.3|0.4|0|2009|78.1|78|0|01301650|10|3|3|2
4752|2764|col|ORE|2000|16|9|4.9|0.1|0.6|1.3|0|2010|74.6|82|0|00003601|17|0|3|2
4753|2765|col|ORE|2000|3|9.9|3.7|0.8|1.1|0.2|0|2009|73.8|77|0|00010210|6|7|3|2
4754|2766|col|ORE|2000|3|6.8|1.7|2|0.7|0.1|0|2009|67.8|74|0|10100000|4|17|2|2
4755|2767|col|ORE|2010|3|20.5|4.3|5.5|1.5|0|0|2020|90.3|73|1|99997399|5|15|4|3
4756|2768|col|ORE|2010|1|20.7|4.4|3.8|1.1|0|0|2015|88.4|74|1|99966179|5|14|3|1
4757|2769|col|ORE|2010|24|10.9|8.8|1.8|1.3|2.3|0|2017|86.5|80|0|22216961|16|1|6|0
4758|2770|col|ORE|2010|14|16.7|5.4|3.1|1.1|0.4|0|2016|86.3|79|1|57797377|6|9|5|2
4759|2771|col|ORE|2010|3|16.7|3.8|3.3|1.4|0.1|0|2012|85.4|76|1|99886387|5|14|4|2
4760|2772|col|ORE|2010|30|12.1|7.4|0.4|0.8|2.9|0|2016|84.9|80|1|25224817|12|12|6|2
4761|2763|col|ORE|2010|24|15.9|6.7|1.5|1.1|0.3|0|2011|84.5|78|0|42227563|12|5|3|2
4762|2773|col|ORE|2010|24|9.4|10|1.4|2|0.7|0|2013|84|79|0|11204971|21|0|5|2
4763|2774|col|ORE|2010|24|13.2|7.7|1.6|1.1|0.7|0|2014|84|80|1|36527755|9|13|3|2
4764|2775|col|ORE|2010|12|14.8|5.1|2.3|1.4|0.3|0|2016|84|78|0|13373573|10|5|3|2
4765|2776|col|ORE|2010|12|13.6|5.6|2.2|0.6|0.4|0|2012|81.9|78|1|35544333|9|13|2|2
4766|2777|col|ORE|2010|7|13.4|4.3|2|0.8|0.2|0|2016|80.1|76|1|56533123|6|15|3|1
4767|2778|col|ORE|2010|3|11|3.7|2.3|1.4|0.2|0|2020|79|77|1|55643355|7|10|4|2
4768|2766|col|ORE|2010|3|12.2|2.5|2.7|1|0.2|0|2012|78.8|74|1|77633025|5|18|3|2
4769|2779|col|ORE|2010|12|10.6|3.9|1.4|0.8|0.4|0|2019|76|81|1|25322214|6|15|2|2
4770|2780|col|ORE|2010|3|7|1.8|4.7|1.1|0.1|0|2014|75.9|69|0|31430021|7|10|3|2
4771|2781|col|ORE|2020|16|17|9.2|1.6|1.7|1.9|0|2024|90|83|0|63369985|19|0|6|0
4772|2782|col|ORE|2020|16|16.8|6.9|2.6|0.9|1.8|0|2026|88.6|83|0|54469857|9|12|4|2
4773|2783|col|ORE|2020|15|17.1|4.6|2.7|1.9|0.8|0|2021|87.4|77|1|89887798|5|15|6|1
4774|2784|col|ORE|2020|4|17.1|5.4|2.3|1.5|0.6|0|2021|86.6|78|1|67787686|13|9|5|1
4775|2785|col|ORE|2020|3|16.6|4.6|3.3|1.6|0.2|0|2024|86.4|75|1|98885587|6|14|5|2
4776|2786|col|ORE|2020|24|13.3|7.4|2|1|1.3|0|2026|85.3|82|0|33338742|10|12|4|2
4777|2778|col|ORE|2020|3|12.2|3.6|5.1|1.5|0.1|0|2023|84.3|77|1|86976376|6|14|4|2
4778|2787|col|ORE|2020|3|12|2.9|3.4|1.3|0.1|0|2022|80.6|75|0|32450252|6|8|4|2
4779|2788|col|ORE|2020|3|13.7|2.9|2.7|1|0|0|2025|80.2|75|1|76653034|5|15|3|2
4780|2789|col|ORE|2020|3|10.5|3.4|3|1.8|0.1|0|2025|80|75|0|32440461|7|10|5|2
4781|2790|col|ORE|2020|3|10|6|1.6|0.6|0.5|0|2021|77.8|78|1|35312414|8|14|3|2
4782|2791|col|ORE|2020|3|10.8|2.6|2.1|1.3|0.1|0|2022|76.7|75|1|55522236|4|14|4|2
4783|1910|col|ORE|2020|12|10.1|5.3|0.8|0.7|0.3|0|2022|75.2|80|0|01011300|6|18|2|2
4784|2792|col|ORE|2020|3|7.6|3.6|1.8|0.8|0.1|0|2024|71.6|75|1|34311003|4|14|3|2
4785|2793|col|ORE|2020|3|7.2|3.6|1.8|0.6|0.3|0|2023|71.1|75|0|10100000|6|14|2|2
4786|2794|col|ORE|2020|3|6.1|2.7|1.1|0.7|0.1|0|2024|65.7|75|1|24200003|3|16|2|2
4787|2795|col|OSU|2000|6|20.4|9.2|6|1.7|0.9|0|2010|93.5|78|0|54797899|5|4|6|4
4788|2796|col|OSU|2000|16|15.7|9.6|0.7|0.6|3.3|0|2007|89.3|84|0|31029912|19|0|5|0
4789|2797|col|OSU|2000|3|18.3|4|4.4|1.8|0.1|0|2003|88.4|75|1|97995499|6|7|5|2
4790|2798|col|OSU|2000|3|15|2.9|5.9|1.3|0|0|2008|86.4|75|1|99987278|4|20|4|2
4791|2799|col|OSU|2000|1|11.3|3.4|6.1|2.2|0.3|0|2007|86.3|73|0|53621573|10|7|6|2
4792|2800|col|OSU|2000|24|15.3|8|0.6|0.9|1.1|0|2006|84.9|82|0|31028832|16|0|3|2
4793|2801|col|OSU|2000|3|14.4|5.6|3.1|1.1|0.3|0|2010|84.6|78|1|76775374|7|9|3|2
4794|2802|col|OSU|2000|3|16.1|4.1|3.3|0.9|0.1|0|2002|84.3|75|1|76774156|6|8|3|2
4795|2803|col|OSU|2000|3|12.2|4.3|3.1|2.3|0.2|0|2006|83.7|75|1|88855679|5|21|6|2
4796|2804|col|OSU|2000|16|14.4|6.7|0.5|0.4|1.8|0|2008|83.5|84|0|31019701|15|4|3|2
4797|2805|col|OSU|2000|6|12.6|4.5|3|1.6|0.5|0|2010|83.4|77|1|56764575|9|11|5|2
4798|2806|col|OSU|2000|3|10.1|7|1.5|0.8|0.6|0|2006|79.5|75|1|35311514|12|11|3|2
4799|2807|col|OSU|2000|3|11.2|3.6|2.5|1|0.3|0|2009|78.7|78|1|88745138|4|23|3|2
4800|2808|col|OSU|2000|3|12.7|3.6|1.3|0.9|0.3|0|2007|77.9|75|1|45321113|7|17|3|2
4801|2809|col|OSU|2000|12|10.3|6.5|0.8|0.3|0.7|0|2004|76.9|80|0|00011600|10|0|2|2
4802|2810|col|OSU|2000|12|9.6|5.9|1.3|0.6|0.2|0|2002|75.9|80|0|00011310|9|0|2|2
4803|2811|col|OSU|2010|3|19.3|5.7|5|1.6|0.3|0|2015|90.4|75|1|99998599|4|14|5|2
4804|2812|col|OSU|2010|12|19.8|8.7|1.6|0.9|1.6|0|2018|90|80|1|58589867|11|11|4|1
4805|2813|col|OSU|2010|24|17.5|9.2|1.2|1.2|1.1|0|2012|88.3|81|0|63249974|10|3|4|2
4806|2814|col|OSU|2010|24|14|9.3|1.9|0.7|1|0|2020|86|81|1|26528936|10|11|3|2
4807|2815|col|OSU|2010|12|19.8|5.9|1.3|0.5|0.3|0|2013|85.6|78|1|47467435|8|11|1|2
4808|2816|col|OSU|2010|14|14.3|6.4|2|1.1|0.5|0|2017|84|76|0|12352553|13|3|4|3
4809|2817|col|OSU|2010|3|9.8|3.6|4.7|2.5|0.1|0|2014|83.6|74|0|42551572|10|7|6|2
4810|2801|col|OSU|2010|3|14.5|5|2.7|0.8|0.2|0|2012|82.9|78|1|76665243|6|11|3|2
4811|2805|col|OSU|2010|6|12.1|4|3.3|1.5|0.5|0|2011|82.8|77|1|66864576|8|12|5|2
4812|2818|col|OSU|2010|3|8.5|3.6|5.9|1.7|0.1|0|2015|82.8|73|0|43641362|6|9|5|2
4813|2819|col|OSU|2010|3|12.6|3.9|3.9|1|0.2|0|2018|82.5|73|1|77844134|5|16|3|2
4814|2820|col|OSU|2010|12|14|5.3|1.5|0.6|0.4|0|2016|80.9|79|1|35444324|7|14|2|2
4815|2821|col|OSU|2010|12|10.2|3.9|1.8|1.3|0.9|0|2015|79|79|0|02231541|10|9|4|2
4816|2822|col|OSU|2010|3|11|5.1|1.5|0.8|0.1|0|2014|77.2|75|1|45311213|7|16|3|2
4817|2823|col|OSU|2010|12|8.6|4.1|1.8|0.6|0.4|0|2019|74.1|78|1|25311114|6|15|2|2
4818|2824|col|OSU|2010|3|9.4|2.1|1|0.8|0.1|0|2017|70.2|74|1|35200003|3|16|3|2
4819|2825|col|OSU|2020|8|19.4|7.9|2.5|0.6|2.6|0|2022|91|78|1|47659869|13|9|4|0
4820|2826|col|OSU|2020|1|19.9|5.1|3.9|1.1|0.2|0|2026|88.7|74|1|98865279|9|12|3|2
4821|2827|col|OSU|2020|14|16.3|5.4|1.2|0.5|0.4|0|2023|82.4|78|1|46344324|3|12|2|2
4822|2828|col|OSU|2020|3|16.4|3.4|2.9|0.4|0|0|2021|82.3|74|1|88765015|4|19|2|1
4823|2829|col|OSU|2020|3|13.5|4.6|3.1|0.8|0.2|0|2024|82.3|75|0|32350133|9|8|3|2
4824|2830|col|OSU|2020|24|13.7|6.9|1.1|0.9|0.3|0|2025|81.8|82|0|21117621|12|7|2|2
4825|2831|col|OSU|2020|3|15.7|2.4|2.8|0.7|0.1|0|2026|81.5|75|1|89765025|3|21|2|2
4826|2832|col|OSU|2020|14|15.3|5.2|1.4|0.4|0.2|0|2024|81|79|1|57445214|6|18|2|2
4827|2833|col|OSU|2020|3|13.3|4.4|1.5|1.2|0.4|0|2025|80.6|75|1|66532346|7|17|4|2
4828|2834|col|OSU|2020|24|10.8|7.5|0.8|0.6|1|0|2023|80.1|80|0|10004710|15|4|2|2
4829|2835|col|OSU|2020|12|12.3|5.2|1.8|0.7|0.4|0|2023|79.8|79|0|01232321|8|8|2|2
4830|2836|col|OSU|2020|16|6.6|6.4|0.5|0.4|2.4|0|2024|77|83|0|00005701|17|1|4|2
4831|2837|col|OSU|2020|12|8.6|5.5|1.3|0.4|0.6|0|2021|74.7|80|0|00011400|11|6|1|2
4832|2838|col|OSU|2020|3|9.7|2|1.3|0.5|0.1|0|2023|70.3|75|1|35200003|3|19|2|2
4833|2839|col|OSU|2020|3|4.3|4.2|1.7|1|0.7|0|2024|70.2|75|0|10100310|10|4|4|2
4834|2840|col|OSU|2020|3|5.7|1.9|0.4|0.5|0.2|0|2021|61|77|1|24100004|2|23|2|2
4835|2841|col|OSU|LEG|6|21.9|6.5|3|2|0.1|0|1998|90.6|78|0|44594799|10|0|5|2
4836|2842|col|OSU|LEG|3|16.9|3.9|4.3|1.9|0.1|0|1999|87.6|75|1|87995598|6|8|5|2
4837|2843|col|OU|2000|24|22.7|14.4|2.3|1.1|1.2|0|2009|93.6|81|0|74479989|11|0|4|1
4838|2844|col|OU|2000|3|12.7|3.7|6.9|1.8|0.1|0|2006|87.4|75|0|54672484|6|9|5|2
4839|2845|col|OU|2000|24|14.6|8.2|1.5|1.2|1.8|0|2005|87.3|82|0|42238853|15|0|5|2
4840|2846|col|OU|2000|3|18|2.9|2.8|1.6|0.2|0|2003|85.6|75|1|87783386|6|7|5|2
4841|2847|col|OU|2000|1|16.3|3.3|4.1|1|0|0|2010|84.9|76|0|54551057|7|13|3|1
4842|2848|col|OU|2000|24|16|7.7|1.1|0.6|0.8|0|2002|84.8|82|0|31128823|12|0|2|2
4843|2849|col|OU|2000|3|14.1|2.9|5|0.9|0|0|2010|83.9|71|1|88866034|5|14|3|2
4844|2850|col|OU|2000|12|14.6|5.8|1.6|1|0.4|0|2002|82.8|80|0|01253442|9|0|3|2
4845|2851|col|OU|2000|3|11.3|2.5|3.9|1.7|0|0|2004|81|75|1|75854366|5|12|5|2
4846|2852|col|OU|2000|3|11.4|6.2|1.7|1.1|0.5|0|2010|80.8|78|0|22230541|9|14|4|2
4847|2853|col|OU|2000|3|8.6|3|3.9|1.3|0.8|0|2009|79.9|75|1|66734345|7|16|5|2
4848|2854|col|OU|2000|4|9.6|5.8|1.3|1.3|1|0|2009|79.6|79|0|01120640|17|2|5|1
4849|2855|col|OU|2000|3|8.6|3.8|4.1|1.2|0.1|0|2003|79|75|1|65734244|5|16|3|2
4850|2856|col|OU|2000|24|11.5|6.6|0.6|0.8|0.5|0|2005|78.7|82|0|10004610|15|0|2|2
4851|2857|col|OU|2000|3|9.9|3.9|1|1.5|0.3|0|2010|75.9|77|1|45411438|4|21|4|2
4852|2858|col|OU|2000|3|7.4|4.6|1.7|1.3|0.6|0|2007|75.5|75|1|45411436|6|18|4|2
4853|2859|col|OU|2010|1|27.4|3.9|8.7|1.7|0.3|0|2018|95|74|1|99988499|4|17|5|3
4854|2860|col|OU|2010|6|25|5.7|2|1.1|0.5|0|2016|90.4|76|1|89887378|4|17|4|4
4855|2861|col|OU|2010|24|15.8|8.9|2|1.3|0.4|0|2020|87|79|1|36648884|9|7|3|2
4856|2862|col|OU|2010|3|14.6|4.6|3.1|1.9|0.1|0|2017|85|72|1|88864588|6|14|5|2
4857|2863|col|OU|2010|3|12.6|4.5|4.5|1.4|0.3|0|2016|84.7|75|1|87966477|6|12|4|2
4858|2864|col|OU|2010|24|16|7|1.3|0.6|0.8|0|2013|84.6|80|0|42128623|16|1|2|2
4859|2865|col|OU|2010|7|14.7|5.3|3|1|0.3|0|2020|84.3|77|0|34472364|5|14|3|2
4860|2866|col|OU|2010|3|14.6|6.2|1.9|1.2|0.2|0|2019|83.6|76|1|77653466|6|15|4|2
4861|2867|col|OU|2010|3|15.6|5.5|1.1|1|0.4|0|2014|82.7|78|1|45341343|9|6|3|2
4862|2868|col|OU|2010|24|14.4|6.2|0.9|0.5|1.2|0|2020|82.7|81|1|37318618|7|17|2|2
4863|2869|col|OU|2010|3|16.2|3.9|1.6|1|0.2|0|2012|82.2|75|1|78552135|6|15|3|2
4864|2870|col|OU|2010|24|9.6|9.3|1.4|0.5|0.9|0|2014|81.1|80|0|00105810|19|1|2|2
4865|2871|col|OU|2010|24|8.4|6.3|0.4|1.2|2.1|0|2017|79.8|81|0|10003821|14|0|5|2
4866|2872|col|OU|2010|12|12.6|5|0.7|1.1|0.7|0|2011|79.7|80|0|01032530|11|0|3|2
4867|2873|col|OU|2010|3|10.1|4.4|1.8|1|0.1|0|2017|76.5|78|0|10220130|14|1|3|2
4868|2865|col|OU|2020|7|18.3|5.5|4.6|0.9|0.3|0|2021|88.6|77|0|44594379|6|11|3|2
4869|2874|col|OU|2020|3|17.1|4.1|4.1|1.6|0.1|0|2025|87.1|75|0|54691488|8|10|4|4
4870|2875|col|OU|2020|3|15.4|3.2|3.3|1.3|0.2|0|2026|84|75|1|87874265|7|13|4|2
4871|2876|col|OU|2020|3|16.8|3|3.2|0.7|0.3|0|2026|83.9|75|1|99876037|4|19|3|2
4872|2877|col|OU|2020|3|15.9|2.5|3.3|0.7|0|0|2023|82.3|75|1|88765025|4|16|2|2
4873|2878|col|OU|2020|28|15.9|5.8|0.6|0.5|0.6|0|2025|81.9|81|1|25247514|8|9|2|2
4874|2692|col|OU|2020|12|13|5.6|2.3|0.6|0.2|0|2026|81|80|0|01253322|13|5|2|2
4875|2879|col|OU|2020|24|10.2|7.2|1.4|0.8|1.1|0|2023|80.9|82|0|11105711|11|11|3|2
4876|2880|col|OU|2020|3|13.3|2.6|3.4|0.8|0.1|0|2024|80.5|75|0|33451023|4|17|3|2
4877|2881|col|OU|2020|3|9|3.4|4.4|1.2|0.3|0|2024|80.1|75|0|33541241|4|13|4|2
4878|2882|col|OU|2020|3|8.1|5.4|2.3|1.9|0.3|0|2021|79|75|0|22320662|9|10|5|2
4879|2883|col|OU|2020|3|11.4|3.8|1|1.5|0.4|0|2024|77.8|75|0|11110431|12|6|5|2
4880|2884|col|OU|2020|3|13.3|2.1|1.5|1.3|0|0|2022|77.5|73|1|77521128|4|22|4|2
4881|2885|col|OU|2020|12|9.7|5.8|1.3|0.8|0.6|0|2023|77.5|79|0|00111410|12|8|2|2
4882|2886|col|OU|2020|12|6.5|5.2|0.8|0.9|0.6|0|2025|71.9|80|0|00010410|17|0|2|2
4883|2887|col|OU|2020|12|6.8|2.5|0.8|0.4|0.1|0|2023|64.5|80|1|14100002|1|17|1|2
4884|2888|col|OU|LEG|24|23.6|8.4|2.2|2.2|0.7|0|1995|92.3|82|1|58889999|8|5|6|2
4885|2889|col|OU|LEG|3|20.8|5.6|3.2|1.6|0.5|0|1998|89.9|75|1|88895699|8|6|5|2
4886|2890|col|OU|LEG|28|18.4|9.2|2.1|1.7|0.7|0|2000|89.8|80|0|74498998|17|0|5|1
4887|2891|col|OU|LEG|4|23.7|7.8|0.7|1|0.7|0|1994|89.7|80|0|12175765|11|0|4|1
4888|2892|col|OU|LEG|3|20.5|4.8|3.1|1.9|0.3|0|1997|89.2|75|1|88894699|7|6|5|2
4889|2893|col|PUR|2000|24|18.9|7.3|1.2|1.2|0.9|0|2007|87.8|81|0|63259775|14|1|4|2
4890|2894|col|PUR|2000|24|15.7|6.9|2.1|1.1|1|0|2010|86.4|80|1|47648665|10|13|3|2
4891|2895|col|PUR|2000|6|17.8|5|2.2|1.7|0.2|0|2003|86.3|78|0|33482696|10|0|5|2
4892|2896|col|PUR|2000|8|15.5|7.1|0.7|0.9|2.1|0|2010|86.3|82|0|42027832|15|0|4|2
4893|2897|col|PUR|2000|7|16.4|3.8|2.7|1.5|0.3|0|2010|84.9|75|1|77774475|5|10|4|2
4894|2898|col|PUR|2000|24|12|7.5|1.8|1|1.1|0|2006|83.7|82|0|22227831|8|9|3|2
4895|2899|col|PUR|2000|3|11.8|3.4|3.8|1.3|0.2|0|2005|81.8|75|0|33451252|5|9|4|2
4896|2900|col|PUR|2000|3|14.3|5|2|0.7|0.1|0|2007|81.2|75|1|77643124|5|16|2|2
4897|2901|col|PUR|2000|24|9.8|5.8|1.2|0.5|1.9|0|2002|80|82|0|00004701|9|0|3|2
4898|2902|col|PUR|2000|6|13.3|3.4|2.2|0.7|0.1|0|2004|79|78|1|45442022|5|10|2|2
4899|2903|col|PUR|2000|3|6.8|3.2|2.9|2.3|0.5|0|2008|77.9|75|0|22430552|12|8|7|2
4900|2904|col|PUR|2000|3|11.2|3.2|1.6|1.1|0.5|0|2008|77.4|76|1|56422226|7|19|4|2
4901|2905|col|PUR|2000|6|7.5|3.6|0.6|0.5|0.4|0|2004|68.4|78|0|00000100|11|0|2|2
4902|2906|col|PUR|2000|12|5.5|2.5|0.9|0.7|0.4|0|2006|65|78|0|00000100|5|15|2|2
4903|2907|col|PUR|2010|24|18.5|12.5|3.1|0.4|0.8|0|2017|90.9|81|1|36779959|12|6|2|1
4904|2896|col|PUR|2010|8|20.5|8.6|1|0.9|2.3|0|2011|90.6|82|0|73159955|13|3|5|2
4905|2908|col|PUR|2010|2|24.3|3.6|2.9|1.3|0.3|0|2019|89.8|71|1|99986279|5|18|4|0
4906|2897|col|PUR|2010|7|18|5.1|3.2|1.2|0.5|0|2011|87.4|75|1|89886378|4|11|4|2
4907|2909|col|PUR|2010|16|15|8.2|1.1|0.3|2.5|0|2016|86.9|84|0|31029912|16|0|4|2
4908|2894|col|PUR|2010|24|16.4|7.2|1.9|0.7|1.2|0|2012|86.6|80|1|48639747|8|13|3|2
4909|2910|col|PUR|2010|24|14.6|7.4|2.9|0.5|0.6|0|2018|85.3|80|1|26648735|9|11|2|2
4910|2911|col|PUR|2010|2|12|4.1|3.9|1.2|0.2|0|2018|82.5|76|1|88855258|5|21|4|0
4911|2912|col|PUR|2010|16|14.7|5.7|0.7|0.1|1.3|0|2018|81.6|86|0|21029601|18|0|2|2
4912|2913|col|PUR|2010|3|13.5|4.7|2.9|0.5|0.2|0|2013|81.5|74|1|55643113|6|8|2|2
4913|2914|col|PUR|2010|3|12|2.9|3.3|0.6|0.1|0|2019|78.9|77|1|88747016|1|23|2|2
4914|1762|col|PUR|2010|24|9.4|5.4|1.1|0.2|2.1|0|2019|78.9|87|0|00004701|15|4|3|2
4915|2915|col|PUR|2010|3|10.7|4.4|2.6|0.8|0.2|0|2015|78.5|77|0|21330121|10|7|3|2
4916|2916|col|PUR|2010|6|10.1|4.1|2.7|0.9|0.2|0|2013|77.9|77|1|57633135|3|23|3|2
4917|2917|col|PUR|2010|3|7.5|5.5|2.5|1.1|0.3|0|2019|76.9|78|0|11330340|12|0|3|2
4918|2918|col|PUR|2010|3|7.4|2.1|2.9|1|0|0|2017|72.3|70|1|55612014|5|23|3|2
4919|2919|col|PUR|2020|16|25.2|12.2|2|0.3|2.2|0|2024|93.8|87|0|63279939|16|0|4|0
4920|2920|col|PUR|2020|1|15.8|4.5|8.7|2.2|0.2|0|2025|91.6|72|1|99957698|4|15|6|2
4921|2921|col|PUR|2020|24|20.1|6.5|2.2|0.7|0.3|0|2025|87.5|82|0|53379548|16|0|2|2
4922|2922|col|PUR|2020|24|15.5|9.1|2.3|0.7|0.6|0|2021|86.7|81|0|32348845|11|0|2|2
4923|2923|col|PUR|2020|7|17.3|4.9|3.1|0.9|0.6|0|2022|86.4|75|1|78775357|6|13|3|1
4924|2924|col|PUR|2020|16|10.6|7.5|1.8|0.5|0.9|0|2026|81.1|83|0|00117811|20|0|2|2
4925|2925|col|PUR|2020|3|14.1|2.3|2.1|0.7|0.1|0|2026|78.6|75|1|78643015|4|23|2|2
4926|2926|col|PUR|2020|3|11.7|2.7|1.9|1.3|0.2|0|2024|77.7|75|1|66532237|4|19|4|2
4927|2927|col|PUR|2020|3|10.4|2.5|3|0.4|0.2|0|2022|75.8|76|1|67634005|3|23|2|2
4928|2928|col|PUR|2020|3|8.5|2.2|2.8|1.1|0.2|0|2021|74.6|75|0|22320120|5|13|3|2
4929|2929|col|PUR|2020|3|8|3.5|1.3|0.8|0.4|0|2021|71.9|77|1|35311104|4|17|3|2
4930|2930|col|PUR|2020|3|8.5|2.8|1.3|0.5|0.1|0|2026|69.6|75|1|35200003|4|21|2|2
4931|2931|col|PUR|2020|12|6.4|4.8|1.1|0.4|0.2|0|2022|68.8|78|1|14200203|8|20|1|2
4932|2932|col|PUR|2020|3|3.8|2.9|2.4|0.8|0.5|0|2023|67.8|78|0|11220110|6|23|3|2
4933|2933|col|PUR|2020|12|5.5|4.6|0.7|0.4|0.3|0|2023|66.3|80|0|00000200|11|9|1|2
4934|2934|col|PUR|LEG|12|30.3|10.1|1.9|1.6|0.9|0|1994|94.6|79|1|69799999|5|7|5|1
4935|2935|col|PUR|LEG|24|17.2|8.9|2.5|1.2|1.6|0|1998|90|83|0|64479987|14|0|4|2
4936|2936|col|PUR|LEG|3|17|3.7|3.7|1.3|0.1|0|1998|85.9|75|1|86884277|6|8|4|2
4937|2937|col|PUR|LEG|6|18.4|3.9|2.2|0.7|0.2|0|1995|84.2|77|1|55574046|6|7|2|0
4938|2938|col|SJU|2000|3|22.2|5.4|4.1|2.9|0.5|0|2003|92.3|75|0|64692799|12|0|7|2
4939|2939|col|SJU|2000|3|20.7|3.3|3.5|1.8|0.4|0|2005|88.9|75|1|99996599|8|9|5|2
4940|2940|col|SJU|2000|4|15.1|6.1|3.1|1.2|0.7|0|2010|86.3|78|1|57887585|9|12|4|0
4941|2941|col|SJU|2000|24|13.3|7.5|1|1|1.6|0|2005|84.6|82|0|21118831|12|0|4|2
4942|2942|col|SJU|2000|3|14.6|3.4|2.2|1.6|0.5|0|2009|83.1|75|1|77753467|7|14|5|2
4943|2943|col|SJU|2000|3|9.3|4.8|4.9|1.6|0|0|2006|82.6|75|0|43651472|6|16|4|2
4944|2944|col|SJU|2000|12|14|4.4|2.3|1|0.3|0|2008|81.9|79|1|46664254|5|11|5|2
4945|2945|col|SJU|2000|12|11.8|6.2|1.1|1.2|1.1|0|2004|81.8|80|0|01132640|10|0|4|2
4946|2946|col|SJU|2000|6|13.2|3.7|2.3|1.5|0.2|0|2004|81.4|78|1|55663465|6|10|4|2
4947|2947|col|SJU|2000|12|11.2|7.2|1.1|0.9|0.7|0|2004|80.6|80|0|00122720|11|0|3|2
4948|2948|col|SJU|2000|24|10.3|7.1|0.6|1|0.3|0|2009|77.9|80|0|00003620|11|0|3|2
4949|2949|col|SJU|2000|12|10.9|6.4|0.4|0.9|0.5|0|2002|77.8|80|0|00011510|10|0|2|2
4950|2950|col|SJU|2000|3|6.4|3.1|4.4|1.5|0.1|0|2009|77.2|69|0|32530241|6|11|4|2
4951|2951|col|SJU|2000|12|10.8|5.9|0.5|0.4|0.7|0|2008|76.5|80|0|00011500|10|0|2|2
4952|2952|col|SJU|2010|1|21.6|5|4.7|2.3|0.1|0|2018|91.4|72|0|84771699|8|11|6|1
4953|2953|col|SJU|2010|3|13.7|7.7|3|1.9|2.4|0|2015|89.7|77|0|34571894|16|2|8|2
4954|2954|col|SJU|2010|3|12.2|7.1|5.1|2.5|0.8|0|2018|89.1|77|0|44772894|12|3|7|2
4955|2955|col|SJU|2010|12|15.3|8.6|1.4|1.6|1.4|0|2012|87.8|79|0|13266883|16|6|5|2
4956|2956|col|SJU|2010|3|17.8|4.3|2.3|1.4|0.3|0|2013|85.7|75|0|54470476|6|15|4|2
4957|2957|col|SJU|2010|28|14.9|6.6|1.1|1.1|1.1|0|2013|84.6|79|0|42146652|16|0|4|0
4958|2958|col|SJU|2010|3|15.9|2.9|3.8|1.3|0|0|2017|84.4|72|1|87874165|6|12|4|2
4959|2959|col|SJU|2010|3|14.4|6.4|1.7|1.8|0.2|0|2019|84.3|78|1|66663686|10|11|5|2
4960|2960|col|SJU|2010|3|18.3|2.9|1.9|1.3|0.1|0|2011|84|74|1|87672255|7|13|4|2
4961|2961|col|SJU|2010|3|14.1|3.7|3.1|1.7|0.3|0|2015|83.9|76|1|77874576|7|11|5|2
4962|2962|col|SJU|2010|24|3.9|6.2|1.1|0.9|4|0|2013|80.3|81|0|00003812|11|0|6|2
4963|2963|col|SJU|2010|3|13.4|5.5|1.2|0.5|0.6|0|2017|80.2|79|1|45332415|8|13|2|2
4964|2964|col|SJU|2010|8|8.4|5.9|0.5|0.6|2.8|0|2018|79.9|82|0|00002702|11|5|5|1
4965|2965|col|SJU|2010|12|12.5|4.7|1|1.2|0.2|0|2018|78.8|79|1|46432346|6|16|3|2
4966|2966|col|SJU|2010|3|13|3.2|1.6|0.9|0|0|2015|77.6|74|1|55421014|4|13|3|2
4967|2967|col|SJU|2010|3|6.1|2.4|2.7|1.1|0.1|0|2013|71|75|0|10320120|6|5|3|2
4968|2968|col|SJU|2020|8|16.3|7.3|3.5|1.2|2.1|0|2026|90.1|81|0|64578888|14|5|5|2
4969|2969|col|SJU|2020|14|19.2|6.6|2|2|1.1|0|2022|89.6|79|1|79898897|10|12|7|2
4970|2970|col|SJU|2020|2|12.4|6.4|5.3|2|0.9|0|2025|88.6|78|0|34683894|11|3|6|0
4971|2971|col|SJU|2020|3|18.2|7.2|2|1.4|0.6|0|2025|87.9|75|1|77773687|11|8|5|2
4972|2972|col|SJU|2020|3|13.8|4.4|5.5|2.3|0.2|0|2022|87.9|72|0|54671685|10|6|6|2
4973|2973|col|SJU|2020|16|15.2|11.9|1.3|0.3|1.4|0|2023|87.8|83|0|31129913|18|0|2|2
4974|2974|col|SJU|2020|3|14.9|3.5|5.4|1.6|0.5|0|2024|87.4|76|1|98987486|4|12|5|2
4975|2975|col|SJU|2020|24|13.2|6.8|1.6|1.3|0.4|0|2023|83|82|0|33227652|6|11|3|2
4976|2976|col|SJU|2020|4|13.6|6.2|1.9|1.1|0.3|0|2026|82.7|79|0|12352552|9|8|3|2
4977|2977|col|SJU|2020|3|9.5|6.9|1.8|1.4|1.2|0|2024|82|75|0|12320751|10|9|5|2
4978|1810|col|SJU|2020|4|8.3|7|3|1.3|0.7|0|2026|81.6|80|0|12452661|17|2|4|2
4979|2978|col|SJU|2020|3|8.5|3.9|3.9|1.3|0.2|0|2022|79.2|76|1|65744355|6|14|4|2
4980|2979|col|SJU|2020|3|8.4|4.3|1|1.4|0.6|0|2025|75.2|75|0|12100421|5|20|5|2
4981|2980|col|SJU|2020|3|10.3|2.7|1.6|0.5|0.3|0|2026|73.5|75|1|35311003|5|15|2|2
4982|2981|col|SJU|2020|3|8|1.9|1.4|1.1|0.4|0|2025|70.9|75|0|11100110|6|13|4|2
4983|2982|col|SJU|LEG|6|22.9|4.4|4|2.1|0.4|0|1984|91.3|79|1|89998799|7|9|6|2
4984|2983|col|SJU|LEG|24|20.8|10.3|0.8|0.5|0.7|0|1996|89|83|0|62149925|17|0|2|0
4985|2984|col|SJU|LEG|7|17.6|4.8|2.7|1.2|0.8|0|1998|86.6|77|1|77785577|11|8|4|2
4986|2985|col|SJU|LEG|3|14.9|4.5|1.8|1.5|0.2|0|1999|82.7|75|1|65552464|7|9|4|2
4987|2986|col|STAN|2000|14|22|8.8|2.8|1.6|0.8|0|2010|91.8|79|0|34597899|12|5|5|2
4988|2987|col|STAN|2000|16|16.9|11|2|0.6|2.9|0|2002|91.1|84|0|43269936|17|0|5|0
4989|2988|col|STAN|2000|16|19.3|8.2|1.4|0.6|2.1|0|2008|89.6|85|0|53169926|11|0|5|2
4990|2989|col|STAN|2000|7|21.9|4.3|3.5|0.6|0.1|0|2002|88.2|78|1|76796159|13|6|2|3
4991|2990|col|STAN|2000|7|15.7|7.6|2.7|0.9|1.6|0|2004|88.2|80|1|66787866|14|8|5|2
4992|2991|col|STAN|2000|24|16.2|8.7|1.4|0.6|1.7|0|2006|87.5|82|0|42139923|13|1|3|2
4993|2992|col|STAN|2000|24|15.7|6|1.8|0.7|1.1|0|2007|85|80|1|36538636|10|11|3|2
4994|2993|col|STAN|2000|3|17.9|5.5|1.8|0.6|0.1|0|2005|84.3|75|1|65452235|10|7|2|2
4995|2994|col|STAN|2000|3|15.2|2.1|4|1.7|0|0|2005|84.2|75|1|98986378|5|17|5|2
4996|2995|col|STAN|2000|3|16|2.7|3.8|0.8|0|0|2003|83.5|75|1|75774035|6|8|2|2
4997|2996|col|STAN|2000|3|16.2|3.3|1.8|0.7|0.1|0|2009|81.2|76|1|77553023|5|15|2|2
4998|2997|col|STAN|2000|3|12.3|3.1|3.5|0.7|0.3|0|2004|80.5|75|1|65644013|6|11|3|2
4999|2998|col|STAN|2000|3|6.7|4.3|5.2|0.8|0.1|0|2008|78.6|73|0|32421122|7|15|3|2
5000|2999|col|STAN|2000|12|8.2|5.2|3.6|0.7|0.3|0|2007|78.5|80|0|01342321|14|0|2|2
5001|3000|col|STAN|2000|12|8.2|4.6|2.2|1.5|0.2|0|2005|76.9|80|0|01341551|6|7|4|2
5002|3001|col|STAN|2000|12|9.7|5.6|0.6|0.5|1|0|2004|76.2|80|0|00011500|10|0|2|2
5003|3002|col|STAN|2010|24|19.5|8.7|1.3|0.7|0.1|0|2018|87.2|80|0|52149746|15|4|2|2
5004|3003|col|STAN|2010|1|19.6|3.3|3|1.4|0.1|0|2015|86.8|74|1|99855278|7|15|4|0
5005|3004|col|STAN|2010|24|14.9|8.4|2.1|0.8|1.1|0|2013|86.6|82|0|33348844|14|2|3|2
5006|3005|col|STAN|2010|8|16.8|5.7|2|1|0.5|0|2019|85.3|80|1|46548465|10|7|3|0
5007|3006|col|STAN|2010|12|15.7|6.4|1.5|1.1|0.8|0|2020|85|81|0|13276653|15|4|3|2
5008|3007|col|STAN|2010|6|14.8|6.9|2.5|0.8|0.2|0|2015|84.4|79|1|67766554|5|14|3|0
5009|3008|col|STAN|2010|24|15.6|6.5|1.7|1.2|0.2|0|2016|84.3|81|1|47648665|7|16|3|2
5010|3009|col|STAN|2010|1|14.6|4.5|3.2|1.4|0.1|0|2020|84.2|74|1|88835377|6|15|4|1
5011|3010|col|STAN|2010|8|10.5|9|0.9|0.8|2.1|0|2013|84|79|0|11104922|15|8|4|0
5012|3011|col|STAN|2010|3|10.7|4.4|4.8|1.2|0.2|0|2018|83|75|0|33551252|8|8|4|2
5013|3012|col|STAN|2010|24|11.6|6.5|1.2|0.8|0.9|0|2011|80.8|80|0|10104620|17|0|3|2
5014|3013|col|STAN|2010|3|14.5|3.6|2|0.8|0.1|0|2018|80.3|77|1|78654025|5|20|3|2
5015|3014|col|STAN|2010|24|10.3|6.4|0.8|1|1.3|0|2016|80.1|81|0|11004721|10|3|4|2
5016|3015|col|STAN|2010|3|11.1|3.9|1.9|1.4|0|0|2016|78|75|0|21220340|8|10|4|2
5017|3016|col|STAN|2010|3|11.7|1.6|3.7|0.6|0|0|2012|77.7|71|1|76633003|5|17|2|2
5018|3017|col|STAN|2020|16|20.2|10.6|1.7|0.9|1.4|0|2025|90.9|85|1|48679958|4|11|4|3
5019|3018|col|STAN|2020|1|23.2|3.6|3.6|1.6|0.3|0|2026|90.1|74|1|99975489|8|11|5|2
5020|3006|col|STAN|2020|24|18.5|6.7|2.4|0.9|1|0|2021|88.1|81|0|64369668|14|5|3|2
5021|3019|col|STAN|2020|3|13.1|2.9|4.7|1.7|0.3|0|2025|84.7|75|0|44671473|8|11|5|2
5022|3020|col|STAN|2020|12|14.1|4.7|1.2|1.2|0.9|0|2023|82.3|79|1|58445558|9|16|4|2
5023|3021|col|STAN|2020|4|10.5|5.8|3.7|0.8|0.5|0|2023|82.2|77|0|13442432|8|12|3|1
5024|3022|col|STAN|2020|12|13.9|3.9|2.2|1.1|0.4|0|2026|81.7|80|0|13363242|8|10|3|2
5025|3023|col|STAN|2020|12|13|4.7|1.7|0.6|0.3|0|2024|79.4|80|1|25443213|11|10|2|2
5026|3024|col|STAN|2020|14|10.7|4.6|2.2|0.9|0.6|0|2021|79.2|81|0|12242421|7|13|3|1
5027|3025|col|STAN|2020|12|12.5|4.1|1|0.9|0.4|0|2021|77.9|81|0|01031210|8|6|2|2
5028|2980|col|STAN|2020|3|13.7|2.8|1.3|0.7|0.3|0|2025|77.7|75|1|45321003|6|12|3|2
5029|3026|col|STAN|2020|3|10.9|2.5|1.7|1.6|0.1|0|2026|76.6|75|1|77622339|3|23|4|2
5030|1950|col|STAN|2020|3|10.8|2.6|2.1|0.9|0.1|0|2024|75.6|75|1|55522014|6|19|3|2
5031|3027|col|STAN|2020|3|7.1|2.7|3.6|1|0|0|2022|74.2|74|0|21320020|5|12|3|2
5032|3028|col|STAN|2020|3|7.3|4.9|2.1|0.7|0.2|0|2025|73.7|75|0|11210110|4|19|2|2
5033|3029|col|STAN|2020|12|6.5|3.8|1.4|1|0.4|0|2026|71|80|0|00110210|10|9|3|2
5034|3030|col|TENN|2000|6|18.1|7.5|2.8|1.9|0.8|0|2002|89.7|79|1|78898898|3|7|6|1
5035|3031|col|TENN|2000|24|21.2|8|2.1|0.7|0.1|0|2003|88.7|82|1|35679658|7|6|2|2
5036|3032|col|TENN|2000|6|17.4|5.8|3.4|0.7|0.2|0|2009|86.5|79|0|23494368|8|7|2|1
5037|3033|col|TENN|2000|3|20.8|3.1|1.7|1.5|0.1|0|2007|86.1|75|1|99774379|6|19|4|2
5038|3034|col|TENN|2000|12|16.7|6.6|1|0.4|1.8|0|2002|85.9|82|0|02067713|10|0|3|0
5039|3035|col|TENN|2000|3|15.3|3.1|3.9|2|0.1|0|2006|85.6|74|1|87884487|4|13|5|2
5040|3036|col|TENN|2000|24|14.8|6.8|1.2|0.8|1.3|0|2004|84.6|82|0|31128722|10|0|3|2
5041|3037|col|TENN|2000|24|13.7|8|1.2|0.8|1|0|2009|84.1|81|0|32118832|10|12|3|2
5042|3038|col|TENN|2000|3|15.2|4.5|1.3|2.1|0.2|0|2007|83.5|75|1|78642679|7|20|6|2
5043|3039|col|TENN|2000|6|17.6|4.4|2|0.6|0|0|2004|83.2|78|1|55574135|7|8|2|2
5044|3040|col|TENN|2000|3|7.1|5.4|3.9|1.9|0.4|0|2006|81|75|0|33541672|8|13|6|2
5045|3041|col|TENN|2000|3|9.9|4.2|3.1|1.5|0.6|0|2009|80.9|79|0|22451561|15|3|5|2
5046|3042|col|TENN|2000|3|10.7|3.3|3.1|1.1|0.3|0|2007|79.2|75|0|22330131|9|6|3|2
5047|3043|col|TENN|2000|3|7.6|4.5|3.9|1|0.1|0|2002|77.8|75|1|65734133|5|16|3|2
5048|3044|col|TENN|2000|2|12.2|3.4|1.2|1|0.2|0|2010|76.9|79|1|45331123|6|13|3|0
5049|3045|col|TENN|2000|3|9.4|2.4|3.1|0.8|0.1|0|2010|75.5|74|0|21320010|6|11|3|2
5050|3046|col|TENN|2010|28|18.8|7.5|3.2|1.1|1.5|0|2019|90.3|79|0|84598789|11|3|4|3
5051|3047|col|TENN|2010|3|22.2|3.5|3.5|1.4|0.2|0|2016|89.1|76|1|99996389|7|13|4|2
5052|3048|col|TENN|2010|24|12.2|7.6|4.1|1.2|1.6|0|2016|87.9|77|0|34536773|10|5|4|2
5053|3049|col|TENN|2010|24|15.1|10.6|2|0.7|0.9|0|2014|87.5|81|0|32239944|17|0|2|0
5054|3050|col|TENN|2010|7|16|4.5|3.6|2.1|0.5|0|2015|87.5|77|1|88896696|6|10|6|2
5055|3051|col|TENN|2010|7|18.7|3.5|2.5|0.7|1|0|2014|86.1|77|1|78686347|4|14|3|0
5056|3052|col|TENN|2010|12|16.5|6.1|2|0.9|0.5|0|2019|85.2|77|1|58667455|9|11|2|0
5057|3053|col|TENN|2010|12|15.3|7.3|1.3|0.7|0.9|0|2011|84.6|80|0|02155733|9|6|2|2
5058|3054|col|TENN|2010|1|13.5|3.2|5.8|0.7|0.1|0|2019|84.6|74|1|86826024|6|11|2|0
5059|3055|col|TENN|2010|12|13.7|5.9|1.3|1.1|0.9|0|2020|82.9|79|0|01143641|19|0|3|2
5060|3056|col|TENN|2010|3|13.6|3|4.5|0.8|0.1|0|2012|82.9|73|1|76754023|6|13|3|2
5061|3057|col|TENN|2010|3|13.7|4|2.7|1|0.3|0|2020|81.9|75|0|33350143|6|15|3|2
5062|3058|col|TENN|2010|3|11|2.8|3.8|1.3|0.1|0|2019|80.2|72|0|43440142|5|19|4|2
5063|3059|col|TENN|2010|3|13.7|4.6|1.7|0.7|0.2|0|2017|80|78|0|11140122|10|2|2|2
5064|3060|col|TENN|2010|16|7.3|6.6|0.5|0.5|1.7|0|2019|76.3|83|0|00005701|18|1|3|1
5065|3061|col|TENN|2010|3|6.6|1.3|0.7|0.6|0|0|2012|62.1|75|1|35200003|2|23|2|2
5066|3062|col|TENN|2020|1|18.4|2.8|5.4|2.1|0.2|0|2026|89.3|73|1|99977499|5|17|6|2
5067|3063|col|TENN|2020|3|13.6|2.9|7.4|1.9|0.2|0|2025|88.3|75|0|64782484|7|18|5|2
5068|3064|col|TENN|2020|14|21.7|4.9|1.8|0.7|0.6|0|2024|87.6|78|1|79687347|6|13|3|2
5069|3065|col|TENN|2020|4|16.7|6.3|2.3|1|0.6|0|2026|86.1|82|1|56698656|8|10|4|2
5070|3066|col|TENN|2020|1|13.9|3.2|4.7|2.2|0.2|0|2022|86.1|72|1|97935487|7|11|6|0
5071|3067|col|TENN|2020|3|13.3|4.4|3.2|1.7|0.2|0|2022|83.8|75|1|99966579|4|23|5|2
5072|3068|col|TENN|2020|24|11.4|7.3|1|0.7|1.8|0|2024|82.8|83|0|10007811|12|1|4|2
5073|3069|col|TENN|2020|2|18|3.9|1.1|0.9|0.1|0|2025|82.6|75|1|79543036|4|18|3|2
5074|3070|col|TENN|2020|3|10.3|6|1.7|1.4|1.1|0|2022|81.6|78|0|23330652|6|20|5|2
5075|3071|col|TENN|2020|3|12.5|3.5|2.9|1.2|0.4|0|2021|81.3|76|0|33450252|9|6|4|1
5076|2593|col|TENN|2020|12|10.8|5|2|0.4|0.6|0|2023|78.2|80|0|01132310|11|5|1|2
5077|3072|col|TENN|2020|3|11.6|3.3|1.9|1|0.4|0|2025|78|75|0|22220120|7|15|3|2
5078|3055|col|TENN|2020|12|9.5|5.5|1.7|0.5|0.6|0|2021|76.9|79|0|00121410|15|0|2|2
5079|2836|col|TENN|2020|16|8|6.3|0.5|0.4|1.5|0|2026|75.9|83|0|00005601|18|1|3|2
5080|3073|col|TENN|2020|2|6|4.2|1.5|1.7|0.5|0|2025|73.6|76|0|11210541|8|11|5|1
5081|3074|col|TEX|2000|12|25.8|11.1|1.3|1.9|1.9|0|2007|94.2|83|1|79799998|6|10|7|3
5082|3075|col|TEX|2000|1|15|3.7|7.7|2|0.2|0|2003|89.9|72|0|64751587|10|0|5|0
5083|3076|col|TEX|2000|6|18|10.3|1|1.7|1.2|0|2010|89.7|79|1|56575994|16|7|6|0
5084|3077|col|TEX|2000|30|16.1|9.5|2.9|1.8|0.4|0|2006|89.1|77|0|24586897|14|0|5|2
5085|3078|col|TEX|2000|1|19.2|2.9|5.8|1.2|0|0|2008|88.8|71|1|98966179|8|11|3|2
5086|3079|col|TEX|2000|24|15|9.2|0.5|1.4|2|0|2006|87.6|83|0|42129952|7|0|5|3
5087|3080|col|TEX|2000|3|14.2|3.6|3.9|1.8|0.3|0|2005|85.2|74|1|99976579|3|19|5|1
5088|3081|col|TEX|2000|24|12.5|8.3|1|0.8|1.6|0|2005|84.3|82|0|21117821|12|5|4|2
5089|3082|col|TEX|2000|3|16.5|2.9|1.5|1.6|0.1|0|2008|82.4|71|1|89642359|3|20|4|2
5090|3083|col|TEX|2000|8|11.1|10.6|0.5|0.5|0.7|0|2003|81.8|80|0|10004910|14|0|2|0
5091|3084|col|TEX|2000|6|14.8|4|1.7|1|0.3|0|2003|81.4|78|1|45453143|7|9|3|2
5092|3085|col|TEX|2000|3|9.4|4|4.3|1.2|0.2|0|2004|80.6|75|0|31441242|8|0|4|2
5093|3086|col|TEX|2000|24|9.5|5.3|0.8|0.8|2.1|0|2008|79.7|82|1|15204707|8|13|4|2
5094|3087|col|TEX|2000|16|11.2|5.8|1|0.4|1.1|0|2005|78.9|83|0|10006600|7|1|2|2
5095|3088|col|TEX|2000|3|7.1|4.5|3|1.1|0.4|0|2008|76.6|74|0|22320230|7|11|4|2
5096|3089|col|TEX|2010|16|12.9|10.5|0.5|0.8|3.7|0|2018|88.8|84|0|21019911|12|6|6|1
5097|3090|col|TEX|2010|6|18.6|7.7|2.1|0.9|0.6|0|2011|87.9|79|1|79788778|5|14|3|0
5098|3091|col|TEX|2010|3|20.1|3.4|3.8|1.2|0.1|0|2012|87.7|73|1|99985179|6|13|3|2
5099|3092|col|TEX|2010|24|13.1|7.8|1.3|0.9|2.4|0|2011|86.3|81|0|21117831|13|0|5|4
5100|3093|col|TEX|2010|1|15|2.8|5|0.9|0.2|0|2016|84.9|75|0|53541045|11|5|3|1
5101|3094|col|TEX|2010|3|15.1|4.4|3.3|1.2|0.3|0|2019|84.7|76|1|88875365|7|14|4|2
5102|3095|col|TEX|2010|16|13.4|8.4|0.8|0.6|1.5|0|2017|84.2|81|0|21008811|20|0|3|2
5103|3096|col|TEX|2010|16|11.2|8.2|0.4|0.5|2.2|0|2014|82.9|81|0|10007801|19|0|4|2
5104|3097|col|TEX|2010|24|12.8|7.2|0.9|0.6|1.3|0|2014|82.5|82|0|21007711|11|9|3|2
5105|3098|col|TEX|2010|24|13.4|7.2|1.2|1|0.2|0|2018|81.9|81|0|21116631|7|12|3|2
5106|3099|col|TEX|2010|3|12.7|3|3.4|1.3|0.1|0|2020|81.4|74|1|76753255|5|12|4|2
5107|3100|col|TEX|2010|3|10.9|3.9|2.9|1|0.1|0|2020|78.9|75|0|22330131|5|13|3|2
5108|3101|col|TEX|2010|3|11.6|1.8|2.8|0.9|0|0|2014|76.8|70|1|65632014|4|15|3|2
5109|3102|col|TEX|2010|3|7.1|4.7|2.4|1.2|0.1|0|2014|74.9|74|0|11310230|8|7|3|2
5110|3103|col|TEX|2010|12|7.1|5.3|0.9|0.6|0.4|0|2016|71.5|81|1|15212304|5|23|2|2
5111|3104|col|TEX|2010|3|9.3|2.4|0.9|0.6|0.5|0|2020|71|77|1|46201108|3|23|3|2
5112|3105|col|TEX|2020|2|17.3|7.5|3.6|1.6|0.3|0|2026|89|79|0|44694799|12|7|5|2
5113|3106|col|TEX|2020|7|19.9|3.1|2.7|0.9|0.3|0|2025|86.1|77|1|89796157|2|14|3|2
5114|3107|col|TEX|2020|3|15.9|3|4.1|1.6|0.1|0|2023|85.6|75|1|99986388|5|15|4|2
5115|3108|col|TEX|2020|3|16.8|3.1|4.1|0.9|0.1|0|2024|85.2|75|1|99887057|4|18|3|2
5116|3109|col|TEX|2020|24|15.5|5|1.5|1.3|1.1|0|2024|84.7|82|1|47548656|6|10|4|2
5117|3110|col|TEX|2020|24|12.3|7.5|1.8|0.9|0.9|0|2025|83.4|82|1|25427735|8|10|3|2
5118|3099|col|TEX|2020|3|13.2|3.5|4|1.2|0.1|0|2021|83|74|1|86854155|7|14|3|2
5119|3111|col|TEX|2020|16|15.6|7.1|0.6|0.2|0.9|0|2026|82.8|83|0|31029702|20|0|2|2
5120|3112|col|TEX|2020|4|12.1|6.4|2.1|1.2|0.4|0|2022|82.3|78|0|12342562|13|1|4|0
5121|3113|col|TEX|2020|3|14.6|4.5|2.3|1|0.1|0|2021|82.1|76|1|77654144|4|16|3|2
5122|3100|col|TEX|2020|3|12.2|3.2|3.9|1|0.1|0|2021|81.3|75|1|76755034|5|14|3|2
5123|2284|col|TEX|2020|3|11.1|2.9|4.1|1.3|0.2|0|2024|81.1|75|1|75754254|7|11|4|2
5124|1621|col|TEX|2020|3|14|3.5|1.8|0.9|0.5|0|2026|80.6|75|1|55432224|10|12|3|2
5125|1810|col|TEX|2020|4|9.6|7.5|1.4|1|0.9|0|2024|80.5|80|0|00121730|19|0|4|2
5126|3114|col|TEX|2020|24|8.8|6.1|0.6|0.7|1.7|0|2025|78.2|82|0|00003701|16|3|3|2
5127|3115|col|TEX|2020|3|13.1|2.1|1.9|0.4|0.1|0|2026|76.1|75|1|66422003|3|20|2|2
5128|3116|col|TEX|LEG|1|22.8|3.4|6.2|3.1|0.2|0|1994|93.1|73|1|99987599|6|9|6|2
5129|3117|col|TEX|LEG|3|20.3|2.7|7|3.4|0|0|1995|92.4|75|1|98996499|7|6|6|2
5130|3118|col|TEX|LEG|3|21.8|7.6|4.2|1.8|0.5|0|1997|92.1|75|0|54692799|13|0|5|2
5131|3119|col|TEX|LEG|1|20.8|5.3|4|2.3|0.2|0|1995|90.7|75|0|64671699|10|0|6|1
5132|3120|col|TEX|LEG|24|17.7|10.5|0.7|0.3|2.7|0|2000|89.7|84|0|52039913|9|0|4|2
5133|3121|col|TEX|LEG|3|20.2|6.2|0.5|1.1|0.3|0|1993|86|75|1|67451454|8|11|3|2
5134|3122|col|UCLA|2000|24|17.5|10.6|1.9|0.7|1.4|0|2008|89.5|82|0|53359947|11|6|3|1
5135|3123|col|UCLA|2000|6|18.4|7.9|2.3|1.5|0.3|0|2005|88.5|79|1|77797798|10|9|4|1
5136|3124|col|UCLA|2000|1|12.7|2.3|5.7|2.2|0.1|0|2007|85.7|72|1|97936477|5|12|6|3
5137|3125|col|UCLA|2000|1|13.2|3.5|5.3|1.4|0.1|0|2005|85.1|74|1|86836264|9|11|4|2
5138|3126|col|UCLA|2000|12|13.5|6.1|3.5|1.1|0.3|0|2002|84.8|79|1|46776474|9|10|3|1
5139|3127|col|UCLA|2000|3|12.7|3.9|4.3|1.6|0.2|0|2008|84.2|76|0|43571473|9|6|5|4
5140|3128|col|UCLA|2000|12|11.6|6.6|2.1|1.7|0.4|0|2004|82.9|80|0|12353772|16|0|4|2
5141|3129|col|UCLA|2000|14|16.8|4.8|2|0.6|0|0|2003|82.9|80|1|45575234|2|8|2|2
5142|3130|col|UCLA|2000|3|14.1|2.8|3.6|1|0.1|0|2010|82.2|77|1|88876046|3|17|3|2
5143|3131|col|UCLA|2000|6|13.3|3.9|2.6|1.3|0.3|0|2007|81.9|77|0|23461362|9|12|4|2
5144|3132|col|UCLA|2000|6|16.9|2.8|1.9|0.6|0.2|0|2007|81.5|77|1|68564024|5|16|2|3
5145|3133|col|UCLA|2000|12|8.2|7.4|1.9|1.7|0.8|0|2007|81.1|80|0|02332861|12|4|5|2
5146|3134|col|UCLA|2000|12|12.8|6.8|1.2|0.1|0.2|0|2004|79|80|0|00022511|9|0|1|2
5147|3135|col|UCLA|2000|12|12|4.4|1.3|0.8|0.6|0|2010|78.5|81|0|02132310|6|18|2|2
5148|3136|col|UCLA|2000|24|9.9|6.3|0.6|1|0.2|0|2009|76.3|81|0|00002510|15|0|3|2
5149|3137|col|UCLA|2000|16|6.6|5.4|0.3|0.4|1.2|0|2007|71.6|83|0|00003601|19|0|2|2
5150|3138|col|UCLA|2010|28|14.6|8.8|6.5|1.8|0.8|0|2014|91.5|80|0|64798898|9|5|5|2
5151|3139|col|UCLA|2010|3|14.6|6|7.6|1.8|0.8|0|2017|91.1|77|1|99998798|7|18|6|1
5152|3140|col|UCLA|2010|1|20.3|3.7|5.8|1.3|0.2|0|2018|90.1|72|1|99977289|5|14|4|2
5153|3141|col|UCLA|2010|2|17.4|5.3|2.3|2.6|0.1|0|2014|87.5|77|1|77784696|8|11|6|1
5154|3142|col|UCLA|2010|8|16.3|8.2|2.4|0.6|1.1|0|2017|87.4|82|0|53358846|12|5|2|1
5155|3143|col|UCLA|2010|4|12.8|7.2|2.8|0.9|2.1|0|2011|87|80|1|47767858|8|14|5|1
5156|3144|col|UCLA|2010|3|14.2|3.7|6.1|1.3|0.2|0|2019|86.9|75|1|98987376|6|15|4|2
5157|3145|col|UCLA|2010|3|16.1|3.8|5.2|0.7|0|0|2016|86|75|1|98887048|6|16|2|2
5158|3146|col|UCLA|2010|7|16.4|4.7|2.1|1.8|0.4|0|2015|85.5|75|0|34470684|11|8|5|2
5159|3147|col|UCLA|2010|16|12.6|10.8|1.4|0.7|0.9|0|2018|85.2|84|1|25429915|8|11|2|1
5160|3148|col|UCLA|2010|3|16.8|4.2|3.3|1|0.1|0|2016|85.1|76|1|87885167|6|12|3|2
5161|3149|col|UCLA|2010|3|13.5|3.5|4.1|1.8|0.2|0|2012|84.7|72|1|87864477|6|11|5|2
5162|3150|col|UCLA|2010|3|17.4|4.8|1.7|0.6|0.4|0|2019|83.8|80|1|77574234|7|14|2|2
5163|3151|col|UCLA|2010|24|12.6|8.2|0.7|0.6|1|0|2016|82.2|81|0|10007810|12|0|2|2
5164|3152|col|UCLA|2010|3|13.1|5.4|1.6|1|0.4|0|2020|81.1|81|1|45453433|9|9|3|2
5165|3153|col|UCLA|2010|4|11.5|5.9|0.4|0.7|1.2|0|2012|79.2|81|0|00021600|4|0|4|1
5166|3154|col|UCLA|2020|30|17.8|8.2|2.4|1.5|0.6|0|2023|88.8|78|0|24497898|8|6|5|3
5167|3155|col|UCLA|2020|3|13.3|2.9|7.6|1.7|0.3|0|2026|88.2|75|0|54672474|7|5|5|2
5168|3156|col|UCLA|2020|7|13|6|1.9|2.6|0.3|0|2023|84.8|77|0|23350782|11|8|6|2
5169|3157|col|UCLA|2020|3|13.4|2.6|5|1.2|0|0|2023|83.7|71|1|86864154|6|11|3|2
5170|3158|col|UCLA|2020|12|17.6|5.6|1.1|0.5|0.4|0|2026|83.6|80|1|47367424|9|13|1|2
5171|3159|col|UCLA|2020|16|12.4|5.9|1.2|1.1|1.8|0|2024|83.5|82|0|21117731|21|0|5|2
5172|3160|col|UCLA|2020|14|16|4.1|1.6|0.8|0.3|0|2021|82|79|1|57464134|3|14|3|0
5173|3161|col|UCLA|2020|3|12.9|2.2|3.7|0.8|0.1|0|2024|80.3|75|0|33451022|5|12|3|2
5174|3162|col|UCLA|2020|2|12.8|4.7|1.7|1|0.2|0|2022|79.8|78|1|55433244|7|15|3|2
5175|3163|col|UCLA|2020|3|11.5|6.1|1.6|1.1|0.1|0|2024|79.7|75|1|55522435|7|15|3|2
5176|3164|col|UCLA|2020|3|11.6|5.8|1.3|0.9|0.3|0|2026|79|75|0|11110320|11|10|3|2
5177|3165|col|UCLA|2020|3|12.1|3.6|1.6|1.3|0.1|0|2024|78.3|75|0|21220230|7|10|4|2
5178|2439|col|UCLA|2020|3|11.5|2.3|2|1.2|0.1|0|2026|76.7|75|1|66532126|4|18|3|2
5179|3166|col|UCLA|2020|3|9|2.8|1.1|1.1|0.2|0|2023|72.1|76|1|45311116|3|22|3|2
5180|3167|col|UCLA|LEG|24|19.3|14.7|5.5|1.2|2.6|0|1974|95.3|83|0|74799999|10|0|6|0
5181|3168|col|UCLA|LEG|6|20.4|8.3|2.5|1.9|0.8|0|1995|90.9|80|1|78898899|7|6|6|2
5182|3169|col|UCLA|LEG|2|17.9|5.9|4.1|1.2|0.7|0|1998|88.9|78|0|44593599|11|0|4|1
5183|3170|col|UCLA|LEG|4|19|7.8|1.5|1.2|0.4|0|1998|87.7|80|0|13285776|10|0|4|2
5184|3171|col|UCLA|LEG|6|17.7|6.9|2.4|1.1|0.7|0|1997|87.7|77|0|23383677|13|0|4|1
5185|3172|col|UCLA|LEG|3|17.2|4.3|2.9|1.7|0.4|0|1993|86.7|75|0|44480587|11|0|5|2
5186|3129|col|UCLA|LEG|14|17.2|5.7|2.2|1.2|0.1|0|2001|85.5|80|1|56687476|2|8|3|2
5187|3173|col|UH|2000|3|25.6|7.4|2.6|2.7|0.2|0|2010|92.9|76|0|54591799|9|7|6|2
5188|3174|col|UH|2000|3|23.6|3.9|2.9|1.6|0.1|0|2008|89.6|75|1|99997489|5|21|4|2
5189|3175|col|UH|2000|2|14.3|5.9|3.1|2.4|0.2|0|2007|86.6|74|0|44661684|6|18|6|0
5190|3176|col|UH|2000|24|15.3|11.8|1.1|0.7|0.3|0|2003|86.5|82|0|31128833|14|0|2|2
5191|3177|col|UH|2000|1|16|5.6|3|1.6|0.2|0|2004|86.3|76|0|43550586|10|0|5|0
5192|3178|col|UH|2000|24|10.2|7.4|2.3|1.2|1.7|0|2002|84.4|82|0|12326851|10|0|5|2
5193|3179|col|UH|2000|3|12.1|2.6|5.4|1.7|0.1|0|2006|84.2|75|1|87966378|5|17|5|2
5194|3180|col|UH|2000|3|18|3.3|1.3|1.5|0.2|0|2009|83.8|76|1|89563368|5|17|4|2
5195|3181|col|UH|2000|3|15.1|2.8|3.1|1.5|0|0|2002|83.1|75|1|76773264|6|9|4|2
5196|3182|col|UH|2000|16|10.9|8.4|0.7|0.5|2.1|0|2009|83|83|0|10008901|14|0|3|1
5197|3183|col|UH|2000|24|12.1|6.1|0.6|1.8|1.1|0|2006|82.4|82|1|47416858|6|19|5|2
5198|3184|col|UH|2000|24|10.9|6.8|1|0.6|1.5|0|2008|81|82|1|26306708|5|21|3|2
5199|3185|col|UH|2000|3|7.2|3.4|4.1|2.1|0.6|0|2006|80.5|75|0|33541562|8|14|6|2
5200|3186|col|UH|2000|12|10.9|6.1|1|1.4|0.7|0|2007|80.2|80|0|01122640|14|4|4|2
5201|3187|col|UH|2000|3|5.7|1.9|4.8|1.5|0.1|0|2010|75.8|68|0|32530241|5|11|4|2
5202|3188|col|UH|2000|3|10.1|3.2|1|0.4|0|0|2004|71|75|0|00000000|10|0|2|2
5203|3189|col|UH|2010|24|16.9|9.8|2.4|1|1.7|0|2013|90|80|0|53359977|16|0|4|2
5204|3190|col|UH|2010|3|19.3|3.7|4.4|1.1|0.1|0|2018|87.9|74|1|98896179|7|11|3|2
5205|3191|col|UH|2010|7|17.4|6.9|1.1|0.9|0.2|0|2017|84.7|77|1|79554546|4|18|3|1
5206|3192|col|UH|2010|3|17|3.3|2.8|1|0.1|0|2019|83.9|73|1|99865047|5|20|3|2
5207|2768|col|UH|2010|1|18|3.5|2.5|0.6|0|0|2013|83.6|74|1|87634026|6|12|2|1
5208|3193|col|UH|2010|24|13.3|7.6|0.6|0.8|1.4|0|2011|83.4|81|0|21007820|16|0|3|2
5209|3194|col|UH|2010|24|13.3|6.4|1.2|0.7|1.3|0|2012|82.9|78|0|21105621|15|2|3|2
5210|3195|col|UH|2010|2|10.6|8.7|2|1.4|0.2|0|2020|82.7|77|1|55633866|8|15|4|1
5211|3196|col|UH|2010|6|14.7|5|2.2|0.7|0.4|0|2012|82.6|78|1|45554233|9|9|3|2
5212|3197|col|UH|2010|12|14|5.7|1.6|0.9|0.6|0|2016|82.4|80|0|01253432|13|0|2|2
5213|3198|col|UH|2010|3|14.2|3.6|2.5|1.2|0.3|0|2015|82.1|77|1|89866258|4|23|4|2
5214|3199|col|UH|2010|3|13.4|6.3|0.9|0.8|0.3|0|2019|80.4|75|1|68412418|2|23|3|0
5215|3200|col|UH|2010|3|8|3.1|4.9|1.3|0.1|0|2019|79.4|72|0|32530241|7|11|4|2
5216|3201|col|UH|2010|24|9.9|5.6|1.1|0.5|1.3|0|2015|78.2|82|0|11004601|6|14|2|2
5217|3202|col|UH|2010|3|7.4|6.4|1.3|0.8|0.7|0|2015|75.7|78|0|00110511|9|13|3|2
5218|3203|col|UH|2010|12|9.3|5.5|0.8|0.5|0.5|0|2020|74.5|79|0|00000400|8|0|1|2
5219|3204|col|UH|2020|1|12.9|3.7|6.3|2.2|0.5|0|2024|88|73|0|64732584|6|10|6|4
5220|3205|col|UH|2020|1|16.1|4.1|5.2|1.5|0.3|0|2026|87.8|76|1|97966488|9|7|4|2
5221|3206|col|UH|2020|6|17.8|5.7|2|1.4|0.3|0|2021|86.3|77|1|89887589|6|19|4|2
5222|3207|col|UH|2020|1|16.8|2.8|3.1|1.6|0.2|0|2023|85|73|1|99845378|2|19|5|2
5223|3208|col|UH|2020|3|13.8|5.9|3.2|1|0.4|0|2022|84.5|75|1|89856357|5|21|3|2
5224|3209|col|UH|2020|2|10.6|5.4|4.3|1.3|0.5|0|2021|83.8|77|1|66855575|8|11|4|0
5225|3210|col|UH|2020|12|11.2|6.8|1.8|1|1.3|0|2023|82.9|79|1|35534746|6|9|4|2
5226|3203|col|UH|2020|24|12.5|5.7|1.2|1|1.4|0|2022|82.4|79|1|25305636|9|11|4|2
5227|3211|col|UH|2020|2|10.4|4.9|2.9|1.6|0.6|0|2022|81.9|77|0|23441671|6|13|5|1
5228|3212|col|UH|2020|24|9.5|6.8|1.9|1.3|0.9|0|2024|81.2|79|0|11213650|19|0|4|2
5229|3213|col|UH|2020|2|15.5|3|1.7|1.2|0.1|0|2026|81.1|75|1|78652147|5|20|3|2
5230|2881|col|UH|2020|3|11.4|3.1|4.3|0.9|0.1|0|2025|80.9|75|1|76745033|4|12|3|2
5231|1721|col|UH|2020|1|15.5|2.4|1.9|1.1|0.1|0|2024|80.7|72|1|89613138|3|19|3|1
5232|3214|col|UH|2020|24|8.4|5.3|1.3|1.3|1.5|0|2026|79.1|82|0|11103731|13|0|5|2
5233|1621|col|UH|2020|3|10.1|4.9|1.8|1.1|0.4|0|2023|78.1|77|0|12220330|8|11|4|2
5234|3215|col|UH|2020|24|6|5.2|0.2|0.9|1.6|0|2024|73.1|82|0|00002701|17|0|4|2
5235|3216|col|UH|LEG|24|16.8|13.5|1.3|1.6|5.6|0|1984|94.6|84|0|63259974|14|0|8|3
5236|3217|col|UH|LEG|24|20.1|10.6|1.2|1.7|3|0|1995|92.8|82|0|84269986|13|0|8|2
5237|3218|col|UH|LEG|3|20.6|4.2|3.9|1.8|0.2|0|1999|89.5|75|1|98995599|6|6|5|2
5238|3219|col|UK|2000|3|16.6|4.3|6.5|1.8|0.5|0|2010|90.1|75|0|64793699|8|8|5|2
5239|3220|col|UK|2000|24|17.9|9.3|1.9|0.6|2.1|0|2009|89.8|80|0|53249947|7|0|4|2
5240|3221|col|UK|2000|7|23.7|3.4|1.8|1.3|0.1|0|2009|88|76|1|99785278|5|16|4|2
5241|3222|col|UK|2000|24|15.1|9.8|1|1|1.8|0|2010|87.7|82|0|42129942|10|0|4|2
5242|3223|col|UK|2000|24|16.1|7.8|1.1|0.8|2.1|0|2007|87.5|82|0|42139833|17|0|4|0
5243|3224|col|UK|2000|12|17.5|6.2|1.6|1.1|1.3|0|2002|87.1|81|1|46588764|8|8|6|4
5244|3225|col|UK|2000|3|11.2|6.1|4.9|2|0.1|0|2006|86|73|0|43651683|11|7|6|2
5245|3226|col|UK|2000|24|10.7|8.1|3|1.3|1.4|0|2004|85.8|78|0|22425872|22|0|4|2
5246|3227|col|UK|2000|3|15.9|4.2|3.4|1.6|0.2|0|2008|85.7|75|1|88885487|6|15|5|2
5247|3228|col|UK|2000|4|14.5|6.1|2.8|1.1|0.5|0|2004|85|80|0|13484564|9|0|4|2
5248|3229|col|UK|2000|6|15.7|3.8|2.7|1.2|0.1|0|2003|83.5|77|1|66774264|9|8|3|2
5249|3230|col|UK|2000|4|17.9|3.6|2.1|0.6|0.2|0|2008|83.4|77|1|67575035|8|14|2|0
5250|3231|col|UK|2000|1|16.2|4.1|1.4|1.3|0.1|0|2004|82.4|75|1|65421354|6|8|4|0
5251|3232|col|UK|2000|6|14.7|4.7|1.5|1.1|0.4|0|2005|82|77|1|45443343|9|11|4|0
5252|3233|col|UK|2000|24|7.8|5.9|1.4|0.8|1.9|0|2009|79.1|81|0|00103711|15|1|4|2
5253|3234|col|UK|2000|3|11|2.1|3.6|1.2|0|0|2005|78.7|75|1|87845148|3|22|3|2
5254|3235|col|UK|2010|24|14.2|10.4|1.3|1.4|4.7|0|2012|91.8|82|0|42238962|11|1|7|2
5255|3236|col|UK|2010|24|10.5|9.5|1.6|2.1|4.4|0|2013|90.4|82|0|22317971|15|0|9|0
5256|3237|col|UK|2010|1|17.3|3|7|1.5|0.1|0|2016|89.4|70|1|98966289|2|12|4|2
5257|3238|col|UK|2010|24|15.7|8.8|1.6|1.1|1.9|0|2011|88.4|81|0|53239963|13|5|5|0
5258|3239|col|UK|2010|1|16.7|4|4.6|1.5|0.2|0|2017|87.4|75|0|64661488|8|5|4|2
5259|3240|col|UK|2010|7|14.4|4.1|5.1|1.6|0.5|0|2018|87.1|78|0|44693595|10|4|5|2
5260|3241|col|UK|2010|3|20|5.2|2.2|1|0.3|0|2016|87.1|76|1|99886268|4|17|3|2
5261|3242|col|UK|2010|1|11.5|3.9|6.4|1.9|0.2|0|2020|86.5|75|0|53632583|8|7|5|0
5262|3243|col|UK|2010|24|15|10.4|1.4|0.5|0.8|0|2014|86.2|81|0|31128923|13|1|2|2
5263|3244|col|UK|2010|3|17.3|4|4.2|0.7|0.2|0|2011|86.1|74|1|98886048|6|15|2|2
5264|3245|col|UK|2010|24|15.2|7.5|1.8|0.8|1.2|0|2019|86|79|0|43228743|12|7|3|2
5265|3246|col|UK|2010|16|14|7.8|0.2|0.1|2.1|0|2020|83.7|83|0|20019801|18|0|3|2
5266|3247|col|UK|2010|1|12.1|5.4|4.2|0.8|0.2|0|2017|83.4|75|0|32411233|9|5|3|1
5267|3248|col|UK|2010|3|16.1|4.2|1.9|0.9|0.1|0|2020|82.4|74|1|77552134|3|14|3|2
5268|3249|col|UK|2010|24|8.9|6.4|1|1.2|1.7|0|2015|80.4|84|0|11105821|14|0|5|2
5269|3250|col|UK|2010|2|13.7|3|1.9|1.1|0.3|0|2014|79.9|78|1|56553144|6|14|3|0
5270|3251|col|UK|2020|24|17.4|15.1|1.1|1.8|1.6|0|2022|92.2|80|0|63249994|21|0|6|0
5271|2883|col|UK|2020|3|18.6|4.8|2.7|1.8|0.3|0|2026|87.6|75|1|87884698|10|9|5|2
5272|3252|col|UK|2020|7|12.5|4.1|4.5|2.5|0.7|0|2024|86.8|74|1|89965689|2|18|7|3
5273|3253|col|UK|2020|2|20.2|4.2|1.6|0.7|0.2|0|2024|85.2|77|1|78574135|6|13|2|1
5274|3254|col|UK|2020|8|10.9|8.5|3.2|0.6|1.2|0|2025|85|83|0|12337822|13|0|3|2
5275|3255|col|UK|2020|7|11.7|3.7|4.3|2|0.5|0|2023|84.6|75|1|77864577|8|13|6|3
5276|3256|col|UK|2020|1|15.2|2.9|3.9|1|0.1|0|2024|83.7|74|1|98836045|5|13|3|2
5277|3257|col|UK|2020|3|10.1|2.6|6.9|1.1|0.1|0|2022|83.6|75|0|32551142|6|6|3|2
5278|3258|col|UK|2020|24|10.7|7.2|2.6|0.7|1|0|2024|82.8|82|0|12326722|10|12|3|2
5279|3259|col|UK|2020|1|12.5|3.5|3.9|1.3|0.2|0|2022|82.6|75|1|86825254|6|10|4|0
5280|3260|col|UK|2020|4|12.4|6.8|2.2|0.5|0.5|0|2023|81.9|81|0|01253622|9|5|2|1
5281|3261|col|UK|2020|3|13.5|2.5|3.4|0.7|0.1|0|2026|80.4|75|1|76654023|5|15|2|2
5282|3262|col|UK|2020|4|10.3|6.8|1.6|0.6|0.8|0|2021|79.8|79|0|01121610|9|6|3|0
5283|3263|col|UK|2020|3|11.5|3.2|3.1|1|0.2|0|2021|79.5|75|1|77744136|4|20|3|2
5284|3264|col|UK|2020|3|9.7|2.8|2.3|1.2|0.3|0|2026|76.3|75|1|66623237|4|22|4|2
5285|3265|col|UK|2020|2|11.6|3.2|1.3|0.5|0.3|0|2025|75.1|77|1|56312007|3|22|2|2
5286|3266|col|UK|LEG|12|21|8.4|3.6|1.5|0.4|0|1993|91.3|80|1|79999899|9|10|4|1
5287|3267|col|UK|LEG|28|15.2|8.4|2.9|1.7|0.7|0|1996|88.2|81|0|53598896|14|0|5|4
5288|3224|col|UK|LEG|12|16.9|6.5|2.9|0.7|1.1|0|2001|87.5|81|1|46798657|8|8|6|4
5289|3268|col|UK|LEG|6|18.1|5.2|2.4|1.6|0.2|0|1997|87|79|1|66796597|5|7|5|2
5290|3269|col|UK|LEG|3|17.8|4.2|1.8|1.9|0.4|0|1996|85.7|73|1|76661575|6|7|6|2
5291|3229|col|UK|LEG|6|17|4.6|2.4|1|0.2|0|2001|84.6|77|1|56674266|9|8|3|2
5292|3270|col|UMD|2000|3|19.6|4.6|6.3|1.7|0.4|0|2010|91.3|78|1|99998699|4|12|5|3
5293|3271|col|UMD|2000|3|20.4|4.3|2.9|2.6|0.2|0|2002|89.4|75|1|87894698|5|6|6|2
5294|3272|col|UMD|2000|24|15.9|7.9|1.4|1.3|2.3|0|2008|88.6|82|0|53249963|12|6|6|2
5295|3273|col|UMD|2000|3|15.4|4.1|5|1.8|0.3|0|2004|87.6|75|1|87986597|7|9|5|2
5296|3274|col|UMD|2000|2|15.2|3.5|3.6|2.2|0.6|0|2006|86.6|77|1|88885697|9|14|6|1
5297|3275|col|UMD|2000|1|11.6|3.4|7.1|1.6|0.2|0|2003|86.6|75|1|86937476|3|12|5|2
5298|3276|col|UMD|2000|24|15.3|7.6|0.8|0.9|2|0|2002|86.5|80|0|42118832|17|0|4|1
5299|3277|col|UMD|2000|2|14.9|4.4|3.5|2|0.4|0|2007|86.2|77|1|77885696|9|8|6|2
5300|3278|col|UMD|2000|12|16|6.2|2.2|1.3|0.5|0|2005|85.8|80|1|56787574|10|10|3|2
5301|3279|col|UMD|2000|6|17.8|3.6|2.7|1.2|0.4|0|2003|85.5|78|1|67795376|6|7|4|2
5302|3280|col|UMD|2000|24|10.4|7.8|0.8|1|2.7|0|2007|84.4|82|0|10006821|14|0|5|2
5303|3281|col|UMD|2000|24|12.7|4.9|0.8|1.1|1.2|0|2010|81|79|0|21004630|12|3|4|2
5304|3282|col|UMD|2000|3|9.9|3.2|4.5|1.1|0.2|0|2008|80.5|76|1|76845145|4|19|3|2
5305|3283|col|UMD|2000|24|10.1|6.5|0.8|0.4|1.3|0|2005|78.6|82|0|00004601|10|4|2|2
5306|3284|col|UMD|2000|3|13.8|3.2|1.4|0.8|0.2|0|2007|78.4|75|1|67422014|5|17|3|2
5307|3285|col|UMD|2000|3|9|3|2.5|1.1|0.3|0|2009|75.8|74|0|21320120|10|7|3|2
5308|3286|col|UMD|2010|24|15.5|10.5|0.8|0.7|2.4|0|2020|88.6|80|1|25319936|11|9|4|2
5309|3287|col|UMD|2010|16|16.9|11.8|0.6|0.7|1.4|0|2011|88.6|82|0|42029933|19|0|3|2
5310|3288|col|UMD|2010|16|13.6|10.6|2|0.6|1.9|0|2019|87.9|81|0|22229933|17|1|3|1
5311|3289|col|UMD|2010|3|15.8|4.4|5.1|1.5|0.3|0|2018|87.7|72|1|98986487|7|14|4|2
5312|3290|col|UMD|2010|3|21.6|3.4|1.9|0.7|0.1|0|2012|85.8|73|1|89663026|6|14|2|2
5313|3291|col|UMD|2010|3|14.8|3.6|4.9|1.2|0.1|0|2016|85.5|75|0|54682265|6|15|3|2
5314|3292|col|UMD|2010|6|14.8|5|3.4|0.6|0.7|0|2018|84.7|78|1|68777347|4|18|3|3
5315|3293|col|UMD|2010|3|15.1|5.3|2.8|1|0.4|0|2015|84.5|77|0|33471364|10|5|3|2
5316|3294|col|UMD|2010|24|12.3|6.9|1.9|0.8|1.3|0|2016|83.7|81|0|22216732|14|8|3|2
5317|3295|col|UMD|2010|16|11.9|7.8|1|0.2|2.1|0|2013|83.3|84|0|10018801|14|0|3|2
5318|3296|col|UMD|2010|12|12.5|5.8|1.4|0.8|0.7|0|2015|80.8|80|1|25334524|11|13|2|0
5319|3297|col|UMD|2010|3|10.2|5|2.1|1|0.5|0|2012|78.9|76|1|45522334|8|12|4|2
5320|3298|col|UMD|2010|3|9.4|3.7|2|1.2|0.6|0|2014|77.2|78|0|22230341|8|18|4|2
5321|2519|col|UMD|2010|3|8.5|4.7|2.1|0.8|0.3|0|2020|75.6|76|0|11210210|8|7|3|2
5322|3299|col|UMD|2010|3|8.5|2.9|2.5|0.4|0.1|0|2020|72.4|77|0|11220000|4|20|2|2
5323|3300|col|UMD|2010|3|6.1|1.4|0.4|0.3|0.2|0|2015|59.9|79|1|24100003|1|23|2|2
5324|3301|col|UMD|2020|1|20.4|4.9|4.2|1.3|0.3|0|2024|89.5|72|0|74661389|7|11|4|1
5325|3302|col|UMD|2020|24|16.5|9|1.9|1.1|1.1|0|2025|88.2|81|0|53359875|11|3|4|3
5326|3303|col|UMD|2020|24|13.7|9.5|1.3|1|1.9|0|2024|87.2|81|0|32128942|18|0|4|0
5327|3062|col|UMD|2020|1|14.7|2.8|4.8|1.9|0.1|0|2025|85.9|73|1|99947379|5|17|5|2
5328|3304|col|UMD|2020|3|15.1|4.1|3.7|1.3|0.2|0|2022|85|75|1|87875375|7|11|4|2
5329|3305|col|UMD|2020|15|14.5|5.8|2.5|1.1|0.5|0|2021|84.4|77|1|67765465|8|14|4|2
5330|3299|col|UMD|2020|3|15.1|4.3|2.2|1.2|0.1|0|2021|82.7|77|1|77764265|7|17|3|2
5331|3306|col|UMD|2020|24|9.8|9.2|1|1.1|0.8|0|2026|81.6|82|0|11106830|11|6|3|2
5332|3307|col|UMD|2020|12|12.6|6.2|1.2|0.8|0.8|0|2022|81.2|79|0|02122521|9|13|3|2
5333|3308|col|UMD|2020|3|11.4|4.1|2.6|1.2|0.2|0|2023|79.8|78|1|65654354|8|14|4|2
5334|3309|col|UMD|2020|3|13.8|2.2|2.1|0.7|0.1|0|2025|78.1|75|1|66533013|4|18|2|2
5335|3310|col|UMD|2020|3|11.6|1.9|1.8|1|0.2|0|2025|75.7|75|1|66422015|3|16|3|2
5336|3311|col|UMD|2020|3|7.3|4.3|2.2|0.9|0.1|0|2024|73.4|75|0|10210110|7|12|3|2
5337|3312|col|UMD|2020|12|9|4.4|0.9|0.4|0.3|0|2026|72|80|1|25211204|4|19|1|2
5338|3313|col|UMD|LEG|24|20.8|10.6|1.2|1.5|2.9|0|1995|92.8|82|0|84269986|7|0|7|3
5339|3314|col|UMD|LEG|4|19.5|7.9|2.6|2|0.6|0|1997|90.3|78|0|34596899|12|0|6|1
5340|3315|col|UMD|LEG|12|15.8|8.6|2.4|1.6|2.1|0|2000|89.9|81|1|57798996|7|8|6|1
5341|3271|col|UMD|LEG|3|18|5.5|3.6|2.7|0.3|0|2000|89.7|75|1|88995799|4|7|6|1
5342|3316|col|UMD|LEG|3|17|4.5|4.5|2.8|0.2|0|1999|89.4|75|1|87995698|9|8|6|2
5343|3276|col|UMD|LEG|24|15.6|8.8|0.9|1|2.3|0|2000|88|80|0|42128952|17|0|5|1
5344|3317|col|UNC|2000|24|22.6|10.2|0.9|1.5|0.4|0|2008|90.7|81|0|73259986|7|0|4|2
5345|3318|col|UNC|2000|24|17.5|10.7|1.7|1.2|1|0|2005|89.5|82|0|63359976|11|0|4|0
5346|3319|col|UNC|2000|3|16.6|3|6.6|2.1|0.1|0|2009|89.4|71|1|98996488|10|10|6|2
5347|3320|col|UNC|2000|3|12.9|4.3|6.9|2|0.3|0|2005|88.4|75|1|98977688|7|15|6|4
5348|3321|col|UNC|2000|6|20|4.1|2.2|1.8|0.7|0|2004|88.1|78|1|77796697|9|7|6|2
5349|3322|col|UNC|2000|24|13.4|9.6|1|0.4|2.8|0|2010|87.2|82|0|21018911|13|0|4|2
5350|3323|col|UNC|2000|24|15.6|8.2|3|1.2|0.1|0|2002|86.9|82|0|32468887|8|0|3|2
5351|3324|col|UNC|2000|24|12.9|6.8|3.5|1.1|0.7|0|2006|85.6|82|1|36857664|7|10|3|2
5352|3325|col|UNC|2000|6|13.1|4.7|2.7|1.8|1.3|0|2009|85.4|77|1|78865788|6|15|6|2
5353|3326|col|UNC|2000|24|14.7|6.2|1|1|1.8|0|2007|85.1|82|0|32128732|14|0|4|0
5354|3327|col|UNC|2000|12|14.9|5.4|2|1|1.1|0|2003|84.7|80|1|46567655|7|9|3|1
5355|3328|col|UNC|2000|3|15.8|4.9|2.7|0.9|0.2|0|2009|84.1|76|1|88765255|3|15|3|2
5356|3329|col|UNC|2000|24|13.7|6.7|0.8|1.1|1|0|2010|83.1|80|0|31117641|12|0|3|2
5357|3330|col|UNC|2000|3|9.9|2.7|2.7|1.4|0.3|0|2004|77.7|75|1|65632345|5|14|4|2
5358|3331|col|UNC|2000|6|7.7|4.9|2.8|1.2|0.1|0|2010|76.7|77|0|11330340|6|12|3|2
5359|3332|col|UNC|2000|6|7.3|3.8|2|1.3|0.8|0|2003|75.7|78|0|11220440|12|0|5|2
5360|3333|col|UNC|2010|24|17|10.4|1.5|1.1|1.5|0|2016|89.4|81|0|53249964|20|0|4|1
5361|3334|col|UNC|2010|24|16.9|10.1|2.4|1|1|0|2018|89.2|80|1|37759977|10|7|3|2
5362|3335|col|UNC|2010|3|18.5|5.7|4|1.3|0.3|0|2020|88.7|75|1|99997489|4|13|4|2
5363|3336|col|UNC|2010|24|13.7|9.9|1.3|0.6|2.9|0|2012|88.3|82|0|21118922|14|0|5|2
5364|3337|col|UNC|2010|24|16.3|9.6|0.9|0.9|1.5|0|2012|87.7|84|0|42139933|12|0|4|2
5365|3338|col|UNC|2010|3|17.5|3.2|4.2|1.5|0.2|0|2014|87|72|1|99986378|6|16|4|1
5366|3339|col|UNC|2010|24|16.8|8.5|2|0.5|0.5|0|2020|86.4|81|0|42249836|14|0|1|2
5367|3340|col|UNC|2010|3|8.1|2.6|9.8|1.2|0.2|0|2012|86.2|75|0|33541142|7|11|4|0
5368|3341|col|UNC|2010|3|16.9|5.8|2.4|1.2|0.3|0|2019|85.9|80|1|99887477|6|16|4|2
5369|3342|col|UNC|2010|12|18.3|4.7|2.8|0.8|0.2|0|2017|85.8|80|1|69898258|5|15|2|2
5370|3343|col|UNC|2010|3|17.1|3.5|3.2|1.2|0.3|0|2018|85.4|72|1|99875267|5|17|4|2
5371|3344|col|UNC|2010|24|10.3|6.5|5.1|1.1|0.5|0|2018|85.1|78|0|13523563|11|6|3|0
5372|3345|col|UNC|2010|6|13.9|6.5|2.9|1.3|0.3|0|2013|84.9|79|1|79877688|4|18|4|1
5373|3346|col|UNC|2010|24|14.2|6.8|1.7|1.3|0.9|0|2014|84.9|81|0|32237762|15|0|4|1
5374|3347|col|UNC|2010|24|12.5|9.5|1|1|1.2|0|2017|84.8|81|0|21117931|17|0|4|2
5375|3348|col|UNC|2010|3|11.4|3.7|2.4|1|0.5|0|2018|79.4|76|1|66633236|7|18|4|2
5376|3349|col|UNC|2020|24|19.8|9.4|2.7|1.5|1.4|0|2026|91.5|82|0|74589999|15|2|5|2
5377|3350|col|UNC|2020|24|16.3|13.1|1.5|0.8|1.7|0|2022|90.3|82|0|42249944|17|0|4|2
5378|3351|col|UNC|2020|3|21.2|3.6|3.5|1.2|0.2|0|2024|88.3|72|1|99996279|5|15|4|2
5379|3352|col|UNC|2020|16|17|8.7|2.1|0.6|1.2|0|2026|88|83|1|26559936|13|9|3|2
5380|3021|col|UNC|2020|24|12.2|8.8|2.2|1.4|0.4|0|2024|84.8|82|1|37737877|6|15|3|1
5381|1574|col|UNC|2020|3|16.7|3.7|2.8|1.1|0.2|0|2023|84.4|76|0|44471165|4|16|3|2
5382|2868|col|UNC|2020|12|15.1|6.1|1.8|0.6|0.7|0|2022|83.6|80|1|58567527|8|18|2|2
5383|3353|col|UNC|2020|3|14|3.8|3|1.3|0.2|0|2026|82.9|75|0|33460363|10|8|4|2
5384|2597|col|UNC|2020|3|9.4|2.9|6.2|1.1|0.3|0|2025|82.7|75|0|33541142|8|10|3|2
5385|3354|col|UNC|2020|24|9.5|7.6|1.4|0.8|0.9|0|2021|80.1|83|0|00105810|18|0|3|1
5386|3355|col|UNC|2020|24|7.3|6.5|1.5|1.3|0.8|0|2023|77.7|79|0|11202641|8|13|4|0
5387|2694|col|UNC|2020|3|11.5|2.8|1.2|0.7|0.4|0|2024|75.1|75|1|45311106|5|21|3|0
5388|3356|col|UNC|2020|3|7.4|3.4|1.1|0.7|0.7|0|2025|71.1|75|1|25200205|5|15|3|2
5389|3357|col|UNC|2020|3|8.2|1.7|1.8|0.5|0.2|0|2021|69.2|77|1|45312004|3|23|2|2
5390|2441|col|UNC|2020|12|6.5|4.5|0.7|0.4|0.4|0|2025|68.2|80|1|14101204|7|18|1|2
5391|3358|col|UNC|LEG|24|19.2|8.2|2.7|1.5|1.7|0|1995|91.1|82|1|48889999|11|7|5|2
5392|3359|col|UNC|LEG|3|20.9|6.1|3.5|2|0.4|0|2001|90.6|75|1|88995799|8|6|6|1
5393|3360|col|UNC|LEG|24|22.2|10.5|0.8|0.8|0.8|0|1998|90.3|82|0|62149946|8|0|3|2
5394|3361|col|UNC|LEG|12|20|5.5|1.6|2.2|0.8|0|1983|88.9|80|1|68698897|9|11|6|2
5395|3362|col|UNC|LEG|24|16.6|8.2|1|0.5|2.7|0|1995|88.5|82|0|42029823|10|0|4|2
5396|3363|col|UNC|LEG|24|14.7|9.6|1.9|2.3|0.6|0|1993|88.3|82|0|43358993|10|0|6|1
5397|3364|col|UNC|LEG|3|16.8|3.2|4.2|1|0.1|0|1998|85.5|75|1|86885057|4|8|3|1
5398|3365|col|UNC|LEG|12|15.6|5.1|1.9|1.2|0.9|0|1998|85|80|1|46577664|5|9|4|2
5399|3366|col|UNC|LEG|16|15.8|7.6|0.7|0.6|1.2|0|1993|84.9|83|0|31029812|10|0|3|2
5400|3367|col|USC|2000|24|19.1|9|1.7|1.7|1.5|0|2002|90.6|82|0|74379997|10|0|6|2
5401|3368|col|USC|2000|6|20.7|4.5|3.3|1.5|0.4|0|2008|89|77|1|99998599|5|13|5|3
5402|3369|col|USC|2000|28|14.3|9|1.3|1|2.9|0|2009|88.7|81|0|42157942|12|0|6|3
5403|3370|col|USC|2000|3|16.9|4|3.1|2.2|0.3|0|2006|87|76|1|99986699|6|18|6|1
5404|3371|col|USC|2000|2|19.4|4.1|1.8|1.2|0.1|0|2004|85.4|77|1|66583266|6|7|3|0
5405|3372|col|USC|2000|6|17.3|6.6|1.6|1|0.2|0|2006|85.2|79|0|23272564|5|5|3|2
5406|3373|col|USC|2000|3|12.5|2.1|5.8|1.7|0|0|2002|84.6|75|0|42571373|9|0|5|2
5407|3374|col|USC|2000|3|12.3|4.2|4.7|1.4|0.3|0|2009|84.5|77|1|76876475|8|12|4|2
5408|3375|col|USC|2000|6|13|4.7|2.6|2.5|0.2|0|2003|84.4|78|0|22461682|10|0|6|2
5409|3376|col|USC|2000|16|10.7|9.4|1.2|0.6|1.3|0|2010|83|81|0|10107911|9|4|3|2
5410|3377|col|USC|2000|3|14.4|3.3|2.1|1.1|0.2|0|2009|81|77|1|66553144|6|11|3|2
5411|3378|col|USC|2000|24|11.1|7.9|1.5|0.8|0.4|0|2004|80.9|82|0|10115720|9|0|2|2
5412|3379|col|USC|2000|3|13.8|3.5|1.2|1.1|0.4|0|2007|79.5|75|1|57421225|6|14|4|2
5413|3380|col|USC|2000|24|10.1|4.4|0.8|0.6|1.3|0|2003|76.8|82|0|00003501|9|0|3|2
5414|3381|col|USC|2000|12|6.7|5.3|1.3|0.8|0.2|0|2005|71.8|80|0|00010310|10|1|2|2
5415|3382|col|USC|2010|16|16.2|8.6|1.1|1.2|2.7|0|2020|89.3|82|0|53239963|18|0|6|2
5416|3383|col|USC|2010|3|12.8|3.7|7.8|2|0.2|0|2018|88.8|71|1|87965587|9|12|5|1
5417|3376|col|USC|2010|16|17.1|10.3|1.6|0.5|1.4|0|2011|88.6|81|0|53239935|8|6|3|2
5418|3384|col|USC|2010|24|18.2|6.6|2.5|0.7|0.6|0|2019|87.1|82|1|59769648|6|16|2|2
5419|3385|col|USC|2010|24|15.7|7.4|1.6|0.8|1.7|0|2018|86.9|82|0|43239833|12|3|4|1
5420|3386|col|USC|2010|24|14.7|9.3|1.3|0.8|1.4|0|2019|86.6|83|0|32129932|16|0|3|2
5421|3387|col|USC|2010|3|17.8|6.4|2.3|0.9|0.3|0|2014|86.3|77|0|33381467|10|5|3|2
5422|3388|col|USC|2010|3|11.6|4.9|5.5|1.2|0.4|0|2016|85.4|75|0|43562363|10|5|4|2
5423|3389|col|USC|2010|3|13|2.7|3.5|1.8|0|0|2012|82.3|67|0|44550362|6|13|5|2
5424|3390|col|USC|2010|7|8.3|4.7|3.5|1.9|1|0|2017|82.2|74|0|23530662|7|10|6|2
5425|3391|col|USC|2010|3|12.3|3.9|1.2|0.8|1.2|0|2017|79.7|77|1|57322418|6|18|4|2
5426|3392|col|USC|2010|24|12.3|7|0.5|0.4|0.8|0|2015|79.6|82|0|10006700|14|1|2|2
5427|3393|col|USC|2010|3|13.4|2.5|1.9|1.4|0.2|0|2020|79.6|75|1|77642247|5|17|4|2
5428|3394|col|USC|2010|3|9.3|1.7|5.3|0.8|0.1|0|2013|78.9|72|0|32431012|6|11|3|2
5429|3395|col|USC|2010|3|12.5|2.4|1.7|1|0.2|0|2015|77.1|78|1|66433125|4|14|3|2
5430|3396|col|USC|2010|3|8.3|4.3|2.3|0.8|0.3|0|2019|75.3|79|0|11230120|7|12|3|2
5431|3397|col|USC|2020|24|16.4|8.7|2.4|0.8|2.9|0|2021|90.4|83|0|53369956|11|3|5|2
5432|1671|col|USC|2020|3|18.5|4.2|2.8|0.7|1.3|0|2026|87.3|75|1|89775448|9|15|4|2
5433|3398|col|USC|2020|8|14.2|8.3|3.3|0.8|0.9|0|2022|87.1|80|1|36748855|9|11|3|0
5434|3399|col|USC|2020|8|13.9|6.2|4.3|1.1|0.8|0|2023|87|80|1|47857675|9|12|3|0
5435|3400|col|USC|2020|3|16.3|2.9|4.3|1.5|0.2|0|2024|86.1|76|1|87895387|5|8|4|2
5436|3401|col|USC|2020|3|17.7|3.7|3.1|1.4|0.2|0|2023|86|75|1|99886377|5|16|4|2
5437|3402|col|USC|2020|3|15.8|3.5|4.2|0.6|0.2|0|2025|84.5|75|0|43471036|10|6|2|2
5438|3403|col|USC|2020|3|10.9|4.6|3.3|2.2|0.8|0|2024|84.2|75|0|44551772|7|13|7|2
5439|3404|col|USC|2020|24|14.8|6.5|1.7|1|0.4|0|2026|83.7|82|0|32237643|15|0|3|2
5440|3405|col|USC|2020|12|9.5|5.9|4.2|1.3|0.5|0|2025|83.1|80|0|13563562|9|10|3|2
5441|3406|col|USC|2020|3|13.6|2.9|2.8|0.6|0|0|2021|79.4|74|1|76643013|5|15|2|2
5442|3407|col|USC|2020|3|11.8|4.5|1.2|1|0.2|0|2025|77.7|75|1|56411126|4|21|3|2
5443|3408|col|USC|2020|12|11|6.4|0.6|0.4|0.5|0|2022|77|81|0|00012500|14|0|1|2
5444|3409|col|USC|2020|24|7|5.2|0.5|0.5|2.2|0|2023|75.8|83|0|00003701|16|0|4|2
5445|3410|col|USC|2020|3|7.7|3.5|0.7|0.5|0.5|0|2022|69.3|80|0|00000200|7|14|2|2
5446|3411|col|USC|2020|3|5.7|1.8|2.7|0.5|0|0|2021|67|73|0|10210000|5|11|2|2
5447|3412|col|UVA|2000|1|19.8|3.8|6.1|1.8|0|0|2008|90.5|72|1|99976499|8|11|5|2
5448|3413|col|UVA|2000|24|14.3|9.9|2.2|1.5|1.3|0|2003|88.5|82|0|43458983|10|0|5|2
5449|3414|col|UVA|2000|7|18.6|3.1|4.1|0.9|0.4|0|2002|86.9|77|1|77796168|4|7|3|1
5450|3415|col|UVA|2000|3|18.4|4|3.7|0.9|0.1|0|2007|86.5|75|1|88886058|6|13|3|2
5451|3416|col|UVA|2000|3|16.6|6|2.8|1|0.1|0|2009|85.6|78|0|33481477|9|4|3|2
5452|3417|col|UVA|2000|12|14|5.8|2.7|1.7|0.6|0|2002|85.4|80|0|13484783|9|0|4|2
5453|3418|col|UVA|2000|12|16.5|6.1|0.9|0.9|0.8|0|2005|84.3|80|1|58457537|7|17|3|2
5454|3419|col|UVA|2000|12|14.8|6|1.4|0.6|0.5|0|2004|82.3|80|0|01154522|10|0|2|2
5455|3420|col|UVA|2000|28|12|7.2|1.3|0.6|0.3|0|2010|80.1|79|0|10123610|11|0|2|2
5456|3421|col|UVA|2000|3|13.5|2.1|3.4|0.6|0.1|0|2003|79.8|75|1|65653013|5|10|2|2
5457|3422|col|UVA|2000|6|11.8|4.4|1.1|0.6|0.7|0|2008|77.7|77|1|35311306|7|15|3|2
5458|3423|col|UVA|2000|3|8.9|3.8|2.6|1.2|0.3|0|2010|77.1|73|1|66723237|3|21|4|2
5459|3424|col|UVA|2000|12|9.9|5.7|0.9|0.6|0.4|0|2008|75.7|80|1|25212405|5|18|2|2
5460|3425|col|UVA|2000|3|8.4|2.3|2.8|1.1|0.2|0|2009|74.6|74|0|21320120|6|10|3|2
5461|3426|col|UVA|2000|3|6.5|1.9|0.9|0.5|0.1|0|2009|63.6|78|0|00000000|2|17|2|2
5462|3420|col|UVA|2010|28|18|8.3|1.2|0.7|0.5|0|2012|86.5|79|0|52168744|10|1|2|2
5463|3427|col|UVA|2010|7|13.6|4.2|5.5|1.5|0|0|2019|86.1|77|1|88987487|2|16|4|0
5464|3428|col|UVA|2010|3|18.2|4.1|3.1|0.9|0.2|0|2016|85.8|76|1|88786158|10|12|3|1
5465|3429|col|UVA|2010|24|13.1|8.9|1.5|1.3|0.4|0|2013|84.5|80|0|21217862|17|0|3|2
5466|3430|col|UVA|2010|3|10.8|4.2|5.9|1.2|0.1|0|2020|84.2|69|1|75844254|6|11|3|2
5467|3431|col|UVA|2010|14|16.3|4|2.2|0.9|0.5|0|2013|83.7|78|1|68676255|9|14|3|2
5468|3432|col|UVA|2010|12|15.2|5.1|2|0.6|0.6|0|2019|83|79|1|35466333|7|8|2|1
5469|3433|col|UVA|2010|24|13.7|6.8|0.6|0.8|1.3|0|2020|82.9|81|0|31017721|10|5|3|0
5470|3434|col|UVA|2010|3|15.4|4.5|2.1|0.7|0.1|0|2019|82|73|1|89644126|4|21|2|1
5471|1517|col|UVA|2010|4|9.9|7.4|1.8|1.2|0.6|0|2020|81.1|79|0|01231650|12|9|4|0
5472|3435|col|UVA|2010|1|11|3|4.4|1.1|0.1|0|2016|81|74|1|87816136|5|19|3|2
5473|3436|col|UVA|2010|28|13.8|6.1|0.8|0.6|0.6|0|2016|80.7|79|0|20024511|13|0|2|1
5474|3437|col|UVA|2010|1|11.7|4.2|3.1|0.9|0.1|0|2018|80.2|74|1|76714124|6|15|3|1
5475|3438|col|UVA|2010|14|12.2|4|1.7|0.7|0.5|0|2015|78.6|78|1|35432215|8|15|3|0
5476|3439|col|UVA|2010|24|6|6.2|1.6|1.2|1.4|0|2018|77.5|80|0|01202731|10|3|4|2
5477|3440|col|UVA|2010|3|7.3|2|3.9|1.6|0.2|0|2012|76.5|71|0|32430341|7|2|5|2
5478|3441|col|UVA|2020|1|14.3|3.6|6.2|2|0.5|0|2024|88.4|75|0|64752585|10|8|6|1
5479|3442|col|UVA|2020|16|13|7.1|1|0.5|2.6|0|2021|85.1|85|1|15318807|12|11|4|1
5480|2502|col|UVA|2020|14|16|6.8|1.8|0.6|0.4|0|2021|84.3|79|1|58567536|3|17|2|3
5481|3443|col|UVA|2020|12|15.6|6.2|1.6|0.8|0.5|0|2026|83.8|80|1|35467543|12|9|2|2
5482|3444|col|UVA|2020|12|15.3|6.4|1.4|0.5|0.4|0|2022|82.7|80|0|01154523|10|1|1|2
5483|3430|col|UVA|2020|3|10.7|2.6|5.4|1|0.1|0|2023|81.7|69|1|75844033|5|12|3|2
5484|3445|col|UVA|2020|12|8.1|6.9|0.8|1.3|2.3|0|2024|81.4|79|0|01111841|12|5|6|2
5485|2443|col|UVA|2020|3|14.4|2.7|2.9|0.8|0.1|0|2025|80.9|75|1|89755027|3|23|3|2
5486|3446|col|UVA|2020|3|9.3|2.9|4.3|1.2|0.2|0|2025|79.5|75|1|75744145|4|14|4|2
5487|3447|col|UVA|2020|3|9.3|3.7|3.4|1.6|0.1|0|2026|79.3|75|1|65743356|6|16|4|2
5488|3448|col|UVA|2020|3|12.4|4.1|1.4|0.9|0.4|0|2023|78.6|75|1|56421215|5|16|3|2
5489|1761|col|UVA|2020|3|5.9|3.6|4.4|0.9|0.1|0|2026|75.6|75|0|21431021|6|20|3|2
5490|3449|col|UVA|2020|3|10.6|3.6|1.4|0.8|0.3|0|2026|75.4|75|1|45311104|6|17|3|2
5491|3114|col|UVA|2020|24|6.9|5.1|0.2|0.6|1.9|0|2022|74.2|83|0|00003701|19|0|3|2
5492|3450|col|UVA|2020|24|5.4|5.3|1.4|0.5|1.1|0|2025|72.3|82|0|00002501|13|0|2|2
5493|3451|col|UVA|2020|3|4.1|1.5|1.6|0.3|0.2|0|2025|60.2|75|0|00000000|3|12|2|2
5494|3452|col|UVA|LEG|24|19|11.7|1|0.6|3.1|0|1983|91.8|88|0|62159925|12|0|5|1
5495|3453|col|UVA|LEG|24|21|9.2|1.2|0.7|0.4|0|1998|88.8|82|0|52159846|11|0|2|2
5496|3454|col|UVA|LEG|8|18.1|8.7|1.6|0.9|0.8|0|1995|88|80|0|63248866|12|0|3|2
5497|3455|col|UVA|LEG|3|18.8|3.5|4.6|0.8|0.2|0|1993|87.5|73|1|98886049|6|11|3|2
5498|3456|col|UVA|LEG|3|16|3|4.3|1.4|0.2|0|1995|85.7|75|1|87885376|6|8|4|2
5499|3457|col|UVA|LEG|3|18.1|4.4|1.8|0.7|0.1|0|1998|83.9|75|1|65462135|6|7|2|2
5500|3458|col|WAKE|2000|14|19.5|8.2|1.9|2.1|1.5|0|2003|91|79|1|68798998|9|7|7|2
5501|3459|col|WAKE|2000|1|15.3|4.5|6.6|2.4|0|0|2005|89.7|72|1|97956598|7|10|6|2
5502|3460|col|WAKE|2000|12|15.8|10.7|1.3|1.4|1.4|0|2010|88.9|81|0|13277973|11|5|5|3
5503|3461|col|WAKE|2000|24|17.9|7.7|2.6|1.3|0.8|0|2002|88.8|81|0|64479788|11|0|4|2
5504|3462|col|WAKE|2000|3|18.8|3.3|3.5|1.9|0.6|0|2009|88.2|75|1|98895598|9|9|6|3
5505|3463|col|WAKE|2000|1|13.2|4.9|6|1.7|0.6|0|2010|88.1|72|0|54631685|9|4|5|1
5506|3464|col|WAKE|2000|12|15|8.5|2|1.4|1.5|0|2009|88.1|79|0|14376884|12|6|5|1
5507|3465|col|WAKE|2000|16|16.3|8.9|1|1.3|1.1|0|2006|87.3|83|0|52249963|14|0|4|2
5508|3466|col|WAKE|2000|3|18.2|3.6|4.3|1|0.1|0|2006|86.9|75|1|99997169|6|18|3|2
5509|3467|col|WAKE|2000|16|17|7.4|0.6|0.7|1.4|0|2007|86|83|0|42039823|19|0|3|2
5510|3468|col|WAKE|2000|24|10.3|7.7|1.5|1.2|0.9|0|2004|82|82|0|11215840|10|0|4|2
5511|3469|col|WAKE|2000|12|12.3|7.3|1.3|0.5|0.8|0|2003|81.5|80|0|00123711|11|0|2|2
5512|3470|col|WAKE|2000|6|11.6|6.7|1.9|0.7|0.3|0|2006|80.5|78|1|35433523|9|10|3|2
5513|3471|col|WAKE|2000|3|10.2|3.4|4.2|0.6|0.1|0|2003|79.1|75|1|55634012|5|13|2|2
5514|3472|col|WAKE|2000|3|8.7|5.6|1.8|1.4|0.2|0|2010|77.5|76|0|10220440|12|5|4|2
5515|3473|col|WAKE|2000|16|8.4|5.8|0.4|0.5|1.6|0|2008|76.2|84|0|00005701|12|2|3|2
5516|3474|col|WAKE|2010|24|15.6|10.2|2.4|0.7|1.6|0|2016|89|81|0|43349956|16|0|3|2
5517|3475|col|WAKE|2010|28|19.2|9.8|0.5|0.6|1.6|0|2017|88.9|81|0|62069934|18|0|3|2
5518|3476|col|WAKE|2010|3|16.2|3.8|5.5|1.5|0.3|0|2017|88|75|1|98996488|7|13|4|2
5519|3477|col|WAKE|2010|3|14.5|4.8|4.3|1|0.3|0|2015|85.5|75|0|43571255|9|6|3|2
5520|3478|col|WAKE|2010|3|15.6|3|4.6|1.2|0|0|2020|85.2|72|0|54571156|6|14|3|2
5521|3479|col|WAKE|2010|24|16.1|7|1.1|0.8|0.6|0|2012|84.4|79|1|25328643|10|7|2|2
5522|3480|col|WAKE|2010|16|13.7|9|0.9|0.4|1.2|0|2020|84.1|82|0|20019911|18|0|2|0
5523|3481|col|WAKE|2010|3|16.7|3.1|2.5|1.1|0.1|0|2012|83.3|74|1|76663144|7|12|3|2
5524|3482|col|WAKE|2010|16|11.1|9.4|0.3|0.4|2|0|2018|83.1|85|0|10008901|20|0|3|2
5525|3483|col|WAKE|2010|12|13.1|7.6|1.5|0.6|0.6|0|2019|82.5|80|0|01134722|11|5|2|0
5526|3484|col|WAKE|2010|3|12.5|4.2|3.5|0.5|0|0|2017|80.5|75|1|65644013|7|12|2|2
5527|3485|col|WAKE|2010|6|12.1|6.5|1.4|0.5|0.1|0|2020|79|77|0|00120310|9|9|2|0
5528|3486|col|WAKE|2010|12|8.9|6.1|0.9|0.6|0.7|0|2017|75.8|82|0|00012501|7|12|2|2
5529|3487|col|WAKE|2010|12|7.3|4.7|0.9|0.5|0.3|0|2020|70.2|80|0|00000200|5|7|1|2
5530|3488|col|WAKE|2010|3|4.7|2.3|3|1.1|0.2|0|2015|69.9|73|0|20310110|12|0|3|2
5531|3489|col|WAKE|2010|3|7.2|2.3|1.6|1.1|0.1|0|2015|69.7|74|1|45401115|3|23|3|2
5532|2052|col|WAKE|2020|3|18.8|3.5|6.4|1.8|0.1|0|2023|90.2|75|1|99997499|5|16|5|2
5533|3490|col|WAKE|2020|2|18.5|6.4|5.2|1.2|0.4|0|2022|90.2|76|0|54694599|12|10|4|0
5534|3491|col|WAKE|2020|3|21.4|6.5|1.9|1.3|0.2|0|2026|88.6|75|1|89784588|9|16|4|2
5535|3492|col|WAKE|2020|12|14.6|6.6|3.7|1.7|1|0|2022|88.1|79|0|24686796|9|8|5|2
5536|3493|col|WAKE|2020|2|18.3|5.1|2.8|1.2|0.5|0|2025|87.2|76|0|44482388|10|11|4|2
5537|3494|col|WAKE|2020|3|14.7|3.8|2.7|1.7|0.3|0|2025|84|75|0|44460573|9|9|5|2
5538|3495|col|WAKE|2020|3|15.6|2.8|3.5|1.4|0|0|2024|83.9|75|1|86874265|8|8|4|2
5539|3496|col|WAKE|2020|24|13.5|6.8|1.5|0.5|1.5|0|2024|83.9|82|1|25318716|11|10|3|2
5540|3497|col|WAKE|2020|24|11.2|5.8|1.7|1|1.5|0|2026|82.3|82|0|12215721|13|3|4|2
5541|3498|col|WAKE|2020|24|9.6|7.9|1.6|0.6|1.3|0|2024|81.3|82|0|01105811|14|5|3|2
5542|3499|col|WAKE|2020|3|12.9|2.1|2.5|1.3|0|0|2021|79|74|1|76642145|6|14|4|2
5543|3487|col|WAKE|2020|12|10.3|5.2|0.6|0.5|0.4|0|2021|74.7|80|1|14212304|7|13|1|2
5544|3500|col|WAKE|2020|3|5.1|1.3|0.6|0.7|0.1|0|2024|59.7|75|1|24100003|2|23|2|2
5545|3501|col|WAKE|LEG|24|20.8|14.7|3.2|0.7|3.3|0|1997|94.8|83|0|74489969|8|0|6|4
5546|3502|col|WAKE|LEG|12|21.2|7.4|2.3|1.8|0.9|0|1993|90.8|79|0|24498899|12|0|5|3
5547|3503|col|WAKE|LEG|1|20.1|3.6|5.2|1.5|0.2|0|1995|89.8|74|1|98976399|6|7|4|1
5548|3504|col|WAKE|LEG|3|17.5|2.3|2|0.7|0.1|0|1999|81.8|75|1|65462024|6|8|2|2
5549|3505|col|WIS|2000|3|19.5|4.8|4.4|1.8|0.1|0|2004|89.5|75|1|97996599|12|7|5|2
5550|3506|col|WIS|2000|6|19.9|5.4|2|0.9|0.3|0|2007|86.8|78|0|24383367|11|7|3|0
5551|3507|col|WIS|2000|24|13.1|7.6|1.9|1.6|1.3|0|2004|86.1|82|0|32338872|10|0|5|2
5552|3508|col|WIS|2000|2|16.2|6.5|3.1|0.8|0.2|0|2003|85.9|77|1|66775467|8|8|3|0
5553|3509|col|WIS|2000|3|15.3|4.5|2.6|1.7|0.5|0|2010|85.2|73|1|89864578|7|15|5|2
5554|3510|col|WIS|2000|24|15.4|5.8|1.6|0.5|1.3|0|2010|84.4|82|0|42138613|7|5|2|1
5555|3511|col|WIS|2000|4|12.7|4.6|1.5|0.8|1.1|0|2009|81|79|0|02131521|10|8|4|1
5556|3512|col|WIS|2000|24|12.4|6.6|0.8|0.6|0.8|0|2008|80.3|82|0|11006600|9|7|2|2
5557|3513|col|WIS|2000|3|14.2|3|2.4|0.8|0.1|0|2006|80.1|75|1|77643024|5|15|3|2
5558|3514|col|WIS|2000|6|8.2|6.7|2.5|0.9|0.5|0|2009|79|79|0|11331531|11|5|3|2
5559|3515|col|WIS|2000|3|11.6|3.6|2.2|0.9|0.4|0|2010|78.6|74|1|67523116|6|21|3|2
5560|3516|col|WIS|2000|3|9.6|3.9|2.7|1.6|0.1|0|2008|78.6|75|1|65733457|5|14|4|2
5561|3517|col|WIS|2000|3|10.3|1.9|1.7|0.6|0|0|2003|72|75|0|00110000|9|0|2|2
5562|3518|col|WIS|2000|3|6.5|2.4|1.7|0.6|0|0|2005|66.8|75|1|35301003|3|23|2|2
5563|3519|col|WIS|2010|24|17.3|10.1|4.5|1.1|1.3|0|2019|91.6|81|0|64689999|10|0|4|2
5564|3520|col|WIS|2010|24|18.8|8.2|2.6|0.8|1.5|0|2015|89.8|84|1|37789959|9|6|3|2
5565|3521|col|WIS|2010|3|18.1|4.1|4.7|0.7|0.1|0|2011|87.2|73|1|98886049|7|12|2|2
5566|3510|col|WIS|2010|24|18.3|7.2|1.6|0.5|0.9|0|2011|86.8|82|1|36459736|6|10|2|1
5567|3522|col|WIS|2010|12|15.7|5.8|3|1.1|0.4|0|2016|85.8|79|0|24485476|8|10|3|0
5568|3523|col|WIS|2010|24|11|6.9|0.9|0.6|2.1|0|2013|82.4|82|0|11006701|10|9|4|2
5569|3524|col|WIS|2010|24|13.1|4.5|0.6|0.5|1.9|0|2020|81.1|82|1|15206606|7|9|3|2
5570|3525|col|WIS|2010|24|10.1|7.3|2|0.7|0.8|0|2013|80.9|78|0|01203621|11|2|2|2
5571|3526|col|WIS|2010|12|12.4|6.1|1.4|0.8|0.6|0|2014|80.8|81|0|02133521|13|12|2|1
5572|3527|col|WIS|2010|3|10.7|3.8|4|0.7|0.1|0|2014|79.9|74|0|22431012|8|9|2|2
5573|3528|col|WIS|2010|3|9.8|4|4.2|0.8|0.1|0|2020|79.7|72|1|76734024|4|18|3|2
5574|3529|col|WIS|2010|3|11.1|5.1|2.3|1|0.1|0|2013|79.3|73|1|66623226|3|20|3|2
5575|3530|col|WIS|2010|3|14.5|2.1|2|0.6|0.3|0|2017|78.9|75|1|78543017|4|20|2|2
5576|3531|col|WIS|2010|3|12.1|2.3|2.5|1.2|0|0|2018|78.1|75|1|76643136|5|18|3|2
5577|3532|col|WIS|2010|3|8.6|5.1|1.8|0.8|0.9|0|2018|77.2|77|0|10110410|19|3|4|2
5578|3533|col|WIS|2010|3|8.8|4|1.9|0.7|0.2|0|2014|74.1|75|1|45411003|6|18|2|2
5579|3534|col|WIS|2020|2|19.7|8.2|2.1|1.2|0.7|0|2022|89.3|76|0|34482788|11|8|4|0
5580|3535|col|WIS|2020|3|20.7|3.8|4.3|1|0|0|2026|88.4|75|1|98896179|9|10|3|2
5581|3536|col|WIS|2020|3|19.1|5.1|2.3|1.1|0.1|0|2026|86.3|75|1|99885267|6|17|3|2
5582|3537|col|WIS|2020|2|19.6|5.3|1.8|0.7|0.2|0|2025|85.8|76|1|78574246|8|16|2|2
5583|3538|col|WIS|2020|24|13.1|8.5|1.5|0.5|1.2|0|2026|84.3|82|0|22118812|11|11|2|2
5584|3528|col|WIS|2020|3|13.9|3.4|4|0.8|0|0|2021|82.5|72|1|87754024|5|15|2|2
5585|3539|col|WIS|2020|12|11.3|6.3|2.5|1.2|0.4|0|2023|82.1|79|0|02352562|9|3|3|2
5586|3540|col|WIS|2020|24|12.1|6.9|2.5|0.3|0.5|0|2023|81.7|84|0|12237612|7|8|1|2
5587|2430|col|WIS|2020|1|9.2|3.3|3.9|2.1|0.1|0|2024|80.8|72|0|43510462|6|14|6|2
5588|3541|col|WIS|2020|3|16.8|3.9|0.9|0.6|0.1|0|2024|80.6|75|0|11030012|7|10|2|2
5589|3531|col|WIS|2020|3|14.1|4|2.1|0.8|0|0|2022|80.2|75|1|77643024|5|20|2|2
5590|3542|col|WIS|2020|3|9.2|2.4|2.7|0.8|0.1|0|2025|74.3|75|0|22320010|4|22|3|2
5591|3543|col|WIS|2020|12|3.9|2.6|1.3|0.3|0.5|0|2025|62.3|79|0|00000100|7|18|1|2
5592|3544|col|WIS|LEG|14|22.1|5.8|3.1|1.8|0.6|0|1993|90.7|79|1|89998799|5|10|6|4
5593|3545|col|WIS|LEG|3|16.8|4.3|1.9|0.9|0.4|0|1999|83.7|75|1|66552244|7|8|3|2$d$,E'\n') l) q;
insert into rtt.coaches select a[1]::int,a[2],a[3],string_to_array(a[4],','),a[5],string_to_array(a[6],',')::int[] from (select string_to_array(l,'|') a from regexp_split_to_table($d$1|nba|Red Auerbach|1960|RP|82,66,80,60,53,76,97,44
2|nba|Alex Hannum|1960,1970|PO|44,61,74,66,95,66,37,28
3|nba|Red Holzman|1960,1970,1980|MO|57,78,95,71,64,91,48,46
4|nba|Fred Schaus|1960|ST|68,62,40,40,26,44,80,88
5|nba|Gene Shue|1960,1970,1980|RP|71,46,42,55,78,55,83,37
6|nba|Dolph Schayes|1960,1970|PO|42,57,70,63,90,63,35,27
7|nba|Richie Guerin|1960,1970|MO|47,65,79,59,77,54,40,28
8|nba|Jack Ramsay|1960,1970,1980|MO|73,76,93,70,78,55,86,39
9|nba|Bill Russell|1960,1970|GG|70,45,41,46,64,92,82,46
10|nba|Dick Motta|1960,1970,1980,1990|GG|50,68,83,62,76,85,42,42
11|nba|Larry Costello|1960,1970|PO|47,64,78,66,95,66,39,28
12|nba|Bill Sharman|1960,1970|RP|80,67,82,62,25,42,94,42
13|nba|Butch van Breda Kolff|1960,1970|MO|61,71,86,64,26,39,72,32
14|nba|Johnny Kerr|1960|MO|61,59,72,54,22,32,72,32
15|nba|Paul Seymour|1960|RP|65,42,38,52,74,52,76,34
16|nba|Jack McMahon|1960|ST|65,59,38,38,26,42,76,85
17|nba|Charley Wolf|1960|ST|48,57,70,52,24,40,36,80
18|nba|Harry Gallatin|1960|PO|11,27,34,60,86,76,34,38
19|nba|Lenny Wilkens|1960,1970,1980,1990,2000|MO|52,71,87,65,57,81,44,40
20|nba|Al Attles|1960,1970,1980|GG|48,56,39,44,61,87,39,80
21|nba|Tom Heinsohn|1960,1970|RP|80,66,81,61,24,42,94,42
22|nba|K.C. Jones|1970,1980,1990|PO|52,71,86,64,89,62,43,30
23|nba|Bill Fitch|1970,1980,1990|PO|66,43,39,60,86,83,78,42
24|nba|Cotton Fitzsimmons|1970,1980,1990|RP|80,62,48,24,18,41,91,48
25|nba|Doug Moe|1970,1980,1990|RP|82,73,89,67,27,43,96,43
26|nba|John MacLeod|1970,1980,1990|MO|67,70,85,64,26,38,79,36
27|nba|Hubie Brown|1970,1980,2000|GG|49,67,82,62,59,85,41,42
28|nba|Don Nelson|1970,1980,1990,2000|RP|90,84,69,36,24,42,93,80
29|nba|Tom Nissalke|1970,1980|PO|12,27,35,57,81,78,35,39
30|nba|Billy Cunningham|1970,1980|ST|72,60,42,58,83,58,85,86
31|nba|Larry Brown|1970,1980,1990,2000,2010|GG|54,74,90,68,80,93,45,46
32|nba|Jerry Sloan|1970,1980,1990,2000,2010|GG|52,71,87,65,64,91,44,78
33|nba|Del Harris|1970,1980,1990|PO|43,59,72,62,89,62,36,27
34|nba|Paul Westhead|1970,1980,1990|RP|84,66,50,25,19,44,97,50
35|nba|Pat Riley|1980,1990,2000|RP|82,53,48,62,89,93,97,46
36|nba|Chuck Daly|1980,1990|GG|48,66,80,60,68,97,44,48
37|nba|Frank Layden|1980|GG|12,29,37,57,82,83,37,42
38|nba|Mike Fratello|1980,1990,2000|GG|49,57,40,44,62,89,40,82
39|nba|Rick Adelman|1980,1990,2000,2010|MO|58,79,96,72,80,56,48,34
40|nba|Phil Jackson|1980,1990,2000,2010|TR|51,70,85,99,83,58,42,45
41|nba|Doug Collins|1980,1990,2000,2010|ST|52,61,36,40,55,79,39,87
42|nba|Bernie Bickerstaff|1980,1990,2000|GG|12,29,37,52,74,83,37,42
43|nba|George Karl|1980,1990,2000,2010|RP|80,62,48,42,59,84,95,48
44|nba|Rudy Tomjanovich|1990,2000|PO|66,84,69,67,96,67,46,80
45|nba|Jeff Van Gundy|1990,2000|GG|14,34,43,64,91,96,43,48
46|nba|Gregg Popovich|1990,2000,2010,2020|MO|66,84,97,73,91,93,48,59
47|nba|Larry Bird|1990|MO|54,74,90,68,55,78,45,39
48|nba|Paul Westphal|1990,2000,2010|RP|85,66,51,26,17,39,86,51
49|nba|P.J. Carlesimo|1990,2000,2010|GG|12,28,36,50,72,80,36,40
50|nba|Flip Saunders|1990,2000,2010|MO|53,72,88,66,26,42,44,85
51|nba|Rick Pitino|1980,1990,2000|RP|77,85,70,34,18,41,91,59
52|nba|Scott Skiles|1990,2000,2010|GG|43,59,72,54,64,91,41,46
53|nba|Mike D'Antoni|1990,2000,2010|S7|99,94,77,40,27,44,84,89
54|nba|Doc Rivers|1990,2000,2010,2020|ST|51,59,38,52,74,84,38,85
55|nba|Alvin Gentry|1990,2000,2010,2020|S7|91,85,70,34,13,30,77,59
56|nba|Lionel Hollins|1990,2000,2010|GG|15,34,44,66,95,97,44,48
57|nba|Rick Carlisle|2000,2010,2020|MO|89,88,91,68,56,80,76,62
58|nba|Stan Van Gundy|2000,2010,2020|PS|73,93,76,59,84,80,51,65
59|nba|Avery Johnson|2000,2010|GG|50,58,39,43,60,86,39,83
60|nba|Byron Scott|2000,2010|MO|63,70,85,64,26,38,74,33
61|nba|Nate McMillan|2000,2010,2020|GG|46,54,40,44,62,89,40,77
62|nba|Eddie Jordan|1990,2000|MO|55,75,92,69,28,41,46,32
63|nba|Mike Brown|2000,2010,2020|GG|68,62,41,46,64,91,80,88
64|nba|Erik Spoelstra|2000,2010,2020|PS|73,93,90,68,65,93,51,65
65|nba|Scott Brooks|2000,2010,2020|ST|67,64,40,41,27,46,79,91
66|nba|Dwane Casey|2000,2010,2020|GG|50,58,38,42,59,85,38,83
67|nba|Terry Stotts|2000,2010,2020|PS|69,89,84,63,26,42,49,85
68|nba|Steve Kerr|2010,2020|MO|75,96,98,74,29,44,53,67
69|nba|Mike Budenholzer|2010,2020|PS|74,95,90,68,58,83,52,66
70|nba|Tom Thibodeau|2010,2020|GG|52,60,44,52,74,97,44,86
71|nba|Frank Vogel|2010,2020|GG|14,33,43,61,87,95,43,48
72|nba|Nick Nurse|2010,2020|GG|74,85,70,44,61,87,87,59
73|nba|Quin Snyder|2010,2020|PS|71,91,89,67,55,78,50,64
74|nba|Brad Stevens|2010,2020|MO|68,87,91,68,58,83,48,61
75|nba|Dave Joerger|2010|GG|14,32,41,60,86,92,41,46
76|nba|Kenny Atkinson|2010,2020|PS|72,92,88,66,26,40,51,64
77|nba|Tyronn Lue|2010,2020|ST|69,89,73,42,28,47,49,94
78|nba|Michael Malone|2010,2020|MO|55,75,92,69,90,63,46,32
79|nba|Mark Jackson|2010|GG|51,59,38,52,75,85,38,85
80|nba|Monty Williams|2010,2020|MO|52,71,87,65,26,42,44,85
81|nba|Taylor Jenkins|2010,2020|RP|76,79,65,41,57,82,89,55
82|nba|Jason Kidd|2010,2020|ST|55,64,36,41,57,81,41,92
83|nba|J.B. Bickerstaff|2010,2020|GG|47,55,40,44,62,89,40,78
84|nba|Joe Mazzulla|2020|PS|77,99,81,42,59,84,54,69
85|nba|Mark Daigneault|2020|GG|72,92,75,47,66,94,85,64
86|nba|Chris Finch|2020|MO|51,70,85,64,59,85,42,83
87|nba|Ime Udoka|2020|GG|50,58,42,47,66,94,42,83
88|nba|JJ Redick|2020|ST|68,87,71,40,27,44,48,89
89|nba|Will Hardy|2020|MO|64,82,85,64,26,38,45,57
90|nba|Jamahl Mosley|2020|GG|14,33,42,46,65,93,42,46
91|col|John Wooden|LEG|RP|82,72,88,66,93,65,97,44
92|col|Dean Smith|LEG|MO|72,80,97,73,93,65,85,38
93|col|Bob Knight|LEG,2000|MO|59,81,99,74,66,95,50,48
94|col|Mike Krzyzewski|LEG,2000,2010,2020|MO|68,87,94,70,64,91,48,80
95|col|John Thompson|LEG|GG|71,46,44,67,96,97,84,48
96|col|Rick Pitino|LEG,2000,2010,2020|RP|83,88,72,44,61,87,98,62
97|col|Nolan Richardson|LEG,2000|RP|80,62,50,25,20,45,99,48
98|col|Jim Boeheim|LEG,2000,2010,2020|GG|70,55,41,44,62,89,82,79
99|col|Lute Olson|LEG,2000|RP|76,71,86,64,26,40,89,40
100|col|Jerry Tarkanian|LEG,2000|RP|82,53,48,44,62,89,97,44
101|col|Denny Crum|LEG|RP|75,66,80,60,24,40,88,40
102|col|Jim Calhoun|LEG,2000,2010|RP|76,49,44,55,78,89,89,44
103|col|Lou Carnesecca|LEG|PO|50,68,83,62,85,59,42,29
104|col|Guy Lewis|LEG|RP|78,51,46,63,90,63,92,41
105|col|Dale Brown|LEG|ST|53,62,31,61,87,61,40,88
106|col|Tom Izzo|LEG,2000,2010,2020|GG|70,45,43,58,83,95,82,48
107|col|Roy Williams|LEG,2000,2010,2020|RP|82,53,48,64,92,64,96,43
108|col|Pete Carril|LEG|MO|59,80,98,74,29,44,49,34
109|col|Al McGuire|LEG|GG|47,55,39,44,61,87,39,79
110|col|Tex Winter|LEG|TR|52,71,86,99,69,50,43,45
111|col|Rollie Massimino|LEG|GG|51,70,85,64,59,85,42,42
112|col|Steve Fisher|LEG,2000,2010|GG|69,45,40,42,59,85,81,42
113|col|Gene Keady|LEG,2000|GG|51,70,85,64,62,89,42,44
114|col|Eddie Sutton|LEG,2000|GG|14,33,43,55,79,95,43,48
115|col|Larry Brown|LEG,2010|MO|55,75,91,68,86,88,46,44
116|col|Bobby Cremins|LEG|ST|69,59,40,38,26,42,81,85
117|col|John Calipari|LEG,2000,2010,2020|ST|74,62,44,42,59,85,87,89
118|col|Bill Self|LEG,2000,2010,2020|PO|53,73,89,67,95,85,44,42
119|col|Billy Donovan|LEG,2000,2010|PS|73,89,84,63,25,39,86,62
120|col|Jay Wright|LEG,2000,2010,2020|MO|74,95,95,71,28,43,52,66
121|col|Mark Few|LEG,2000,2010,2020|MO|72,76,93,70,93,65,85,38
122|col|Tony Bennett|2000,2010,2020|GG|52,71,87,65,69,99,45,50
123|col|Bo Ryan|2000,2010|MO|56,77,94,70,83,89,47,44
124|col|John Beilein|LEG,2000,2010|PS|74,95,94,70,28,42,52,66
125|col|Thad Matta|2000,2010,2020|PO|47,65,79,59,85,59,40,28
126|col|Rick Barnes|LEG,2000,2010,2020|GG|49,67,82,62,80,91,41,46
127|col|Ben Howland|2000,2010,2020|GG|14,33,42,57,81,94,42,47
128|col|Gary Williams|LEG,2000,2010|RP|77,71,86,64,26,41,91,41
129|col|Bob McKillop|LEG,2000,2010,2020|MO|69,89,94,70,28,42,49,62
130|col|Tubby Smith|LEG,2000,2010,2020|GG|13,31,40,56,80,89,40,44
131|col|Bruce Pearl|2000,2010,2020|RP|85,66,51,26,19,42,93,51
132|col|Tom Crean|2000,2010,2020|RP|71,58,42,37,25,42,84,83
133|col|John Thompson III|2000,2010|MO|56,77,94,70,55,78,47,39
134|col|Matt Painter|2000,2010,2020|PO|66,84,90,68,95,66,46,59
135|col|Kelvin Sampson|LEG,2000,2010,2020|GG|15,34,44,49,69,98,44,49
136|col|Scott Drew|2000,2010,2020|PS|69,89,82,62,61,87,49,62
137|col|Dana Altman|LEG,2000,2010,2020|MO|69,71,87,65,26,39,81,36
138|col|Nate Oats|2010,2020|PS|96,98,80,39,15,34,82,69
139|col|Dan Hurley|2010,2020|MO|59,80,98,74,61,87,49,44
140|col|Mick Cronin|2000,2010,2020|GG|14,33,42,46,65,93,42,46
141|col|Brad Underwood|2010,2020|PS|69,89,85,64,26,38,49,62
142|col|Eric Musselman|2010,2020|ST|52,61,38,42,59,85,39,87
143|col|Greg McDermott|2000,2010,2020|PS|71,91,88,66,26,40,50,64
144|col|Shaka Smart|2000,2010,2020|RP|81,52,48,41,57,82,95,43
145|col|Mike Brey|LEG,2000,2010,2020|MO|68,87,88,66,26,40,48,61
146|col|Jon Scheyer|2020|PS|70,90,74,38,26,42,50,85
147|col|Todd Golden|2020|PS|71,90,74,36,17,37,83,63
148|col|T.J. Otzelberger|2010,2020|GG|73,47,43,46,65,93,86,46
149|col|Hubert Davis|2020|RP|72,81,66,32,17,38,85,57$d$,E'\n') l) q;
insert into rtt.shop values ('b.street','b',120,null),('b.ice','b',150,null),('b.gum','b',150,null),('b.lime','b',150,null),('b.tri','b',250,null),('b.galaxy','b',400,null),('b.lava','b',400,null),('b.silver','b',0,'ring'),('b.gold','b',0,'perfect'),('f.night','f',200,null),('f.wood','f',200,null),('f.beach','f',250,null),('f.ice','f',250,null),('f.grape','f',250,null),('f.neon','f',400,null),('f.gold','f',0,'ten_wins'),('j.stripe','j',150,null),('j.pin','j',150,null),('j.split','j',200,null),('j.hoop','j',200,null),('j.star','j',250,null),('j.bolt','j',300,null),('c.ball','c',200,null),('c.snow','c',200,null),('c.stream','c',250,null),('c.fire','c',350,null),('c.gold','c',0,'full_house'),('m.red','m',60,null),('m.bow','m',120,null),('m.party','m',120,null),('m.shades','m',150,null),('m.beanie','m',150,null),('m.cap','m',180,null),('m.phones','m',250,null),('m.chain','m',300,null),('m.crown','m',0,'streak7'),('m.laurel','m',0,'weekly');
create index on rtt.pool (mode,team,era);
analyze rtt.pool;
select 'Run The Table is ready: '||count(*)||' players loaded' as result from rtt.pool;
