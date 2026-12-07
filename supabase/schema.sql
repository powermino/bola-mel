-- Estrutura do painel Bola Mel
create table if not exists public.veiculos (
  id uuid primary key default gen_random_uuid(),
  categoria text not null check (categoria in ('caminhoes','carros','jetskis','outros')),
  nome text not null,
  subtitulo text not null default '',
  descricao text not null default '',
  preco numeric(12,2) not null check (preco >= 0),
  obs text not null default '',
  fotos text[] not null default '{}',
  vendido boolean not null default false,
  ordem integer not null default 0,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create table if not exists public.admins (
  email text primary key
);

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admins a
    where lower(a.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;

create or replace function public.touch_atualizado_em()
returns trigger language plpgsql set search_path = '' as $$
begin new.atualizado_em = now(); return new; end; $$;

drop trigger if exists veiculos_touch on public.veiculos;
create trigger veiculos_touch before update on public.veiculos
for each row execute function public.touch_atualizado_em();

alter table public.veiculos enable row level security;
alter table public.admins enable row level security;

create policy "todos veem os veiculos" on public.veiculos
  for select to anon, authenticated using (true);
create policy "admin cadastra" on public.veiculos
  for insert to authenticated with check (public.is_admin());
create policy "admin edita" on public.veiculos
  for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "admin exclui" on public.veiculos
  for delete to authenticated using (public.is_admin());

create policy "admin ve a propria permissao" on public.admins
  for select to authenticated using (lower(email) = lower(coalesce(auth.jwt() ->> 'email', '')));

-- Fotos
insert into storage.buckets (id, name, public)
values ('fotos', 'fotos', true)
on conflict (id) do nothing;

create policy "admin envia fotos" on storage.objects
  for insert to authenticated with check (bucket_id = 'fotos' and public.is_admin());
create policy "admin altera fotos" on storage.objects
  for update to authenticated using (bucket_id = 'fotos' and public.is_admin());
create policy "admin apaga fotos" on storage.objects
  for delete to authenticated using (bucket_id = 'fotos' and public.is_admin());
