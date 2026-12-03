-- ============================================================================
-- SOLATERRA Cloud Database Schema, Indexes, Row Level Security (RLS),
-- & Private Supabase Storage
-- Target: Supabase PostgreSQL + Supabase Auth + Supabase Storage
--
-- Seluruh tabel, kolom, constraint UNIQUE (onConflict), indeks (orderBy),
-- RPC, dan bucket Storage pada skrip ini dicocokkan langsung dengan:
--   - lib/features/auth/services/auth_service.dart
--   - lib/features/auth/services/supabase_config.dart
--   - lib/features/cloud_sync/services/cloud_database_gateway.dart
--   - lib/features/cloud_sync/services/cloud_photo_storage_service.dart
--   - lib/features/cloud_sync/services/cloud_sync_service.dart
--
-- Cara pakai:
--   Jalankan seluruh skrip ini di Supabase Dashboard -> SQL Editor -> New Query.
--   Skrip bersifat idempoten (aman dijalankan ulang).
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. PROFIL PENGGUNA (`user_profiles`)
--    onConflict: `user_id`
-- ----------------------------------------------------------------------------
create table if not exists public.user_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null check (char_length(trim(full_name)) >= 2),
  username text not null check (username ~ '^[a-zA-Z0-9_]{3,24}$'),
  email text not null,
  role text not null default 'Petani',
  location text not null default '',
  farming_focus text not null default '',
  avatar_preset text not null default 'leaf',
  avatar_storage_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists user_profiles_username_lower_uidx
  on public.user_profiles (lower(username));

alter table public.user_profiles enable row level security;

drop policy if exists "user_profiles_select_own" on public.user_profiles;
create policy "user_profiles_select_own"
  on public.user_profiles for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "user_profiles_insert_own" on public.user_profiles;
create policy "user_profiles_insert_own"
  on public.user_profiles for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "user_profiles_update_own" on public.user_profiles;
create policy "user_profiles_update_own"
  on public.user_profiles for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "user_profiles_delete_own" on public.user_profiles;
create policy "user_profiles_delete_own"
  on public.user_profiles for delete
  to authenticated
  using (auth.uid() = user_id);

-- RPC aman untuk memeriksa ketersediaan username unik saat pendaftaran
-- tanpa membuka akses baca tabel user_profiles milik pengguna lain.
create or replace function public.is_username_available(p_username text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  clean_name text := lower(trim(coalesce(p_username, '')));
begin
  if clean_name !~ '^[a-z0-9_]{3,24}$' then
    return false;
  end if;
  return not exists (
    select 1 from public.user_profiles where lower(username) = clean_name
  );
end;
$$;

grant execute on function public.is_username_available(text) to anon, authenticated;

-- Trigger otomatis membuat baris profil saat user baru mendaftar di auth.users
create or replace function public.handle_new_solaterra_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  meta_full_name text := trim(coalesce(new.raw_user_meta_data->>'full_name', ''));
  meta_username text := lower(trim(coalesce(new.raw_user_meta_data->>'username', '')));
  fallback_username text := 'user_' || substr(replace(new.id::text, '-', ''), 1, 10);
begin
  if char_length(meta_full_name) < 2 then
    meta_full_name := coalesce(nullif(split_part(new.email, '@', 1), ''), 'Pengguna SOLATERRA');
  end if;
  if meta_username !~ '^[a-z0-9_]{3,24}$' then
    meta_username := fallback_username;
  end if;

  begin
    insert into public.user_profiles (user_id, full_name, username, email)
    values (new.id, meta_full_name, meta_username, coalesce(new.email, ''))
    on conflict (user_id) do nothing;
  exception when unique_violation then
    insert into public.user_profiles (user_id, full_name, username, email)
    values (new.id, meta_full_name, fallback_username, coalesce(new.email, ''))
    on conflict (user_id) do nothing;
  end;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created_solaterra on auth.users;
create trigger on_auth_user_created_solaterra
  after insert on auth.users
  for each row execute function public.handle_new_solaterra_user();

-- ----------------------------------------------------------------------------
-- 2. SOLAGROW — DATA TANAMAN & PERTUMBUHAN (`solagrow_plants`)
--    onConflict: `user_id,client_id` | orderBy: `updated_at`
-- ----------------------------------------------------------------------------
create table if not exists public.solagrow_plants (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null,
  name text not null,
  crop_id text not null,
  planting_date timestamptz not null,
  height_cm double precision not null default 0,
  payload_json jsonb not null,
  photo_storage_path text,
  updated_at timestamptz not null default now(),
  unique (user_id, client_id)
);

create index if not exists solagrow_plants_user_updated_idx
  on public.solagrow_plants (user_id, updated_at desc);

alter table public.solagrow_plants enable row level security;
drop policy if exists "solagrow_plants_own_all" on public.solagrow_plants;
create policy "solagrow_plants_own_all"
  on public.solagrow_plants for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 3. SOLAHARVEST — CATATAN PANEN (`solaharvest_records`)
--    onConflict: `user_id,client_id` | orderBy: `harvest_date`
-- ----------------------------------------------------------------------------
create table if not exists public.solaharvest_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null,
  plant_name text not null,
  crop_id text not null,
  harvest_date timestamptz not null,
  weight_kg double precision not null default 0,
  payload_json jsonb not null,
  updated_at timestamptz not null default now(),
  unique (user_id, client_id)
);

create index if not exists solaharvest_records_user_harvest_date_idx
  on public.solaharvest_records (user_id, harvest_date desc);

alter table public.solaharvest_records enable row level security;
drop policy if exists "solaharvest_records_own_all" on public.solaharvest_records;
create policy "solaharvest_records_own_all"
  on public.solaharvest_records for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 4. SOLASEED — RIWAYAT ANALISIS BENIH & BIBIT (`solaseed_records`)
--    onConflict: `user_id,client_id` | orderBy: `created_at`
-- ----------------------------------------------------------------------------
create table if not exists public.solaseed_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null,
  plant_type text not null,
  sample_type text not null,
  analysis_status text not null,
  payload_json jsonb not null,
  photo_storage_path text,
  created_at timestamptz not null default now(),
  unique (user_id, client_id)
);

create index if not exists solaseed_records_user_created_idx
  on public.solaseed_records (user_id, created_at desc);

alter table public.solaseed_records enable row level security;
drop policy if exists "solaseed_records_own_all" on public.solaseed_records;
create policy "solaseed_records_own_all"
  on public.solaseed_records for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 5. SOLASOIL — RIWAYAT ANALISIS TANAH (`solasoil_records`)
--    onConflict: `user_id,client_id` | orderBy: `analyzed_at`
-- ----------------------------------------------------------------------------
create table if not exists public.solasoil_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null,
  is_photo_analysis boolean not null default true,
  analysis_status text not null default 'Selesai',
  payload_json jsonb not null,
  photo_storage_path text,
  analyzed_at timestamptz not null default now(),
  unique (user_id, client_id)
);

create index if not exists solasoil_records_user_analyzed_idx
  on public.solasoil_records (user_id, analyzed_at desc);

alter table public.solasoil_records enable row level security;
drop policy if exists "solasoil_records_own_all" on public.solasoil_records;
create policy "solasoil_records_own_all"
  on public.solasoil_records for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 6. SOLACARE — RIWAYAT PEMERIKSAAN HAMA & PENYAKIT (`solacare_records`)
--    onConflict: `user_id,client_id` | orderBy: `created_at`
-- ----------------------------------------------------------------------------
create table if not exists public.solacare_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null,
  plant_type text not null,
  analysis_status text not null,
  payload_json jsonb not null,
  photo_storage_path text,
  created_at timestamptz not null default now(),
  unique (user_id, client_id)
);

create index if not exists solacare_records_user_created_idx
  on public.solacare_records (user_id, created_at desc);

alter table public.solacare_records enable row level security;
drop policy if exists "solacare_records_own_all" on public.solacare_records;
create policy "solacare_records_own_all"
  on public.solacare_records for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 7. SOLASPACE & AI GARDEN (`solaspace_plans`)
--    onConflict: `user_id,client_id,plan_kind` | orderBy: `updated_at`
-- ----------------------------------------------------------------------------
create table if not exists public.solaspace_plans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null,
  plan_kind text not null check (plan_kind in ('manual', 'ai_garden', 'ai_garden_visualization')),
  payload_json jsonb not null,
  photo_storage_path text,
  updated_at timestamptz not null default now(),
  unique (user_id, client_id, plan_kind)
);

create index if not exists solaspace_plans_user_updated_idx
  on public.solaspace_plans (user_id, updated_at desc);

alter table public.solaspace_plans enable row level security;
drop policy if exists "solaspace_plans_own_all" on public.solaspace_plans;
create policy "solaspace_plans_own_all"
  on public.solaspace_plans for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 8. SOLACLIMATE — RIWAYAT CUACA & PENGAMATAN (`solaclimate_history`)
--    onConflict: `user_id,client_id` | orderBy: `recorded_at`
-- ----------------------------------------------------------------------------
create table if not exists public.solaclimate_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null,
  date_key text not null,
  location_label text not null,
  payload_json jsonb not null,
  recorded_at timestamptz not null default now(),
  unique (user_id, client_id)
);

create index if not exists solaclimate_history_user_recorded_idx
  on public.solaclimate_history (user_id, recorded_at desc);

alter table public.solaclimate_history enable row level security;
drop policy if exists "solaclimate_history_own_all" on public.solaclimate_history;
create policy "solaclimate_history_own_all"
  on public.solaclimate_history for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 9. SOLALY — RIWAYAT PERCAKAPAN (`solaly_messages`)
--    onConflict: `user_id,client_id` | orderBy: `created_at` (ascending)
-- ----------------------------------------------------------------------------
create table if not exists public.solaly_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null,
  role text not null,
  text_content text not null,
  source text not null,
  payload_json jsonb not null,
  created_at timestamptz not null default now(),
  unique (user_id, client_id)
);

create index if not exists solaly_messages_user_created_idx
  on public.solaly_messages (user_id, created_at asc);

alter table public.solaly_messages enable row level security;
drop policy if exists "solaly_messages_own_all" on public.solaly_messages;
create policy "solaly_messages_own_all"
  on public.solaly_messages for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 10. SOLA FARM — PROGRES PERTANIAN VIRTUAL (`solafarm_states`)
--     onConflict: `user_id`
-- ----------------------------------------------------------------------------
create table if not exists public.solafarm_states (
  user_id uuid primary key references auth.users(id) on delete cascade,
  state_json jsonb not null,
  updated_at timestamptz not null default now()
);

alter table public.solafarm_states enable row level security;
drop policy if exists "solafarm_states_own_all" on public.solafarm_states;
create policy "solafarm_states_own_all"
  on public.solafarm_states for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 11. DATA PENDUKUNG FITUR LAINNYA (`user_module_kv`)
--     (solaterra_active_cultivation_v1, solaclimate_location_prefs,
--      solaclimate_selected_crop) | onConflict: `user_id,module_key`
-- ----------------------------------------------------------------------------
create table if not exists public.user_module_kv (
  user_id uuid not null references auth.users(id) on delete cascade,
  module_key text not null,
  payload_json jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, module_key)
);

alter table public.user_module_kv enable row level security;
drop policy if exists "user_module_kv_own_all" on public.user_module_kv;
create policy "user_module_kv_own_all"
  on public.user_module_kv for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 12. PRIVATE SUPABASE STORAGE BUCKET (`solaterra-photos`)
--     Struktur path wajib: `{user_id}/{module}/{filename}`
--     Akses privat: hanya pemilik `auth.uid()` yang dapat membaca/mengunggah/menghapus.
-- ----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'solaterra-photos',
  'solaterra-photos',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp', 'image/heic']
)
on conflict (id) do update
set public = false,
    file_size_limit = 5242880,
    allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'image/heic'];

drop policy if exists "solaterra_photos_select_own" on storage.objects;
create policy "solaterra_photos_select_own"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'solaterra-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "solaterra_photos_insert_own" on storage.objects;
create policy "solaterra_photos_insert_own"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'solaterra-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "solaterra_photos_update_own" on storage.objects;
create policy "solaterra_photos_update_own"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'solaterra-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'solaterra-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "solaterra_photos_delete_own" on storage.objects;
create policy "solaterra_photos_delete_own"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'solaterra-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
