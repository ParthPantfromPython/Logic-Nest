-- Harden public workspace RPC wrappers.
-- Public API functions are SECURITY INVOKER wrappers; privileged implementation
-- functions live in the non-exposed private schema.
-- Also allow an account to clear its own application activity.

begin;

create or replace function private.workspace_update_my_profile_impl(
  p_display_name text,
  p_avatar_path text default null,
  p_preferences jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  if not private.is_workspace_active() then
    raise exception 'Workspace access is disabled for this account';
  end if;
  if p_display_name is null or length(btrim(p_display_name)) < 2 or length(p_display_name) > 60 then
    raise exception 'Display name must be between 2 and 60 characters';
  end if;
  if p_avatar_path is not null and (
    length(p_avatar_path) > 512 or split_part(p_avatar_path, '/', 1) <> v_uid::text
  ) then
    raise exception 'Avatar path must belong to the signed-in user';
  end if;
  if p_preferences is null or jsonb_typeof(p_preferences) <> 'object'
     or octet_length(p_preferences::text) > 16384 then
    raise exception 'Preferences must be a JSON object under 16 KB';
  end if;
  update public.workspace_profiles
  set display_name = btrim(p_display_name),
      avatar_path = p_avatar_path,
      preferences = p_preferences,
      updated_at = now()
  where id = v_uid and is_disabled = false;
  if not found then
    raise exception 'Workspace profile not found or disabled';
  end if;
end;
$$;

create or replace function private.workspace_admin_set_profile_impl(
  p_user_id uuid, p_role text, p_is_disabled boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_admin_count integer;
  v_target_role text;
  v_target_disabled boolean;
begin
  if (select auth.uid()) is null or not private.is_workspace_admin() then
    raise exception 'Administrator access required';
  end if;
  if p_role not in ('user','admin') or p_is_disabled is null then
    raise exception 'Invalid role or disabled flag';
  end if;
  select role, is_disabled into v_target_role, v_target_disabled
  from public.workspace_profiles where id = p_user_id for update;
  if not found then raise exception 'Workspace profile not found'; end if;
  if v_target_role = 'admin' and not v_target_disabled
     and (p_role <> 'admin' or p_is_disabled) then
    select count(*) into v_admin_count from public.workspace_profiles
    where role = 'admin' and is_disabled = false;
    if v_admin_count <= 1 then
      raise exception 'The last active administrator cannot be demoted or disabled';
    end if;
  end if;
  update public.workspace_profiles
  set role = p_role, is_disabled = p_is_disabled, updated_at = now()
  where id = p_user_id;
end;
$$;

create or replace function private.workspace_admin_set_app_permission_impl(
  p_user_id uuid, p_app_id text, p_enabled boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null or not private.is_workspace_admin() then
    raise exception 'Administrator access required';
  end if;
  if p_app_id not in (
    'browser','explorer','code','python','blender',
    'node','remote','settings','store','activity'
  ) then
    raise exception 'Unknown workspace application';
  end if;
  insert into public.workspace_app_permissions
    (user_id, app_id, enabled, updated_at, updated_by)
  values (p_user_id, p_app_id, coalesce(p_enabled, true), now(), (select auth.uid()))
  on conflict (user_id, app_id) do update
    set enabled = excluded.enabled,
        updated_at = now(),
        updated_by = (select auth.uid());
end;
$$;

revoke all on function private.workspace_update_my_profile_impl(text,text,jsonb) from public, anon;
revoke all on function private.workspace_admin_set_profile_impl(uuid,text,boolean) from public, anon;
revoke all on function private.workspace_admin_set_app_permission_impl(uuid,text,boolean) from public, anon;
grant execute on function private.workspace_update_my_profile_impl(text,text,jsonb) to authenticated;
grant execute on function private.workspace_admin_set_profile_impl(uuid,text,boolean) to authenticated;
grant execute on function private.workspace_admin_set_app_permission_impl(uuid,text,boolean) to authenticated;

create or replace function public.workspace_update_my_profile(
  p_display_name text, p_avatar_path text default null, p_preferences jsonb default '{}'::jsonb
)
returns void language sql security invoker set search_path = ''
as $$ select private.workspace_update_my_profile_impl(p_display_name,p_avatar_path,p_preferences); $$;

create or replace function public.workspace_admin_set_profile(
  p_user_id uuid, p_role text, p_is_disabled boolean
)
returns void language sql security invoker set search_path = ''
as $$ select private.workspace_admin_set_profile_impl(p_user_id,p_role,p_is_disabled); $$;

create or replace function public.workspace_admin_set_app_permission(
  p_user_id uuid, p_app_id text, p_enabled boolean
)
returns void language sql security invoker set search_path = ''
as $$ select private.workspace_admin_set_app_permission_impl(p_user_id,p_app_id,p_enabled); $$;

drop policy if exists workspace_activity_delete_owner on public.workspace_activity;
create policy workspace_activity_delete_owner
  on public.workspace_activity
  for delete to authenticated
  using (user_id = (select auth.uid()) and (select private.is_workspace_active()));
grant delete on public.workspace_activity to authenticated;

commit;
