-- Run only after supabase-schema.sql has succeeded, in Supabase SQL Editor.
-- This performs read-only privilege/policy assertions and changes no data.
do $$
begin
  if public.yatzy_box_points('casa',12,'[6,6,6,5,5]'::jsonb,'[]'::jsonb)<>25 or
     public.yatzy_box_points('scan',10,'[1,2,3,4,5]'::jsonb,'[]'::jsonb)<>15 or
     public.yatzy_box_points('yahtzee',14,'[6,6,6,6,6]'::jsonb,'[]'::jsonb)<>50 or
     public.yatzy_box_points('maxi',19,'[6,6,6,6,6,6]'::jsonb,'[]'::jsonb)<>100 or
     public.yatzy_box_points('maxi',19,'[6,6,6,6,6,1]'::jsonb,'[]'::jsonb)<>0 then
    raise exception 'Yatzy variant scoring checks failed';
  end if;
  if has_table_privilege('authenticated','public.games','INSERT') or
     has_table_privilege('authenticated','public.games','UPDATE') or
     has_table_privilege('authenticated','public.games','DELETE') then
    raise exception 'Authenticated role has a direct write grant on games';
  end if;
  if has_table_privilege('authenticated','public.game_players','INSERT') or
     has_table_privilege('authenticated','public.game_players','UPDATE') or
     has_table_privilege('authenticated','public.game_players','DELETE') then
    raise exception 'Authenticated role has a direct write grant on game_players';
  end if;
  if has_table_privilege('anon','public.game_players','SELECT') or
     has_table_privilege('anon','public.games','SELECT') then
    raise exception 'Anonymous role can read private game state';
  end if;
  if has_table_privilege('authenticated','public.yatzy_private_seeds','SELECT') or
     has_table_privilege('authenticated','public.yatzy_private_seeds','INSERT') or
     has_table_privilege('authenticated','public.yatzy_private_seeds','UPDATE') then
    raise exception 'Authenticated role can access the private dice seed';
  end if;
  if not has_function_privilege('authenticated','public.create_yatzy_room(text,text,boolean,boolean,integer)','EXECUTE') or
     not has_function_privilege('authenticated','public.join_yatzy_room(text)','EXECUTE') or
     not has_function_privilege('authenticated','public.submit_yatzy_state(uuid,jsonb,jsonb,jsonb)','EXECUTE') or
     not has_function_privilege('authenticated','public.roll_yatzy_dice(uuid,boolean[])','EXECUTE') then
    raise exception 'Authenticated role is missing a required game RPC';
  end if;
  if has_function_privilege('anon','public.submit_yatzy_state(uuid,jsonb,jsonb,jsonb)','EXECUTE') or
     has_function_privilege('anon','public.roll_yatzy_dice(uuid,boolean[])','EXECUTE') then
    raise exception 'Anonymous role can call a game mutation RPC';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.yatzy_private_seeds'::regclass) then
    raise exception 'RLS is not enabled on the private seed table';
  end if;
end;
$$;

select 'RLS and RPC privilege checks passed' as result;
