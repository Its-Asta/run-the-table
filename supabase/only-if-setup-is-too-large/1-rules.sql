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
alter table public.profiles add column if not exists team text;   -- team name and colour
alter table public.profiles add column if not exists color int;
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

drop table if exists rtt.pool; drop table if exists rtt.combos; drop table if exists rtt.coaches; drop function if exists public.daily_submit(date,int[],jsonb); drop function if exists rtt.winp(numeric,text); drop function if exists rtt.style(int[],text); drop function if exists rtt.strength(int[],text);
create table rtt.pool (id int primary key, person int not null, mode text not null, team text not null, era text not null, mask int not null,
  pts numeric, reb numeric, ast numeric, stl numeric, blk numeric, star boolean, season int, ovr numeric not null, ht int, shoot boolean, fit text);
create table rtt.coaches (id int primary key, mode text, name text, eras text[], prime text, rate int[]);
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

create or replace function rtt.taken(st jsonb, uid text) returns int[] language sql stable as $$
  select array(select value::int from jsonb_array_elements_text(st->'bans')) ||
    array(select o.person from jsonb_array_elements(st->'players') pl, jsonb_each_text(coalesce(pl->'roster','{}')) r join rtt.pool o on o.id=r.value::int
      where not (st->'settings'->>'dupes')::boolean or pl->>'id'=uid) $$;
create or replace function rtt.open(st jsonb, i int) returns int[] language sql stable as $$
  select array(select o.id from rtt.pool o, (select st->'players'->i pl) q where o.mode=st->'settings'->>'mode' and o.team=q.pl->'spin'->>'t' and o.era=q.pl->'spin'->>'e'
    and o.mask=any(rtt.okmasks(q.pl->'roster')) and o.person<>all(rtt.taken(st,q.pl->>'id'))) $$;
-- Random team+era that still has someone this player can use. kind: both | team (keep the era) | era (keep the team)
create or replace function rtt.roll(st jsonb, i int, kind text) returns jsonb language plpgsql volatile as $$
declare p jsonb:=st->'players'->i; ok int[]:=rtt.okmasks(p->'roster'); tk int[]:=rtt.taken(st,p->>'id'); er text[]; t text:=p->'spin'->>'t'; e text:=p->'spin'->>'e'; o record; full_n int;
begin
  er:=array(select jsonb_array_elements_text(st->'settings'->'eras'));
  select team,era into o from (select distinct team,era from rtt.pool where mode=st->'settings'->>'mode' and (cardinality(er)=0 or era=any(er)) and mask=any(ok) and person<>all(tk)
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
  select case when not coalesce((x->>'coach')::boolean,false) then 0 when (x->>'tank')::boolean then -10 else case x->>'mode' when 'star' then 4.5 when 'col' then 3 else 4 end end $$;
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
create or replace function rtt.record(st jsonb) returns void language plpgsql as $$
declare g uuid:=gen_random_uuid(); r jsonb; p jsonb; u uuid; pl int; n int:=jsonb_array_length(coalesce(st->'results'->'lg'->'pl',st->'players')); tank boolean:=(st->'settings'->>'tank')::boolean; m text:=st->'settings'->>'mode'; w int; ids int[]; champ boolean; tied boolean;
begin
  if n<2 then return; end if;
  for r in select * from jsonb_array_elements(st->'results'->'rows') loop
    u:=(r->>'id')::uuid; p:=null; if st->'results' ? 'lg' then select x into p from jsonb_array_elements(st->'results'->'lg'->'pl') x where x->>'id'=r->>'id'; end if;   -- they still count if they left during the playoffs
    p:=coalesce(p,'{}'::jsonb)||coalesce(st->'players'->rtt.idx(st,r->>'id'),'{}'::jsonb); if not p ? 'roster' then continue; end if;
    if not exists(select 1 from public.profiles where id=u and not guest) then continue; end if;
    select o into pl from jsonb_array_elements_text(st->'results'->'order') with ordinality x(v,o) where v=r->>'id';
    w:=(r->>'w')::int; ids:=rtt.ids(p->'roster'); champ:=pl=1;
    insert into public.results(gid,user_id,mode,tank,w,place,n,ids,info) values(g,u,m,tank,w,pl,n,ids,case when (r->>'r')::int=4 then jsonb_build_object('roster',p->'roster','sys',p->'sys','coach',p->'coach','team',coalesce(p->>'tn',''),'tc',p->'tc','beat',rtt.beaten(st)) end);
    if (r->>'r')::int=4 then perform rtt.award(u,'ring'); end if;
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
  end loop;
end $$;

create or replace function rtt.rate(p jsonb, m text) returns numeric language sql stable as $$
  select rtt.strength(rtt.ids(p->'roster'),m,(p->>'sys')::int)+rtt.plan(rtt.ids(p->'roster'),p)+coalesce((p->>'real')::numeric,0) $$;
-- Matchups: every system beats two others and loses to two. The edge grows with how many of its own three demands a team hits. Same list as BEATS in js/engine.js
create or replace function rtt.beats(a int, b int) returns boolean language sql immutable as $$ select (a*10+b) in (3,6,14,15,26,27,32,35,40,42,50,57,61,64,71,73) $$;
create or replace function rtt.edge(sa int, ha int, sb int, hb int) returns float language sql immutable as $$
  select case when sa is null or sb is null then 0 when rtt.beats(sa,sb) then 0.3228*ha/3 when rtt.beats(sb,sa) then -0.3228*hb/3 else 0 end $$;
create or replace function rtt.hits(p jsonb, m text) returns int language sql stable as $$ select case when p->>'sys' is null then 0 else rtt.asks(p->'roster',(p->>'sys')::int,m) end $$;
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
create or replace function rtt.series(p float, luck text) returns text language plpgsql volatile as $$
declare g text:=''; a int:=0; b int:=0; x float:=abs(p-0.5); k int;
begin
  if luck='none' then k:=case when x>0.4 then 0 when x>0.25 then 1 when x>0.1 then 2 else 3 end; return repeat(case when p>=0.5 then '0' else '1' end,k)||repeat(case when p>=0.5 then '1' else '0' end,4); end if;
  if luck='low' then p:=1/(1+power((1-p)/p,1.5)); end if;
  while a<4 and b<4 loop if random()<p then a:=a+1; g:=g||'1'; else b:=b+1; g:=g||'0'; end if; end loop; return g;
end $$;
create or replace function rtt.league(st jsonb) returns jsonb language plpgsql volatile as $$
declare x jsonb:=st->'settings'; m text:=x->>'mode'; luck text:=coalesce(x->>'luck','real'); dupes boolean:=(x->>'dupes')::boolean; hascoach boolean:=(x->>'coach')::boolean; sh numeric:=rtt.shift(x); n int:=jsonb_array_length(st->'players');
  taken int[]:='{}'; hired int[]:=rtt.hired(st); er text[]:=array(select jsonb_array_elements_text(x->'eras')); ai jsonb:='[]'; c record; ro jsonb; co int; t jsonb; s numeric[]:='{}'; e float[]:='{}'; v numeric; pr float;
  lft int[]:=array_fill(0,array[256]); tot int[]:=array_fill(0,array[256]); w int[]:=array_fill(0,array[16]); vs int[]:=array_fill(0,array[256]); d int; k int; a int; b int; lo int; hi int; q int; z int; g int; i int; won boolean; days text:=''; byte int; sy int[]:='{}'; ht int[]:='{}'; kn int; snap jsonb; lg jsonb;
  seeds int[];
begin
  if not dupes then taken:=array(select o.person from jsonb_array_elements(st->'players') pl, jsonb_each_text(pl->'roster') r join rtt.pool o on o.id=r.value::int); end if;
  for c in select r.* from rtt.combos r, generate_series(1,2) pass where mode=m and era<>'LEG' order by pass, (cardinality(er)=0 or era=any(er)) desc, random() loop
    exit when n+jsonb_array_length(ai)=16; ro:=rtt.squad(m,c.team,c.era,taken); continue when ro is null;
    co:=case when hascoach and c.coach>0 and c.coach<>all(hired) then c.coach else 0 end; t:=jsonb_build_object('t',c.team,'e',c.era,'roster',ro,'real',rtt.real_for(c.real,m,c.team,c.era,ro,taken));
    if hascoach then kn:=coalesce((select array_position(array['S7','PS','MO','TR','PO','GG','RP','ST'],prime)-1 from rtt.coaches where id=co),c.sys); t:=t||jsonb_build_object('coach',co,'sys',case when m='star' then c.sys else rtt.best_sys(ro,co,m,kn) end); end if;
    if not dupes then taken:=taken||array(select person from rtt.pool where id=any(rtt.ids(ro))); if co>0 then hired:=hired||co; end if; end if; ai:=ai||jsonb_build_array(t); end loop;
  for t in select * from jsonb_array_elements((st->'players')||ai) loop v:=round(rtt.rate(t,m),2); pr:=rtt.winp(v,m,sh); s:=s||v; e:=e||ln(pr/(1-pr)); sy:=sy||(t->>'sys')::int; ht:=ht||rtt.hits(t,m); end loop;
  for d in 0..81 loop for k in 0..7 loop
    a:=case when k=0 then d%15 else (d%15+k)%15 end; b:=case when k=0 then 15 else (d%15-k+15)%15 end; q:=least(a,b)*16+greatest(a,b)+1; tot[q]:=tot[q]+1; end loop; end loop;
  for lo in 0..14 loop for hi in lo+1..15 loop
    q:=lo*16+hi+1; g:=tot[q]; pr:=1/(1+exp(e[hi+1]-e[lo+1]-rtt.edge(sy[lo+1],ht[lo+1],sy[hi+1],ht[hi+1]))); z:=0; for i in 1..g loop if random()<pr then z:=z+1; end if; end loop;
    if luck='none' then z:=round((g*pr)::numeric); elsif luck='low' then z:=round((g*pr+(z-g*pr)/2)::numeric); end if; lft[q]:=z; end loop; end loop;
  for d in 0..81 loop byte:=0; for k in 0..7 loop
    a:=case when k=0 then d%15 else (d%15+k)%15 end; b:=case when k=0 then 15 else (d%15-k+15)%15 end; lo:=least(a,b); hi:=greatest(a,b); q:=lo*16+hi+1;
    won:=random()<lft[q]::float/tot[q]; tot[q]:=tot[q]-1; if won then lft[q]:=lft[q]-1; w[lo+1]:=w[lo+1]+1; vs[q]:=vs[q]+1; else w[hi+1]:=w[hi+1]+1; vs[hi*16+lo+1]:=vs[hi*16+lo+1]+1; end if;
    if won=(a<b) then byte:=byte|(1<<k); end if; end loop; days:=days||lpad(to_hex(byte),2,'0'); end loop;
  select array_agg(t1 order by w[t1+1] desc, h desc, e[t1+1] desc, t1) into seeds from (select t1,(select coalesce(sum(vs[t1*16+j+1]-vs[j*16+t1+1]),0) from generate_series(0,15) j where j<>t1 and w[j+1]=w[t1+1]) h from generate_series(0,15) t1) y;
  select jsonb_agg(jsonb_build_object('id',who->'id','name',who->'name','tn',who->'tn','tc',who->'tc','roster',who->'roster','sys',who->'sys','coach',who->'coach') order by nr) into snap from jsonb_array_elements(st->'players') with ordinality y(who,nr);
  lg:=jsonb_build_object('days',days,'seeds',to_jsonb(seeds),'po','[]'::jsonb,'s',to_jsonb(s),'ai',ai,'pl',snap,'mx',1);
  st:=st||jsonb_build_object('deadline',null,'results',jsonb_build_object('at',rtt.ms()+1500,'lg',lg));
  if coalesce((x->>'moves')::boolean,true) and cardinality(rtt.alive(st,0))>0 then
    -- somebody made the playoffs, so they get to make a move before every series. The first one opens when the season has played out on screen (16.4 seconds)
    st:=jsonb_set(st,'{results,lg,rt}','[]'); return st||jsonb_build_object('phase','po','po',jsonb_build_object('r',0,'mv','{}'::jsonb,'at',rtt.ms()+17900),'deadline',rtt.po_deadline(st,17900)); end if;
  return rtt.end_league(st);
end $$;
create or replace function rtt.po_deadline(st jsonb, wait int) returns jsonb language sql volatile as $$
  select case when (st->'settings'->>'timer')::int>0 then to_jsonb(rtt.ms()+wait+greatest(30,(st->'settings'->>'timer')::int)*1000) else 'null'::jsonb end $$;
create or replace function rtt.team(lg jsonb, i int) returns jsonb language sql immutable as $$ select case when i<jsonb_array_length(lg->'pl') then lg->'pl'->i else lg->'ai'->(i-jsonb_array_length(lg->'pl')) end $$;
-- Who plays who in round 0, 1 or 2, better seed first: a flat list, two numbers per series. Same as pairs() in js/engine.js
create or replace function rtt.po_pairs(lg jsonb, r int) returns int[] language plpgsql immutable as $$
declare sd int[]:=array(select value::int from jsonb_array_elements_text(lg->'seeds') with ordinality q(value,o) order by o); w int[]:=array(select case when right(m->>'g',1)='1' then (m->>'a')::int else (m->>'b')::int end from jsonb_array_elements(lg->'po') with ordinality q(m,o) order by o); o int[]:='{}'; i int; a int; b int;
begin
  if r=0 then return array[sd[1],sd[8],sd[4],sd[5],sd[2],sd[7],sd[3],sd[6]]; end if;
  for i in 0..case when r=1 then 1 else 0 end loop
    if r=1 then a:=w[i*2+1]; b:=w[i*2+2]; else a:=w[5]; b:=w[6]; end if;
    o:=o||case when array_position(sd,a)<array_position(sd,b) then array[a,b] else array[b,a] end; end loop;
  return o;
end $$;
-- The people still in it who are in the room, in round r
create or replace function rtt.alive(st jsonb, r int) returns text[] language sql stable as $$
  select array(select st->'results'->'lg'->'pl'->i->>'id' from unnest(rtt.po_pairs(st->'results'->'lg',r)) i where i<jsonb_array_length(st->'results'->'lg'->'pl') and rtt.idx(st,st->'results'->'lg'->'pl'->i->>'id') is not null order by i) $$;
-- Doubling a team's top scorer. Same as star() in js/engine.js
create or replace function rtt.star(ro jsonb, m text) returns numeric language sql stable as $$
  with t as (select o.pts,o.shoot,row_number() over (order by o.pts desc,o.id) k from jsonb_each_text(ro) x join rtt.pool o on o.id=x.value::int)
  select round(least(4.5,(max(pts) filter (where k=1)-max(pts) filter (where k=2))*case when m='col' then 0.45 else 0.35 end)-(array[0,0.5,1.2,2.4,3.8])[1+(count(*) filter (where k>1 and shoot))::int],1) from t $$;
-- Log-odds of team a winning one playoff game. Moves: 0 straight, 1 double their star, 2 slow it down, 10+n switch to system n. Same as seriesOdds() in js/engine.js
create or replace function rtt.series_odds(st jsonb, a int, b int, ma int, mb int) returns float language plpgsql stable as $$
declare lg jsonb:=st->'results'->'lg'; m text:=st->'settings'->>'mode'; sh numeric:=rtt.shift(st->'settings'); ta jsonb:=rtt.team(lg,a); tb jsonb:=rtt.team(lg,b); ra numeric:=(lg->'s'->>a)::numeric; rb numeric:=(lg->'s'->>b)::numeric; pa float; pb float;
begin
  if ma>=10 then ta:=ta||jsonb_build_object('sys',ma-10); ra:=round(rtt.rate(ta,m),2)-1.5; end if; if mb>=10 then tb:=tb||jsonb_build_object('sys',mb-10); rb:=round(rtt.rate(tb,m),2)-1.5; end if;
  if ma=1 then rb:=rb-rtt.star(tb->'roster',m); end if; if mb=1 then ra:=ra-rtt.star(ta->'roster',m); end if;
  pa:=rtt.winp(ra,m,sh); pb:=rtt.winp(rb,m,sh);
  return (ln(pa/(1-pa))-ln(pb/(1-pb))+rtt.edge((ta->>'sys')::int,rtt.hits(ta,m),(tb->>'sys')::int,rtt.hits(tb,m)))*1.2*case when ma=2 or mb=2 then 0.7 else 1 end;
end $$;
create or replace function rtt.best_move(st jsonb, a int, b int) returns int language sql stable as $$
  select m from generate_series(0,2) m order by rtt.series_odds(st,a,b,m,0)-case when m=0 then 0 else 0.05 end desc, m limit 1 $$;
-- Plays round r. mv = {"player id": move}, or null when nobody gets a move. The teams that people face make a move of their own half the time
create or replace function rtt.play_round(st jsonb, r int, mv jsonb) returns jsonb language plpgsql volatile as $$
declare lg jsonb:=st->'results'->'lg'; q int[]:=rtt.po_pairs(lg,r); n int:=jsonb_array_length(lg->'pl'); lk text:=coalesce(st->'settings'->>'luck','real'); i int; a int; b int; ma int; mb int; ha boolean; hb boolean; o jsonb; po jsonb:=lg->'po';
begin
  for i in 0..cardinality(q)/2-1 loop
    a:=q[i*2+1]; b:=q[i*2+2]; ma:=0; mb:=0;
    if mv is not null then
      ha:=a<n and mv ? (lg->'pl'->a->>'id'); hb:=b<n and mv ? (lg->'pl'->b->>'id'); ha:=coalesce(ha,false); hb:=coalesce(hb,false);
      if ha then ma:=(mv->>(lg->'pl'->a->>'id'))::int; elsif hb and (lk='none' or random()<0.5) then ma:=rtt.best_move(st,a,b); end if;
      if hb then mb:=(mv->>(lg->'pl'->b->>'id'))::int; elsif ha and (lk='none' or random()<0.5) then mb:=rtt.best_move(st,b,a); end if; end if;
    o:=jsonb_build_object('a',a,'b',b,'g',rtt.series(1/(1+exp(-rtt.series_odds(st,a,b,ma,mb))),lk)); if ma<>0 or mb<>0 then o:=o||jsonb_build_object('m',jsonb_build_array(ma,mb)); end if;
    po:=po||jsonb_build_array(o); end loop;
  return jsonb_set(st,'{results,lg,po}',po);
end $$;
-- Everyone still in it has made a move: play the round, then open the next one or finish. Reveals wait until the season has played out on screen
create or replace function rtt.po_next(st jsonb) returns jsonb language plpgsql volatile as $$
declare r int:=(st->'po'->>'r')::int; t bigint:=greatest(rtt.ms()+600,(st->'po'->>'at')::bigint);
begin
  st:=rtt.play_round(st,r,st->'po'->'mv'); st:=jsonb_set(st,'{results,lg,rt}',(st->'results'->'lg'->'rt')||to_jsonb(t)); r:=r+1;
  if r<3 and cardinality(rtt.alive(st,r))>0 then
    return st||jsonb_build_object('po',jsonb_build_object('r',r,'mv','{}'::jsonb,'at',t+6500),'deadline',rtt.po_deadline(st,(t+6500-rtt.ms())::int)); end if;
  return rtt.end_league(st);
end $$;
create or replace function rtt.end_league(st jsonb) returns jsonb language plpgsql volatile as $$
declare lg jsonb; r int; days text:=st->'results'->'lg'->>'days'; w int[]:=array_fill(0,array[16]); d int; k int; a int; b int; byte int; rws jsonb; champ text;
begin
  for r in (array[0,0,0,0,1,1,2,3])[1+jsonb_array_length(st->'results'->'lg'->'po')]..2 loop
    st:=rtt.play_round(st,r,null); if st->'results'->'lg' ? 'rt' then st:=jsonb_set(st,'{results,lg,rt}',(st->'results'->'lg'->'rt')||to_jsonb(case when r=0 then rtt.ms() else (st->'results'->'lg'->'rt'->>(r-1))::bigint+6500 end)); end if; end loop;
  lg:=st->'results'->'lg';
  for d in 0..81 loop byte:=('x'||substr(days,d*2+1,2))::bit(8)::int; for k in 0..7 loop
    a:=case when k=0 then d%15 else (d%15+k)%15 end; b:=case when k=0 then 15 else (d%15-k+15)%15 end; if (byte>>k)&1=1 then w[a+1]:=w[a+1]+1; else w[b+1]:=w[b+1]+1; end if; end loop; end loop;
  -- how far each person went: 0 missed the playoffs, 1 first round, 2 semifinals, 3 final, 4 champion
  select jsonb_agg(jsonb_build_object('id',pl->>'id','w',w[i1],'l',82-w[i1],'s',(lg->'s'->>(i1-1))::numeric,'seed',sd,'r',rr) order by rr desc, sd) into rws from (
    select pl, o::int i1, (select e::int from jsonb_array_elements_text(lg->'seeds') with ordinality z(v,e) where v::int=o-1) sd,
      coalesce((select max(case when gm<=4 then 1 when gm<=6 then 2 when (right(m->>'g',1)='1')=((m->>'a')::int=o-1) then 4 else 3 end) from jsonb_array_elements(lg->'po') with ordinality z(m,gm) where o-1 in ((m->>'a')::int,(m->>'b')::int)),0) rr
    from jsonb_array_elements(lg->'pl') with ordinality y(pl,o)) u;
  champ:=rws->0->>'id';
  st:=(st-'po')||jsonb_build_object('phase','done','deadline',null,'tally',(st->'tally')||jsonb_build_object(champ,coalesce((st->'tally'->>champ)::int,0)+1),
    'results',(st->'results')||jsonb_build_object('rows',rws,'ties','[]'::jsonb,'champ',champ,'order',(select jsonb_agg(y->'id' order by o) from jsonb_array_elements(rws) with ordinality u(y,o))));
  perform rtt.record(st); return st;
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
        p:=st->'players'->rtt.idx(st,a->>'id'); q:=st->'players'->rtt.idx(st,b->>'id'); ex:=((a->>'s')::float-(b->>'s')::float)/6+rtt.edge((p->>'sys')::int,rtt.hits(p,m),(q->>'sys')::int,rtt.hits(q,m)); aw:=case when luck='none' and ex<>0 then ex>0 else random()<1/(1+exp(-ex*case luck when 'low' then 2 else 1 end)) end; hi:=100+floor(random()*28)::int; lo:=hi-1-floor(random()*12)::int;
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
  perform rtt.record(st);
  return st;
end $$;
create or replace function rtt.next(st jsonb, done text) returns jsonb language plpgsql volatile as $$
declare o text[]:=array['start','ban','system','coach']; k text;
begin
  foreach k in array o[array_position(o,done)+1:] loop
    if coalesce((st->'settings'->>case k when 'ban' then 'ban' else 'coach' end)::boolean,false) then
      return st||jsonb_build_object('phase',k,'round',0,'deadline',rtt.deadline(st,1500)); end if; end loop;
  return rtt.new_round(st,1);
end $$;
create or replace function rtt.hired(st jsonb) returns int[] language sql immutable as $$
  select case when (st->'settings'->>'dupes')::boolean then '{}' else array(select (p->>'coach')::int from jsonb_array_elements(st->'players') p where p->>'coach' is not null) end $$;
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
  if st->>'phase'='system' then return case when p->>'sys' is null then rtt.setp(st,i,'sys',to_jsonb(floor(random()*8)::int)) else st end; end if;
  if p->>'coach' is not null then return st; end if;
  if jsonb_typeof(p->'cs') is distinct from 'object' or rtt.coach_stuck(st,i) then st:=rtt.coach_roll(st,i); end if;
  select id into cid from rtt.coaches where id in (select x::int from jsonb_array_elements_text(st->'players'->i->'cs'->'c') x) and id<>all(rtt.hired(st))
    order by rate[(p->>'sys')::int+1]*case when (st->'settings'->>'tank')::boolean then -1 else 1 end desc limit 1;
  return rtt.log(rtt.setp(st,i,'coach',to_jsonb(cid)),'hire',p->>'id',cid,null);
end $$;
create or replace function rtt.advance(st jsonb) returns jsonb language plpgsql volatile as $$
begin
  if st->>'phase'='draft' and not exists(select 1 from jsonb_array_elements(st->'players') p where rtt.cnt(p->'roster')<(st->>'round')::int) then
    if (st->>'round')::int<5 then return rtt.new_round(st,(st->>'round')::int+1); else return rtt.finish(st); end if;
  elsif st->>'phase'='ban' and not exists(select 1 from jsonb_array_elements(st->'players') p where not p ? 'ban') then return rtt.next(st,'ban');
  elsif st->>'phase'='system' and not exists(select 1 from jsonb_array_elements(st->'players') p where p->>'sys' is null) then return rtt.next(st,'system');
  elsif st->>'phase'='coach' and not exists(select 1 from jsonb_array_elements(st->'players') p where p->>'coach' is null) then return rtt.next(st,'coach');
  elsif st->>'phase'='po' and not exists(select 1 from unnest(rtt.alive(st,(st->'po'->>'r')::int)) u where not st->'po'->'mv' ? u) then return rtt.po_next(st);
  end if; return st;
end $$;
create or replace function rtt.add_pick(st jsonb, i int, pid int, l jsonb, how text) returns jsonb language plpgsql volatile as $$
declare uid text:=st->'players'->i->>'id';
begin
  st:=rtt.setp(st,i,'roster',l); st:=rtt.setp(st,i,'spin',null);
  st:=rtt.setp(st,i,'picks',(st->'players'->i->'picks')||(jsonb_build_object('id',pid,'r',(st->>'round')::int)||case how when 'auto' then '{"auto":true}'::jsonb when 'steal' then '{"stolen":true}'::jsonb else '{}'::jsonb end));
  return st;
end $$;
create or replace function rtt.auto(st jsonb, i int) returns jsonb language plpgsql volatile as $$
declare o int[]; pid int; r jsonb; n jsonb;
begin
  if rtt.cnt(st->'players'->i->'roster')>=(st->>'round')::int then return st; end if;
  if jsonb_typeof(st->'players'->i->'spin')='object' then o:=rtt.open(st,i); end if;
  if coalesce(cardinality(o),0)=0 then n:=rtt.roll(st,i,'both'); if n is null then return st; end if; st:=n; o:=rtt.open(st,i); end if;
  select id into pid from rtt.pool where id=any(o) order by ovr*case when (st->'settings'->>'tank')::boolean then -1 else 1 end desc limit 1;
  r:=st->'players'->i->'roster';
  st:=rtt.add_pick(st,i,pid,rtt.seat(r,pid),'auto');
  return rtt.log(st,'pick',st->'players'->i->>'id',pid,null);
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
  if rtt.cnt(st->'players'->i->'roster')>=(st->>'round')::int then raise exception 'You already picked this round' using errcode='P0001'; end if;
  return i;
end $$;
create or replace function rtt.clean(x jsonb) returns jsonb language plpgsql immutable as $$
declare m text:=coalesce(x->>'mode','nba'); t int:=coalesce((x->>'timer')::int,30); r int:=coalesce((x->>'respins')::int,1); er jsonb; lk text:=coalesce(x->>'luck','real');
begin
  if lk not in ('real','low','none') then lk:='real'; end if;
  if m not in ('nba','star','col') then m:='nba'; end if; if t not in (0,15,30,60) then t:=30; end if; if r not in (-1,0,1) then r:=1; end if;
  select coalesce(jsonb_agg(distinct e),'[]') into er from jsonb_array_elements_text(case when jsonb_typeof(x->'eras')='array' then x->'eras' else '[]' end) e
    where e=any(case when m='col' then array['LEG','2000','2010','2020'] else array['1960','1970','1980','1990','2000','2010','2020'] end);
  return jsonb_build_object('mode',m,'timer',t,'respins',r,'eras',er,'stats',coalesce((x->>'stats')::boolean,true),'dupes',coalesce((x->>'dupes')::boolean,false),
    'ban',coalesce((x->>'ban')::boolean,false),'steal',coalesce((x->>'steal')::boolean,false),'tank',coalesce((x->>'tank')::boolean,false),'luck',lk,'coach',coalesce((x->>'coach')::boolean,true),'league',coalesce((x->>'league')::boolean,true),'moves',coalesce((x->>'moves')::boolean,true));
end $$;
create or replace function rtt.seen(rid uuid) returns void language sql volatile as $$
  insert into rtt.room_seen(room,uid,at) values(rid,auth.uid(),now()) on conflict(room,uid) do update set at=now() $$;
create or replace function rtt.person(u uuid) returns jsonb language plpgsql stable as $$
declare p public.profiles; begin select * into p from public.profiles where id=u; if p.id is null then raise exception 'Pick a name first' using errcode='P0001'; end if;
  return jsonb_strip_nulls(jsonb_build_object('id',p.id,'name',p.username,'guest',p.guest,'tn',p.team,'tc',p.color)); end $$;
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
  delete from public.rooms where updated_at<now()-interval '1 day';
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
  return rtt.save(rid,st)||jsonb_build_object('id',rid);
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
begin perform rtt.host(st); if st->>'phase'<>'done' then perform rtt.fail('Finish this game first'); end if; return rtt.save(rid,rtt.promote(st)||'{"phase":"lobby"}'); end $$;
create or replace function public.room_start(rid uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int; r jsonb;
begin
  perform rtt.host(st); if st->>'phase' not in ('lobby','done') then perform rtt.fail('Already started'); end if;
  st:=rtt.promote(st); if jsonb_array_length(st->'players')<2 then perform rtt.fail('You need at least 2 players'); end if;
  r:=st->'settings'->'respins';
  st:=(st-'results'-'po')||jsonb_build_object('game',(st->>'game')::int+1,'bans','[]'::jsonb,'log','[]'::jsonb);
  for i in 0..jsonb_array_length(st->'players')-1 loop
    st:=jsonb_set(st,array['players',i::text],((st->'players'->i)-'ban'-'sys'-'coach')||jsonb_build_object('cs',null,'rc',r,'roster','{}'::jsonb,'picks','[]'::jsonb,'spin',null,'rt',r,'re',r,'steal',st->'settings'->'steal'));
  end loop;
  st:=rtt.next(st,'start');
  return rtt.save(rid,st);
end $$;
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
  else c:=(st->'players'->i->>k)::int; if c=0 then perform rtt.fail('No '||what||' respin left'); end if;
    n:=rtt.roll(st,i,what); if n is not null and c>0 then n:=rtt.setp(n,i,k,to_jsonb(c-1)); end if; end if;
  if n is null then perform rtt.fail(case when what='era' then 'That team has no other era to land on' else 'No other team to land on' end); end if;
  return rtt.save(rid,n);
end $$;
create or replace function rtt.check_lineup(r jsonb, l jsonb, pid int) returns void language plpgsql stable as $$
begin
  if rtt.ids(l)<>array(select x from unnest(rtt.ids(r)||pid) x where x is not null order by 1) or not rtt.legal(l) then raise exception 'Your lineup just changed. Try that again.' using errcode='P0001'; end if;
end $$;
create or replace function public.room_pick(rid uuid, pid int, lineup jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.turn(st); p jsonb:=st->'players'->i; o rtt.pool;
begin
  select * into o from rtt.pool where id=pid;
  if o.id is null or o.mode<>st->'settings'->>'mode' or o.team is distinct from p->'spin'->>'t' or o.era is distinct from p->'spin'->>'e' then perform rtt.fail('He is not on this team'); end if;
  if o.person=any(rtt.taken(st,p->>'id')) then perform rtt.fail('TAKEN'); end if;
  perform rtt.check_lineup(p->'roster',lineup,pid);
  return rtt.save(rid,rtt.advance(rtt.log(rtt.add_pick(st,i,pid,lineup,'pick'),'pick',p->>'id',pid,null)));
end $$;
create or replace function public.room_arrange(rid uuid, lineup jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,auth.uid()::text);
begin
  if i is null or st->>'phase'<>'draft' then perform rtt.fail('The draft is over'); end if;
  perform rtt.check_lineup(st->'players'->i->'roster',lineup,null); return rtt.save(rid,rtt.setp(st,i,'roster',lineup));
end $$;
create or replace function public.room_steal(rid uuid, victim uuid, pid int, lineup jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.turn(st); j int:=rtt.idx(st,victim::text); p jsonb:=st->'players'->i; v jsonb; sl text; pr int;
begin
  if not coalesce((p->>'steal')::boolean,false) then perform rtt.fail('Your steal card is used up'); end if;
  if j is null or j=i then perform rtt.fail('He is not there any more'); end if; v:=st->'players'->j;
  select key into sl from jsonb_each_text(v->'roster') where value::int=pid; if sl is null then perform rtt.fail('He is not there any more'); end if;
  if exists(select 1 from jsonb_array_elements(v->'picks') k where (k->>'id')::int=pid and (k->>'stolen')::boolean) then perform rtt.fail('Stolen players are safe'); end if;
  select person into pr from rtt.pool where id=pid;
  if exists(select 1 from rtt.pool where id=any(rtt.ids(p->'roster')) and person=pr) then perform rtt.fail('You already have him'); end if;
  perform rtt.check_lineup(p->'roster',lineup,pid);
  st:=rtt.setp(st,j,'roster',(v->'roster')-sl); st:=rtt.setp(st,j,'spin',null);
  st:=rtt.setp(st,j,'picks',(select coalesce(jsonb_agg(k order by o),'[]') from jsonb_array_elements(v->'picks') with ordinality q(k,o) where (k->>'id')::int<>pid));
  st:=rtt.setp(rtt.add_pick(st,i,pid,lineup,'steal'),i,'steal','false');
  if jsonb_typeof(st->'deadline')='number' then st:=jsonb_set(st,'{deadline}',to_jsonb(greatest((st->>'deadline')::bigint,rtt.ms()+20000))); end if;
  return rtt.save(rid,rtt.advance(rtt.log(st,'steal',p->>'id',pid,victim::text)));
end $$;
create or replace function rtt.no_move(st jsonb, i int) returns jsonb language sql stable as $$   -- plays it straight for someone who hasn't chosen
  select case when st->'po'->'mv' ? (st->'players'->i->>'id') or not (st->'players'->i->>'id')=any(rtt.alive(st,(st->'po'->>'r')::int)) then st else jsonb_set(st,array['po','mv',st->'players'->i->>'id'],'0') end $$;
create or replace function public.room_move(rid uuid, mv int, r int) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u text:=auth.uid()::text; i int:=rtt.idx(st,u);
begin
  if st->>'phase'<>'po' or r is distinct from (st->'po'->>'r')::int or not u=any(rtt.alive(st,r)) or st->'po'->'mv' ? u then perform rtt.fail('Too late to change that'); end if;
  if mv is null or not (mv in (0,1,2) or (mv between 10 and 17 and st->'players'->i->>'sys' is not null)) then perform rtt.fail('Pick one of the moves'); end if;
  return rtt.save(rid,rtt.advance(jsonb_set(st,array['po','mv',u],to_jsonb(mv))));
end $$;
create or replace function public.room_skip(rid uuid, who uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); i int:=rtt.idx(st,who::text);
begin
  perform rtt.host(st); if i is null then perform rtt.fail('He already left'); end if;
  if (st->'settings'->>'timer')::int>0 then perform rtt.fail('The timer will pick for them'); end if;
  if st->>'phase'='ban' then st:=case when st->'players'->i ? 'ban' then st else rtt.setp(st,i,'ban','0') end; elsif st->>'phase' in ('system','coach') then st:=rtt.auto_plan(st,i); elsif st->>'phase'='draft' then st:=rtt.auto(st,i); elsif st->>'phase'='po' then st:=rtt.no_move(st,i); end if;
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
        if st->>'phase'='ban' then if not st->'players'->i ? 'ban' then st:=rtt.setp(st,i,'ban','0'); end if; elsif st->>'phase' in ('system','coach') then st:=rtt.auto_plan(st,i); elsif st->>'phase'='po' then st:=rtt.no_move(st,i); else st:=rtt.auto(st,i); end if; end loop;
      st:=rtt.advance(st);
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
create or replace function public.me() returns jsonb language sql security definer set search_path='' as $$
  select jsonb_build_object('id',id,'name',username,'guest',guest,'tn',team,'tc',color) from public.profiles where id=auth.uid() $$;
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
  'friends',coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.username,'online',p.last_seen>now()-interval '70 seconds') order by p.last_seen desc) filter (where f.ok),'[]'),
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
  if f.a is not null and f.asked_by<>u then update public.friendships set ok=true where a=f.a and b=f.b; return 'You and '||o.username||' are now friends'; end if;
  if (select count(*) from public.friendships where asked_by=u and not ok)>=50 then perform rtt.fail('You have too many requests waiting'); end if;
  if not exists(select 1 from public.blocks where by_id=o.id and who=u) then
    insert into public.friendships(a,b,asked_by) values(least(u,o.id),greatest(u,o.id),u) on conflict do nothing; end if;
  return 'Request sent to '||o.username;
end $$;
create or replace function public.friend_respond(who uuid, yes boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me();
begin
  if yes then update public.friendships set ok=true where a=least(u,who) and b=greatest(u,who) and asked_by=who;
  else delete from public.friendships where a=least(u,who) and b=greatest(u,who); end if; return public.friends_list();
end $$;
create or replace function public.friend_block(who uuid, block boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.real_me();
begin
  if block and who<>u then insert into public.blocks values(u,who) on conflict do nothing; delete from public.friendships where a=least(u,who) and b=greatest(u,who); delete from public.invites where from_id=who and to_id=u;
  else delete from public.blocks where by_id=u and blocks.who=friend_block.who; end if; return public.friends_list();
end $$;
create or replace function public.room_invite(rid uuid, who uuid) returns void language plpgsql security definer set search_path='' as $$
declare st jsonb:=rtt.lock(rid); u uuid:=rtt.real_me(); me jsonb:=rtt.person(u);
begin
  if not rtt.friends(u,who) then perform rtt.fail('You can only invite friends'); end if;
  delete from public.invites where (room=rid and to_id=who) or at<now()-interval '1 day';
  insert into public.invites(room,code,mode,from_id,from_name,to_id) values(rid,st->>'code',st->'settings'->>'mode',u,me->>'name',who);
end $$;
create or replace function public.invite_dismiss(iid bigint) returns void language sql security definer set search_path='' as $$ delete from public.invites where id=iid and to_id=auth.uid() $$;
create or replace function public.inbox() returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me();
begin
  update public.profiles set last_seen=now() where id=u;
  return jsonb_build_object('requests',(select count(*) from public.friendships where u in (a,b) and not ok and asked_by<>u),
    'invites',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'code',code,'mode',mode,'from',from_name) order by at desc),'[]') from public.invites where to_id=u and at>now()-interval '10 minutes'));
end $$;

-- ---------- stats ----------
create or replace function public.stats_get(who uuid default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); t uuid:=coalesce(who,u);
begin
  if t<>u and not rtt.friends(u,t) then perform rtt.fail('You can only see friends'' stats'); end if;
  return (select jsonb_build_object('name',(select username from public.profiles where id=t),'games',count(*),'wins',count(*) filter (where place=1),
      'best',max(w) filter (where not tank),'worst',min(w) filter (where tank),'avg',round(avg(w) filter (where not tank),1)) from public.results where user_id=t)
    ||jsonb_build_object(
      'fav',(select jsonb_build_object('id',min(i),'n',count(*)) from public.results r, unnest(r.ids) i join rtt.pool p on p.id=i where r.user_id=t group by p.person order by count(*) desc limit 1),
      'badges',(select coalesce(jsonb_agg(badge order by at),'[]') from public.badges where user_id=t),
      'versus',(select coalesce(jsonb_agg(z order by (z->>'w')::int+(z->>'l')::int desc),'[]') from (
        select jsonb_build_object('name',pr.username,'w',count(*) filter (where x.place<y.place),'l',count(*) filter (where x.place>y.place)) z
        from public.results x join public.results y on y.gid=x.gid and y.user_id<>t join public.profiles pr on pr.id=y.user_id
        where x.user_id=t and rtt.friends(t,y.user_id) group by pr.id,pr.username) q));
end $$;

-- Every team that won you a title in a league with other people, newest first
create or replace function public.trophies_get(who uuid default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=rtt.me(); t uuid:=coalesce(who,u);
begin
  if t<>u and not rtt.friends(u,t) then perform rtt.fail('You can only see friends'' trophies'); end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('at',(extract(epoch from at)*1000)::bigint,'mode',mode,'w',w,'n',n)||info order by at desc),'[]') from (select * from public.results where user_id=t and info is not null order by at desc limit 60) q);
end $$;

-- ---------- daily challenge ----------
create or replace function rtt.hash(s text) returns bigint language plpgsql immutable as $$
declare h bigint:=7; i int; begin for i in 1..length(s) loop h:=(h*31+ascii(substr(s,i,1)))%1000003; end loop; return h; end $$;
create or replace function rtt.daily(d date) returns jsonb language plpgsql stable as $$
declare m text:=(array['nba','col','star','nba','col','nba','star'])[1+((d-date '1970-01-01')%7)]; hd bigint:=rtt.hash(to_char(d,'YYYY-MM-DD'))+17; o record; seen text[]:='{}'; out jsonb:='[]'; cm text; ce text; four jsonb:='[]'; ps text[]:='{}';
begin
  for o in select team,era from rtt.combos where mode=m and daily order by hd*(rtt.hash(team||era)+31)%1000003, (team||era) collate "C" loop
    if m<>'star' and o.team=any(seen) then continue; end if; seen:=seen||o.team; out:=out||jsonb_build_object('team',o.team,'era',o.era); exit when jsonb_array_length(out)=5;
  end loop;
  cm:=case m when 'col' then 'col' else 'nba' end;
  select e into ce from (select e, count(distinct prime) n from rtt.coaches, unnest(eras) e where mode=cm group by e) q where n>=4 order by hd*(rtt.hash(e)+31)%1000003 limit 1;
  for o in select id,prime from rtt.coaches where mode=cm and ce=any(eras) order by hd*(rtt.hash(name)+31)%1000003, id loop
    if o.prime=any(ps) then continue; end if; ps:=ps||o.prime; four:=four||to_jsonb(o.id); exit when jsonb_array_length(four)=4; end loop;
  return jsonb_build_object('day',to_char(d,'YYYY-MM-DD'),'mode',m,'spins',out,'coaches',jsonb_build_object('e',ce,'c',four));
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
declare u uuid:=rtt.real_me(); today date:=(now() at time zone 'utc')::date; dd jsonb:=rtt.daily(d); s numeric; w int; g text; k int; m text:=dd->>'mode';
begin
  if d<>today and not (d=today-1 and extract(hour from now() at time zone 'utc')<2) then perform rtt.fail('That challenge is over'); end if;
  if exists(select 1 from public.daily q where q.day=d and q.user_id=u) then return public.daily_board(d); end if;
  if cardinality(ids)<>5 or (select count(distinct person) from rtt.pool where id=any(ids))<>5 then perform rtt.fail('Pick 5 different players'); end if;
  for k in 1..5 loop
    if not exists(select 1 from rtt.pool p where p.id=ids[k] and p.mode=m and p.team=dd->'spins'->(k-1)->>'team' and p.era=dd->'spins'->(k-1)->>'era') then perform rtt.fail('That pick was not in today''s spins'); end if; end loop;
  if rtt.ids(lineup)<>array(select unnest(ids) order by 1) or rtt.cnt(lineup)<>5 or not rtt.legal(lineup) then perform rtt.fail('That lineup does not work'); end if;
  if sys is null or sys not between 0 and 7 or not coalesce(dd->'coaches'->'c' @> to_jsonb(coach),false) then perform rtt.fail('Pick a system and one of today''s coaches'); end if;
  s:=rtt.rate(jsonb_build_object('sys',sys,'coach',coach,'roster',lineup),m); w:=round(82*rtt.winp(s,m,rtt.shift(jsonb_build_object('mode',m,'coach',true,'tank',false))));
  select string_agg(case when n<=82-w then 'L' else 'W' end,'' order by random()) into g from generate_series(1,82) n;
  insert into public.daily(day,user_id,w,s,g,ids) values(d,u,w,round(s,1),g,ids);
  if w=82 then perform rtt.award(u,'perfect'); end if; if w>=70 then perform rtt.award(u,'seventy'); end if;
  if rtt.streak(u,d)>=7 then perform rtt.award(u,'streak7'); end if; if rtt.streak(u,d)>=30 then perform rtt.award(u,'streak30'); end if;
  return public.daily_board(d);
end $$;
create or replace function public.ping() returns text language sql security definer set search_path='' as $$ select 'ok '||count(*) from rtt.combos $$;

-- ---------- permissions ----------
do $$ declare f record; begin
  for f in select p.oid::regprocedure sig, p.proname from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public'
    and p.proname in ('room_create','room_join','room_leave','room_kick','room_settings','room_lobby','room_start','room_ban','room_system','room_coach_spin','room_hire','room_spin','room_respin','room_pick','room_arrange','room_steal','room_skip','room_move','room_tick','set_team','trophies_get','username_check','set_username','set_guest','me','friends_list','friend_request','friend_respond','friend_block','room_invite','invite_dismiss','inbox','stats_get','daily_board','daily_submit','ping') loop
    execute format('revoke all on function %s from public, anon',f.sig); execute format('grant execute on function %s to authenticated',f.sig);
    if f.proname in ('username_check','ping') then execute format('grant execute on function %s to anon',f.sig); end if;
  end loop; end $$;
revoke all on schema rtt from public;
do $$ begin alter publication supabase_realtime add table public.rooms; exception when others then null; end $$;
do $$ begin alter publication supabase_realtime add table public.invites; exception when others then null; end $$;

select 'Part 1 done. Now run 2-players.sql' as result;
