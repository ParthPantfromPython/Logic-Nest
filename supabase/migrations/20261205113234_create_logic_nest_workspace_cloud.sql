-- Logic Nest Workspace cloud schema
-- Applied to Supabase project lpynccsiitfhpqlbbxnf on 2026-12-05.
-- Supabase Auth is the identity provider. Never expose service_role keys to browsers.

begin;

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create table if not exists public.workspace_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  display_name text not null default 'Logic Nest User',
  avatar_path text,
  role text not null default 'user' check (role in ('user','admin')),
  is_disabled boolean not null default false,
  preferences jsonb not null default '{}'::jsonb check (jsonb_typeof(preferences) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.workspace_favorites (
  user_id uuid not null references public.workspace_profiles(id) on delete cascade,
  app_id text not null,
  created_at timestamptz not null default now(),
  primary key (user_id, app_id),
  constraint workspace_favorites_app_id_check
    check (app_id in ('browser','explorer','code','python','blender','node','remote','settings','store','activity'))
);

create table if not exists public.workspace_activity (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.workspace_profiles(id) on delete cascade,
  action text not null,
  app_id text,
  details jsonb not null default '{}'::jsonb check (jsonb_typeof(details) = 'object'),
  created_at timestamptz not null default now(),
  constraint workspace_activity_action_check
    check (action in ('app_opened','app_closed','favorite_added','favorite_removed','preference_updated','file_uploaded','file_deleted'))
);

create table if not exists public.workspace_app_permissions (
  user_id uuid not null references public.workspace_profiles(id) on delete cascade,
  app_id text not null,
  enabled boolean not null default true,
  updated_at timestamptz not null default now(),
  updated_by uuid references public.workspace_profiles(id) on delete set null,
  primary key (user_id, app_id),
  constraint workspace_permissions_app_id_check
    check (app_id in ('browser','explorer','code','python','blender','node','remote','settings','store','activity'))
);

create index if not exists workspace_activity_user_created_idx
  on public.workspace_activity (user_id, created_at desc);

create or replace function private.is_workspace_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.workspace_profiles p
    where p.id = (select auth.uid())
      and p.role = 'admin'
      and p.is_disabled = false
  );
$$;

create or replace function private.is_workspace_active()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.workspace_profiles p
    where p.id = (select auth.uid())
      and p.is_disabled = false
  );
$$;

revoke all on function private.is_workspace_admin() from public, anon;
revoke all on function private.is_workspace_active() from public, anon;
grant execute on function private.is_workspace_admin() to authenticated;
grant execute on function private.is_workspace_active() to authenticated;

create or replace function private.handle_new_workspace_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_role text;
begin
  v_name := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'display_name', '')), '');
  if v_name is null then
    v_name := split_part(coalesce(new.email, 'Logic Nest User'), '@', 1);
  end if;

  -- Only the existing, verified Logic Nest owner account is seeded as initial admin.
  -- Client-supplied user_metadata never decides authorization.
  v_role := case
    when lower(coalesce(new.email,'')) = 'pantparth021@gmail.com'
      and new.email_confirmed_at is not null
    then 'admin'
    else 'user'
  end;

  insert into public.workspace_profiles (id, email, display_name, role)
  values (new.id, lower(new.email), left(v_name, 60), v_role)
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

drop trigger if exists on_auth_user_created_workspace on auth.users;
create trigger on_auth_user_created_workspace
  after insert on auth.users
  for each row execute function private.handle_new_workspace_user();

insert into public.workspace_profiles (id, email, display_name, role)
select
  u.id,
  lower(u.email),
  left(coalesce(
    nullif(btrim(u.raw_user_meta_data ->> 'display_name'), ''),
    split_part(u.email, '@', 1),
    'Logic Nest User'
  ), 60),
  case
    when lower(u.email) = 'pantparth021@gmail.com'
      and u.email_confirmed_at is not null
    then 'admin'
    else 'user'
  end
from auth.users u
on conflict (id) do update
set email = excluded.email,
    role = case
      when public.workspace_profiles.role = 'admin' then 'admin'
      else excluded.role
    end,
    updated_at = now();

insert into public.workspace_app_permissions (user_id, app_id, enabled)
select p.id, app_id, true
from public.workspace_profiles p
cross join unnest(array[
  'browser','explorer','code','python','blender',
  'node','remote','settings','store','activity'
]::text[]) as app_id
on conflict (user_id, app_id) do nothing;

alter table public.workspace_profiles enable row level security;
alter table public.workspace_favorites enable row level security;
alter table public.workspace_activity enable row level security;
alter table public.workspace_app_permissions enable row level security;

drop policy if exists workspace_profiles_select_owner_admin on public.workspace_profiles;
create policy workspace_profiles_select_owner_admin
  on public.workspace_profiles
  for select to authenticated
  using (id = (select auth.uid()) or (select private.is_workspace_admin()));

drop policy if exists workspace_favorites_select_owner on public.workspace_favorites;
create policy workspace_favorites_select_owner
  on public.workspace_favorites
  for select to authenticated
  using (user_id = (select auth.uid()) and (select private.is_workspace_active()));

drop policy if exists workspace_favorites_insert_owner on public.workspace_favorites;
create policy workspace_favorites_insert_owner
  on public.workspace_favorites
  for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_workspace_active()));

drop policy if exists workspace_favorites_delete_owner on public.workspace_favorites;
create policy workspace_favorites_delete_owner
  on public.workspace_favorites
  for delete to authenticated
  using (user_id = (select auth.uid()) and (select private.is_workspace_active()));

drop policy if exists workspace_activity_select_owner on public.workspace_activity;
create policy workspace_activity_select_owner
  on public.workspace_activity
  for select to authenticated
  using (user_id = (select auth.uid()) and (select private.is_workspace_active()));

drop policy if exists workspace_activity_insert_owner on public.workspace_activity;
create policy workspace_activity_insert_owner
  on public.workspace_activity
  for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_workspace_active()));

drop policy if exists workspace_permissions_select_owner_admin on public.workspace_app_permissions;
create policy workspace_permissions_select_owner_admin
  on public.workspace_app_permissions
  for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_workspace_admin()));

drop policy if exists workspace_permissions_admin_manage on public.workspace_app_permissions;
create policy workspace_permissions_admin_manage
  on public.workspace_app_permissions
  for all to authenticated
  using ((select private.is_workspace_admin()))
  with check ((select private.is_workspace_admin()));

grant select on public.workspace_profiles to authenticated;
grant select, insert, delete on public.workspace_favorites to authenticated;
grant select, insert on public.workspace_activity to authenticated;
grant select, insert, update, delete on public.workspace_app_permissions to authenticated;

create or replace function public.workspace_update_my_profile(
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
    length(p_avatar_path) > 512
    or split_part(p_avatar_path, '/', 1) <> v_uid::text
  ) then
    raise exception 'Avatar path must belong to the signed-in user';
  end if;

  if p_preferences is null
     or jsonb_typeof(p_preferences) <> 'object'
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

create or replace function public.workspace_admin_set_profile(
  p_user_id uuid,
  p_role text,
  p_is_disabled boolean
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

  select role, is_disabled
  into v_target_role, v_target_disabled
  from public.workspace_profiles
  where id = p_user_id
  for update;

  if not found then
    raise exception 'Workspace profile not found';
  end if;

  if v_target_role = 'admin' and not v_target_disabled
     and (p_role <> 'admin' or p_is_disabled) then
    select count(*) into v_admin_count
    from public.workspace_profiles
    where role = 'admin' and is_disabled = false;

    if v_admin_count <= 1 then
      raise exception 'The last active administrator cannot be demoted or disabled';
    end if;
  end if;

  update public.workspace_profiles
  set role = p_role,
      is_disabled = p_is_disabled,
      updated_at = now()
  where id = p_user_id;
end;
$$;

create or replace function public.workspace_admin_set_app_permission(
  p_user_id uuid,
  p_app_id text,
  p_enabled boolean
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

revoke all on function public.workspace_update_my_profile(text,text,jsonb) from public, anon;
revoke all on function public.workspace_admin_set_profile(uuid,text,boolean) from public, anon;
revoke all on function public.workspace_admin_set_app_permission(uuid,text,boolean) from public, anon;
grant execute on function public.workspace_update_my_profile(text,text,jsonb) to authenticated;
grant execute on function public.workspace_admin_set_profile(uuid,text,boolean) to authenticated;
grant execute on function public.workspace_admin_set_app_permission(uuid,text,boolean) to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'workspace-files',
  'workspace-files',
  false,
  10485760,
  array['image/png','image/jpeg','image/webp','image/gif','application/pdf','text/plain','text/markdown']
)
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists workspace_files_select_owner on storage.objects;
create policy workspace_files_select_owner
  on storage.objects for select to authenticated
  using (
    bucket_id = 'workspace-files'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select private.is_workspace_active())
  );

drop policy if exists workspace_files_insert_owner on storage.objects;
create policy workspace_files_insert_owner
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'workspace-files'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select private.is_workspace_active())
  );

drop policy if exists workspace_files_update_owner on storage.objects;
create policy workspace_files_update_owner
  on storage.objects for update to authenticated
  using (
    bucket_id = 'workspace-files'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select private.is_workspace_active())
  )
  with check (
    bucket_id = 'workspace-files'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select private.is_workspace_active())
  );

drop policy if exists workspace_files_delete_owner on storage.objects;
create policy workspace_files_delete_owner
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'workspace-files'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select private.is_workspace_active())
  );

commit;
