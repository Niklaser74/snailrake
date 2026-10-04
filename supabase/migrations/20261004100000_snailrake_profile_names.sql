-- The name on Snigelkrattan's boards and in tournaments is the account's
-- name, as in Snailman (snailman_profile_names, 2026-10-04). Until now the
-- game took the series profile name once, at start, and only if it had no
-- name of its own; a rename on snails.se/account/ never reached the boards.
--
-- The rule: the profile name (snails_profiles.name) when the player has chosen
-- one, otherwise the name the game sent. "Snäcka" is the default the profile
-- gets for an empty name, not a choice. Many functions write names here
-- (submit, rename, daily_start, tourney_start, tourney_rematch), so the rule
-- sits in a trigger on each table instead of in each function — a new writer
-- cannot forget it. A second trigger, on snails_profiles, carries a rename to
-- every row the player already has.

create or replace function public.snailrake_profile_name(p_user uuid)
returns text language sql stable set search_path = public as $$
  select nullif(nullif(left(trim(p.name), 24), ''), 'Snäcka') from public.snails_profiles p where p.user_id = p_user;
$$;
revoke all on function public.snailrake_profile_name(uuid) from anon, authenticated, public;

create or replace function public.snailrake_use_profile_name()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.name := coalesce(public.snailrake_profile_name(new.user_id), new.name);
  return new;
end $$;
revoke all on function public.snailrake_use_profile_name() from anon, authenticated, public;

do $$
declare t text;
begin
  foreach t in array array['snailrake_best', 'snailrake_weekly', 'snailrake_daily', 'snailrake_entries'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_profile_name', t);
    execute format('create trigger %I before insert or update of name on public.%I for each row execute function public.snailrake_use_profile_name()', t || '_profile_name', t);
  end loop;
end $$;

create or replace function public.snailrake_profile_renamed()
returns trigger language plpgsql security definer set search_path = public as $$
declare nm text := public.snailrake_profile_name(new.user_id);
begin
  if nm is null then return new; end if; -- back to the default: keep what the game sent
  update public.snailrake_best set name = nm where user_id = new.user_id and name is distinct from nm;
  update public.snailrake_weekly set name = nm where user_id = new.user_id and name is distinct from nm;
  update public.snailrake_daily set name = nm where user_id = new.user_id and name is distinct from nm;
  update public.snailrake_entries set name = nm where user_id = new.user_id and name is distinct from nm;
  return new;
end $$;
revoke all on function public.snailrake_profile_renamed() from anon, authenticated, public;
drop trigger if exists snailrake_profile_renamed on public.snails_profiles;
create trigger snailrake_profile_renamed after insert or update of name on public.snails_profiles
  for each row execute function public.snailrake_profile_renamed();

-- once: the rows already written (the before-triggers above apply the rule)
update public.snailrake_best b set name = n.nm from (select user_id, public.snailrake_profile_name(user_id) nm from public.snails_profiles) n
 where n.user_id = b.user_id and n.nm is not null and b.name is distinct from n.nm;
update public.snailrake_weekly w set name = n.nm from (select user_id, public.snailrake_profile_name(user_id) nm from public.snails_profiles) n
 where n.user_id = w.user_id and n.nm is not null and w.name is distinct from n.nm;
update public.snailrake_daily d set name = n.nm from (select user_id, public.snailrake_profile_name(user_id) nm from public.snails_profiles) n
 where n.user_id = d.user_id and n.nm is not null and d.name is distinct from n.nm;
update public.snailrake_entries e set name = n.nm from (select user_id, public.snailrake_profile_name(user_id) nm from public.snails_profiles) n
 where n.user_id = e.user_id and n.nm is not null and e.name is distinct from n.nm;
