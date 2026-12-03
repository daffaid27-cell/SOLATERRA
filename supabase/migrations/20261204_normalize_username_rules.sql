-- ============================================================================
-- SOLATERRA Forward-Only Migration: Normalisasi & Aturan Username
-- File: supabase/migrations/20261204_normalize_username_rules.sql
--
-- STATUS PRODUCTION:
--   Migration ini SUDAH DITERAPKAN SECARA MANUAL di Supabase Production
--   pada 4 Desember 2026. JANGAN dijalankan ulang di Production.
--   (Untuk database baru / staging, jalankan setelah
--    20261203_solaterra_cloud_schema.sql. Jika kelak memakai Supabase CLI
--    di Production, tandai dengan:
--    `supabase migration repair --status applied 20261204`.)
--
-- Ekspresi normalisasi tunggal:
--   lower(regexp_replace(btrim(username), '\s+', ' ', 'g'))
-- Aman dijalankan ulang (idempotent), tidak mengubah/menghapus data lama.
-- ============================================================================

begin;

-- ----------------------------------------------------------------------------
-- 1. GUARD: Hentikan & batalkan transaksi jika ada duplikasi hasil normalisasi
--    (Selaras dengan predicate unique index `where username is not null`.)
-- ----------------------------------------------------------------------------
do $$
declare
  conflict_report text;
begin
  with normalized as (
    select
      user_id,
      username as raw_username,
      lower(regexp_replace(btrim(username), '\s+', ' ', 'g')) as norm_username
    from public.user_profiles
    where username is not null
  ),
  conflicts as (
    select
      norm_username,
      count(*) as cnt,
      string_agg(user_id::text || ' (' || quote_literal(raw_username) || ')', ', ' order by user_id) as details
    from normalized
    group by norm_username
    having count(*) > 1
  )
  select string_agg(
    format('normalized=%L (jumlah=%s): %s', norm_username, cnt, details),
    E'\n'
  )
  into conflict_report
  from conflicts;

  if conflict_report is not null then
    raise exception using
      errcode = '23505',
      message = 'Migrasi dibatalkan: ditemukan duplikasi username berdasarkan hasil normalisasi. Tangani konflik secara manual terlebih dahulu.',
      detail = conflict_report;
  end if;
end;
$$;

-- ----------------------------------------------------------------------------
-- 2. CONSTRAINT: Hapus HANYA CHECK constraint aturan format/normalisasi `username`
--    (nama resmi `user_profiles_username_check` atau single-column conkey = username
--     yang definisinya memang aturan regex/normalisasi/panjang username).
-- ----------------------------------------------------------------------------
do $$
declare
  username_attnum smallint;
  r record;
begin
  select a.attnum
  into username_attnum
  from pg_attribute a
  where a.attrelid = 'public.user_profiles'::regclass
    and a.attname = 'username'
    and not a.attisdropped;

  for r in
    select c.conname
    from pg_constraint c
    where c.conrelid = 'public.user_profiles'::regclass
      and c.contype = 'c'
      and (
        c.conname = 'user_profiles_username_check'
        or (
          username_attnum is not null
          and c.conkey = array[username_attnum]
          and pg_get_constraintdef(c.oid) ~* '(~\s*''\^|regexp_replace|lower\(|char_length|btrim)'
        )
      )
  loop
    execute format(
      'alter table public.user_profiles drop constraint if exists %I',
      r.conname
    );
  end loop;
end;
$$;

-- Tambahkan CHECK constraint baru dengan `username is not null` & `btrim(username) <> ''`
-- secara eksplisit. Dengan `NOT VALID`:
-- - Data lama tidak diubah/dihapus dan tidak memblokir migrasi.
-- - Seluruh INSERT dan UPDATE baru WAJIB memenuhi semua aturan termasuk larangan NULL/kosong/spasi.
alter table public.user_profiles
  add constraint user_profiles_username_check
  check (
    username is not null
    and btrim(username) <> ''
    and username = lower(regexp_replace(btrim(username), '\s+', ' ', 'g'))
    and username ~ '^[a-z0-9_ ]{3,24}$'
    and username ~ '[a-z]'
  ) not valid;

-- Validasi constraint hanya bila seluruh data lama sudah memenuhi seluruh aturan
do $$
declare
  legacy_invalid_count bigint;
begin
  select count(*)
  into legacy_invalid_count
  from public.user_profiles
  where username is null
     or btrim(username) = ''
     or username is distinct from lower(regexp_replace(btrim(username), '\s+', ' ', 'g'))
     or username !~ '^[a-z0-9_ ]{3,24}$'
     or username !~ '[a-z]';

  if legacy_invalid_count = 0 then
    alter table public.user_profiles
      validate constraint user_profiles_username_check;
  else
    raise notice 'Constraint user_profiles_username_check aktif sebagai NOT VALID (% baris data lama NULL/kosong/tidak sesuai format/belum dinormalisasi). Data lama tidak diubah dan memerlukan penanganan manual; seluruh INSERT/UPDATE baru tetap divalidasi penuh termasuk larangan NULL.', legacy_invalid_count;
  end if;
end;
$$;

-- ----------------------------------------------------------------------------
-- 3. UNIQUE INDEX: Unik berbasis hasil normalisasi untuk semua username non-NULL
--    Partial predicate `where username is not null` menjaga kompatibilitas jika
--    ada data lama NULL sambil tetap unik ketat untuk seluruh username aktif.
-- ----------------------------------------------------------------------------
drop index if exists public.user_profiles_username_lower_uidx;
create unique index if not exists user_profiles_username_normalized_uidx
  on public.user_profiles (lower(regexp_replace(btrim(username), '\s+', ' ', 'g')))
  where username is not null;

-- ----------------------------------------------------------------------------
-- 4. RPC: public.is_username_available
--    Predicate `username is not null` + ekspresi normalisasi identik dengan
--    partial unique index agar PostgreSQL dapat langsung memakai Index Scan.
-- ----------------------------------------------------------------------------
create or replace function public.is_username_available(p_username text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  clean_name text := lower(regexp_replace(btrim(coalesce(p_username, '')), '\s+', ' ', 'g'));
begin
  if clean_name = '' or clean_name !~ '^[a-z0-9_ ]{3,24}$' or clean_name !~ '[a-z]' then
    return false;
  end if;

  return not exists (
    select 1
    from public.user_profiles
    where username is not null
      and lower(regexp_replace(btrim(username), '\s+', ' ', 'g')) = clean_name
  );
end;
$$;

grant execute on function public.is_username_available(text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 5. TRIGGER FUNCTION: public.handle_new_solaterra_user
--    Menghasilkan username ternormalisasi & fallback pasti valid (17 char:
--    `user_` + 12 hex lowercase) dengan retry anti-konflik.
-- ----------------------------------------------------------------------------
create or replace function public.handle_new_solaterra_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  meta_full_name text := btrim(coalesce(new.raw_user_meta_data->>'full_name', ''));
  meta_username text := lower(regexp_replace(btrim(coalesce(new.raw_user_meta_data->>'username', '')), '\s+', ' ', 'g'));
  candidate_username text;
  attempt int := 0;
begin
  if char_length(meta_full_name) < 2 then
    meta_full_name := coalesce(nullif(btrim(split_part(coalesce(new.email, ''), '@', 1)), ''), 'Pengguna SOLATERRA');
  end if;

  if meta_username <> '' and meta_username ~ '^[a-z0-9_ ]{3,24}$' and meta_username ~ '[a-z]' then
    candidate_username := meta_username;
  else
    candidate_username := 'user_' || substr(replace(new.id::text, '-', ''), 1, 12);
  end if;

  loop
    attempt := attempt + 1;
    begin
      insert into public.user_profiles (user_id, full_name, username, email)
      values (new.id, meta_full_name, candidate_username, coalesce(new.email, ''))
      on conflict (user_id) do nothing;
      exit;
    exception when unique_violation or check_violation then
      if attempt >= 10 then
        raise exception 'Gagal menghasilkan username fallback unik untuk user_id %', new.id;
      end if;
      if attempt = 1 then
        candidate_username := 'user_' || substr(replace(new.id::text, '-', ''), 1, 12);
      else
        candidate_username := 'user_' || substr(
          md5(new.id::text || ':' || attempt::text || ':' || clock_timestamp()::text || ':' || random()::text),
          1,
          12
        );
      end if;
    end;
  end loop;

  return new;
end;
$$;

-- Hapus semua trigger non-internal pada auth.users yang memanggil
-- public.handle_new_solaterra_user agar hanya tepat 1 trigger yang aktif.
do $$
declare
  r record;
begin
  for r in
    select t.tgname
    from pg_trigger t
    join pg_proc p on p.oid = t.tgfoid
    join pg_namespace n on n.oid = p.pronamespace
    where t.tgrelid = 'auth.users'::regclass
      and not t.tgisinternal
      and n.nspname = 'public'
      and p.proname = 'handle_new_solaterra_user'
  loop
    execute format('drop trigger if exists %I on auth.users', r.tgname);
  end loop;
end;
$$;

create trigger on_auth_user_created_solaterra
  after insert on auth.users
  for each row execute function public.handle_new_solaterra_user();

commit;
