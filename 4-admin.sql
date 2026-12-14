-- À exécuter dans Supabase > SQL Editor (après 1-schema.sql)

-- 1) Fonction : l'utilisateur connecté est-il administrateur ?
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.kv where collection = 'admins' and id = auth.uid()::text)
$$;

-- 2) Règle d'écriture par collection
create or replace function public.kv_ok(c text, i text, d jsonb) returns boolean
language sql stable as $$
  select public.is_admin() or case c
    when 'profiles'  then i = auth.uid()::text
    when 'bugs'      then d->>'uid' = auth.uid()::text
    when 'admins'    then false
    when 'languages' then false
    else true end
$$;

-- 3) Remplace les anciennes règles
drop policy if exists "lire" on public.kv;
drop policy if exists "ajouter" on public.kv;
drop policy if exists "modifier" on public.kv;
drop policy if exists "supprimer" on public.kv;
drop policy if exists kv_select on public.kv;
drop policy if exists kv_insert on public.kv;
drop policy if exists kv_update on public.kv;
drop policy if exists kv_delete on public.kv;

create policy kv_select on public.kv for select to authenticated using (
  collection not in ('admins','bugs')
  or public.is_admin()
  or (collection = 'admins' and id = auth.uid()::text)
  or (collection = 'bugs' and data->>'uid' = auth.uid()::text)
);
create policy kv_insert on public.kv for insert to authenticated with check (public.kv_ok(collection, id, data));
create policy kv_update on public.kv for update to authenticated using (public.kv_ok(collection, id, data)) with check (public.kv_ok(collection, id, data));
create policy kv_delete on public.kv for delete to authenticated using (public.kv_ok(collection, id, data));

-- 4) Premier administrateur : remplacez l'e-mail par le vôtre (compte déjà créé dans l'application)
insert into public.kv (collection, id, data)
select 'admins', id::text, '{}'::jsonb from auth.users where email = 'chrismbwete@gmail.com'
on conflict do nothing;

-- 5) Gestion des administrateurs depuis la page admin.html (réservé aux administrateurs)
create or replace function public.admin_list() returns table(id text, email text)
language sql stable security definer set search_path = public, auth as $$
  select k.id, u.email::text from public.kv k
  left join auth.users u on u.id::text = k.id
  where k.collection = 'admins' and public.is_admin()
$$;

create or replace function public.admin_users() returns table(id text, email text, created timestamptz, last_login timestamptz)
language sql stable security definer set search_path = public, auth as $$
  select u.id::text, u.email::text, u.created_at, u.last_sign_in_at from auth.users u where public.is_admin()
$$;

create or replace function public.admin_add(p_email text) returns text
language plpgsql security definer set search_path = public, auth as $$
declare v uuid;
begin
  if not public.is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  select id into v from auth.users where lower(email) = lower(trim(p_email));
  if v is null then raise exception 'Aucun compte avec cet e-mail : la personne doit créer son compte avant'; end if;
  insert into public.kv (collection, id, data) values ('admins', v::text, '{}'::jsonb) on conflict do nothing;
  return 'ok';
end $$;

create or replace function public.admin_remove(p_id text) returns text
language plpgsql security definer set search_path = public, auth as $$
begin
  if not public.is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  if (select count(*) from public.kv where collection = 'admins') <= 1 then
    raise exception 'Impossible de retirer le dernier administrateur';
  end if;
  delete from public.kv where collection = 'admins' and id = p_id;
  return 'ok';
end $$;

revoke all on function public.admin_list(), public.admin_users(), public.admin_add(text), public.admin_remove(text) from public, anon;
grant execute on function public.admin_list(), public.admin_users(), public.admin_add(text), public.admin_remove(text) to authenticated;
