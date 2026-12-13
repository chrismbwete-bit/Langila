-- À exécuter dans Supabase > SQL Editor
create table if not exists public.kv (
  collection text not null,
  id text not null,
  data jsonb not null default '{}',
  updated timestamptz default now(),
  primary key (collection, id)
);
alter table public.kv enable row level security;
alter table public.kv replica identity full;

create policy "lire"     on public.kv for select to authenticated using (true);
create policy "ajouter"  on public.kv for insert to authenticated
  with check (collection <> 'profiles' or id = auth.uid()::text);
create policy "modifier" on public.kv for update to authenticated
  using (collection <> 'profiles' or id = auth.uid()::text)
  with check (collection <> 'profiles' or id = auth.uid()::text);
create policy "supprimer" on public.kv for delete to authenticated
  using (collection <> 'profiles' or id = auth.uid()::text);

alter publication supabase_realtime add table public.kv;
