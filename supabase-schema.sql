-- Consigliere Yatzy: schema and hardened RPC layer.
-- Run in Supabase SQL Editor. Passwords are handled only by Supabase Auth.
-- This file replaces the initial schema shipped with the configured package.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null,
  is_admin boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index if not exists profiles_username_lower_uq on public.profiles (lower(username));

create table if not exists public.games (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  created_by uuid not null references auth.users(id),
  variant text not null default 'casa',
  status text not null default 'waiting' check (status in ('waiting','active','finished','cancelled')),
  free_play boolean not null default false,
  same_dice boolean not null default true,
  series_size integer not null default 1 check (series_size between 1 and 100),
  current_game_no integer not null default 1 check (current_game_no >= 1),
  turn_order uuid[] not null default '{}',
  settings jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.game_players (
  id uuid primary key default gen_random_uuid(),
  game_id uuid not null references public.games(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  seat integer not null,
  display_name text not null,
  scorecard jsonb not null default '{}'::jsonb,
  live_state jsonb not null default '{}'::jsonb,
  result jsonb,
  joined_at timestamptz not null default now(),
  finished_at timestamptz,
  unique (game_id, user_id),
  unique (game_id, seat)
);

create table if not exists public.game_events (
  id bigint generated always as identity primary key,
  game_id uuid not null references public.games(id) on delete cascade,
  actor_id uuid not null references auth.users(id) on delete cascade,
  event_type text not null,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create table if not exists public.game_results (
  id uuid primary key default gen_random_uuid(),
  game_id uuid not null references public.games(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  game_no integer not null,
  variant text not null,
  result jsonb not null,
  created_at timestamptz not null default now(),
  unique (game_id, game_no, user_id)
);
create table if not exists public.yatzy_private_seeds (
  game_id uuid primary key references public.games(id) on delete cascade,
  seed uuid not null default gen_random_uuid()
);
insert into public.yatzy_private_seeds(game_id)
  select id from public.games on conflict (game_id) do nothing;
create index if not exists game_players_user_idx on public.game_players(user_id);
create index if not exists game_events_game_created_idx on public.game_events(game_id, created_at);
create index if not exists game_results_user_created_idx on public.game_results(user_id, created_at desc);

create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end;
$$;
drop trigger if exists profiles_touch_updated_at on public.profiles;
create trigger profiles_touch_updated_at before update on public.profiles
for each row execute function public.touch_updated_at();
drop trigger if exists games_touch_updated_at on public.games;
create trigger games_touch_updated_at before update on public.games
for each row execute function public.touch_updated_at();

create or replace function public.protect_profile_admin_flag()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is not null and auth.uid() <> old.id then raise exception 'Profile update is not allowed'; end if;
  if auth.uid() = old.id and new.is_admin is distinct from old.is_admin then raise exception 'Admin flag is server-managed'; end if;
  return new;
end;
$$;
drop trigger if exists profiles_protect_admin_flag on public.profiles;
create trigger profiles_protect_admin_flag before update on public.profiles
for each row execute function public.protect_profile_admin_flag();

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare requested_username text;
begin
  requested_username := trim(coalesce(nullif(new.raw_user_meta_data ->> 'username',''), split_part(new.email,'@',1)));
  if length(requested_username) < 2 or length(requested_username) > 24 then
    raise exception 'Username must contain 2 to 24 characters';
  end if;
  insert into public.profiles(id, username) values (new.id, requested_username);
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.is_game_member(target_game uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.game_players gp where gp.game_id=target_game and gp.user_id=auth.uid());
$$;

alter table public.profiles enable row level security;
alter table public.games enable row level security;
alter table public.game_players enable row level security;
alter table public.game_events enable row level security;
alter table public.game_results enable row level security;
alter table public.yatzy_private_seeds enable row level security;

drop policy if exists "profiles readable by authenticated users" on public.profiles;
drop policy if exists "users update own profile" on public.profiles;
drop policy if exists "authenticated users create games" on public.games;
drop policy if exists "members read games" on public.games;
drop policy if exists "authenticated users discover waiting rooms" on public.games;
drop policy if exists "members update games" on public.games;
drop policy if exists "users join games as themselves" on public.game_players;
drop policy if exists "game members read players" on public.game_players;
drop policy if exists "players update own game row" on public.game_players;
drop policy if exists "members read game events" on public.game_events;
drop policy if exists "members publish own events" on public.game_events;
drop policy if exists "members read game results" on public.game_results;
drop policy if exists "users read own results" on public.game_results;
drop policy if exists "users read own profile" on public.profiles;
drop policy if exists "members read games" on public.games;
drop policy if exists "members read players" on public.game_players;
drop policy if exists "members read events" on public.game_events;
drop policy if exists "members read results" on public.game_results;

create policy "users read own profile" on public.profiles for select to authenticated using (id=auth.uid());
create policy "members read games" on public.games for select to authenticated
  using (public.is_game_member(id));
create policy "members read players" on public.game_players for select to authenticated
  using (public.is_game_member(game_id));
create policy "members read events" on public.game_events for select to authenticated using (public.is_game_member(game_id));
create policy "members read results" on public.game_results for select to authenticated
  using (user_id=auth.uid() or public.is_game_member(game_id));

-- Remove all client-side write paths. Mutations go through the checked, atomic RPCs below.
revoke all on public.games, public.game_players, public.game_events, public.game_results, public.profiles, public.yatzy_private_seeds from anon, authenticated;
grant select on public.games, public.game_players, public.game_events, public.game_results, public.profiles to authenticated;
revoke all on sequence public.game_events_id_seq from anon, authenticated;
grant usage, select on sequence public.game_events_id_seq to authenticated;
grant usage on schema public to authenticated;

create or replace function public.yatzy_required_turns(v text)
returns integer language sql immutable as $$
  select case when v='yahtzee' then 13 when v='maxi' then 20 when v in ('casa','scan','forced') then 15 else null end;
$$;

create or replace function public.yatzy_score_count(card jsonb, v text)
returns integer language plpgsql immutable as $$
declare a jsonb; n integer:=0; i integer;
begin
  a:=card->'scores';
  if a is null or jsonb_typeof(a)<>'array' then return 0; end if;
  for i in 0..jsonb_array_length(a)-1 loop
    if not (v='yahtzee' and i in (6,7)) and a->i <> 'null'::jsonb then n:=n+1; end if;
  end loop;
  return n;
end;
$$;

create or replace function public.yatzy_box_points(v text, box integer, dice jsonb, prior_scores jsonb)
returns integer language plpgsql immutable as $$
declare n integer; cnt integer[]; i integer; face integer; total integer:=0; best_score integer:=0; pairs integer[]:='{}';
  has_three boolean:=false; has_two boolean:=false; has_four boolean:=false; has_five boolean:=false; has_six boolean:=false; exact_three_count integer:=0;
begin
  if v not in ('casa','scan','yahtzee','forced','maxi') or jsonb_typeof(dice)<>'array' then return -1; end if;
  n:=jsonb_array_length(dice); if n<>(case when v='maxi' then 6 else 5 end) or box<0 or box>=(case when v='maxi' then 20 else 15 end) then return -1; end if;
  cnt:=array_fill(0,ARRAY[6]);
  for i in 0..n-1 loop
    face:=(dice->>i)::integer;
    if face<1 or face>6 then return -1; end if;
    cnt[face]:=cnt[face]+1;total:=total+face;
  end loop;
  for i in 1..6 loop
    if cnt[i]>=2 then pairs:=array_append(pairs,i);end if;
    if cnt[i]=3 then has_three:=true;exact_three_count:=exact_three_count+1;end if;
    if cnt[i]=4 then has_four:=true;end if;
    if cnt[i]>=5 then has_five:=true;end if;
    if cnt[i]=6 then has_six:=true;end if;
    if cnt[i]=2 then has_two:=true;end if;
  end loop;
  if box<=5 then
    return cnt[box+1]*(box+1);
  end if;
  if v='maxi' then
    case box
      when 6 then for i in reverse 6..1 loop if cnt[i]>=2 then return 2*i;end if;end loop;return 0;
      when 7 then if cardinality(pairs)>=2 then return 2*(pairs[cardinality(pairs)]+pairs[cardinality(pairs)-1]);end if;return 0;
      when 8 then return case when cardinality(pairs)>=3 then total else 0 end;
      when 9 then for i in reverse 6..1 loop if cnt[i]>=3 then return 3*i;end if;end loop;return 0;
      when 10 then for i in reverse 6..1 loop if cnt[i]>=4 then return 4*i;end if;end loop;return 0;
      when 11 then for i in reverse 6..1 loop if cnt[i]>=5 then return 5*i;end if;end loop;return 0;
      when 12 then return case when cnt[1]>0 and cnt[2]>0 and cnt[3]>0 and cnt[4]>0 and cnt[5]>0 then 15 else 0 end;
      when 13 then return case when cnt[2]>0 and cnt[3]>0 and cnt[4]>0 and cnt[5]>0 and cnt[6]>0 then 20 else 0 end;
      when 14 then return case when cnt[1]>0 and cnt[2]>0 and cnt[3]>0 and cnt[4]>0 and cnt[5]>0 and cnt[6]>0 then 21 else 0 end;
      when 15 then
        for i in 1..6 loop if cnt[i]>=3 then for face in 1..6 loop if face<>i and cnt[face]>=2 then best_score:=greatest(best_score,3*i+2*face);end if;end loop;end if;end loop;return best_score;
      when 16 then return case when exact_three_count=2 then total else 0 end;
      when 17 then return case when has_four and has_two then total else 0 end;
      when 18 then return total;
      when 19 then return case when has_six then 100 else 0 end;
      else return -1;
    end case;
  end if;
  case box
    when 6 then for i in reverse 6..1 loop if cnt[i]>=2 then return 2*i;end if;end loop;return 0;
    when 7 then if cardinality(pairs)>=2 then return 2*(pairs[cardinality(pairs)]+pairs[cardinality(pairs)-1]);end if;return 0;
    when 8 then
      for i in reverse 6..1 loop if cnt[i]>=3 then return case when v in ('scan','forced') then 3*i else total end;end if;end loop;return 0;
    when 9 then
      for i in reverse 6..1 loop if cnt[i]>=4 then return case when v in ('scan','forced') then 4*i else total end;end if;end loop;return 0;
    when 10 then
      if v in ('scan','forced') then return case when cnt[1]=1 and cnt[2]=1 and cnt[3]=1 and cnt[4]=1 and cnt[5]=1 then 15 else 0 end;end if;
      for i in 1..3 loop if cnt[i]>0 and cnt[i+1]>0 and cnt[i+2]>0 and cnt[i+3]>0 then return 30;end if;end loop;return 0;
    when 11 then
      if v in ('scan','forced') then return case when cnt[2]=1 and cnt[3]=1 and cnt[4]=1 and cnt[5]=1 and cnt[6]=1 then 20 else 0 end;end if;
      for i in 1..2 loop if cnt[i]>0 and cnt[i+1]>0 and cnt[i+2]>0 and cnt[i+3]>0 and cnt[i+4]>0 then return 40;end if;end loop;return 0;
    when 12 then
      if v in ('scan','forced') then return case when has_three and has_two then total else 0 end;end if;
      return case when exact_three_count=1 and has_two then 25 else 0 end;
    when 13 then
      if v='casa' and prior_scores->14='50'::jsonb and has_five then return 100;end if;
      return total;
    when 14 then return case when has_five then 50 else 0 end;
    else return -1;
  end case;
end;
$$;

create or replace function public.create_yatzy_room(
  p_code text, p_variant text, p_free_play boolean, p_same_dice boolean, p_series_size integer
) returns jsonb language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare uid uuid:=auth.uid(); n integer; g public.games; p public.profiles;
begin
  if uid is null then raise exception 'Authentication required'; end if;
  n:=public.yatzy_required_turns(p_variant);
  if n is null then raise exception 'Unsupported variant'; end if;
  if p_series_size<1 or p_series_size>100 then raise exception 'Series size must be from 1 to 100'; end if;
  if p_code !~ '^[A-Z0-9]{5,8}$' then raise exception 'Invalid room code'; end if;
  select * into p from public.profiles where id=uid;
  insert into public.games(code,created_by,variant,status,free_play,same_dice,series_size,turn_order,settings)
   values (p_code,uid,p_variant,'waiting',coalesce(p_free_play,false),coalesce(p_same_dice,true),p_series_size,
    array[uid],jsonb_build_object('active_user_id',uid,'series_results','[]'::jsonb)) returning * into g;
  insert into public.yatzy_private_seeds(game_id) values(g.id);
  insert into public.game_players(game_id,user_id,seat,display_name,scorecard)
   values(g.id,uid,0,p.username,jsonb_build_object('scores',to_jsonb(array_fill(null::integer,array[case when p_variant='maxi' then 20 else 15 end])),'extra',0));
  return to_jsonb(g);
end;
$$;

create or replace function public.join_yatzy_room(p_code text) returns jsonb
language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare uid uuid:=auth.uid(); g public.games; p public.profiles; seats integer; n integer; created public.game_players;
begin
  if uid is null then raise exception 'Authentication required'; end if;
  select * into g from public.games where code=upper(trim(p_code)) for update;
  if not found then raise exception 'Room not found'; end if;
  if exists(select 1 from public.game_players where game_id=g.id and user_id=uid) then return to_jsonb(g); end if;
  if g.status not in ('waiting','active') then raise exception 'This room is no longer accepting players'; end if;
  select count(*) into seats from public.game_players where game_id=g.id;
  if seats>=3 then raise exception 'A room can contain at most 3 players'; end if;
  if g.status='active' and exists(select 1 from public.game_players gp where gp.game_id=g.id and public.yatzy_score_count(gp.scorecard,g.variant)>0) then
    raise exception 'The first move has already been made; this room is locked';
  end if;
  select * into p from public.profiles where id=uid;
  insert into public.game_players(game_id,user_id,seat,display_name,scorecard)
   values(g.id,uid,seats,p.username,jsonb_build_object('scores',to_jsonb(array_fill(null::integer,array[case when g.variant='maxi' then 20 else 15 end])),'extra',0)) returning * into created;
  g.turn_order:=array_append(g.turn_order,uid); g.status:='active';
  update public.games set turn_order=g.turn_order,status=g.status where id=g.id returning * into g;
  insert into public.game_events(game_id,actor_id,event_type,payload) values(g.id,uid,'player_joined',jsonb_build_object('username',p.username,'seat',seats));
  return to_jsonb(g);
end;
$$;

create or replace function public.submit_yatzy_state(
  p_game_id uuid, p_scorecard jsonb, p_live_state jsonb, p_result jsonb default null
) returns jsonb language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare uid uuid:=auth.uid(); g public.games; me public.game_players; old_scores jsonb; new_scores jsonb;
  n integer; i integer; added integer:=0; completed integer; required integer; next_uid uuid; current_pos integer; ord integer;
  new_cat integer; expected_cat integer; dice jsonb; pts integer; face integer; all_same boolean;
  old_extra integer; expected_extra integer; lower_open boolean; upper_score integer:=0; final_score integer:=0; bonus_threshold integer; bonus_points integer;
begin
  if uid is null then raise exception 'Authentication required'; end if;
  select * into g from public.games where id=p_game_id for update;
  if not found or not public.is_game_member(p_game_id) then raise exception 'Room not found or access denied'; end if;
  if g.status<>'active' then raise exception 'Game is not active'; end if;
  if not exists(select 1 from public.game_players where game_id=g.id and user_id=uid) then raise exception 'Player is not in this room'; end if;
  if not g.free_play and (g.settings->>'active_user_id')::uuid is distinct from uid then raise exception 'It is not your turn'; end if;
  select * into me from public.game_players where game_id=g.id and user_id=uid for update;
  if jsonb_typeof(p_scorecard)<>'object' or jsonb_typeof(p_scorecard->'scores')<>'array' then raise exception 'Invalid scorecard'; end if;
  required:=public.yatzy_required_turns(g.variant);
  n:=case when g.variant='maxi' then 20 else 15 end;
  new_scores:=p_scorecard->'scores'; old_scores:=coalesce(me.scorecard->'scores',to_jsonb(array_fill(null::integer,array[n])));
  if jsonb_array_length(new_scores)<>n then raise exception 'Scorecard size does not match variant'; end if;
  for i in 0..n-1 loop
    if old_scores->i is distinct from 'null'::jsonb and old_scores->i is not null and old_scores->i is distinct from new_scores->i then
      raise exception 'Previously scored boxes cannot be changed';
    end if;
    if (old_scores->i is null or old_scores->i='null'::jsonb) and new_scores->i is not null and new_scores->i<>'null'::jsonb then
      if jsonb_typeof(new_scores->i)<>'number' or (new_scores->>i)::numeric<0 or (new_scores->>i)::numeric>1000 then raise exception 'Invalid box score'; end if;
      added:=added+1;new_cat:=i;
    end if;
  end loop;
  if added>1 then raise exception 'Only one box can be scored per turn'; end if;
  if jsonb_typeof(p_live_state)<>'object' then raise exception 'Invalid live state'; end if;
  if coalesce((p_live_state->>'roll')::integer,0) not between 0 and 3 then raise exception 'Invalid roll count'; end if;
  if added=0 and me.live_state ? 'dice' and
    (me.live_state->'dice' is distinct from p_live_state->'dice' or me.live_state->'roll' is distinct from p_live_state->'roll') then
    raise exception 'Dice are assigned by the game server';
  end if;
  if added=0 and not (me.live_state ? 'dice') and
    (p_live_state->'dice' is distinct from to_jsonb(array_fill(0,ARRAY[case when g.variant='maxi' then 6 else 5 end])) or coalesce((p_live_state->>'roll')::integer,0)<>0) then
    raise exception 'Dice are assigned by the game server';
  end if;
  old_extra:=coalesce((me.scorecard->>'extra')::integer,0);expected_extra:=old_extra;
  if added=1 then
    if g.variant='yahtzee' and new_cat in (6,7) then raise exception 'This box is not used in Yahtzee'; end if;
    if coalesce((me.live_state->>'roll')::integer,0)<1 then raise exception 'Roll the dice before scoring a box'; end if;
    dice:=me.live_state->'dice';
    if jsonb_typeof(dice)<>'array' or jsonb_array_length(dice)<>(case when g.variant='maxi' then 6 else 5 end) then raise exception 'No valid dice are available'; end if;
    if g.variant='forced' then
      expected_cat:=null;
      for i in 0..n-1 loop if old_scores->i is null or old_scores->i='null'::jsonb then expected_cat:=i;exit;end if;end loop;
      if new_cat is distinct from expected_cat then raise exception 'Yatzy forzato requires the next open box'; end if;
    end if;
    all_same:=true;face:=(dice->>0)::integer;
    for i in 1..jsonb_array_length(dice)-1 loop if (dice->>i)::integer<>face then all_same:=false;end if;end loop;
    if g.variant='yahtzee' and old_scores->14 is not null and old_scores->14<>'null'::jsonb and all_same then
      if old_scores->14='50'::jsonb then expected_extra:=old_extra+100;end if;
      if old_scores->(face-1) is null or old_scores->(face-1)='null'::jsonb then
        if new_cat<>face-1 then raise exception 'Yahtzee joker requires the matching upper box';end if;
        pts:=5*face;
      else
        lower_open:=false;
        for i in 8..13 loop if old_scores->i is null or old_scores->i='null'::jsonb then lower_open:=true;end if;end loop;
        if lower_open then
          if new_cat<8 or new_cat>13 or old_scores->new_cat is not null and old_scores->new_cat<>'null'::jsonb then raise exception 'Yahtzee joker requires an open lower box';end if;
          pts:=case new_cat when 10 then 30 when 11 then 40 when 12 then 25 else (select sum((dice->>gs.i)::integer) from generate_series(0,jsonb_array_length(dice)-1) as gs(i)) end;
        else
          expected_cat:=null;
          for i in 0..5 loop if old_scores->i is null or old_scores->i='null'::jsonb then expected_cat:=i;exit;end if;end loop;
          if new_cat is distinct from expected_cat then raise exception 'Yahtzee joker requires an open upper box';end if;
          pts:=0;
        end if;
      end if;
    else
      pts:=public.yatzy_box_points(g.variant,new_cat,dice,old_scores);
    end if;
    if pts<0 or new_scores->new_cat is distinct from to_jsonb(pts) then raise exception 'The score does not match the dice and rules'; end if;
  elsif coalesce((p_scorecard->>'extra')::integer,0)<>old_extra then
    raise exception 'Bonus score cannot be changed without scoring a box';
  end if;
  if coalesce((p_scorecard->>'extra')::integer,0)<>expected_extra then raise exception 'Invalid bonus score'; end if;
  completed:=public.yatzy_score_count(p_scorecard,g.variant);
  if completed>public.yatzy_score_count(me.scorecard,g.variant)+1 then raise exception 'Invalid scorecard progress'; end if;
  bonus_threshold:=case g.variant when 'forced' then 42 when 'maxi' then 84 else 63 end;
  bonus_points:=case g.variant when 'scan' then 50 when 'forced' then 50 when 'maxi' then 100 else 35 end;
  for i in 0..n-1 loop
    if not (g.variant='yahtzee' and i in (6,7)) and new_scores->i is not null and new_scores->i<>'null'::jsonb then
      final_score:=final_score+(new_scores->>i)::integer;
      if i<6 then upper_score:=upper_score+(new_scores->>i)::integer;end if;
    end if;
  end loop;
  if upper_score>=bonus_threshold then final_score:=final_score+bonus_points;end if;
  final_score:=final_score+expected_extra;
  if p_result is not null then
    if completed<required then raise exception 'Result cannot be recorded before the scorecard is complete';end if;
    if p_result->>'variant' is distinct from g.variant or (p_result->>'tot')::integer is distinct from final_score then
      raise exception 'Final result does not match the scorecard';
    end if;
    if coalesce((p_result->>'voto')::integer,0)<1 or coalesce((p_result->>'voto')::integer,0)>100 then
      raise exception 'Invalid final evaluation';
    end if;
  end if;
  update public.game_players set scorecard=p_scorecard,live_state=p_live_state,
    result=case when completed>=required then coalesce(p_result,me.result) else null end,
    finished_at=case when completed>=required then coalesce(finished_at,now()) else null end
    where game_id=g.id and user_id=uid returning * into me;

  if completed>=required and p_result is not null then
    insert into public.game_results(game_id,user_id,game_no,variant,result)
      values(g.id,uid,g.current_game_no,g.variant,p_result)
      on conflict(game_id,game_no,user_id) do update set result=excluded.result;
  end if;
  if not g.free_play and added=1 then
    select array_position(g.turn_order,uid) into current_pos;
    for ord in 1..cardinality(g.turn_order) loop
      next_uid:=g.turn_order[((current_pos+ord-1)%cardinality(g.turn_order))+1];
      if public.yatzy_score_count((select gp.scorecard from public.game_players gp where gp.game_id=g.id and gp.user_id=next_uid),g.variant)<required then exit; end if;
      next_uid:=null;
    end loop;
    if next_uid is null then
      update public.games set status='finished',settings=settings||jsonb_build_object('active_user_id',null) where id=g.id;
      insert into public.game_events(game_id,actor_id,event_type,payload) values(g.id,uid,'match_finished',jsonb_build_object('game_no',g.current_game_no));
    else
      update public.games set settings=settings||jsonb_build_object('active_user_id',next_uid) where id=g.id;
    end if;
  elsif (select bool_and(public.yatzy_score_count(gp.scorecard,g.variant)>=required) from public.game_players gp where gp.game_id=g.id) then
    update public.games set status='finished',settings=settings||jsonb_build_object('active_user_id',null) where id=g.id;
    insert into public.game_events(game_id,actor_id,event_type,payload) values(g.id,uid,'match_finished',jsonb_build_object('game_no',g.current_game_no));
  end if;
  insert into public.game_events(game_id,actor_id,event_type,payload)
    values(g.id,uid,case when added=1 then 'box_scored' else 'live_state' end,jsonb_build_object('game_no',g.current_game_no,'turn',completed));
  return jsonb_build_object('player',to_jsonb(me),'active_user_id',(select settings->>'active_user_id' from public.games where id=g.id),
    'status',(select status from public.games where id=g.id));
end;
$$;

create or replace function public.start_next_yatzy_match(p_game_id uuid) returns jsonb
language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare uid uuid:=auth.uid(); g public.games; n integer; p public.game_players;
begin
  select * into g from public.games where id=p_game_id for update;
  if uid is null or not public.is_game_member(p_game_id) then raise exception 'Access denied'; end if;
  if g.status<>'finished' then raise exception 'Finish the current match first'; end if;
  if g.current_game_no>=g.series_size then raise exception 'Series is complete'; end if;
  n:=case when g.variant='maxi' then 20 else 15 end;
  update public.game_players set scorecard=jsonb_build_object('scores',to_jsonb(array_fill(null::integer,array[n])),'extra',0),
    live_state='{}'::jsonb,result=null,finished_at=null where game_id=g.id;
  update public.games set status='active',current_game_no=current_game_no+1,
    settings=settings||jsonb_build_object('active_user_id',turn_order[1])
    where id=g.id returning * into g;
  update public.yatzy_private_seeds set seed=gen_random_uuid() where game_id=g.id;
  insert into public.game_events(game_id,actor_id,event_type,payload)
    values(g.id,uid,'match_started',jsonb_build_object('game_no',g.current_game_no));
  return to_jsonb(g);
end;
$$;

create or replace function public.roll_yatzy_dice(p_game_id uuid, p_held boolean[])
returns jsonb language plpgsql security definer set search_path = public, auth, extensions, pg_temp as $$
declare uid uuid:=auth.uid(); g public.games; me public.game_players; n integer; old_roll integer; next_roll integer;
  turn_no integer; i integer; old_dice jsonb; out_dice integer[]; out_held boolean[]; seed_text text; raw bytea;
begin
  if uid is null then raise exception 'Authentication required'; end if;
  select * into g from public.games where id=p_game_id for update;
  if not found or g.status<>'active' or not public.is_game_member(p_game_id) then raise exception 'Game unavailable'; end if;
  if not g.free_play and (g.settings->>'active_user_id')::uuid is distinct from uid then raise exception 'It is not your turn'; end if;
  select * into me from public.game_players where game_id=g.id and user_id=uid for update;
  n:=case when g.variant='maxi' then 6 else 5 end;
  if p_held is null or cardinality(p_held)<>n then raise exception 'Invalid held dice'; end if;
  old_roll:=coalesce((me.live_state->>'roll')::integer,0);
  if old_roll>=3 then raise exception 'No rolls remain in this turn'; end if;
  next_roll:=old_roll+1;
  turn_no:=public.yatzy_score_count(me.scorecard,g.variant)+1;
  old_dice:=me.live_state->'dice';out_dice:=array_fill(0,ARRAY[n]);out_held:=array_fill(false,ARRAY[n]);
  if old_roll>0 and jsonb_typeof(old_dice)='array' and jsonb_array_length(old_dice)=n then
    for i in 1..n loop out_dice[i]:=coalesce((old_dice->>(i-1))::integer,0);end loop;
  end if;
  select seed::text into seed_text from public.yatzy_private_seeds where game_id=g.id;
  if seed_text is null then raise exception 'Game seed is missing'; end if;
  for i in 1..n loop
    if old_roll=0 or not p_held[i] or out_dice[i]=0 then
      if g.same_dice then
        raw:=digest(seed_text||':'||g.current_game_no||':'||turn_no||':'||next_roll||':'||i,'sha256');
        out_dice[i]:=(get_byte(raw,0)%6)+1;
      else out_dice[i]:=(get_byte(gen_random_bytes(1),0)%6)+1; end if;
    end if;
    out_held[i]:=coalesce(p_held[i],false);
  end loop;
  update public.game_players set live_state=coalesce(live_state,'{}'::jsonb)||
    jsonb_build_object('variant',g.variant,'dice',to_jsonb(out_dice),'held',to_jsonb(out_held),'roll',next_roll,'turn',turn_no)
    where game_id=g.id and user_id=uid returning * into me;
  return jsonb_build_object('dice',to_jsonb(out_dice),'held',to_jsonb(out_held),'roll',next_roll,'turn',turn_no);
end;
$$;

create or replace function public.my_yatzy_history(p_limit integer default 100)
returns setof public.game_results language sql stable security definer set search_path = public, auth, pg_temp as $$
  select r.* from public.game_results r where r.user_id=auth.uid() order by r.created_at desc limit least(greatest(p_limit,1),300);
$$;

revoke all on function public.create_yatzy_room(text,text,boolean,boolean,integer) from public, anon;
revoke all on function public.join_yatzy_room(text) from public, anon;
revoke all on function public.submit_yatzy_state(uuid,jsonb,jsonb,jsonb) from public, anon;
revoke all on function public.roll_yatzy_dice(uuid,boolean[]) from public, anon;
revoke all on function public.start_next_yatzy_match(uuid) from public, anon;
revoke all on function public.my_yatzy_history(integer) from public, anon;
grant execute on function public.create_yatzy_room(text,text,boolean,boolean,integer) to authenticated;
grant execute on function public.join_yatzy_room(text) to authenticated;
grant execute on function public.submit_yatzy_state(uuid,jsonb,jsonb,jsonb) to authenticated;
grant execute on function public.roll_yatzy_dice(uuid,boolean[]) to authenticated;
grant execute on function public.start_next_yatzy_match(uuid) to authenticated;
grant execute on function public.my_yatzy_history(integer) to authenticated;
grant execute on function public.is_game_member(uuid) to authenticated;

-- Realtime source tables; RLS is evaluated for the subscribing authenticated user.
do $$ begin
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='games') then
    alter publication supabase_realtime add table public.games;
  end if;
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='game_players') then
    alter publication supabase_realtime add table public.game_players;
  end if;
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='game_events') then
    alter publication supabase_realtime add table public.game_events;
  end if;
end $$;

-- After registering your account, grant the admin flag from the SQL Editor only:
-- update public.profiles set is_admin=true where id='YOUR-AUTH-USER-UUID';
