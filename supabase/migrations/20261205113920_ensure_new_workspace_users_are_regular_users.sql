-- Ensure future self-service registrations always receive the regular-user role.
-- The initial confirmed owner is seeded by the first workspace migration.

begin;

create or replace function private.handle_new_workspace_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
begin
  v_name := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'display_name', '')), '');
  if v_name is null then
    v_name := split_part(coalesce(new.email, 'Logic Nest User'), '@', 1);
  end if;

  insert into public.workspace_profiles (id, email, display_name, role)
  values (new.id, lower(new.email), left(v_name, 60), 'user')
  on conflict (id) do nothing;

  insert into public.workspace_app_permissions (user_id, app_id, enabled)
  select new.id, app_id, true
  from unnest(array[
    'browser','explorer','code','python','blender',
    'node','remote','settings','store','activity'
  ]::text[]) as app_id
  on conflict (user_id, app_id) do nothing;

  return new;
end;
$$;

commit;
