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
select 'admins', id::text, '{}'::jsonb from auth.users where email = 'VOTRE@EMAIL.COM'
on conflict do nothing;
